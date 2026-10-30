import MapKit
import SwiftData
import SwiftUI

/// Starting a trip, writing one down afterwards, or changing one. A recorded
/// trip is named, nothing more: its route, times and distance are what GPS
/// measured. One written down afterwards gets its two ends from Maps search,
/// and Maps' road between them as its route and distance, which stay editable.
/// In the expense sheet's language, without its keypad. A reading typed at
/// the start is an ordinary odometer record: the trip keeps no readings of its own.
struct TripEditor: View {
    enum Mode {
        case start, past, edit
    }

    let vehicle: Vehicle
    var trip: Trip?
    let mode: Mode

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(TripTracker.self) private var tracker
    @State private var title: String
    @State private var reading: String
    @State private var startedAt: Date
    @State private var endedAt: Date
    @State private var distance: String
    @State private var from: MKMapItem?
    @State private var to: MKMapItem?
    @State private var route: [CLLocationCoordinate2D]
    @State private var picking: PlaceEnd?
    @State private var opened: DateField?
    @State private var failure: PersistenceFailure?

    private enum DateField {
        case start, end
    }

    private enum PlaceEnd: Identifiable {
        case from, to
        var id: Self { self }
    }

    init(vehicle: Vehicle, trip: Trip? = nil, mode: Mode) {
        self.vehicle = vehicle
        self.trip = trip
        self.mode = mode
        _title = State(initialValue: trip?.title ?? "")
        _reading = State(initialValue: vehicle.odometer.map(String.init) ?? "")
        _startedAt = State(initialValue: trip?.startedAt ?? .now)
        _endedAt = State(initialValue: trip?.endedAt ?? .now)
        _distance = State(initialValue: trip.map { NumberText.text(Decimal($0.distance), fractionDigits: 1) } ?? "")
        _route = State(initialValue: trip?.coordinates ?? [])
    }

    /// GPS measured it, or is about to.
    private var isRecorded: Bool { mode == .start || trip?.isRecorded == true }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    if isRecorded {
                        titleGroup
                        if mode == .start { startGroup }
                    } else {
                        if route.count > 1 {
                            TripMap(coordinates: route)
                                .frame(height: 160)
                                .clipShape(.rect(cornerRadius: 16, style: .continuous))
                                .allowsHitTesting(false)
                        }
                        placesGroup
                        pastGroup
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .entryToolbar(canSave: canSave, confirm: mode == .start ? "Start" : "Save", save: save)
        }
        .entrySheet(height: mode == .start ? 260 : isRecorded ? 180 : nil)
        .sheet(item: $picking) { end in
            PlacePicker(title: end == .from ? "From" : "To") { item in
                if end == .from { from = item } else { to = item }
                Task { await findRoute() }
            }
        }
        .persistenceAlert($failure)
    }

    private var navigationTitle: Text {
        switch mode {
        case .start: Text("Start Trip")
        case .past: Text("Past Trip")
        case .edit: Text("Edit Trip")
        }
    }

    private var titleGroup: some View {
        EntryRow(systemImage: "mappin.and.ellipse", title: Text("Where To")) {
            TextField("Where To", text: $title, prompt: Text("Such as Bodrum"))
                .multilineTextAlignment(.trailing)
                .foregroundStyle(Color.ink)
        }
        .entryGroup()
    }

    // MARK: - Starting

    private var startGroup: some View {
        VStack(alignment: .leading, spacing: 6) {
            EntryRow(systemImage: "gauge.with.dots.needle.33percent", title: Text("Odometer")) {
                HStack(spacing: 4) {
                    NumberField(title: "Odometer", text: $reading, prompt: Text("Optional"))
                        .multilineTextAlignment(.trailing)
                    Text(verbatim: vehicle.distanceUnit.symbol).foregroundStyle(Color.inkMuted)
                }
            }
            .entryGroup()
            Group {
                if readingFits {
                    Text("The route, distance and time are recorded on this iPhone, with the screen off too.")
                } else {
                    Text("This reading is below the car's last one.").foregroundStyle(Color.overdue)
                }
            }
            .entryFooter()
        }
    }

    private var typedReading: Int? { NumberText.positiveInt(reading) }

    /// Only a higher reading is written down; the one shown is the last one.
    private var newReading: Int? {
        guard let typedReading, typedReading != vehicle.odometer else { return nil }
        return typedReading
    }

    private var readingFits: Bool {
        newReading.map { vehicle.readingFits($0, on: .now) } ?? true
    }

    // MARK: - Afterwards

    private var placesGroup: some View {
        VStack(spacing: 0) {
            placeRow(.from, systemImage: "circle", title: "From", name: from?.name ?? trip?.startPlace)
            Hairline(leading: 56)
            placeRow(.to, systemImage: "mappin", title: "To", name: to?.name ?? trip?.endPlace)
        }
        .entryGroup()
    }

    private func placeRow(_ end: PlaceEnd, systemImage: String, title: LocalizedStringKey, name: String?) -> some View {
        Button { picking = end } label: {
            EntryRow(systemImage: systemImage, title: Text(title)) {
                if let name {
                    Text(verbatim: name).foregroundStyle(Color.ink)
                } else {
                    Text("Choose").foregroundStyle(Color.inkMuted)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var pastGroup: some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(spacing: 0) {
                DateRow(title: "Starts", date: $startedAt, choosesDay: isOpen(.start))
                Hairline(leading: 56)
                DateRow(title: "Ends", date: $endedAt, choosesDay: isOpen(.end), range: startedAt ... .now)
                Hairline(leading: 56)
                EntryRow(systemImage: "point.topleft.down.to.point.bottomright.curvepath", title: Text("Distance")) {
                    HStack(spacing: 4) {
                        NumberField(title: "Distance", text: $distance, fractionDigits: 1, prompt: Text("Optional"))
                            .multilineTextAlignment(.trailing)
                        Text(verbatim: vehicle.distanceUnit.symbol).foregroundStyle(Color.inkMuted)
                    }
                }
            }
            .entryGroup()
            if from != nil, to != nil, route.count > 1 {
                Text("The distance is the road in Maps; change it if you went another way.").entryFooter()
            }
        }
    }

    private func isOpen(_ field: DateField) -> Binding<Bool> {
        Binding { opened == field } set: { opened = $0 ? field : nil }
    }

    /// Maps' road between the two ends, once both are chosen here.
    private func findRoute() async {
        guard let from, let to else { return }
        let request = MKDirections.Request()
        request.source = from
        request.destination = to
        request.transportType = .automobile
        guard let road = try? await MKDirections(request: request).calculate().routes.first else { return }
        route = road.polyline.coordinates
        distance = NumberText.text(Decimal(road.distance / vehicle.distanceUnit.meters), fractionDigits: 1)
    }

    // MARK: - Saving

    private var canSave: Bool {
        if mode == .start { return readingFits }
        return isRecorded || endedAt >= startedAt
    }

    private func save() {
        let target = trip ?? Trip(vehicle: vehicle)
        if trip == nil { context.insert(target) }
        if isRecorded {
            target.title = title.nonEmpty
        } else {
            target.startedAt = startedAt
            target.endedAt = max(endedAt, startedAt)
            target.distance = NumberText.decimal(distance).map { NSDecimalNumber(decimal: $0).doubleValue } ?? 0
            if let from { target.startPlace = from.name }
            if let to { target.endPlace = to.name }
            target.route = route.count > 1 ? TripRoute.pack(route) : nil
        }
        if mode == .start {
            target.isRecorded = true
            if let newReading {
                let record = VehicleRecord(vehicle: vehicle, kind: .odometer)
                record.odometer = newReading
                context.insert(record)
            }
        }
        do {
            try context.saveOrRollback()
            if mode == .start { tracker.record(target, in: context) }
            dismiss()
        } catch {
            failure = PersistenceFailure(error)
        }
    }
}

/// Maps search for one end of a trip written down afterwards: a town, a
/// place or an address.
private struct PlacePicker: View {
    let title: LocalizedStringKey
    let choose: (MKMapItem) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var items: [MKMapItem] = []
    @FocusState private var isSearching: Bool

    var body: some View {
        NavigationStack {
            List(items, id: \.self) { item in
                Button {
                    choose(item)
                    dismiss()
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: item.name ?? "").foregroundStyle(Color.ink)
                        if let address = item.placemark.title {
                            Text(verbatim: address).font(.footnote).foregroundStyle(Color.inkMuted)
                        }
                    }
                    .lineLimit(1)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.canvas)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: Text("Town, place or address"))
            .searchFocused($isSearching)
            .navigationTitle(Text(title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .task(id: query) { await search() }
            .onAppear { isSearching = true }
        }
    }

    /// After a pause in typing: Maps limits how often an app may search.
    private func search() async {
        guard let text = query.nonEmpty else {
            items = []
            return
        }
        do {
            try await Task.sleep(for: .milliseconds(300))
        } catch {
            return
        }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = text
        request.resultTypes = [.address, .pointOfInterest]
        items = (try? await MKLocalSearch(request: request).start())?.mapItems ?? []
    }
}

private extension MKPolyline {
    var coordinates: [CLLocationCoordinate2D] {
        var points = [CLLocationCoordinate2D](repeating: kCLLocationCoordinate2DInvalid, count: pointCount)
        getCoordinates(&points, range: NSRange(location: 0, length: pointCount))
        return points
    }
}

/// Ending the trip under way: how far it went, and the odometer it should now
/// read, offered as the last reading plus the distance. Kept, it is an
/// ordinary odometer record.
struct TripEndEditor: View {
    let vehicle: Vehicle
    let trip: Trip

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(TripTracker.self) private var tracker
    @State private var reading: String
    @State private var failure: PersistenceFailure?

    init(vehicle: Vehicle, trip: Trip) {
        self.vehicle = vehicle
        self.trip = trip
        let suggested = vehicle.odometer.map { $0 + Int(trip.distance.rounded()) }
        _reading = State(initialValue: suggested.map(String.init) ?? "")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    VStack(spacing: 4) {
                        Text(verbatim: vehicle.distanceUnit.format(distance: trip.distance))
                            .font(.system(size: 44, weight: .bold))
                            .foregroundStyle(Color.numberInk)
                            .figure()
                        Text(verbatim: trip.duration.drivingTime)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Color.numberMuted)
                    }
                    .entryCard(isActive: true)
                    VStack(alignment: .leading, spacing: 6) {
                        EntryRow(systemImage: "gauge.with.dots.needle.33percent", title: Text("Odometer")) {
                            HStack(spacing: 4) {
                                NumberField(title: "Odometer", text: $reading, prompt: Text("Optional"))
                                    .multilineTextAlignment(.trailing)
                                Text(verbatim: vehicle.distanceUnit.symbol).foregroundStyle(Color.inkMuted)
                            }
                        }
                        .entryGroup()
                        Group {
                            if readingFits {
                                Text("The last reading plus this trip. Kept as a reading, so the odometer stays right.")
                            } else {
                                Text("This reading is below the car's last one.").foregroundStyle(Color.overdue)
                            }
                        }
                        .entryFooter()
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }
            .scrollBounceBehavior(.basedOnSize)
            .navigationTitle(Text("End Trip"))
            .navigationBarTitleDisplayMode(.inline)
            .entryToolbar(canSave: readingFits, confirm: "End", save: end)
        }
        .entrySheet(height: 460)
        .persistenceAlert($failure)
    }

    private var newReading: Int? {
        guard let typed = NumberText.positiveInt(reading), typed != vehicle.odometer else { return nil }
        return typed
    }

    private var readingFits: Bool {
        newReading.map { vehicle.readingFits($0, on: .now) } ?? true
    }

    private func end() {
        if tracker.trip?.id == trip.id { tracker.stop() }
        trip.endedAt = .now
        if let newReading {
            let record = VehicleRecord(vehicle: vehicle, kind: .odometer)
            record.odometer = newReading
            context.insert(record)
        }
        do {
            try context.saveOrRollback()
            dismiss()
        } catch {
            failure = PersistenceFailure(error)
        }
    }
}
