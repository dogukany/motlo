//
//  PolicyEditor.swift
//  motlo
//
//  Adding a policy, editing it, or renewing it, as an iOS form: what it covers
//  and its name, who it is with and its number, its period, its premium, the
//  reminder before it ends, a note and its files. No country's insurance is
//  built in. The end follows the start a year on until it is set by hand. The
//  premium becomes an insurance expense on the start day. Renewing adds the
//  next period, from the day this one ends, and leaves this one as it was.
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
    @State private var premium: String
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
        _premium = State(initialValue: premium.map {
            NumberText.text(Money.decimal($0, currency: vehicle.currencyCode),
                            fractionDigits: MinorUnits.fractionDigits(currency: vehicle.currencyCode))
        } ?? "")
        _reminds = State(initialValue: policy?.remindsBeforeEnd ?? true)
        _notes = State(initialValue: renewing ? "" : policy?.notes ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if mode != .renew {
                        Picker(selection: $coverage) {
                            ForEach(PolicyCoverage.allCases, id: \.self) { option in
                                Label { Text(option.title) } icon: { Image(systemName: option.systemImage) }
                                    .tag(option)
                            }
                        } label: {
                            Text("Coverage")
                        }
                    }
                    TextField("Name", text: $name, prompt: Text(coverage.title))
                        .focused($focus, equals: .name)
                }
                Section {
                    TextField("Insurer", text: $insurer, prompt: Text("Insurer"))
                        .focused($focus, equals: .insurer)
                    TextField("Policy Number", text: $policyNumber, prompt: Text("Policy Number"))
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .focused($focus, equals: .number)
                }
                Section {
                    DatePicker("Starts", selection: $start, displayedComponents: .date)
                    DatePicker("Ends", selection: endBinding, in: start..., displayedComponents: .date)
                    FieldRow(title: "Premium", suffix: Money.symbol(vehicle.currencyCode)) {
                        NumberField(title: "Premium", text: $premium,
                                    fractionDigits: MinorUnits.fractionDigits(currency: vehicle.currencyCode),
                                    prompt: Text("Optional"))
                            .focused($focus, equals: .premium)
                    }
                } footer: {
                    Text("The premium is added to the expenses on the day it starts.")
                }
                Section {
                    Toggle("Remind Me", isOn: $reminds)
                } footer: {
                    Text("30, 7 and 1 days before it ends, and on the day.")
                }
                Section {
                    TextField("Note", text: $notes, axis: .vertical)
                        .lineLimit(1...4)
                        .focused($focus, equals: .notes)
                }
                PendingFilesSection(attachments: mode == .edit ? policy?.attachments : nil, pending: $files)
            }
            .scrollDismissesKeyboard(.interactively)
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
        let minor = NumberText.decimal(premium).map { Money.minor($0, currency: vehicle.currencyCode) } ?? 0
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
