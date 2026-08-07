import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: TripStore
    @EnvironmentObject private var recorder: DriveRecorder
    @State private var selectedTab = 0
    @State private var completedTrip: Trip?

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
        .alert("Location Problem", isPresented: Binding(
            get: { recorder.errorMessage != nil },
            set: { if !$0 { recorder.errorMessage = nil } }
        )) {
            Button("OK") { recorder.errorMessage = nil }
        } message: {
            Text(recorder.errorMessage ?? "")
        }
        .confirmationDialog("Unfinished Drive", isPresented: Binding(
            get: { recorder.hasRecoveredDrive },
            set: { _ in }
        ), titleVisibility: .visible) {
            Button("Resume Recording") { recorder.continueRecoveredDrive() }
            Button("Finish and Save") { completedTrip = recorder.finish() }
            Button("Delete Drive", role: .destructive) { recorder.discard() }
        } message: {
            Text("AllRoads recovered a drive that was interrupted before you finished it.")
        }
    }
}
