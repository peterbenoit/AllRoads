import Foundation
import Security
import UIKit

struct PublishedTrip: Codable {
    let id: UUID
    let url: URL
    let secret: String
    let serverURL: URL
}

enum WebShareError: LocalizedError {
    case invalidServer
    case missingPhoto
    case photoTooLarge
    case unableToSaveLink
    case server(String)

    var errorDescription: String? {
        switch self {
        case .invalidServer: "Enter an HTTPS server URL and a publishing key."
        case .missingPhoto: "One of this trip's photos is missing from the phone."
        case .photoTooLarge: "A photo is too large to publish."
        case .unableToSaveLink: "The iPhone could not save the link needed to stop sharing. The page was not published."
        case .server(let message): message
        }
    }
}

enum WebShareService {
    private static let keychainService = "com.peterbenoit.AllRoads.websharing"
    private static let publisherAccount = "publisher-key"

    static var serverURL: String {
        get { UserDefaults.standard.string(forKey: "webShare.serverURL") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "webShare.serverURL") }
    }

    static var publisherKey: String {
        get { readSecret(publisherAccount) ?? "" }
        set { saveSecret(newValue, account: publisherAccount) }
    }

    static func publishedTrip(for id: UUID) -> PublishedTrip? {
        guard let data = readSecret("trip-\(id.uuidString)")?.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(PublishedTrip.self, from: data)
    }

    static func publish(_ trip: Trip, serverURL rawURL: String, key: String) async throws -> PublishedTrip {
        guard let base = URL(string: rawURL.trimmingCharacters(in: .whitespacesAndNewlines)),
              base.scheme == "https", base.host != nil, base.path.isEmpty || base.path == "/",
              base.query == nil, base.fragment == nil, !key.isEmpty else { throw WebShareError.invalidServer }
        let payload = WebTripPayload(trip: trip)
        var request = URLRequest(url: base.appending(path: "api/trips"))
        request.httpMethod = "POST"
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        request.httpBody = try encoder.encode(payload)
        let response: CreateResponse = try await send(request)

        for photo in trip.photos {
            guard let image = TripPhotoStorage.image(for: photo),
                  let bytes = compressedJPEG(image) else { throw WebShareError.missingPhoto }
            guard bytes.count <= 3_000_000 else { throw WebShareError.photoTooLarge }
            var upload = URLRequest(url: base.appending(path: "api/trips/\(response.id.uuidString.lowercased())/photos/\(photo.id.uuidString.lowercased())"))
            upload.httpMethod = "PUT"
            upload.setValue(response.secret, forHTTPHeaderField: "x-trip-secret")
            upload.setValue("image/jpeg", forHTTPHeaderField: "Content-Type")
            upload.httpBody = bytes
            let _: UploadResponse = try await send(upload)
        }

        var finish = URLRequest(url: base.appending(path: "api/trips/\(response.id.uuidString.lowercased())"))
        finish.httpMethod = "PATCH"
        finish.setValue(response.secret, forHTTPHeaderField: "x-trip-secret")
        let _: FinalizeResponse = try await send(finish)

        let record = PublishedTrip(id: response.id, url: response.url, secret: response.secret, serverURL: base)
        let recordData = try JSONEncoder().encode(record)
        let saved = String(data: recordData, encoding: .utf8).map {
            saveSecret($0, account: "trip-\(trip.id.uuidString)")
        } ?? false
        if !saved {
            try? await revoke(record, tripID: trip.id)
            throw WebShareError.unableToSaveLink
        }
        WebShareService.serverURL = rawURL
        WebShareService.publisherKey = key
        return record
    }

    static func revoke(_ record: PublishedTrip, tripID: UUID) async throws {
        var request = URLRequest(url: record.serverURL.appending(path: "api/trips/\(record.id.uuidString.lowercased())"))
        request.httpMethod = "DELETE"
        request.setValue(record.secret, forHTTPHeaderField: "x-trip-secret")
        let _: RevokeResponse = try await send(request)
        deleteSecret("trip-\(tripID.uuidString)")
    }

    private static func send<T: Decodable>(_ request: URLRequest) async throws -> T {
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw WebShareError.server("No server response.") }
        guard (200..<300).contains(http.statusCode) else {
            let message = (try? JSONDecoder().decode(ServerError.self, from: data).error) ?? "Server returned \(http.statusCode)."
            throw WebShareError.server(message)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    private static func compressedJPEG(_ image: UIImage) -> Data? {
        let maxDimension: CGFloat = 1600
        let scale = min(1, maxDimension / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let smaller = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return smaller.jpegData(compressionQuality: 0.72)
    }

    private static func query(_ account: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: keychainService,
         kSecAttrAccount as String: account]
    }

    private static func readSecret(_ account: String) -> String? {
        var query = query(account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    private static func saveSecret(_ value: String, account: String) -> Bool {
        deleteSecret(account)
        var item = query(account)
        item[kSecValueData as String] = Data(value.utf8)
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }

    private static func deleteSecret(_ account: String) {
        SecItemDelete(query(account) as CFDictionary)
    }
}

private struct WebTripPayload: Encodable {
    let title: String
    let notes: String
    let startedAt: Date
    let endedAt: Date
    let distanceMeters: Double
    let activeDuration: Double
    let segments: [[WebPoint]]
    let photos: [WebPhoto]

    init(trip: Trip) {
        title = trip.title
        notes = trip.notes
        startedAt = trip.startedAt
        endedAt = trip.endedAt
        distanceMeters = trip.distance
        activeDuration = trip.activeDuration
        segments = trip.segments.map { $0.points.map { WebPoint(latitude: $0.latitude, longitude: $0.longitude) } }
        photos = trip.photos.map { WebPhoto(id: $0.id.uuidString.lowercased(), title: $0.title, caption: $0.caption, capturedAt: $0.capturedAt, latitude: $0.latitude, longitude: $0.longitude) }
    }
}

private struct WebPoint: Encodable { let latitude: Double; let longitude: Double }
private struct WebPhoto: Encodable { let id: String; let title: String; let caption: String; let capturedAt: Date; let latitude: Double?; let longitude: Double? }
private struct CreateResponse: Decodable { let id: UUID; let url: URL; let secret: String }
private struct UploadResponse: Decodable { let uploaded: Bool }
private struct FinalizeResponse: Decodable { let url: URL }
private struct RevokeResponse: Decodable { let revoked: Bool }
private struct ServerError: Decodable { let error: String }
