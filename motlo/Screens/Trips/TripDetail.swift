import SwiftUI

/// An ended trip, as activity apps show one: the route from edge to edge
/// under the bar's buttons, and the canvas rising over its foot like a sheet,
/// with a card for the trip (when, its name, where from and where to), one
/// for its figures and one for the expenses put on it.
struct TripDetail: View {
    let trip: Trip

    @Environment(\.dismiss) private var dismiss
    @Environment(\.currency) private var currency
    @Environment(AppRouter.self) private var router
    @State private var deleting: Trip?
    /// How far the page is pulled down past its top: the map grows by it.
    @State private var pull: CGFloat = 0

    private static let mapHeight: CGFloat = 280
    /// How far the canvas rides up over the map's foot, and its corners.
    private static let overlap: CGFloat = 32

    private var hasRoute: Bool { trip.coordinates.count > 1 }
    private var hasPlaces: Bool { trip.startPlace != nil || trip.endPlace != nil }
    private var spansDays: Bool {
        trip.endedAt.map { !Calendar.current.isDate($0, inSameDayAs: trip.startedAt) } ?? false
    }
    private var unit: DistanceUnit { trip.vehicle?.distanceUnit ?? .kilometers }

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    if hasRoute {
                        // Under the bar too; Apple's attribution stays above the canvas.
                        // Pulled down, it grows upward instead of showing a gap.
                        Color.clear
                            .frame(height: Self.mapHeight + proxy.safeAreaInsets.top)
                            .overlay(alignment: .bottom) {
                                mapLink.frame(height: Self.mapHeight + proxy.safeAreaInsets.top + pull)
                            }
                    }
                    cards
                        .padding(.top, hasRoute ? 20 : 8)
                        // To the screen's foot, so the sheet has no lower edge.
                        .frame(minHeight: proxy.size.height, alignment: .top)
                        .background {
                            // A shadow so the sheet's edge reads over a pale map;
                            // masked to the top edge, or it shows under the last card.
                            UnevenRoundedRectangle(topLeadingRadius: Self.overlap, topTrailingRadius: Self.overlap,
                                                   style: .continuous)
                                .fill(Color.canvas)
                                .shadow(color: .black.opacity(hasRoute ? 0.2 : 0), radius: 16, y: -3)
                                .mask { Rectangle().padding(.top, -40) }
                        }
                        .padding(.top, hasRoute ? -Self.overlap : proxy.safeAreaInsets.top)
                }
            }
            .scrollIndicators(.hidden)
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                max(0, -(geometry.contentOffset.y + geometry.contentInsets.top))
            } action: { _, pull in
                self.pull = pull
            }
            .ignoresSafeArea(edges: .top)
            .barClearOverMap()
        }
        .background(Color.canvas)
        // The name is in the card; over the map the bar has its buttons only.
        .navigationTitle(Text(verbatim: trip.displayTitle))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(removing: .title)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { menu }
        }
        .confirmsDelete($deleting) { dismiss() }
    }

    /// The map is a picture here; tapped, it opens to be explored.
    private var mapLink: some View {
        Button { router.cover = .tripMap(trip) } label: {
            ZStack {
                TripMap(coordinates: trip.coordinates)
                    .safeAreaPadding(.bottom, Self.overlap)
                    .allowsHitTesting(false)
                Color.clear.contentShape(.rect)
            }
        }
        .buttonStyle(.plain)
    }

    private var cards: some View {
        VStack(spacing: 12) {
            summary
            figures.card()
            expenses
        }
        .padding(.bottom, 24)
    }

    private var menu: some View {
        Menu {
            Button("Edit", systemImage: "pencil") { router.sheet = .editingTrip(trip) }
            Button("Delete Trip", systemImage: "trash", role: .destructive) { deleting = trip }
        } label: {
            Label("More", systemImage: "ellipsis")
        }
    }

    // MARK: - Summary

    private var summary: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: trip.dates)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.inkMuted)
                Text(verbatim: trip.displayTitle)
                    .font(.title2.bold())
                    .foregroundStyle(Color.ink)
            }
            if hasPlaces {
                VStack(alignment: .leading, spacing: 0) {
                    stop(trip.startPlace, at: trip.startedAt, isEnd: false)
                    Rectangle()
                        .fill(Color.tile)
                        .frame(width: 2, height: 14)
                        .padding(.leading, 5)
                    stop(trip.endPlace, at: trip.endedAt, isEnd: true)
                }
            }
        }
        .card()
    }

    /// One end of the trip: a hollow dot where it began, the brand's where it ended, as on the map.
    private func stop(_ place: String?, at date: Date?, isEnd: Bool) -> some View {
        HStack(spacing: 12) {
            Circle()
                .fill(isEnd ? Color.brand : Color.surface)
                .stroke(Color.brand, lineWidth: 2.5)
                .frame(width: 12, height: 12)
            Text(verbatim: place ?? "—")
                .font(.body.weight(.medium))
                .foregroundStyle(place == nil ? Color.inkMuted : Color.ink)
            Spacer(minLength: 8)
            if trip.isRecorded, let date {
                Text(date, format: spansDays ? .dateTime.day().month(.abbreviated).hour().minute()
                                             : .dateTime.hour().minute())
                    .font(.subheadline)
                    .foregroundStyle(Color.inkMuted)
                    .monospacedDigit()
            }
        }
        .lineLimit(1)
    }

    // MARK: - Figures

    /// How far and what it cost first; then only what is known: a trip
    /// written down afterwards has no time on the move or speeds.
    private var figures: some View {
        var details: [(LocalizedStringKey, String)] = []
        if trip.drivingTime >= 60 { details.append(("Driving", trip.drivingTime.drivingTime)) }
        if let average = trip.averageSpeed { details.append(("Average", unit.format(speed: average))) }
        if trip.topSpeed > 0 { details.append(("Top Speed", unit.format(speed: trip.topSpeed))) }
        if trip.distance >= 1, trip.spent > 0 {
            details.append((unit == .kilometers ? "Per Kilometer" : "Per Mile",
                            Money.format(Int((Double(trip.spent) / trip.distance).rounded()), currency: currency)))
        }
        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                figure(unit.format(distance: trip.distance), "Distance", font: .title.bold())
                figure(Money.format(trip.spent, currency: currency), "Spent", font: .title.bold())
            }
            if !details.isEmpty {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: 2),
                          alignment: .leading, spacing: 14) {
                    ForEach(details.indices, id: \.self) { index in
                        figure(details[index].1, details[index].0, font: .headline)
                    }
                }
            }
        }
    }

    private func figure(_ value: String, _ title: LocalizedStringKey, font: Font) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: value)
                .font(font)
                .foregroundStyle(Color.ink)
                .figure()
            Text(title)
                .font(.footnote)
                .foregroundStyle(Color.inkMuted)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Expenses

    private var expenses: some View {
        let records = trip.sortedRecords
        return CardSection(title: "Expenses") {
            if let vehicle = trip.vehicle {
                Button("Add") { router.sheet = .expense(vehicle, trip: trip) }
            }
        } content: {
            if records.isEmpty {
                Text("Nothing put on this trip yet.")
                    .font(.footnote)
                    .foregroundStyle(Color.inkMuted)
                    .padding(.horizontal, 16)
                    .padding(.top, 2)
                    .padding(.bottom, 12)
            } else {
                Rows(records) { RecordLink(record: $0) }
            }
        }
    }
}

/// The route on its own, from edge to edge, to pan and zoom.
struct TripFullMap: View {
    let trip: Trip

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        TripMap(coordinates: trip.coordinates, isExplorable: true)
            .ignoresSafeArea()
            .barClearOverMap()
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
    }
}

private extension View {
    func card() -> some View {
        padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.surface, in: .rect(cornerRadius: 16, style: .continuous))
            .padding(.horizontal, 16)
    }
}
