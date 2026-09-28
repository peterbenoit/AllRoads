import MapKit
import SwiftUI
import UIKit

struct TripDetailView: View {
    @EnvironmentObject private var store: TripStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var trip: Trip
    @State private var position: MapCameraPosition = .automatic
    @State private var showDeleteConfirmation = false
    @State private var isDeletingTrip = false
    @State private var shareFile: URL?
    @State private var showWebShare = false
    @State private var isPreparingShare = false
    @State private var shareError: String?
    @State private var selectedPhoto: TripPhoto?
    @State private var showPhotoExportConfirmation = false
    @State private var isExportingPhotos = false
    @State private var photoExportError: String?
    @State private var offerPhotosSettings = false
    let isCompletion: Bool

    init(trip: Trip, isCompletion: Bool = false) {
        _trip = State(initialValue: trip)
        self.isCompletion = isCompletion
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Map(position: $position) {
                    ForEach(trip.segments) { segment in
                        if segment.points.count > 1 {
                            MapPolyline(coordinates: segment.points.map(\.coordinate))
                                .stroke(.white.opacity(0.85), style: StrokeStyle(lineWidth: 11, lineCap: .round, lineJoin: .round))
                            MapPolyline(coordinates: segment.points.map(\.coordinate))
                                .stroke(.green, style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round))
                        }
                    }
                    ForEach(trip.photos) { photo in
                        if let coordinate = photo.coordinate {
                            Annotation(photo.mapLabel, coordinate: coordinate) {
                                Button {
                                    selectedPhoto = photo
                                } label: {
                                    TripPhotoPin(photo: photo)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .mapStyle(.standard(elevation: .realistic))
                .frame(height: 340)
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .padding(.horizontal)

                if !trip.photos.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Photos")
                            .font(.headline)

                        if exportedPhotoCount > 0 {
                            Text("\(exportedPhotoCount) of \(trip.photos.count) previously exported to Photos")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                            ForEach(trip.photos) { photo in
                                Button {
                                    selectedPhoto = photo
                                } label: {
                                    Group {
                                        if let image = TripPhotoStorage.image(for: photo, thumbnail: true) {
                                            Image(uiImage: image)
                                                .resizable()
                                                .scaledToFill()
                                        } else {
                                            Image(systemName: "photo")
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    .frame(maxWidth: .infinity)
                                    .aspectRatio(1, contentMode: .fit)
                                    .background(.quaternary)
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                                    .clipped()
                                    .overlay(alignment: .topTrailing) {
                                        if photo.lastExportedAt != nil {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundStyle(.white, .green)
                                                .font(.title3)
                                                .padding(8)
                                        }
                                    }
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(photo.mapLabel)
                                .accessibilityValue(photo.lastExportedAt == nil ? "Export history not recorded" : "Previously exported to Photos")
                            }
                        }

                        Button {
                            showPhotoExportConfirmation = true
                        } label: {
                            if isExportingPhotos {
                                ProgressView()
                                    .frame(maxWidth: .infinity)
                                    .accessibilityLabel("Saving photos to Photos")
                            } else {
                                Label(
                                    exportedPhotoCount == trip.photos.count ? "Save All Again" : "Save All to Photos",
                                    systemImage: "square.and.arrow.down"
                                )
                                .frame(maxWidth: .infinity)
                            }
                        }
                        .buttonStyle(.bordered)
                        .disabled(isExportingPhotos)
                        .alert("Save \(trip.photos.count) \(trip.photos.count == 1 ? "photo" : "photos") to Photos?", isPresented: $showPhotoExportConfirmation) {
                            Button(trip.photos.count == 1 ? "Save Photo" : "Save Photos") { saveAllPhotos() }
                            Button("Cancel", role: .cancel) {}
                        } message: {
                            Text("This adds new copies, including any photos exported before.")
                        }
                    }
                    .padding(.horizontal)
                    .alert("Unable to Save Photos", isPresented: Binding(
                        get: { photoExportError != nil },
                        set: { if !$0 { photoExportError = nil } }
                    )) {
                        if offerPhotosSettings {
                            Button("Open Settings") {
                                if let url = URL(string: UIApplication.openSettingsURLString) {
                                    openURL(url)
                                }
                            }
                        }
                        Button("OK", role: .cancel) {}
                    } message: {
                        Text(photoExportError ?? "Please try again.")
                    }
                }

                HStack(spacing: 12) {
                    StatCard(title: "Distance", value: trip.distance.formattedDistance, icon: "road.lanes")
                    StatCard(title: "Drive time", value: trip.activeDuration.formattedDuration, icon: "clock")
                }
                .padding(.horizontal)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Trip title").font(.caption).foregroundStyle(.secondary)
                    TextField("Optional title", text: $trip.title)
                        .textFieldStyle(.roundedBorder)

                    Text("Notes").font(.caption).foregroundStyle(.secondary).padding(.top, 8)
                    TextEditor(text: $trip.notes)
                        .frame(minHeight: 100)
                        .padding(8)
                        .background(.quaternary, in: RoundedRectangle(cornerRadius: 10))

                    Text(trip.startedAt, format: .dateTime.weekday(.wide).month(.wide).day().year().hour().minute())
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal)

                Button {
                    store.update(trip)
                    showWebShare = true
                } label: {
                    Label("Share as Web Page", systemImage: "globe")
                }
                .buttonStyle(.bordered)

                if !isCompletion {
                    Button("Delete Trip", role: .destructive) { showDeleteConfirmation = true }
                        .disabled(isDeletingTrip)
                        .padding(.bottom)
                }
            }
            .padding(.top)
        }
        .navigationTitle(isCompletion ? "Drive Complete" : trip.displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Share Trip", systemImage: "square.and.arrow.up") {
                    prepareShare()
                }
                .disabled(isPreparingShare)
            }
            if isCompletion {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        store.update(trip)
                        dismiss()
                    }
                }
            }
        }
        .onDisappear { store.update(trip) }
        .sheet(isPresented: Binding(
            get: { shareFile != nil },
            set: { if !$0 { removeShareFile() } }
        )) {
            if let shareFile {
                ActivityView(file: shareFile, trip: trip)
                    .presentationDetents([.medium, .large])
            }
        }
        .sheet(item: $selectedPhoto) { photo in
            TripPhotoDetailView(
                photo: photo,
                onUpdate: { updatedPhoto in
                    trip = store.updatePhotoText(
                        updatedPhoto.id,
                        title: updatedPhoto.title,
                        caption: updatedPhoto.caption,
                        in: trip
                    )
                },
                onExport: { date in
                    trip = store.markPhotosExported([photo.id], at: date, in: trip)
                },
                onDelete: {
                    trip = store.deletePhoto(photo, from: trip)
                    selectedPhoto = nil
                }
            )
        }
        .sheet(isPresented: $showWebShare) {
            WebShareView(trip: trip)
        }
        .alert("Unable to Share Trip", isPresented: Binding(
            get: { shareError != nil },
            set: { if !$0 { shareError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(shareError ?? "Please try again.")
        }
        .alert("Delete this trip permanently?", isPresented: $showDeleteConfirmation) {
            Button("Delete Trip", role: .destructive) {
                deleteTrip()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The saved route, notes, and photos will be deleted. If this drive has a shared web page, Went This Way will stop sharing it first.")
        }
    }

    private func saveAllPhotos() {
        guard !isExportingPhotos, !trip.photos.isEmpty else { return }
        let photos = trip.photos
        isExportingPhotos = true
        offerPhotosSettings = false

        Task {
            defer { isExportingPhotos = false }
            do {
                try await TripPhotoExport.saveToPhotos(photos)
                trip = store.markPhotosExported(Set(photos.map(\.id)), at: Date(), in: trip)
            } catch {
                offerPhotosSettings = error as? TripPhotoExportError == .accessDenied
                photoExportError = error.localizedDescription
            }
        }
    }

    private var exportedPhotoCount: Int {
        trip.photos.filter { $0.lastExportedAt != nil }.count
    }

    private func prepareShare() {
        store.update(trip)
        isPreparingShare = true

        Task {
            do {
                shareFile = try await TripShareService.makeShareFile(for: trip)
            } catch {
                shareError = error.localizedDescription
            }
            isPreparingShare = false
        }
    }

    private func removeShareFile() {
        if let shareFile {
            try? FileManager.default.removeItem(at: shareFile)
        }
        shareFile = nil
    }

    private func deleteTrip() {
        isDeletingTrip = true
        Task {
            defer { isDeletingTrip = false }
            do {
                if let published = WebShareService.publishedTrip(for: trip.id) {
                    try await WebShareService.revoke(published, tripID: trip.id)
                }
                store.delete(trip)
                dismiss()
            } catch {
                shareError = "Unable to stop sharing the web page: \(error.localizedDescription)"
            }
        }
    }
}

private struct StatCard: View {
    let title: String
    let value: String
    let icon: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: icon)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.bold())
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}

extension CLLocationDistance {
    var formattedDistance: String {
        Measurement(value: self, unit: UnitLength.meters)
            .converted(to: .miles)
            .formatted(.measurement(width: .abbreviated, usage: .road))
    }
}

extension TimeInterval {
    var formattedDuration: String {
        Duration.seconds(self).formatted(.time(pattern: .hourMinute))
    }
}
