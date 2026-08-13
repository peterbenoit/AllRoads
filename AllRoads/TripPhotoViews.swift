import SwiftUI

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
        .accessibilityLabel("Trip photo")
    }
}

struct TripPhotoDetailView: View {
    @Environment(\.dismiss) private var dismiss
    let photo: TripPhoto
    let onDelete: () -> Void
    @State private var showDeleteConfirmation = false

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
                }
            }
            .navigationTitle("Trip Photo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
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
                Text("This photo is stored only in AllRoads and cannot be recovered.")
            }
        }
    }
}
