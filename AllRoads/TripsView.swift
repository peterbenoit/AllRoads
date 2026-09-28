import SwiftUI

struct TripsView: View {
    @EnvironmentObject private var store: TripStore
    @State private var tripPendingDeletion: Trip?
    @State private var deletionError: String?
    @State private var browsingMode: BrowsingMode = .list

    private enum BrowsingMode: String, CaseIterable, Identifiable {
        case list = "List"
        case map = "Map"

        var id: Self { self }
    }

    var body: some View {
        NavigationStack {
            Group {
                if store.trips.isEmpty {
                    ContentUnavailableView(
                        "No Drives Yet",
                        systemImage: "map",
                        description: Text("Your completed drives will appear here automatically.")
                    )
                } else {
                    switch browsingMode {
                    case .list:
                        List(store.trips) { trip in
                            NavigationLink(value: trip) {
                                TripRow(trip: trip)
                            }
                            .swipeActions(edge: .trailing) {
                                Button("Delete", systemImage: "trash", role: .destructive) {
                                    tripPendingDeletion = trip
                                }
                                .tint(.red)
                            }
                        }
                        .listStyle(.plain)
                    case .map:
                        AllRoutesMapView(trips: store.trips)
                    }
                }
            }
            .navigationTitle("Trips")
            .toolbar {
                if !store.trips.isEmpty {
                    ToolbarItem(placement: .principal) {
                        Picker("Browse trips", selection: $browsingMode) {
                            ForEach(BrowsingMode.allCases) { mode in
                                Text(mode.rawValue).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 180)
                    }
                }
            }
            .navigationDestination(for: Trip.self) { trip in
                TripDetailView(trip: trip)
            }
            .alert(
                "Delete this trip permanently?",
                isPresented: Binding(
                    get: { tripPendingDeletion != nil },
                    set: { if !$0 { tripPendingDeletion = nil } }
                )
            ) {
                Button("Delete Trip", role: .destructive) {
                    if let trip = tripPendingDeletion {
                        tripPendingDeletion = nil
                        Task {
                            do {
                                if let published = WebShareService.publishedTrip(for: trip.id) {
                                    try await WebShareService.revoke(published, tripID: trip.id)
                                }
                                store.delete(trip)
                            } catch {
                                deletionError = "Unable to stop sharing the web page: \(error.localizedDescription)"
                            }
                        }
                    }
                }
                Button("Cancel", role: .cancel) {
                    tripPendingDeletion = nil
                }
            } message: {
                Text("The saved route, notes, and photos will be deleted. If this drive has a shared web page, Went This Way will stop sharing it first.")
            }
            .alert("Unable to Delete Trip", isPresented: Binding(
                get: { deletionError != nil },
                set: { if !$0 { deletionError = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(deletionError ?? "Please try again.")
            }
        }
    }
}

struct TripRow: View {
    let trip: Trip

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(trip.displayTitle)
                .font(.headline)
            Text(trip.startedAt, format: .dateTime.month(.abbreviated).day().year().hour().minute())
                .font(.subheadline)
                .foregroundStyle(.secondary)
            HStack(spacing: 16) {
                Label(trip.distance.formattedDistance, systemImage: "road.lanes")
                Label(trip.activeDuration.formattedDuration, systemImage: "clock")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}
