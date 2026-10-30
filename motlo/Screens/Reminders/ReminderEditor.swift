import SwiftData
import SwiftUI

struct ReminderEditor: View {
    let vehicle: Vehicle
    let reminder: Reminder?

    @Environment(\.modelContext) private var context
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
                        NumberField(title: "Repeats Every", text: $repeatMonths, maxDigits: 3, prompt: Text("Optional"))
                            .focused($focus, equals: .months)
                    }
                } footer: {
                    if monthsFit {
                        Text("Completing it moves it on to its next due date.")
                    } else {
                        Text("Every 1 to 120 months.").foregroundStyle(Color.overdue)
                    }
                }
                Section {
                    TextField("Note", text: $notes, axis: .vertical)
                        .lineLimit(1...4)
                        .focused($focus, equals: .notes)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.canvas)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .entryToolbar(canSave: monthsFit, hasChanges: hasChanges, save: save)
            .toolbar { keyboardBar }
            .persistenceAlert($failure)
        }
    }

    private var title: Text {
        if reminder != nil { return Text("Edit Reminder") }
        return kind == .other ? Text("New Reminder") : Text("\(Text(kind.title)) Reminder")
    }

    /// Ten years at most: past that a date can't hold the next one.
    private var monthsFit: Bool {
        NumberText.positiveInt(repeatMonths).map { $0 <= 120 } ?? true
    }

    private var hasChanges: Bool {
        name != (reminder?.name ?? "") || repeatMonths != (reminder?.repeatMonths.map(String.init) ?? "")
            || notes != (reminder?.notes ?? "")
            || !Calendar.current.isDate(date, inSameDayAs: reminder?.dueDate ?? .now)
    }

    @ToolbarContentBuilder
    private var keyboardBar: some ToolbarContent {
        // The number pad has no return key.
        ToolbarItemGroup(placement: .keyboard) {
            if focus == .months {
                Spacer()
                Button("Done") { focus = nil }
            }
        }
    }

    // MARK: - Save

    /// Asks the rule once more before writing, whatever the button showed.
    private func save() -> Bool {
        guard monthsFit else { return false }
        let target = reminder ?? Reminder(kind: kind, vehicle: vehicle)
        if reminder == nil { context.insert(target) }
        target.name = name.nonEmpty
        target.dueDate = date
        target.repeatMonths = NumberText.positiveInt(repeatMonths)
        target.notes = notes.nonEmpty
        do {
            try context.saveOrRollback()
            return true
        } catch {
            failure = PersistenceFailure(error)
            return false
        }
    }
}

/// A labelled field in a form: the label on the left, what you type on the
/// right, and its unit or currency after it. Not `LabeledContent`, which is for
/// values you only read — its content does not take taps.
private struct FieldRow<Field: View>: View {
    let title: LocalizedStringKey
    var suffix: String?
    @ViewBuilder let field: Field

    var body: some View {
        HStack(spacing: 8) {
            Text(title).layoutPriority(1)
            field
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
            if let suffix {
                Text(suffix).foregroundStyle(.secondary)
            }
        }
    }
}
