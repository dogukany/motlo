//
//  PolicyEditor.swift
//  motlo
//
//  Adding a policy, editing it, or renewing it. The coverage is one tap and the
//  name is the owner's own, so no country's insurance is built in. The end
//  follows the start a year on until it is set by hand. The premium becomes an
//  insurance expense on the start day. Renewing adds the next period, from the
//  day this one ends, and leaves this one as it was.
//

import SwiftData
import SwiftUI

struct PolicyEditor: View {
    enum Mode {
        case add, edit, renew
    }

    let vehicle: Vehicle
    let policy: Policy?
    let mode: Mode

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focus: Field?
    @State private var coverage: PolicyCoverage
    @State private var name: String
    @State private var insurer: String
    @State private var policyNumber: String
    @State private var start: Date
    @State private var end: Date
    /// Once the end date is set by hand, a new start no longer moves it.
    @State private var endIsSet: Bool
    @State private var premium: Decimal?
    @State private var reminds: Bool
    @State private var notes: String
    @State private var files = PendingFiles()
    @State private var saveFailed = false

    private enum Field {
        case name, insurer, number, premium, notes
    }

    init(vehicle: Vehicle, policy: Policy? = nil, mode: Mode = .add) {
        self.vehicle = vehicle
        self.policy = policy
        self.mode = mode
        let renewing = mode == .renew
        _coverage = State(initialValue: policy?.coverage ?? .liability)
        _name = State(initialValue: policy?.name ?? "")
        _insurer = State(initialValue: policy?.insurer ?? "")
        _policyNumber = State(initialValue: renewing ? "" : policy?.policyNumber ?? "")
        let start = (renewing ? policy?.endDate : policy?.startDate) ?? .now
        let setEnd = mode == .edit ? policy?.endDate : nil
        _start = State(initialValue: start)
        _end = State(initialValue: setEnd ?? Self.yearAfter(start))
        _endIsSet = State(initialValue: setEnd != nil)
        let premium = mode == .edit ? policy?.premiumMinor : nil
        _premium = State(initialValue: premium.map { Money.decimal($0, currency: vehicle.currencyCode) })
        _reminds = State(initialValue: policy?.remindsBeforeEnd ?? true)
        _notes = State(initialValue: renewing ? "" : policy?.notes ?? "")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    if mode != .renew {
                        ChoiceChips(options: PolicyCoverage.allCases, selection: $coverage,
                                    title: \.title, systemImage: \.systemImage)
                    }
                    fields
                    ToggleCard(title: "Remind Me",
                               detail: "30, 7 and 1 days before it ends, and on the day.",
                               isOn: $reminds)
                    InputField(title: "Note", isFocused: focus == .notes) {
                        TextField("Note", text: $notes, prompt: Text("Optional"), axis: .vertical)
                            .focused($focus, equals: .notes)
                            .padding(.vertical, 14)
                    }
                    FilesField(attachments: mode == .edit ? policy?.attachments : nil, pending: $files)
                }
                .padding(16)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.canvas)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .alert("Couldn't save", isPresented: $saveFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Please try again.")
            }
            .onChange(of: start) {
                if !endIsSet { end = Self.yearAfter(start) }
            }
        }
        .presentationBackground(Color.canvas)
    }

    private var title: Text {
        switch mode {
        case .add: Text("New Policy")
        case .edit: Text("Edit Policy")
        case .renew: Text("Renew Policy")
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel", role: .cancel) { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
            Button("Save", action: save)
        }
        // The decimal pad has no return key.
        ToolbarItemGroup(placement: .keyboard) {
            if focus == .premium {
                Spacer()
                Button("Done") { focus = nil }
            }
        }
    }

    // MARK: - Fields

    @ViewBuilder
    private var fields: some View {
        InputField(title: "Name", isFocused: focus == .name) {
            TextField("Name", text: $name, prompt: Text(coverage.title))
                .focused($focus, equals: .name)
        }
        InputField(title: "Insurer", isFocused: focus == .insurer) {
            TextField("Insurer", text: $insurer, prompt: Text("Optional"))
                .focused($focus, equals: .insurer)
        }
        InputField(title: "Policy Number", isFocused: focus == .number) {
            TextField("Policy Number", text: $policyNumber, prompt: Text("Optional"))
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .focused($focus, equals: .number)
        }
        HStack(spacing: 12) {
            InputField(title: "Starts") { DateInput(label: "Starts", date: $start) }
            InputField(title: "Ends") { DateInput(label: "Ends", date: endBinding) }
        }
        InputField(title: "Premium", isFocused: focus == .premium, suffix: Money.symbol(vehicle.currencyCode)) {
            TextField("Premium", value: $premium, format: .number.grouping(.never), prompt: Text("Optional"))
                .keyboardType(.decimalPad)
                .focused($focus, equals: .premium)
        }
    }

    private var endBinding: Binding<Date> {
        Binding {
            end
        } set: {
            end = $0
            endIsSet = true
        }
    }

    private static func yearAfter(_ date: Date) -> Date {
        Calendar.current.date(byAdding: .year, value: 1, to: date) ?? date
    }

    // MARK: - Save

    private func save() {
        let calendar = Calendar.current
        let editing = mode == .edit ? policy : nil
        let target = editing ?? Policy(coverage: coverage, vehicle: vehicle)
        if editing == nil { context.insert(target) }
        target.coverage = coverage
        target.name = name.nonEmpty
        target.insurer = insurer.nonEmpty
        target.policyNumber = policyNumber.nonEmpty
        target.startDate = calendar.noon(of: start)
        target.endDate = calendar.noon(of: max(end, start))
        target.remindsBeforeEnd = reminds
        target.notes = notes.nonEmpty
        savePremium(on: target)
        files.apply(to: target.attachments, in: context) { $0.policy = target }
        do {
            try context.save()
            dismiss()
        } catch {
            context.rollback()
            saveFailed = true
        }
    }

    /// The premium as an insurance expense, dated the day the policy starts.
    /// Cleared, the expense goes too.
    private func savePremium(on target: Policy) {
        let minor = premium.map { Money.minor($0, currency: vehicle.currencyCode) } ?? 0
        if minor > 0 {
            if let expense = target.premium {
                expense.amountMinor = minor
            } else {
                let expense = Expense(category: .insurance, amountMinor: minor, date: target.startDate, vehicle: vehicle)
                context.insert(expense)
                target.premium = expense
            }
        } else if let expense = target.premium {
            context.delete(expense)
        }
    }
}
