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
        let needsOriginal = image.longestPixelDimension > maximumImageDimension
        let originalFilename = needsOriginal ? "\(id.uuidString)-original.jpg" : nil
        let resized = image.resized(maximumDimension: maximumImageDimension)
        let thumbnail = image.resized(maximumDimension: thumbnailDimension)
        let originalData = needsOriginal ? image.jpegData(compressionQuality: 0.95) : nil

        guard let imageData = resized.jpegData(compressionQuality: 0.9),
              let thumbnailData = thumbnail.jpegData(compressionQuality: 0.82),
              !needsOriginal || originalData != nil else {
            throw CocoaError(.fileWriteUnknown)
        }

        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var writtenFiles: [URL] = []
        do {
            for (filename, data) in [(imageFilename, imageData), (thumbnailFilename, thumbnailData)] {
                let url = directory.appendingPathComponent(filename)
                try data.write(to: url, options: .atomic)
                writtenFiles.append(url)
            }
            if let originalFilename, let originalData {
                let url = directory.appendingPathComponent(originalFilename)
                try originalData.write(to: url, options: .atomic)
                writtenFiles.append(url)
            }
        } catch {
            writtenFiles.forEach { try? FileManager.default.removeItem(at: $0) }
            throw error
        }

        return TripPhoto(
            id: id,
            capturedAt: capturedAt,
            latitude: coordinate?.latitude,
            longitude: coordinate?.longitude,
            imageFilename: imageFilename,
            thumbnailFilename: thumbnailFilename,
            originalFilename: originalFilename
        )
    }

    static func image(for photo: TripPhoto, thumbnail: Bool = false) -> UIImage? {
        UIImage(contentsOfFile: fileURL(for: photo, thumbnail: thumbnail).path)
    }

    static func fileURL(for photo: TripPhoto, thumbnail: Bool = false) -> URL {
        let filename = thumbnail ? photo.thumbnailFilename : photo.imageFilename
        return directory.appendingPathComponent(filename)
    }

    static func exportFileURL(for photo: TripPhoto) -> URL {
        guard let originalFilename = photo.originalFilename else { return fileURL(for: photo) }
        return directory.appendingPathComponent(originalFilename)
    }

    static func delete(_ photo: TripPhoto) {
        try? FileManager.default.removeItem(at: directory.appendingPathComponent(photo.imageFilename))
        try? FileManager.default.removeItem(at: directory.appendingPathComponent(photo.thumbnailFilename))
        if let originalFilename = photo.originalFilename {
            try? FileManager.default.removeItem(at: directory.appendingPathComponent(originalFilename))
        }
    }

    private static var directory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("AllRoads", isDirectory: true)
            .appendingPathComponent("Photos", isDirectory: true)
    }
}

private extension UIImage {
    var longestPixelDimension: CGFloat {
        max(size.width, size.height) * scale
    }

    func resized(maximumDimension: CGFloat) -> UIImage {
        let longestSide = longestPixelDimension
        guard longestSide > maximumDimension else { return self }
        let scale = maximumDimension / longestSide
        let targetSize = CGSize(width: size.width * self.scale * scale, height: size.height * self.scale * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: targetSize, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }
}
