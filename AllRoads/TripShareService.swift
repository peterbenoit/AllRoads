import MapKit
import SwiftUI
import UIKit

enum TripShareService {
    private static let imageSize = CGSize(width: 1200, height: 1200)
    private static let mapHeight: CGFloat = 790
    private static let photoMarkerDiameter: CGFloat = 76

    static func makeImage(for trip: Trip) async throws -> UIImage {
        let options = MKMapSnapshotter.Options()
        options.size = CGSize(width: imageSize.width, height: mapHeight)
        options.scale = 1
        options.mapType = .standard
        options.showsBuildings = true

        let coordinates = trip.segments.flatMap(\.points).map(\.coordinate) + trip.photos.compactMap(\.coordinate)
        if let region = region(for: coordinates) {
            options.region = region
        }

        let snapshot = try await MKMapSnapshotter(options: options).start()
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: imageSize, format: format)

        return renderer.image { context in
            snapshot.image.draw(in: CGRect(origin: .zero, size: options.size))
            drawRoute(trip, on: snapshot, in: context.cgContext)
            drawPhotoMarkers(trip, on: snapshot, in: context.cgContext)
            drawSummary(trip, in: context.cgContext)
        }
    }

    static func makeShareFile(for trip: Trip) async throws -> URL {
        let image = try await makeImage(for: trip)
        guard let data = image.pngData() else {
            throw CocoaError(.fileWriteUnknown)
        }

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("WentThisWay-\(trip.id.uuidString).png")
        try data.write(to: url, options: .atomic)
        return url
    }

    private static func region(for coordinates: [CLLocationCoordinate2D]) -> MKCoordinateRegion? {
        guard let first = coordinates.first else { return nil }

        var minLatitude = first.latitude
        var maxLatitude = first.latitude
        var minLongitude = first.longitude
        var maxLongitude = first.longitude

        for coordinate in coordinates.dropFirst() {
            minLatitude = min(minLatitude, coordinate.latitude)
            maxLatitude = max(maxLatitude, coordinate.latitude)
            minLongitude = min(minLongitude, coordinate.longitude)
            maxLongitude = max(maxLongitude, coordinate.longitude)
        }

        let latitudeDelta = max((maxLatitude - minLatitude) * 1.35, 0.01)
        let longitudeDelta = max((maxLongitude - minLongitude) * 1.35, 0.01)
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(
                latitude: (minLatitude + maxLatitude) / 2,
                longitude: (minLongitude + maxLongitude) / 2
            ),
            span: MKCoordinateSpan(latitudeDelta: latitudeDelta, longitudeDelta: longitudeDelta)
        )
    }

    private static func drawRoute(_ trip: Trip, on snapshot: MKMapSnapshotter.Snapshot, in context: CGContext) {
        context.setLineCap(.round)
        context.setLineJoin(.round)

        for segment in trip.segments where segment.points.count > 1 {
            let points = segment.points.map { snapshot.point(for: $0.coordinate) }
            let path = CGMutablePath()
            path.move(to: points[0])
            points.dropFirst().forEach { path.addLine(to: $0) }

            context.addPath(path)
            context.setStrokeColor(UIColor.white.withAlphaComponent(0.9).cgColor)
            context.setLineWidth(13)
            context.strokePath()

            context.addPath(path)
            context.setStrokeColor(UIColor.systemGreen.cgColor)
            context.setLineWidth(8)
            context.strokePath()
        }
    }

    private static func drawPhotoMarkers(
        _ trip: Trip,
        on snapshot: MKMapSnapshotter.Snapshot,
        in context: CGContext
    ) {
        let mapBounds = CGRect(x: 0, y: 0, width: imageSize.width, height: mapHeight)

        for photo in trip.photos {
            guard let coordinate = photo.coordinate,
                  let image = TripPhotoStorage.image(for: photo, thumbnail: true) else { continue }

            let point = snapshot.point(for: coordinate)
            guard mapBounds.contains(point) else { continue }

            let markerRect = CGRect(
                x: point.x - photoMarkerDiameter / 2,
                y: point.y - photoMarkerDiameter / 2,
                width: photoMarkerDiameter,
                height: photoMarkerDiameter
            )
            let photoRect = markerRect.insetBy(dx: 6, dy: 6)

            context.saveGState()
            context.setShadow(offset: CGSize(width: 0, height: 4), blur: 8, color: UIColor.black.withAlphaComponent(0.35).cgColor)
            context.setFillColor(UIColor.white.cgColor)
            context.fillEllipse(in: markerRect)
            context.restoreGState()

            context.saveGState()
            context.addEllipse(in: photoRect)
            context.clip()
            image.draw(in: aspectFillRect(for: image.size, in: photoRect))
            context.restoreGState()
        }
    }

    private static func aspectFillRect(for imageSize: CGSize, in bounds: CGRect) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0 else { return bounds }
        let scale = max(bounds.width / imageSize.width, bounds.height / imageSize.height)
        let size = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        return CGRect(
            x: bounds.midX - size.width / 2,
            y: bounds.midY - size.height / 2,
            width: size.width,
            height: size.height
        )
    }

    private static func drawSummary(_ trip: Trip, in context: CGContext) {
        let footer = CGRect(x: 0, y: mapHeight, width: imageSize.width, height: imageSize.height - mapHeight)
        context.setFillColor(UIColor.systemBackground.cgColor)
        context.fill(footer)

        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byTruncatingTail
        let secondary = UIColor.secondaryLabel
        let left: CGFloat = 70
        let width = imageSize.width - (left * 2)

        NSString(string: trip.displayTitle).draw(
            in: CGRect(x: left, y: mapHeight + 48, width: width, height: 66),
            withAttributes: [
                .font: UIFont.systemFont(ofSize: 48, weight: .bold),
                .foregroundColor: UIColor.label,
                .paragraphStyle: paragraph
            ]
        )

        let date = trip.startedAt.formatted(.dateTime.weekday(.wide).month(.wide).day().year())
        NSString(string: date).draw(
            in: CGRect(x: left, y: mapHeight + 118, width: width, height: 40),
            withAttributes: [.font: UIFont.systemFont(ofSize: 27), .foregroundColor: secondary]
        )

        let stats = "\(trip.distance.formattedDistance)  •  \(trip.activeDuration.formattedDuration)"
        NSString(string: stats).draw(
            in: CGRect(x: left, y: mapHeight + 180, width: width, height: 48),
            withAttributes: [.font: UIFont.systemFont(ofSize: 34, weight: .semibold), .foregroundColor: UIColor.label]
        )

        if !trip.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            NSString(string: trip.notes).draw(
                in: CGRect(x: left, y: mapHeight + 250, width: width, height: 94),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 27),
                    .foregroundColor: secondary,
                    .paragraphStyle: paragraph
                ]
            )
        }

        NSString(string: "ALLROADS").draw(
            at: CGPoint(x: left, y: imageSize.height - 52),
            withAttributes: [
                .font: UIFont.systemFont(ofSize: 20, weight: .bold),
                .foregroundColor: UIColor.systemGreen,
                .kern: 3
            ]
        )
    }
}

struct ActivityView: UIViewControllerRepresentable {
    let file: URL
    let trip: Trip

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let tripDetails = TripShareDetails(
            subject: trip.displayTitle,
            body: trip.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        let photoFiles = trip.photos
            .map { TripPhotoStorage.fileURL(for: $0) }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
        let controller = UIActivityViewController(
            activityItems: [file] + photoFiles + [tripDetails],
            applicationActivities: nil
        )
        // Mail does not consistently ask every activity-item source for a subject when
        // multiple file attachments are present. Setting it on the controller covers
        // that path while TripShareDetails continues to support other mail activities.
        controller.setValue(trip.displayTitle, forKey: "subject")
        return controller
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

private final class TripShareDetails: NSObject, UIActivityItemSource {
    let subject: String
    let body: String

    init(subject: String, body: String) {
        self.subject = subject
        self.body = body
    }

    func activityViewControllerPlaceholderItem(_ activityViewController: UIActivityViewController) -> Any {
        body
    }

    func activityViewController(
        _ activityViewController: UIActivityViewController,
        itemForActivityType activityType: UIActivity.ActivityType?
    ) -> Any? {
        body.isEmpty ? nil : body
    }

    func activityViewController(
        _ activityViewController: UIActivityViewController,
        subjectForActivityType activityType: UIActivity.ActivityType?
    ) -> String {
        subject
    }
}
