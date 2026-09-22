import CoreLocation
import UIKit

enum TripPhotoStorage {
    private static let maximumImageDimension: CGFloat = 3_000
    private static let thumbnailDimension: CGFloat = 240

    static func save(
        _ image: UIImage,
        capturedAt: Date,
        coordinate: CLLocationCoordinate2D?
    ) throws -> TripPhoto {
        let id = UUID()
        let imageFilename = "\(id.uuidString).jpg"
        let thumbnailFilename = "\(id.uuidString)-thumb.jpg"
        let resized = image.resized(maximumDimension: maximumImageDimension)
        let thumbnail = image.resized(maximumDimension: thumbnailDimension)

        guard let imageData = resized.jpegData(compressionQuality: 0.9),
              let thumbnailData = thumbnail.jpegData(compressionQuality: 0.82) else {
            throw CocoaError(.fileWriteUnknown)
        }

        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try imageData.write(to: directory.appendingPathComponent(imageFilename), options: .atomic)
        do {
            try thumbnailData.write(to: directory.appendingPathComponent(thumbnailFilename), options: .atomic)
        } catch {
            try? FileManager.default.removeItem(at: directory.appendingPathComponent(imageFilename))
            throw error
        }

        return TripPhoto(
            id: id,
            capturedAt: capturedAt,
            latitude: coordinate?.latitude,
            longitude: coordinate?.longitude,
            imageFilename: imageFilename,
            thumbnailFilename: thumbnailFilename
        )
    }

    static func image(for photo: TripPhoto, thumbnail: Bool = false) -> UIImage? {
        UIImage(contentsOfFile: fileURL(for: photo, thumbnail: thumbnail).path)
    }

    static func fileURL(for photo: TripPhoto, thumbnail: Bool = false) -> URL {
        let filename = thumbnail ? photo.thumbnailFilename : photo.imageFilename
        return directory.appendingPathComponent(filename)
    }

    static func delete(_ photo: TripPhoto) {
        try? FileManager.default.removeItem(at: directory.appendingPathComponent(photo.imageFilename))
        try? FileManager.default.removeItem(at: directory.appendingPathComponent(photo.thumbnailFilename))
    }

    private static var directory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("AllRoads", isDirectory: true)
            .appendingPathComponent("Photos", isDirectory: true)
    }
}

private extension UIImage {
    func resized(maximumDimension: CGFloat) -> UIImage {
        let longestSide = max(size.width, size.height)
        guard longestSide > maximumDimension else { return self }
        let scale = maximumDimension / longestSide
        let targetSize = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: targetSize, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }
}
