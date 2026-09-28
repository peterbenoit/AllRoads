import MapKit
import SwiftUI
import UIKit

struct TripPhotoPin: View {
    let photo: TripPhoto

    var body: some View {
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
        .frame(width: 44, height: 44)
        .background(.background)
        .clipShape(Circle())
        .overlay(Circle().stroke(.white, lineWidth: 3))
        .shadow(radius: 3, y: 2)
        .accessibilityLabel(photo.mapLabel)
    }
}

struct TripPhotoDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    let photo: TripPhoto
    let onUpdate: (TripPhoto) -> Void
    let onExport: (Date) -> Void
    let onDelete: () -> Void
    @State private var showDeleteConfirmation = false
    @State private var title: String
    @State private var caption: String
    @State private var isSavingToPhotos = false
    @State private var lastExportedAt: Date?
    @State private var photoSaveError: String?
    @State private var offerPhotosSettings = false

    private var hasGoogleMaps: Bool {
        UIApplication.shared.canOpenURL(URL(string: "comgooglemaps://")!)
    }

    init(
        photo: TripPhoto,
        onUpdate: @escaping (TripPhoto) -> Void,
        onExport: @escaping (Date) -> Void,
        onDelete: @escaping () -> Void
    ) {
        self.photo = photo
        self.onUpdate = onUpdate
        self.onExport = onExport
        self.onDelete = onDelete
        _title = State(initialValue: photo.title)
        _caption = State(initialValue: photo.caption)
        _lastExportedAt = State(initialValue: photo.lastExportedAt)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let image = TripPhotoStorage.image(for: photo) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: .infinity)
                    } else {
                        ContentUnavailableView("Photo Unavailable", systemImage: "photo.badge.exclamationmark")
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        TextField("Photo title", text: $title)
                            .textFieldStyle(.roundedBorder)

                        TextField("Short caption (optional)", text: $caption, axis: .vertical)
                            .lineLimit(1...2)
                            .textFieldStyle(.roundedBorder)

                        Label {
                            Text(photo.capturedAt, format: .dateTime.weekday(.wide).month(.wide).day().year().hour().minute())
                        } icon: {
                            Image(systemName: "clock")
                        }

                        if let latitude = photo.latitude, let longitude = photo.longitude {
                            Label(
                                String(format: "%.5f, %.5f", latitude, longitude),
                                systemImage: "location"
                            )
                        }
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal)

                    if let coordinate = photo.coordinate, CLLocationCoordinate2DIsValid(coordinate) {
                        Menu {
                            Button("Apple Maps", systemImage: "map") {
                                saveChanges()
                                openAppleMaps(to: coordinate)
                            }

                            if hasGoogleMaps {
                                Button("Google Maps", systemImage: "map") {
                                    saveChanges()
                                    openGoogleMaps(to: coordinate)
                                }
                            }
                        } label: {
                            Label("Directions", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .padding(.horizontal)
                    }

                    if let lastExportedAt {
                        Text("Last exported to Photos: \(lastExportedAt.formatted(date: .abbreviated, time: .shortened))")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal)
                    }

                    Button {
                        saveToPhotos()
                    } label: {
                        if isSavingToPhotos {
                            ProgressView()
                                .frame(maxWidth: .infinity)
                        } else {
                            Label(
                                lastExportedAt == nil ? "Save Copy to Photos" : "Save Another Copy",
                                systemImage: "square.and.arrow.down"
                            )
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(isSavingToPhotos)
                    .padding(.horizontal)
                }
            }
            .navigationTitle("Trip Photo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        saveChanges()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Delete Photo", systemImage: "trash", role: .destructive) {
                        showDeleteConfirmation = true
                    }
                }
            }
            .alert("Delete this photo permanently?", isPresented: $showDeleteConfirmation) {
                Button("Delete Photo", role: .destructive) {
                    onDelete()
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This photo is stored only in Went This Way and cannot be recovered.")
            }
            .alert("Unable to Save Photo", isPresented: Binding(
                get: { photoSaveError != nil },
                set: { if !$0 { photoSaveError = nil } }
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
                Text(photoSaveError ?? "Please try again.")
            }
            .onDisappear(perform: saveChanges)
        }
    }

    private func saveChanges() {
        guard title != photo.title || caption != photo.caption else { return }
        var updated = photo
        updated.title = title
        updated.caption = caption
        onUpdate(updated)
    }

    private func saveToPhotos() {
        guard !isSavingToPhotos else { return }
        isSavingToPhotos = true
        offerPhotosSettings = false

        Task {
            defer { isSavingToPhotos = false }
            do {
                try await TripPhotoExport.saveToPhotos(photo)
                let exportedAt = Date()
                lastExportedAt = exportedAt
                onExport(exportedAt)
            } catch {
                offerPhotosSettings = error as? TripPhotoExportError == .accessDenied
                photoSaveError = error.localizedDescription
            }
        }
    }

    private func openAppleMaps(to coordinate: CLLocationCoordinate2D) {
        let destination = MKMapItem(placemark: MKPlacemark(coordinate: coordinate))
        destination.name = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Trip Photo" : title
        destination.openInMaps(launchOptions: [
            MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving
        ])
    }

    private func openGoogleMaps(to coordinate: CLLocationCoordinate2D) {
        let destination = "\(coordinate.latitude),\(coordinate.longitude)"
        guard let url = URL(string: "comgooglemaps://?saddr=&daddr=\(destination)&directionsmode=driving") else {
            return
        }
        UIApplication.shared.open(url)
    }
}
