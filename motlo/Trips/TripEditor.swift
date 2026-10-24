//
//  TripEditor.swift
//  motlo
//
//  Writing a trip down: from where to where (found on Apple Maps, or kept as
//  typed), when it started and, once over,
//  when it ended; the readings at either end; a name of its own and a note.
//  Opened to end a trip under way, it starts with the end on and set to now.
//

import SwiftData
import SwiftUI

struct TripEditor: View {
    let vehicle: Vehicle
    let trip: Trip?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focus: Field?
    @State private var origin: Place
    @State private var destination: Place
    @State private var picking: End?
    @State private var startDate: Date
    @State private var hasEnded: Bool
    @State private var endDate: Date
    @State private var startOdometer: String
    @State private var endOdometer: String
    @State private var name: String
    @State private var notes: String
    @State private var failure: PersistenceFailure?
    private let ending: Bool

    private enum Field {
        case startOdometer, endOdometer
    }

    /// Which end of the trip is being chosen.
    private enum End: Identifiable {
        case origin, destination
        var id: Self { self }
    }

    init(vehicle: Vehicle, trip: Trip? = nil, ending: Bool = false) {
        self.vehicle = vehicle
        self.trip = trip
        self.ending = ending
        _origin = State(initialValue: Place(name: trip?.origin ?? "", coordinate: trip?.originCoordinate))
        _destination = State(initialValue: Place(name: trip?.destination ?? "", coordinate: trip?.destinationCoordinate))
        _startDate = State(initialValue: trip?.startDate ?? .now)
        _hasEnded = State(initialValue: trip?.endDate != nil || ending)
        _endDate = State(initialValue: trip?.endDate ?? .now)
        // A new trip starts where the car is now.
        _startOdometer = State(initialValue: (trip == nil ? vehicle.odometer : trip?.startOdometer).map(String.init) ?? "")
        _endOdometer = State(initialValue: trip?.endOdometer.map(String.init) ?? "")
        _name = State(initialValue: trip?.name ?? "")
        _notes = State(initialValue: trip?.notes ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    placeRow("From", place: origin, prompt: "Where it starts") { picking = .origin }
                    placeRow("To", place: destination, prompt: "Where it goes") { picking = .destination }
                }
                Section {
                    DatePicker("Starts", selection: $startDate)
                    Toggle("Ended", isOn: $hasEnded.animation())
                    if hasEnded {
                        DatePicker("Ends", selection: $endDate, in: startDate...)
                    }
                } footer: {
                    if !hasEnded {
                        Text("While it's under way, the expenses you add go on it.")
                    }
                }
                Section {
                    FieldRow(title: "At Start", suffix: vehicle.distanceUnit.symbol) {
                        NumberField(title: "At Start", text: $startOdometer, prompt: Text("Optional"))
                            .focused($focus, equals: .startOdometer)
                    }
                    FieldRow(title: "At End", suffix: vehicle.distanceUnit.symbol) {
                        NumberField(title: "At End", text: $endOdometer, prompt: Text("Optional"))
                            .focused($focus, equals: .endOdometer)
                    }
                } header: {
                    Text("Odometer")
                } footer: {
                    if let distance {
                        Text("\(vehicle.distanceUnit.format(distance)) driven")
                    } else if endBeforeStart {
                        Text("The reading at the end can't be lower than at the start.")
                            .foregroundStyle(Color.overdue)
                    }
                }
                Section {
                    FieldRow(title: "Name") {
                        TextField("Name", text: $name, prompt: Text("Optional"))
                    }
                    TextField("Note", text: $notes, axis: .vertical)
                        .lineLimit(1...4)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .persistenceAlert($failure)
            .onAppear {
                if ending { focus = .endOdometer }
            }
            .sheet(item: $picking) { end in
                switch end {
                case .origin: PlacePicker(title: "From", place: origin) { origin = $0 }
                case .destination: PlacePicker(title: "To", place: destination) { destination = $0 }
                }
            }
        }
    }

    /// The place's name, with a pin once it is on the map; the prompt until
    /// there is one.
    private func placeRow(_ title: LocalizedStringKey, place: Place, prompt: LocalizedStringKey,
                          action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title).foregroundStyle(Color.ink)
                Spacer(minLength: 8)
                if let name = place.name.nonEmpty {
                    if place.coordinate != nil {
                        Image(systemName: "mappin.circle.fill").foregroundStyle(Color.brand)
                    }
                    Text(verbatim: name).foregroundStyle(Color.ink).lineLimit(1)
                } else {
                    Text(prompt).foregroundStyle(.tertiary)
                }
            }
            .contentShape(.rect)
        }
    }

    private var title: Text {
        if ending { return Text("End Trip") }
        return trip == nil ? Text("New Trip") : Text("Edit Trip")
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel", role: .cancel) { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
            Button("Save", action: save).disabled(!canSave)
        }
        ToolbarItemGroup(placement: .keyboard) {
            if focus == .startOdometer || focus == .endOdometer {
                Spacer()
                Button("Done") { focus = nil }
            }
        }
    }

    private var startReading: Int? { NumberText.int(startOdometer).flatMap { $0 > 0 ? $0 : nil } }
    private var endReading: Int? { NumberText.int(endOdometer).flatMap { $0 > 0 ? $0 : nil } }

    private var endBeforeStart: Bool {
        guard let start = startReading, let end = endReading else { return false }
        return end < start
    }

    private var distance: Int? {
        guard let start = startReading, let end = endReading, end >= start else { return nil }
        return end - start
    }

    private var canSave: Bool {
        origin.name.nonEmpty != nil && destination.name.nonEmpty != nil && !endBeforeStart
    }

    private func save() {
        let target = trip ?? Trip(vehicle: vehicle)
        if trip == nil { context.insert(target) }
        target.origin = origin.name.trimmed
        target.destination = destination.name.trimmed
        target.originLatitude = origin.coordinate?.latitude
        target.originLongitude = origin.coordinate?.longitude
        target.destinationLatitude = destination.coordinate?.latitude
        target.destinationLongitude = destination.coordinate?.longitude
        target.startDate = startDate
        target.endDate = hasEnded ? max(endDate, startDate) : nil
        target.startOdometer = startReading
        target.endOdometer = endReading
        target.name = name.nonEmpty
        target.notes = notes.nonEmpty
        do {
            try target.validate()
            try context.save()
            dismiss()
        } catch {
            context.rollback()
            failure = PersistenceFailure(error)
        }
    }
}
