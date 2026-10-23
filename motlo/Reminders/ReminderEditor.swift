//
//  ReminderEditor.swift
//  motlo
//
//  Adding or editing a reminder: what it is for, one tap; by when, a day, a
//  reading, or both, whichever comes first; and how often it comes back, in
//  months, in km or miles, or both. Nothing about any country's rules is built
//  in: the owner says when.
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
    @State private var dueOdometer: Int?
    @State private var repeatMonths: Int?
    @State private var repeatDistance: Int?
    @State private var notes: String
    @State private var files = PendingFiles()
    @State private var saveFailed = false

    private enum Field {
        case name, odometer, months, distance, notes
    }

    init(vehicle: Vehicle, reminder: Reminder? = nil) {
        self.vehicle = vehicle
        self.reminder = reminder
        _kind = State(initialValue: reminder?.kind ?? .inspection)
        _name = State(initialValue: reminder?.name ?? "")
        _hasDate = State(initialValue: reminder.map { $0.dueDate != nil } ?? true)
        _date = State(initialValue: reminder?.dueDate ?? .now)
        _dueOdometer = State(initialValue: reminder?.dueOdometer)
        _repeatMonths = State(initialValue: reminder?.repeatMonths)
        _repeatDistance = State(initialValue: reminder?.repeatDistance)
        _notes = State(initialValue: reminder?.notes ?? "")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    ChoiceChips(options: ReminderKind.allCases, selection: $kind,
                                title: \.title, systemImage: \.systemImage)
                    InputField(title: "Name", isFocused: focus == .name) {
                        TextField("Name", text: $name, prompt: Text(kind.title))
                            .focused($focus, equals: .name)
                    }
                    dateField
                    number(title: "At Reading", value: $dueOdometer, field: .odometer, suffix: Distance.symbol)
                    repeats
                    InputField(title: "Note", isFocused: focus == .notes) {
                        TextField("Note", text: $notes, prompt: Text("Optional"), axis: .vertical)
                            .focused($focus, equals: .notes)
                            .padding(.vertical, 14)
                    }
                    FilesField(attachments: reminder?.attachments, pending: $files)
                }
                .padding(16)
                .animation(.snappy(duration: 0.2), value: hasDate)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.canvas)
            .navigationTitle(reminder == nil ? "New Reminder" : "Edit Reminder")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .alert("Couldn't save", isPresented: $saveFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Please try again.")
            }
        }
        .presentationBackground(Color.canvas)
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
    private var isDue: Bool { hasDate || (dueOdometer ?? 0) > 0 }

    // MARK: - Fields

    private var dateField: some View {
        InputField(title: "Due Date") {
            HStack {
                if hasDate {
                    DateInput(label: "Due Date", date: $date)
                } else {
                    Text("None").foregroundStyle(.secondary)
                    Spacer()
                }
                Toggle("Due Date", isOn: $hasDate).labelsHidden().tint(Color.brand)
            }
            .frame(minHeight: 50)
        }
    }

    private var repeats: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                number(title: "Repeats Every", value: $repeatMonths, field: .months,
                       suffix: String(localized: "months"))
                number(title: "Or Every", value: $repeatDistance, field: .distance, suffix: Distance.symbol)
            }
            Text("When it's done, the next one is set from that day and reading.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.leading, 4)
        }
    }

    private func number(title: LocalizedStringKey, value: Binding<Int?>, field: Field, suffix: String) -> some View {
        InputField(title: title, isFocused: focus == field, suffix: suffix) {
            TextField(title, value: value, format: .number.grouping(.never), prompt: Text("Optional"))
                .keyboardType(.numberPad)
                .focused($focus, equals: field)
        }
    }

    // MARK: - Save

    private func save() {
        let target = reminder ?? Reminder(kind: kind, vehicle: vehicle)
        if reminder == nil { context.insert(target) }
        target.kind = kind
        target.name = name.nonEmpty
        target.dueDate = hasDate ? Calendar.current.noon(of: date) : nil
        target.dueOdometer = dueOdometer.flatMap { $0 > 0 ? $0 : nil }
        target.repeatMonths = repeatMonths.flatMap { $0 > 0 ? $0 : nil }
        target.repeatDistance = repeatDistance.flatMap { $0 > 0 ? $0 : nil }
        target.notes = notes.nonEmpty
        files.apply(to: target.attachments, in: context) { $0.reminder = target }
        do {
            try context.save()
            dismiss()
        } catch {
            context.rollback()
            saveFailed = true
        }
    }
}
