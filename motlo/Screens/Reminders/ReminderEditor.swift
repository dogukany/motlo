import MotloKit
import SwiftData
import SwiftUI

/// Adding or editing a reminder, in the expense and document sheets'
/// language (`NumberEntry`): the due day on the tinted card, then labelled
/// rows in white groups. Its kind was picked from the add menu and is the
/// title, so the form never asks it again.
struct ReminderEditor: View {
    let vehicle: Vehicle
    let reminder: Reminder?

    @Environment(\.modelContext) private var context
    @Environment(ProStore.self) private var pro
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @FocusState private var focus: Field?
    @State private var draft: ReminderDraft
    @State private var choosesDay = false
    @State private var failure: PersistenceFailure?

    private enum Field {
        case name, months, notes
    }

    init(vehicle: Vehicle, reminder: Reminder? = nil, kind: ReminderKind = .maintenance) {
        self.vehicle = vehicle
        self.reminder = reminder
        _draft = State(initialValue: ReminderDraft(reminder: reminder, kind: kind))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    DateCard(title: Text("Due Date"), date: draft.date)
                    EntryRow(systemImage: "textformat", title: Text("Name")) {
                        TextField("Name", text: $draft.name, prompt: Text(draft.kind.title))
                            .multilineTextAlignment(.trailing)
                            .foregroundStyle(Color.ink)
                            .focused($focus, equals: .name)
                    }
                    .entryGroup()
                    whenGroup
                    EntryRow(systemImage: "text.alignleft", title: Text("Note")) {
                        TextField("Note", text: $draft.notes, prompt: Text("Optional"))
                            .multilineTextAlignment(.trailing)
                            .foregroundStyle(Color.ink)
                            .focused($focus, equals: .notes)
                    }
                    .entryGroup()
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .entryToolbar(canSave: canSave, hasChanges: draft.hasChanges, save: save)
            .keyboardDone(isShown: focus == .months) { focus = nil }
            // The calendar, not the keyboard, opens under the date.
            .onChange(of: choosesDay) {
                if choosesDay { focus = nil }
            }
            .onChange(of: focus) {
                if focus != nil { choosesDay = false }
            }
        }
        .entrySheet()
        .persistenceAlert($failure)
    }

    private var whenGroup: some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(spacing: 0) {
                DateRow(title: "Due Date", date: $draft.date, choosesDay: $choosesDay, range: .distantPast ... .distantFuture)
                Hairline(leading: 56)
                EntryRow(systemImage: "repeat", title: Text("Repeats Every")) {
                    HStack(spacing: 4) {
                        NumberField(title: "Repeats Every", text: $draft.repeatMonths, maxDigits: 3, prompt: Text("Optional"))
                            .multilineTextAlignment(.trailing)
                            .focused($focus, equals: .months)
                        Text(draft.months == 1 ? "month" : "months").foregroundStyle(Color.inkMuted)
                    }
                }
            }
            .entryGroup()
            // Inside the footer's style: the innermost colour wins.
            if !draft.monthsFit {
                Text("Every 1 to 120 months.").foregroundStyle(Color.overdue).entryFooter()
            } else if opensPastLimit {
                Text("Repeating opens it again, and the free plan keeps three reminders open at a time.")
                    .foregroundStyle(Color.overdue)
                    .entryFooter()
            } else {
                Text("Completing it moves it on to its next due date.").entryFooter()
            }
        }
    }

    private var title: Text {
        if reminder != nil { return Text("Edit Reminder") }
        return draft.kind == .other ? Text("New Reminder") : Text("\(Text(draft.kind.title)) Reminder")
    }

    private var opensPastLimit: Bool { draft.opensPastLimit(canOpenReminder: vehicles.canOpenReminder(isPro: pro.isPro)) }

    private var canSave: Bool { draft.canSave(canOpenReminder: vehicles.canOpenReminder(isPro: pro.isPro)) }

    /// Asks the rule once more before writing, whatever the button showed.
    private func save() -> Bool {
        guard canSave else { return false }
        draft.write(for: vehicle, in: context)
        do {
            try context.saveOrRollback()
            return true
        } catch {
            failure = PersistenceFailure(error)
            return false
        }
    }
}
