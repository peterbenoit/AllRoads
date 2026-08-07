import CoreLocation
import Foundation

@MainActor
final class DriveRecorder: NSObject, ObservableObject {
    @Published private(set) var activeDrive: ActiveDrive?
    @Published private(set) var latestLocation: CLLocation?
    @Published private(set) var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published private(set) var hasRecoveredDrive = false
    @Published var errorMessage: String?

    private let manager = CLLocationManager()
    private weak var store: TripStore?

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
        }
    }

    func start() {
        guard activeDrive == nil else { return }
        let drive = ActiveDrive(startedAt: Date())
        activeDrive = drive
        store?.persist(activeDrive: drive)

        switch authorizationStatus {
        case .notDetermined:
            manager.requestAlwaysAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            manager.startUpdatingLocation()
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
            segments: drive.segments.filter { !$0.points.isEmpty }
        )
        manager.stopUpdatingLocation()
        activeDrive = nil
        hasRecoveredDrive = false
        store?.finish(trip)
        return trip
    }

    func discard() {
        manager.stopUpdatingLocation()
        activeDrive = nil
        hasRecoveredDrive = false
        store?.discardActiveDrive()
    }

    private var isAuthorized: Bool {
        authorizationStatus == .authorizedAlways || authorizationStatus == .authorizedWhenInUse
    }
}

extension DriveRecorder: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            authorizationStatus = manager.authorizationStatus
            if isRecording, isAuthorized {
                manager.startUpdatingLocation()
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
