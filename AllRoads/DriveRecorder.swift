import CoreLocation
import Foundation
import UIKit
import UserNotifications

@MainActor
final class DriveRecorder: NSObject, ObservableObject {
    @Published private(set) var activeDrive: ActiveDrive?
    @Published private(set) var latestLocation: CLLocation?
    @Published private(set) var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published private(set) var hasRecoveredDrive = false
    @Published var errorMessage: String?

    private let manager = CLLocationManager()
    private let inactivityReminder = InactivityReminder()
    private weak var store: TripStore?
    private var movementAnchor: CLLocation?
    private var lastReminderResetAt: Date?

    override init() {
        super.init()
        manager.delegate = self
        manager.activityType = .automotiveNavigation
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 8
        manager.pausesLocationUpdatesAutomatically = false
        manager.allowsBackgroundLocationUpdates = true
        manager.showsBackgroundLocationIndicator = true
        authorizationStatus = manager.authorizationStatus
    }

    var isRecording: Bool { activeDrive?.phase == .recording }
    var isPaused: Bool { activeDrive?.phase == .paused }

    func connect(to store: TripStore) {
        self.store = store
    }

    func restore(_ drive: ActiveDrive?) {
        activeDrive = drive
        hasRecoveredDrive = drive != nil
    }

    func continueRecoveredDrive() {
        guard let drive = activeDrive else { return }
        hasRecoveredDrive = false
        if drive.phase == .paused {
            resume()
        } else if isAuthorized {
            manager.startUpdatingLocation()
            prepareInactivityReminder()
        }
    }

    func start() {
        guard activeDrive == nil else { return }
        latestLocation = nil
        let drive = ActiveDrive(startedAt: Date())
        activeDrive = drive
        store?.persist(activeDrive: drive)

        switch authorizationStatus {
        case .notDetermined:
            manager.requestAlwaysAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            manager.startUpdatingLocation()
            prepareInactivityReminder()
        default:
            errorMessage = "Location access is required to record a drive. Enable it in Settings."
        }
    }

    func pause() {
        guard var drive = activeDrive, drive.phase == .recording else { return }
        if let activeSince = drive.activeSince {
            drive.accumulatedDuration += Date().timeIntervalSince(activeSince)
        }
        drive.activeSince = nil
        drive.phase = .paused
        activeDrive = drive
        manager.stopUpdatingLocation()
        cancelInactivityReminder()
        store?.persist(activeDrive: drive)
    }

    func resume() {
        guard var drive = activeDrive, drive.phase == .paused else { return }
        drive.phase = .recording
        drive.activeSince = Date()
        drive.segments.append(RouteSegment())
        activeDrive = drive
        store?.persist(activeDrive: drive)
        manager.startUpdatingLocation()
        prepareInactivityReminder()
    }

    func finish() -> Trip? {
        guard var drive = activeDrive else { return nil }
        if let activeSince = drive.activeSince {
            drive.accumulatedDuration += Date().timeIntervalSince(activeSince)
        }
        let trip = Trip(
            startedAt: drive.startedAt,
            endedAt: Date(),
            activeDuration: drive.accumulatedDuration,
            segments: drive.segments.filter { !$0.points.isEmpty },
            photos: drive.photos
        )
        manager.stopUpdatingLocation()
        cancelInactivityReminder()
        activeDrive = nil
        latestLocation = nil
        hasRecoveredDrive = false
        store?.finish(trip)
        return trip
    }

    func discard() {
        if let activeDrive {
            activeDrive.photos.forEach(TripPhotoStorage.delete)
        }
        manager.stopUpdatingLocation()
        cancelInactivityReminder()
        activeDrive = nil
        latestLocation = nil
        hasRecoveredDrive = false
        store?.discardActiveDrive()
    }

    func addPhoto(_ image: UIImage) async throws {
        guard var drive = activeDrive else { return }
        let location = photoLocation(in: drive)
        let photo = try TripPhotoStorage.save(
            image,
            capturedAt: Date(),
            coordinate: location?.coordinate
        )
        drive.photos.append(photo)
        activeDrive = drive
        store?.persist(activeDrive: drive)
    }

    func confirmStillRecording() {
        guard isRecording else { return }
        prepareInactivityReminder()
    }

    private func photoLocation(in drive: ActiveDrive) -> CLLocation? {
        if let latestLocation { return latestLocation }
        guard let point = drive.segments.last?.points.last else { return nil }
        return CLLocation(
            coordinate: point.coordinate,
            altitude: 0,
            horizontalAccuracy: -1,
            verticalAccuracy: -1,
            timestamp: point.timestamp
        )
    }

    private var isAuthorized: Bool {
        authorizationStatus == .authorizedAlways || authorizationStatus == .authorizedWhenInUse
    }

    private func prepareInactivityReminder() {
        movementAnchor = nil
        lastReminderResetAt = nil
        Task {
            guard await inactivityReminder.requestAuthorization(), isRecording else { return }
            await inactivityReminder.schedule()
            guard isRecording else {
                inactivityReminder.cancel()
                return
            }
            lastReminderResetAt = Date()
        }
    }

    private func resetInactivityReminderIfVehicleMoved(to location: CLLocation) {
        let hasVehicleSpeed = location.speed >= 2.5
        let movedMeaningfully = movementAnchor.map {
            let distanceThreshold = max(75, location.horizontalAccuracy + $0.horizontalAccuracy)
            return location.distance(from: $0) >= distanceThreshold
        } ?? true
        guard hasVehicleSpeed || movedMeaningfully else { return }

        movementAnchor = location
        guard lastReminderResetAt.map({ Date().timeIntervalSince($0) >= 30 }) ?? true else { return }
        lastReminderResetAt = Date()
        Task {
            guard isRecording else { return }
            await inactivityReminder.schedule()
        }
    }

    private func cancelInactivityReminder() {
        movementAnchor = nil
        lastReminderResetAt = nil
        inactivityReminder.cancel()
    }
}

extension DriveRecorder: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            authorizationStatus = manager.authorizationStatus
            if isRecording, isAuthorized {
                manager.startUpdatingLocation()
                prepareInactivityReminder()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        Task { @MainActor in
            guard var drive = activeDrive, drive.phase == .recording else { return }
            let usable = locations.filter {
                $0.horizontalAccuracy >= 0 && $0.horizontalAccuracy <= 65 && abs($0.timestamp.timeIntervalSinceNow) < 30
            }
            guard !usable.isEmpty else { return }
            latestLocation = usable.last
            if let latestLocation {
                resetInactivityReminderIfVehicleMoved(to: latestLocation)
            }
            guard var segment = drive.segments.popLast() else { return }
            segment.points.append(contentsOf: usable.map(RoutePoint.init))
            drive.segments.append(segment)
            activeDrive = drive
            store?.persist(activeDrive: drive)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            guard (error as? CLError)?.code != .locationUnknown else { return }
            errorMessage = error.localizedDescription
        }
    }
}

private final class InactivityReminder {
    private let center = UNUserNotificationCenter.current()
    private let identifier = "drive-inactivity-reminder"
    private let interval: TimeInterval = 10 * 60

    func requestAuthorization() async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        case .denied:
            return false
        @unknown default:
            return false
        }
    }

    func schedule() async {
        let content = UNMutableNotificationContent()
        content.title = "Are you still driving?"
        content.body = "Went This Way hasn’t detected movement for 10 minutes. Continue recording or finish this drive."
        content.sound = .default
        content.interruptionLevel = .timeSensitive
        content.categoryIdentifier = InactivityNotificationActions.categoryIdentifier

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        try? await center.add(request)
    }

    func cancel() {
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        center.removeDeliveredNotifications(withIdentifiers: [identifier])
    }
}
