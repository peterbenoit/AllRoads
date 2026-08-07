import SwiftUI

struct TripsView: View {
    @EnvironmentObject private var store: TripStore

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
                    List(store.trips) { trip in
                        NavigationLink(value: trip) {
                            TripRow(trip: trip)
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Trips")
            .navigationDestination(for: Trip.self) { trip in
                TripDetailView(trip: trip)
            }
        }
    }
}

private struct TripRow: View {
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

