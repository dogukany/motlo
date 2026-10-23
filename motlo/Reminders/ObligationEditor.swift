//
//  ObligationEditor.swift
//  motlo
//
//  Adding something the car is kept up to date on, editing it, or renewing it.
//  The kind is one tap; a policy asks for its insurer and number, an inspection
//  for its station, a tax for neither. The end date follows the start a year on
//  until it is set by hand. Renewing starts the new period where the old one
//  ended.
//

import SwiftData
import SwiftUI

struct ObligationEditor: View {
    enum Mode {
        case add
        case edit
        case renew
    }

    let vehicle: Vehicle
    let obligation: Obligation?
    let mode: Mode

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var kind: ObligationKind
    @State private var name: String
    @State private var provider: String
    @State private var reference: String
    @State private var start: Date
    @State private var end: Date
    /// Once the end date is set by hand, a new start no longer moves it.
    @State private var endIsSet: Bool
    @State private var notes: String
    @State private var saveFailed = false

    init(vehicle: Vehicle, obligation: Obligation? = nil, mode: Mode = .add) {
        self.vehicle = vehicle
        self.obligation = obligation
        self.mode = mode
        let taken = Set((vehicle.obligations ?? []).map(\.kind))
        _kind = State(initialValue: obligation?.kind
            ?? ObligationKind.allCases.first { $0 != .other && !taken.contains($0) } ?? .other)
        _name = State(initialValue: obligation?.customName ?? "")
        _provider = State(initialValue: obligation?.provider ?? "")
        _reference = State(initialValue: mode == .renew ? "" : obligation?.reference ?? "")
        _notes = State(initialValue: mode == .renew ? "" : obligation?.notes ?? "")
        let start: Date = (mode == .renew ? obligation?.endDate : obligation?.startDate) ?? .now
        let setEnd: Date? = mode == .edit ? obligation?.endDate : nil
        _start = State(initialValue: start)
        _end = State(initialValue: setEnd ?? Self.yearAfter(start))
        _endIsSet = State(initialValue: setEnd != nil)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    if mode == .add { kinds }
                    if kind == .other {
                        InputField(title: "Name") {
                            TextField("Name", text: $name, prompt: Text("Parking permit, vignette…"))
                        }
                    }
                    if kind.hasProvider {
                        InputField(label: Text(kind.providerLabel)) {
                            TextField(String(localized: kind.providerLabel), text: $provider, prompt: Text("Optional"))
                        }
                    }
                    HStack(alignment: .top, spacing: 12) {
                        InputField(label: Text(kind.startLabel)) { datePicker($start, label: kind.startLabel) }
                        InputField(label: Text(kind.endLabel)) { datePicker(endBinding, label: kind.endLabel) }
                    }
                    if kind.hasReference {
                        InputField(title: "Policy Number") {
                            TextField("Policy Number", text: $reference, prompt: Text("Optional"))
                                .textInputAutocapitalization(.characters)
                                .autocorrectionDisabled()
                        }
                    }
                    InputField(title: "Note") {
                        TextField("Note", text: $notes, prompt: Text("Optional"), axis: .vertical)
                            .padding(.vertical, 14)
                    }
                    Text("motlo reminds you 30, 7 and 1 days before it ends, and on the day itself.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 4)
                }
                .padding(16)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.canvas)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(kind == .other && name.nonEmpty == nil)
                }
            }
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
        case .add: Text("New Reminder")
        case .edit: Text("Edit Reminder")
        case .renew: Text("New Period")
        }
    }

    /// The kinds as one row of chips, edge to edge.
    private var kinds: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(ObligationKind.allCases, id: \.self) { option in
                    Button { kind = option } label: {
                        EntryChip(title: Text(option.title), systemImage: option.systemImage,
                                  style: kind == option ? .selected : .plain)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(kind == option ? .isSelected : [])
                }
            }
            .padding(.horizontal, 16)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -16)
    }

    private func datePicker(_ date: Binding<Date>, label: LocalizedStringResource) -> some View {
        DatePicker(selection: date, displayedComponents: .date) { Text(label) }
            .labelsHidden()
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(minHeight: 50)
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

    private func save() {
        let calendar = Calendar.current
        let target = obligation ?? Obligation(kind: kind, vehicle: vehicle)
        if obligation == nil { context.insert(target) }
        target.kind = kind
        target.customName = kind == .other ? name.nonEmpty : nil
        target.provider = kind.hasProvider ? provider.nonEmpty : nil
        target.reference = kind.hasReference ? reference.nonEmpty : nil
        target.startDate = calendar.noon(of: start)
        target.endDate = calendar.noon(of: max(end, start))
        target.notes = notes.nonEmpty
        do {
            try context.save()
            dismiss()
        } catch {
            context.rollback()
            saveFailed = true
        }
    }
}
