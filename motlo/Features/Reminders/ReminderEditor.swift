//
//  ReminderEditor.swift
//  motlo
//
//  Adding or editing a reminder as an iOS form. What it is for (maintenance,
//  a tax, anything else) was picked from the add menu and is its title; the
//  form does not ask again. Its name; the day it is due; how many months it comes back after, if it repeats;
//  and a note. Nothing about any country's rules is built in: the owner says
//  when.
//

import SwiftData
import SwiftUI

struct ReminderEditor: View {
    let vehicle: Vehicle
    let reminder: Reminder?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focus: Field?
    let kind: ReminderKind
    @State private var name: String
    @State private var date: Date
    @State private var repeatMonths: String
    @State private var notes: String
    @State private var failure: PersistenceFailure?

    private enum Field {
        case name, months, notes
    }

    init(vehicle: Vehicle, reminder: Reminder? = nil, kind: ReminderKind = .maintenance) {
        self.vehicle = vehicle
        self.reminder = reminder
        self.kind = reminder?.kind ?? kind
        _name = State(initialValue: reminder?.name ?? "")
        _date = State(initialValue: reminder?.dueDate ?? .now)
        _repeatMonths = State(initialValue: reminder?.repeatMonths.map(String.init) ?? "")
        _notes = State(initialValue: reminder?.notes ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    FieldRow(title: "Name") {
                        TextField("Name", text: $name, prompt: Text(kind.title))
                            .focused($focus, equals: .name)
                    }
                }
                Section {
                    DatePicker("Due Date", selection: $date, displayedComponents: .date)
                    FieldRow(title: "Repeats Every", suffix: String(localized: "months")) {
                        NumberField(title: "Repeats Every", text: $repeatMonths, prompt: Text("Optional"))
                            .focused($focus, equals: .months)
                    }
                } footer: {
                    Text("When it's done, you set the next due date in the same form.")
                }
                Section {
                    TextField("Note", text: $notes, axis: .vertical)
                        .lineLimit(1...4)
                        .focused($focus, equals: .notes)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .persistenceAlert($failure)
        }
    }

    /// "Maintenance Reminder"; plainly "New Reminder" for anything else.
    private var title: Text {
        if reminder != nil { return Text("Edit Reminder") }
        return kind == .other ? Text("New Reminder") : Text("\(Text(kind.title)) Reminder")
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel", role: .cancel) { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
            Button("Save", action: save)
        }
        // The number pad has no return key.
        ToolbarItemGroup(placement: .keyboard) {
            if focus == .months {
                Spacer()
                Button("Done") { focus = nil }
            }
        }
    }

    // MARK: - Save

    private func save() {
        let target = reminder ?? Reminder(kind: kind, vehicle: vehicle)
        if reminder == nil { context.insert(target) }
        target.name = name.nonEmpty
        target.dueDate = Calendar.current.noon(of: date)
        target.repeatMonths = NumberText.positiveInt(repeatMonths)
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
