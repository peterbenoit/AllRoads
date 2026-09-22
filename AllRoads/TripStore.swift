import Foundation

@MainActor
final class TripStore: ObservableObject {
    @Published private(set) var trips: [Trip] = []
    @Published private(set) var activeDrive: ActiveDrive?

    private struct Archive: Codable {
        var trips: [Trip] = []
        var activeDrive: ActiveDrive?
    }

    private var archiveURL: URL {
        let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return directory.appendingPathComponent("AllRoads", isDirectory: true)
            .appendingPathComponent("trips.json")
    }

    func load() async {
        let url = archiveURL
        guard let data = try? Data(contentsOf: url),
              let archive = try? JSONDecoder().decode(Archive.self, from: data) else { return }
        trips = archive.trips.sorted { $0.startedAt > $1.startedAt }
        activeDrive = archive.activeDrive
    }

    func persist(activeDrive: ActiveDrive?) {
        self.activeDrive = activeDrive
        save()
    }

    func finish(_ trip: Trip) {
        trips.insert(trip, at: 0)
        activeDrive = nil
        save()
    }

    func update(_ trip: Trip) {
        guard let index = trips.firstIndex(where: { $0.id == trip.id }) else { return }
        trips[index] = trip
        save()
    }

    func delete(_ trip: Trip) {
        trip.photos.forEach(TripPhotoStorage.delete)
        trips.removeAll { $0.id == trip.id }
        save()
    }

    func deletePhoto(_ photo: TripPhoto, from trip: Trip) -> Trip {
        guard let index = trips.firstIndex(where: { $0.id == trip.id }) else { return trip }
        TripPhotoStorage.delete(photo)
        var updated = trips[index]
        updated.photos.removeAll { $0.id == photo.id }
        trips[index] = updated
        save()
        return updated
    }

    func updatePhotoText(_ photoID: UUID, title: String, caption: String, in trip: Trip) -> Trip {
        guard let tripIndex = trips.firstIndex(where: { $0.id == trip.id }),
              let photoIndex = trips[tripIndex].photos.firstIndex(where: { $0.id == photoID }) else {
            return trip
        }
        trips[tripIndex].photos[photoIndex].title = title
        trips[tripIndex].photos[photoIndex].caption = caption
        save()
        return trips[tripIndex]
    }

    func markPhotosExported(_ photoIDs: Set<UUID>, at date: Date, in trip: Trip) -> Trip {
        guard let tripIndex = trips.firstIndex(where: { $0.id == trip.id }) else { return trip }
        for photoIndex in trips[tripIndex].photos.indices {
            if photoIDs.contains(trips[tripIndex].photos[photoIndex].id) {
                trips[tripIndex].photos[photoIndex].lastExportedAt = date
            }
        }
        save()
        return trips[tripIndex]
    }

    func discardActiveDrive() {
        activeDrive = nil
        save()
    }

    private func save() {
        let archive = Archive(trips: trips, activeDrive: activeDrive)
        guard let data = try? JSONEncoder().encode(archive) else { return }
        let directory = archiveURL.deletingLastPathComponent()
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try data.write(to: archiveURL, options: .atomic)
        } catch {
            assertionFailure("Unable to save trip archive: \(error)")
        }
    }
}
