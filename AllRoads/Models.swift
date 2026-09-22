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
    var photos: [TripPhoto] = []

    init(
        id: UUID = UUID(),
        startedAt: Date,
        endedAt: Date,
        activeDuration: TimeInterval,
        segments: [RouteSegment],
        title: String = "",
        notes: String = "",
        photos: [TripPhoto] = []
    ) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.activeDuration = activeDuration
        self.segments = segments
        self.title = title
        self.notes = notes
        self.photos = photos
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        startedAt = try container.decode(Date.self, forKey: .startedAt)
        endedAt = try container.decode(Date.self, forKey: .endedAt)
        activeDuration = try container.decode(TimeInterval.self, forKey: .activeDuration)
        segments = try container.decode([RouteSegment].self, forKey: .segments)
        title = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
        notes = try container.decodeIfPresent(String.self, forKey: .notes) ?? ""
        photos = try container.decodeIfPresent([TripPhoto].self, forKey: .photos) ?? []
    }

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

struct TripPhoto: Codable, Identifiable, Hashable {
    var id = UUID()
    var capturedAt: Date
    var latitude: Double?
    var longitude: Double?
    var imageFilename: String
    var thumbnailFilename: String
    var originalFilename: String?
    var title: String = ""
    var caption: String = ""
    var lastExportedAt: Date?

    var displayTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Trip Photo" : title
    }

    var mapLabel: String {
        let trimmedCaption = caption.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedCaption.isEmpty ? displayTitle : "\(displayTitle): \(trimmedCaption)"
    }

    init(
        id: UUID = UUID(),
        capturedAt: Date,
        latitude: Double?,
        longitude: Double?,
        imageFilename: String,
        thumbnailFilename: String,
        originalFilename: String? = nil,
        title: String = "",
        caption: String = "",
        lastExportedAt: Date? = nil
    ) {
        self.id = id
        self.capturedAt = capturedAt
        self.latitude = latitude
        self.longitude = longitude
        self.imageFilename = imageFilename
        self.thumbnailFilename = thumbnailFilename
        self.originalFilename = originalFilename
        self.title = title
        self.caption = caption
        self.lastExportedAt = lastExportedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        capturedAt = try container.decode(Date.self, forKey: .capturedAt)
        latitude = try container.decodeIfPresent(Double.self, forKey: .latitude)
        longitude = try container.decodeIfPresent(Double.self, forKey: .longitude)
        imageFilename = try container.decode(String.self, forKey: .imageFilename)
        thumbnailFilename = try container.decode(String.self, forKey: .thumbnailFilename)
        originalFilename = try container.decodeIfPresent(String.self, forKey: .originalFilename)
        title = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
        caption = try container.decodeIfPresent(String.self, forKey: .caption) ?? ""
        lastExportedAt = try container.decodeIfPresent(Date.self, forKey: .lastExportedAt)
    }

    var coordinate: CLLocationCoordinate2D? {
        guard let latitude, let longitude else { return nil }
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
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
    var photos: [TripPhoto] = []

    init(
        id: UUID = UUID(),
        startedAt: Date,
        phase: RecordingPhase = .recording,
        segments: [RouteSegment] = [RouteSegment()],
        accumulatedDuration: TimeInterval = 0,
        activeSince: Date? = Date(),
        photos: [TripPhoto] = []
    ) {
        self.id = id
        self.startedAt = startedAt
        self.phase = phase
        self.segments = segments
        self.accumulatedDuration = accumulatedDuration
        self.activeSince = activeSince
        self.photos = photos
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        startedAt = try container.decode(Date.self, forKey: .startedAt)
        phase = try container.decode(RecordingPhase.self, forKey: .phase)
        segments = try container.decode([RouteSegment].self, forKey: .segments)
        accumulatedDuration = try container.decode(TimeInterval.self, forKey: .accumulatedDuration)
        activeSince = try container.decodeIfPresent(Date.self, forKey: .activeSince)
        photos = try container.decodeIfPresent([TripPhoto].self, forKey: .photos) ?? []
    }

    var activeDuration: TimeInterval {
        accumulatedDuration + (activeSince.map { Date().timeIntervalSince($0) } ?? 0)
    }
}
