import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: TripStore
    @EnvironmentObject private var recorder: DriveRecorder
    @State private var selectedTab = 0
    @State private var completedTrip: Trip?
    @State private var isReady = false
    @State private var showInactivityConfirmation = false

    var body: some View {
        TabView(selection: $selectedTab) {
            DriveView(completedTrip: $completedTrip)
                .tabItem { Label("Drive", systemImage: "steeringwheel") }
                .tag(0)

            TripsView()
                .tabItem { Label("Trips", systemImage: "map") }
                .tag(1)
        }
        .tint(.green)
        .sheet(item: $completedTrip) { trip in
            NavigationStack { TripDetailView(trip: trip, isCompletion: true) }
        }
        .task {
            recorder.connect(to: store)
            await store.load()
            recorder.restore(store.activeDrive)
            isReady = true
            handlePendingInactivityAction()
        }
        .onReceive(NotificationCenter.default.publisher(for: InactivityNotificationActions.responseReceived)) { _ in
            handlePendingInactivityAction()
        }
        .alert("Location Problem", isPresented: Binding(
            get: { recorder.errorMessage != nil },
            set: { if !$0 { recorder.errorMessage = nil } }
        )) {
            Button("OK") { recorder.errorMessage = nil }
        } message: {
            Text(recorder.errorMessage ?? "")
        }
        .alert("Unfinished Drive", isPresented: Binding(
            get: { recorder.hasRecoveredDrive },
            set: { _ in }
        )) {
            Button("Resume Recording") { recorder.continueRecoveredDrive() }
            Button("Finish and Save") { completedTrip = recorder.finish() }
            Button("Delete Drive", role: .destructive) { recorder.discard() }
        } message: {
            Text("Went This Way recovered a drive that was interrupted before you finished it.")
        }
        .alert("Are you still driving?", isPresented: $showInactivityConfirmation) {
            Button("Keep Recording") { recorder.confirmStillRecording() }
            Button("Finish and Save") { completedTrip = recorder.finish() }
        } message: {
            Text("Went This Way hasn’t detected movement for 10 minutes. Do you want to continue recording this drive?")
        }
    }

    private func handlePendingInactivityAction() {
        guard isReady, let action = InactivityNotificationActions.takePending() else { return }
        switch action {
        case InactivityNotificationActions.keepRecordingIdentifier:
            recorder.confirmStillRecording()
        case InactivityNotificationActions.finishDriveIdentifier:
            completedTrip = recorder.finish()
        case InactivityNotificationActions.reviewDriveIdentifier:
            showInactivityConfirmation = recorder.isRecording
        default:
            break
        }
    }
}
