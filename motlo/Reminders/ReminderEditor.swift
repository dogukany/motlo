//
//  ReminderEditor.swift
//  motlo
//
//  Adding or editing a reminder as an iOS form: what it is for and its name;
//  when it is due, by a day, a reading or both, whichever comes first; how
//  often it comes back, in months, in km or miles, or both; and a note.
//  Nothing about any country's rules is built in: the owner says when.
//

import SwiftData
import SwiftUI

struct ReminderEditor: View {
    let vehicle: Vehicle
    let reminder: Reminder?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focus: Field?
    @State private var kind: ReminderKind
    @State private var name: String
    @State private var hasDate: Bool
    @State private var date: Date
    @State private var dueOdometer: String
    @State private var repeatMonths: String
    @State private var repeatDistance: String
    @State private var notes: String
    @State private var failure: PersistenceFailure?

    private enum Field {
        case name, odometer, months, distance, notes
    }

    init(vehicle: Vehicle, reminder: Reminder? = nil, kind: ReminderKind = .maintenance) {
        self.vehicle = vehicle
        self.reminder = reminder
        _kind = State(initialValue: reminder?.kind ?? kind)
        _name = State(initialValue: reminder?.name ?? "")
        _hasDate = State(initialValue: reminder.map { $0.dueDate != nil } ?? true)
        _date = State(initialValue: reminder?.dueDate ?? .now)
        _dueOdometer = State(initialValue: reminder?.dueOdometer.map(String.init) ?? "")
        _repeatMonths = State(initialValue: reminder?.repeatMonths.map(String.init) ?? "")
        _repeatDistance = State(initialValue: reminder?.repeatDistance.map(String.init) ?? "")
        _notes = State(initialValue: reminder?.notes ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker(selection: $kind) {
                        ForEach(ReminderKind.allCases, id: \.self) { option in
                            Label { Text(option.title) } icon: { Image(systemName: option.systemImage) }
                                .tag(option)
                        }
                    } label: {
                        Text("Type")
                    }
                    FieldRow(title: "Name") {
                        TextField("Name", text: $name, prompt: Text(kind.title))
                            .focused($focus, equals: .name)
                    }
                }
                Section {
                    Toggle("Date", isOn: $hasDate.animation())
                    if hasDate {
                        DatePicker("Due Date", selection: $date, displayedComponents: .date)
                    }
                    FieldRow(title: "Odometer", suffix: vehicle.distanceUnit.symbol) {
                        NumberField(title: "Odometer", text: $dueOdometer, prompt: Text("Optional"))
                            .focused($focus, equals: .odometer)
                    }
                } header: {
                    Text("Due")
                } footer: {
                    Text("Whichever comes first.")
                }
                Section {
                    FieldRow(title: "Every", suffix: String(localized: "months")) {
                        NumberField(title: "Every", text: $repeatMonths, prompt: Text("Optional"))
                            .focused($focus, equals: .months)
                    }
                    FieldRow(title: "Or Every", suffix: vehicle.distanceUnit.symbol) {
                        NumberField(title: "Or Every", text: $repeatDistance, prompt: Text("Optional"))
                            .focused($focus, equals: .distance)
                    }
                } header: {
                    Text("Repeats")
                } footer: {
                    if kind == .tax {
                        Text("The next one is set from its due date, however early it's paid.")
                    } else {
                        Text("When it's done, the next one is set from that day and reading.")
                    }
                }
                Section {
                    TextField("Note", text: $notes, axis: .vertical)
                        .lineLimit(1...4)
                        .focused($focus, equals: .notes)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(reminder == nil ? "New Reminder" : "Edit Reminder")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .persistenceAlert($failure)
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel", role: .cancel) { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
            Button("Save", action: save).disabled(!isDue)
        }
        // The number pad has no return key.
        ToolbarItemGroup(placement: .keyboard) {
            if focus == .odometer || focus == .months || focus == .distance {
                Spacer()
                Button("Done") { focus = nil }
            }
        }
    }

    /// Due by a day, a reading or both: one of them is needed.
    private var isDue: Bool { hasDate || positive(dueOdometer) != nil }

    private func positive(_ text: String) -> Int? {
        NumberText.int(text).flatMap { $0 > 0 ? $0 : nil }
    }

    // MARK: - Save

    private func save() {
        let target = reminder ?? Reminder(kind: kind, vehicle: vehicle)
        if reminder == nil { context.insert(target) }
        target.kind = kind
        target.name = name.nonEmpty
        target.dueDate = hasDate ? Calendar.current.noon(of: date) : nil
        target.dueOdometer = positive(dueOdometer)
        target.repeatMonths = positive(repeatMonths)
        target.repeatDistance = positive(repeatDistance)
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
