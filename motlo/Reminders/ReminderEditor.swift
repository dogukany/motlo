//
//  ReminderEditor.swift
//  motlo
//
//  A reminder is a date, a mileage, or both. Dated ones become notifications;
//  mileage ones are measured against the last reading and warned about in the
//  app, since motlo cannot read an odometer.
//

import MotloData
import MotloDomain
import SwiftData
import SwiftUI

struct ReminderEditor: View {
    let vehicle: Vehicle
    /// nil when adding.
    var reminder: VehicleReminder?
    /// What a new reminder starts as.
    var kind: ReminderKind = .inspection
    var coverage: InsuranceCoverage = .liability
    var dueDate: Date?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var chosenKind = ReminderKind.inspection
    @State private var chosenCoverage = InsuranceCoverage.liability
    @State private var title = ""
    @State private var hasDate = true
    @State private var date = Date.now
    @State private var hasMileage = false
    @State private var mileage: Int?
    @State private var repeatMonths: Int?
    @State private var repeatDistance: Int?
    @State private var notes = ""
    @State private var loaded = false
    @State private var confirmingDelete = false
    @FocusState private var focus: Field?

    private enum Field { case title, mileage, repeatDistance, notes }

    @Distance private var unit

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Reminder", selection: $chosenKind) {
                        ForEach(ReminderKind.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    if chosenKind == .insurance {
                        Picker("Type", selection: $chosenCoverage) {
                            ForEach(InsuranceCoverage.allCases, id: \.self) { Text($0.title).tag($0) }
                        }
                    }
                    if chosenKind == .other {
                        TextField("Name", text: $title, prompt: Text("What to remember"))
                            .focused($focus, equals: .title)
                    }
                }

                Section {
                    Toggle("On a date", isOn: $hasDate.animation())
                    if hasDate {
                        DatePicker("Date", selection: $date, displayedComponents: .date)
                        Picker("Repeat", selection: $repeatMonths) {
                            Text("Never").tag(Int?.none)
                            Text("Every 6 months").tag(Int?.some(6))
                            Text("Every year").tag(Int?.some(12))
                            Text("Every 2 years").tag(Int?.some(24))
                        }
                    }
                } footer: {
                    if hasDate {
                        Text("A notification arrives 30, 7 and 1 days before, and on the day.")
                    }
                }

                Section {
                    Toggle("At a mileage", isOn: $hasMileage.animation())
                    if hasMileage {
                        FieldRow(title: "Mileage", suffix: unit.symbol) {
                            TextField("Required", value: $mileage, format: .number)
                                .keyboardType(.numberPad)
                                .focused($focus, equals: .mileage)
                        }
                        FieldRow(title: "Repeat every", suffix: unit.symbol) {
                            TextField("Never", value: $repeatDistance, format: .number)
                                .keyboardType(.numberPad)
                                .focused($focus, equals: .repeatDistance)
                        }
                    }
                } footer: {
                    if hasMileage {
                        Text(mileageFooter)
                    }
                }

                Section {
                    TextField("Notes", text: $notes, axis: .vertical)
                        .lineLimit(1...5)
                        .focused($focus, equals: .notes)
                }

                if let reminder {
                    Section {
                        if reminder.isDone {
                            Button("Reopen", systemImage: "arrow.uturn.backward") { reminder.completedAt = nil }
                        }
                        Button("Delete Reminder", role: .destructive) { confirmingDelete = true }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(reminder == nil ? "New Reminder" : "Reminder")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(!canSave)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focus = nil }
                }
            }
            .confirmationDialog("Delete this reminder?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                Button("Delete Reminder", role: .destructive, action: delete)
            }
            .onAppear(perform: load)
        }
    }

    private var mileageFooter: String {
        guard let latest = vehicle.latestMileage else {
            return String(localized: "Enter the mileage regularly so motlo can warn you in time.")
        }
        return String(localized: "Compared with the last mileage you entered, \(unit.format(latest)).")
    }

    private var canSave: Bool {
        guard hasDate || (hasMileage && (mileage ?? 0) > 0) else { return false }
        return chosenKind != .other || !title.trimmed.isEmpty
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        guard let reminder else {
            chosenKind = kind
            chosenCoverage = coverage
            date = dueDate ?? Calendar.current.date(byAdding: .year, value: 1, to: .now) ?? .now
            return
        }
        chosenKind = reminder.kind
        chosenCoverage = reminder.coverage ?? .liability
        title = reminder.customTitle ?? ""
        hasDate = reminder.dueDate != nil
        date = reminder.dueDate ?? .now
        hasMileage = reminder.targetMileage != nil
        mileage = reminder.targetMileage.map { unit.value(kilometers: $0) }
        repeatMonths = reminder.repeatMonths
        repeatDistance = reminder.repeatDistance.map { unit.value(kilometers: $0) }
        notes = reminder.notes ?? ""
    }

    private func save() {
        let target = reminder ?? VehicleReminder(kindRaw: chosenKind.rawValue, vehicle: vehicle)
        if reminder == nil { context.insert(target) }
        target.kind = chosenKind
        target.coverage = chosenKind == .insurance ? chosenCoverage : nil
        target.customTitle = chosenKind == .other ? title.trimmed.nilIfEmpty : nil
        target.dueDate = hasDate ? date : nil
        target.targetMileage = hasMileage ? mileage.map { unit.kilometers(from: $0) } : nil
        target.repeatMonths = hasDate ? repeatMonths : nil
        target.repeatDistance = hasMileage ? repeatDistance.map { unit.kilometers(from: $0) } : nil
        target.notes = notes.trimmed.nilIfEmpty
        target.completedAt = nil
        dismiss()
    }

    private func delete() {
        if let reminder { context.delete(reminder) }
        dismiss()
    }
}
