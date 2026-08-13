import MapKit
import SwiftUI

struct AllRoutesMapView: View {
    let trips: [Trip]

    @State private var position: MapCameraPosition = .automatic
    @State private var visibleRegion: MKCoordinateRegion?
    @State private var selectedTripID: Trip.ID?
    @State private var isDrawerExpanded = true

    private let routeLimit = 50

    var body: some View {
        MapReader { proxy in
            Map(position: $position) {
                ForEach(displayedTrips) { trip in
                    if trip.id != selectedTripID {
                        ForEach(trip.segments) { segment in
                            if segment.points.count > 1 {
                                MapPolyline(coordinates: simplifiedCoordinates(for: segment))
                                    .stroke(.green.opacity(0.15), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                            }
                        }
                    }
                }

                if let selectedTrip {
                    ForEach(selectedTrip.segments) { segment in
                        if segment.points.count > 1 {
                            MapPolyline(coordinates: simplifiedCoordinates(for: segment))
                                .stroke(.white.opacity(0.9), style: StrokeStyle(lineWidth: 10, lineCap: .round, lineJoin: .round))
                            MapPolyline(coordinates: simplifiedCoordinates(for: segment))
                                .stroke(.green, style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
                        }
                    }
                }
            }
            .mapStyle(.standard(elevation: .realistic))
            .mapControls {
                MapCompass()
                MapScaleView()
            }
            .onMapCameraChange(frequency: .onEnd) { context in
                visibleRegion = context.region
                if let selectedTripID, !displayedTrips.contains(where: { $0.id == selectedTripID }) {
                    self.selectedTripID = nil
                }
            }
            .simultaneousGesture(
                SpatialTapGesture().onEnded { value in
                    guard let coordinate = proxy.convert(value.location, from: .local) else { return }
                    selectRoute(near: coordinate)
                }
            )
            .safeAreaInset(edge: .bottom, spacing: 0) {
                visibleTripsDrawer
            }
            .overlay(alignment: .top) {
                if visibleTrips.count > routeLimit {
                    Text("Showing 50 most recent visible routes")
                        .font(.caption)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(.regularMaterial, in: Capsule())
                        .padding(.top, 8)
                }
            }
        }
        .onAppear {
            if let region = regionContainingAllTrips {
                position = .region(region)
                visibleRegion = region
            }
        }
    }

    private var visibleTripsDrawer: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(.snappy) { isDrawerExpanded.toggle() }
            } label: {
                HStack {
                    Label("Visible Trips", systemImage: "list.bullet")
                    Spacer()
                    Text("\(displayedTrips.count)")
                        .foregroundStyle(.secondary)
                    Image(systemName: isDrawerExpanded ? "chevron.down" : "chevron.up")
                        .foregroundStyle(.secondary)
                }
                .font(.headline)
                .padding()
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isDrawerExpanded {
                if displayedTrips.isEmpty {
                    Text("No saved routes are visible here.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal)
                        .padding(.bottom)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(displayedTrips) { trip in
                                HStack(spacing: 12) {
                                    Button {
                                        selectedTripID = trip.id
                                    } label: {
                                        TripRow(trip: trip)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)

                                    NavigationLink(value: trip) {
                                        Image(systemName: "chevron.right")
                                            .font(.headline)
                                            .foregroundStyle(.secondary)
                                            .padding(10)
                                    }
                                    .accessibilityLabel("View \(trip.displayTitle)")
                                }
                                .padding(.horizontal)
                                .padding(.vertical, 6)
                                .background(trip.id == selectedTripID ? Color.green.opacity(0.12) : Color.clear)

                                if trip.id != displayedTrips.last?.id {
                                    Divider().padding(.leading)
                                }
                            }
                        }
                    }
                    .frame(maxHeight: 310)
                }
            }
        }
        .background(.ultraThinMaterial)
    }

    private var selectedTrip: Trip? {
        guard let selectedTripID else { return nil }
        return displayedTrips.first { $0.id == selectedTripID }
    }

    private var visibleTrips: [Trip] {
        guard let visibleRegion else { return trips }
        return trips.filter { $0.routeBounds?.intersects(visibleRegion.mapRect) == true }
    }

    private var displayedTrips: [Trip] {
        Array(visibleTrips.sorted { $0.startedAt > $1.startedAt }.prefix(routeLimit))
    }

    private var regionContainingAllTrips: MKCoordinateRegion? {
        let bounds = trips.compactMap(\.routeBounds)
        guard var union = bounds.first else { return nil }
        for bound in bounds.dropFirst() {
            union = union.union(bound)
        }
        let padded = union.insetBy(dx: -union.size.width * 0.08, dy: -union.size.height * 0.08)
        return MKCoordinateRegion(padded)
    }

    private func simplifiedCoordinates(for segment: RouteSegment) -> [CLLocationCoordinate2D] {
        let maximumPoints = 500
        guard segment.points.count > maximumPoints else { return segment.points.map(\.coordinate) }
        let strideLength = Int(ceil(Double(segment.points.count) / Double(maximumPoints)))
        var coordinates = Swift.stride(from: 0, to: segment.points.count, by: strideLength)
            .map { segment.points[$0].coordinate }
        if let last = segment.points.last?.coordinate {
            coordinates.append(last)
        }
        return coordinates
    }

    private func selectRoute(near coordinate: CLLocationCoordinate2D) {
        let tolerance = tapToleranceMeters
        let tapLocation = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)

        selectedTripID = displayedTrips.first { trip in
            trip.segments.contains { segment in
                return segment.points.contains {
                    tapLocation.distance(from: CLLocation(latitude: $0.latitude, longitude: $0.longitude)) <= tolerance
                }
            }
        }?.id
    }

    private var tapToleranceMeters: CLLocationDistance {
        guard let visibleRegion else { return 150 }
        let visibleWidth = visibleRegion.span.longitudeDelta * 111_000 * cos(visibleRegion.center.latitude * .pi / 180)
        return max(35, visibleWidth / 12)
    }
}

private extension Trip {
    var routeBounds: MKMapRect? {
        let points = segments.flatMap(\.points).map { MKMapPoint($0.coordinate) }
        guard let first = points.first else { return nil }
        return points.dropFirst().reduce(
            MKMapRect(x: first.x, y: first.y, width: 1, height: 1)
        ) { bounds, point in
            bounds.union(MKMapRect(x: point.x, y: point.y, width: 1, height: 1))
        }
    }
}

private extension MKCoordinateRegion {
    var mapRect: MKMapRect {
        let topLeft = MKMapPoint(CLLocationCoordinate2D(
            latitude: center.latitude + span.latitudeDelta / 2,
            longitude: center.longitude - span.longitudeDelta / 2
        ))
        let bottomRight = MKMapPoint(CLLocationCoordinate2D(
            latitude: center.latitude - span.latitudeDelta / 2,
            longitude: center.longitude + span.longitudeDelta / 2
        ))
        return MKMapRect(
            x: min(topLeft.x, bottomRight.x),
            y: min(topLeft.y, bottomRight.y),
            width: abs(bottomRight.x - topLeft.x),
            height: abs(bottomRight.y - topLeft.y)
        )
    }
}
