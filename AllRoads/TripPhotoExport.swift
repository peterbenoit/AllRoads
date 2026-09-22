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
            "Allow AllRoads to add photos in Settings to save this photo to your library."
        case .photoUnavailable:
            "The photo file is no longer available in AllRoads."
        case .saveFailed:
            "Photos could not save this photo. Please try again."
        }
    }
}

enum TripPhotoExport {
    static func saveToPhotos(_ photo: TripPhoto) async throws {
        let fileURL = TripPhotoStorage.fileURL(for: photo)
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            throw TripPhotoExportError.photoUnavailable
        }

        let status = await authorizationStatus()
        guard status == .authorized || status == .limited else {
            throw TripPhotoExportError.accessDenied
        }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges {
                let request = PHAssetCreationRequest.forAsset()
                let options = PHAssetResourceCreationOptions()
                options.shouldMoveFile = false
                request.addResource(with: .photo, fileURL: fileURL, options: options)
                request.creationDate = photo.capturedAt

                if let coordinate = photo.coordinate, CLLocationCoordinate2DIsValid(coordinate) {
                    request.location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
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
