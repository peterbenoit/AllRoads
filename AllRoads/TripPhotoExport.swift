import CoreLocation
import Foundation
import Photos

enum TripPhotoExportError: LocalizedError, Equatable {
    case accessDenied
    case photoUnavailable
    case saveFailed

    var errorDescription: String? {
        switch self {
        case .accessDenied:
            "Allow Went This Way to add photos in Settings to save trip photos to your library."
        case .photoUnavailable:
            "A photo file is no longer available in Went This Way."
        case .saveFailed:
            "Photos could not complete the save. Please try again."
        }
    }
}

enum TripPhotoExport {
    static func saveToPhotos(_ photo: TripPhoto) async throws {
        try await saveToPhotos([photo])
    }

    static func saveToPhotos(_ photos: [TripPhoto]) async throws {
        guard !photos.isEmpty else { return }

        let photoFiles = photos.map { ($0, TripPhotoStorage.exportFileURL(for: $0)) }
        guard photoFiles.allSatisfy({ FileManager.default.fileExists(atPath: $0.1.path) }) else {
            throw TripPhotoExportError.photoUnavailable
        }

        let status = await authorizationStatus()
        guard status == .authorized || status == .limited else {
            throw TripPhotoExportError.accessDenied
        }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges {
                for (photo, fileURL) in photoFiles {
                    let request = PHAssetCreationRequest.forAsset()
                    let options = PHAssetResourceCreationOptions()
                    options.shouldMoveFile = false
                    request.addResource(with: .photo, fileURL: fileURL, options: options)
                    request.creationDate = photo.capturedAt

                    if let coordinate = photo.coordinate, CLLocationCoordinate2DIsValid(coordinate) {
                        request.location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
                    }
                }
            } completionHandler: { success, error in
                if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: error ?? TripPhotoExportError.saveFailed)
                }
            }
        }
    }

    private static func authorizationStatus() async -> PHAuthorizationStatus {
        let current = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        guard current == .notDetermined else { return current }

        return await withCheckedContinuation { continuation in
            PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
                continuation.resume(returning: status)
            }
        }
    }
}
