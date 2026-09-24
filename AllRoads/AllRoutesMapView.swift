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
                    selectRoute(at: value.location, using: proxy)
                }
            )
            .safeAreaInset(edge: .bottom, spacing: 0) {
                visibleTripsDrawer
            }
            .overlay(alignment: .top) {
                HStack(spacing: 8) {
                    if visibleTrips.count > routeLimit {
                        Text("Showing 50 most recent visible routes")
                            .font(.caption)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(.regularMaterial, in: Capsule())
                    }

                    Spacer(minLength: 0)

                    if regionContainingAllTrips != nil {
                        Button {
                            showAllTrips()
                        } label: {
                            Label("Show All", systemImage: "arrow.up.left.and.arrow.down.right")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .background(.regularMaterial, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Show all trips on map")
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 8)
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

    private func showAllTrips() {
        guard let region = regionContainingAllTrips else { return }
        selectedTripID = nil
        visibleRegion = region
        withAnimation(.smooth) {
            position = .region(region)
        }
    }

    private func selectRoute(at tap: CGPoint, using proxy: MapProxy) {
        let maximumTapDistance: CGFloat = 28
        var closestDistance = maximumTapDistance
        var closestTripID: Trip.ID?

        for trip in displayedTrips {
            for segment in trip.segments where segment.points.count > 1 {
                let screenPoints = simplifiedCoordinates(for: segment)
                    .map { proxy.convert($0, to: .local) }

                for (start, end) in zip(screenPoints, screenPoints.dropFirst()) {
                    guard let start, let end else { continue }
                    let distance = distance(from: tap, toSegmentFrom: start, to: end)
                    if distance < closestDistance {
                        closestDistance = distance
                        closestTripID = trip.id
                    }
                }
            }
        }

        selectedTripID = closestTripID
    }

    private func distance(from point: CGPoint, toSegmentFrom start: CGPoint, to end: CGPoint) -> CGFloat {
        let dx = end.x - start.x
        let dy = end.y - start.y
        let lengthSquared = dx * dx + dy * dy
        guard lengthSquared > 0 else {
            return hypot(point.x - start.x, point.y - start.y)
        }

        let projection = ((point.x - start.x) * dx + (point.y - start.y) * dy) / lengthSquared
        let fraction = min(1, max(0, projection))
        return hypot(point.x - start.x - fraction * dx, point.y - start.y - fraction * dy)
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
