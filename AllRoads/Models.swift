import CoreLocation
import Foundation

struct RoutePoint: Codable, Hashable {
    let latitude: Double
    let longitude: Double
    let timestamp: Date

    init(location: CLLocation) {
        latitude = location.coordinate.latitude
        longitude = location.coordinate.longitude
        timestamp = location.timestamp
    }

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

struct RouteSegment: Codable, Identifiable, Hashable {
    var id = UUID()
    var points: [RoutePoint] = []
}

struct Trip: Codable, Identifiable, Hashable {
    var id = UUID()
    var startedAt: Date
    var endedAt: Date
    var activeDuration: TimeInterval
    var segments: [RouteSegment]
    var title: String = ""
    var notes: String = ""

    var distance: CLLocationDistance {
        segments.reduce(0) { total, segment in
            total + zip(segment.points, segment.points.dropFirst()).reduce(0) { subtotal, pair in
                let first = CLLocation(latitude: pair.0.latitude, longitude: pair.0.longitude)
                let second = CLLocation(latitude: pair.1.latitude, longitude: pair.1.longitude)
                return subtotal + first.distance(from: second)
            }
        }
    }

    var displayTitle: String {
        title.isEmpty ? startedAt.formatted(.dateTime.weekday(.wide).hour().minute()) + " Drive" : title
    }
}

enum RecordingPhase: String, Codable {
    case recording
    case paused
}

struct ActiveDrive: Codable, Hashable {
    var id = UUID()
    var startedAt: Date
    var phase: RecordingPhase = .recording
    var segments: [RouteSegment] = [RouteSegment()]
    var accumulatedDuration: TimeInterval = 0
    var activeSince: Date? = Date()

    var activeDuration: TimeInterval {
        accumulatedDuration + (activeSince.map { Date().timeIntervalSince($0) } ?? 0)
    }
}

