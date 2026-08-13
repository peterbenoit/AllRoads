import AVFoundation
import MapKit
import SwiftUI
import UIKit

struct DriveView: View {
    @EnvironmentObject private var recorder: DriveRecorder
    @Binding var completedTrip: Trip?
    @State private var position: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var showStopConfirmation = false
    @State private var showDiscardConfirmation = false
    @State private var showCamera = false
    @State private var photoError: String?
    @State private var offerCameraSettings = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                Map(position: $position) {
                    if recorder.activeDrive != nil, let location = recorder.latestLocation {
                        Annotation("Recorded location", coordinate: location.coordinate) {
                            RecordedLocationIndicator()
                        }
                    } else {
                        UserAnnotation()
                    }
                    if let drive = recorder.activeDrive {
                        ForEach(drive.segments) { segment in
                            if segment.points.count > 1 {
                                MapPolyline(coordinates: segment.points.map(\.coordinate))
                                    .stroke(.white.opacity(0.85), style: StrokeStyle(lineWidth: 10, lineCap: .round, lineJoin: .round))
                                MapPolyline(coordinates: segment.points.map(\.coordinate))
                                    .stroke(.green, style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
                            }
                        }
                        ForEach(drive.photos) { photo in
                            if let coordinate = photo.coordinate {
                                Annotation("Trip photo", coordinate: coordinate) {
                                    TripPhotoPin(photo: photo)
                                }
                            }
                        }
                    }
                }
                .mapControls {
                    MapUserLocationButton()
                    MapCompass()
                }

                controls
                    .padding()
            }
            .navigationTitle(recorder.activeDrive == nil ? "AllRoads" : recorder.isPaused ? "Drive Paused" : "Recording Drive")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if recorder.activeDrive != nil {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Discard", role: .destructive) { showDiscardConfirmation = true }
                    }
                }
            }
            .alert("Finish this drive?", isPresented: $showStopConfirmation) {
                Button("Finish and Save") {
                    completedTrip = recorder.finish()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("The trip saves automatically and opens its route summary.")
            }
            .alert("Discard this unfinished drive?", isPresented: $showDiscardConfirmation) {
                Button("Delete Drive", role: .destructive) { recorder.discard() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("The route and any photos from this unfinished drive will be permanently deleted.")
            }
            .fullScreenCover(isPresented: $showCamera) {
                CameraView { image in
                    Task {
                        do {
                            try await recorder.addPhoto(image)
                        } catch {
                            photoError = error.localizedDescription
                        }
                    }
                }
                .ignoresSafeArea()
            }
            .alert("Unable to Add Photo", isPresented: Binding(
                get: { photoError != nil },
                set: { if !$0 { photoError = nil } }
            )) {
                if offerCameraSettings {
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            openURL(url)
                        }
                    }
                }
                Button("OK", role: .cancel) {}
            } message: {
                Text(photoError ?? "Please try again.")
            }
        }
    }

    @ViewBuilder
    private var controls: some View {
        VStack(spacing: 12) {
            if let drive = recorder.activeDrive {
                recordingStats(drive)
                Button {
                    prepareCamera()
                } label: {
                    Label("Add Photo", systemImage: "camera.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(SecondaryDriveButtonStyle())
                HStack(spacing: 12) {
                    Button {
                        recorder.isPaused ? recorder.resume() : recorder.pause()
                    } label: {
                        Label(recorder.isPaused ? "Resume" : "Pause", systemImage: recorder.isPaused ? "play.fill" : "pause.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(SecondaryDriveButtonStyle())

                    Button { showStopConfirmation = true } label: {
                        Label("Stop", systemImage: "stop.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(StopDriveButtonStyle())
                }
            } else {
                Button { recorder.start() } label: {
                    Label("Start Drive", systemImage: "record.circle")
                        .font(.title2.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
                .controlSize(.large)
                .accessibilityHint("Begins recording your location in the background")
            }
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24))
    }

    private func prepareCamera() {
        offerCameraSettings = false
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            photoError = "The camera is not available on this device."
            return
        }

        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            showCamera = true
        case .notDetermined:
            Task {
                if await AVCaptureDevice.requestAccess(for: .video) {
                    showCamera = true
                } else {
                    offerCameraSettings = true
                    photoError = "Allow camera access in Settings to add photos to a drive."
                }
            }
        case .denied, .restricted:
            offerCameraSettings = true
            photoError = "Allow camera access in Settings to add photos to a drive."
        @unknown default:
            photoError = "The camera is not available."
        }
    }

    private func recordingStats(_ drive: ActiveDrive) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            HStack {
                Label(recorder.isPaused ? "Paused" : "Recording", systemImage: recorder.isPaused ? "pause.circle.fill" : "location.fill")
                    .foregroundStyle(recorder.isPaused ? .orange : .green)
                Spacer()
                Text(Duration.seconds(drive.activeDuration).formatted(.time(pattern: .hourMinuteSecond)))
                    .monospacedDigit()
            }
            .font(.headline)
        }
    }
}

private struct RecordedLocationIndicator: View {
    var body: some View {
        ZStack {
            Circle()
                .fill(.blue.opacity(0.2))
                .frame(width: 30, height: 30)
            Circle()
                .fill(.white)
                .frame(width: 20, height: 20)
            Circle()
                .fill(.blue)
                .frame(width: 14, height: 14)
        }
        .accessibilityLabel("Current recorded location")
    }
}

private struct SecondaryDriveButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .padding()
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

private struct StopDriveButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .padding()
            .background(.red, in: RoundedRectangle(cornerRadius: 14))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
