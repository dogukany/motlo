//
//  NewTrackingView.swift
//  motlo
//
//  Starting to track something: one of the ready-made items, or anything else
//  under a name the owner gives it — a vignette, a parking permit, a second
//  policy. A ready-made item that was let go comes back with its history.
//

import MotloData
import MotloDomain
import SwiftData
import SwiftUI

struct NewTrackingView: View {
    let vehicle: Vehicle

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    private enum Step: Hashable {
        case date(ObligationTemplate)
        case custom
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(ObligationTemplate.allCases, id: \.self, content: templateRow)
                } header: {
                    MonoLabel("Templates")
                }
                Section {
                    NavigationLink(value: Step.custom) {
                        Label { Text("Other…") } icon: {
                            Image(systemName: ObligationCategory.other.symbol).foregroundStyle(.primary)
                        }
                    }
                }
            }
            .navigationTitle("New Tracking")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .navigationDestination(for: Step.self) { step in
                switch step {
                case let .date(template):
                    TemplateDateStep(template: template) { date in
                        vehicle.track(template, until: date, in: context)
                        dismiss()
                    }
                case .custom:
                    CustomTrackingForm(vehicle: vehicle) { _ in dismiss() }
                }
            }
        }
    }

    /// Already tracked: shown, but not offered again. Let go with a history: taken
    /// straight back up, since its history already knows the date. Otherwise the
    /// next step asks for the date.
    @ViewBuilder
    private func templateRow(_ template: ObligationTemplate) -> some View {
        let existing = vehicle.obligation(for: template)
        let label = Label { Text(template.title) } icon: {
            Image(systemName: template.category.symbol).foregroundStyle(.primary)
        }
        if existing?.isTracked == true {
            HStack {
                label
                Spacer()
                Text("tracking").font(.caption.monospaced())
            }
            .foregroundStyle(.secondary)
            .accessibilityElement(children: .combine)
        } else if let existing, !existing.renewals.isEmpty {
            Button {
                vehicle.track(template, in: context)
                dismiss()
            } label: {
                HStack {
                    label
                    Spacer()
                    Text("with its history")
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        } else {
            NavigationLink(value: Step.date(template)) { label }
        }
    }
}

/// The one question a ready-made item asks: when does it run out?
private struct TemplateDateStep: View {
    let template: ObligationTemplate
    let add: (Date) -> Void

    @State private var date = Calendar.current.date(byAdding: .year, value: 1, to: .now) ?? .now

    var body: some View {
        Form {
            Section {
                DatePicker(selection: $date, displayedComponents: .date) {
                    Text(template.category.endLabel)
                }
                .datePickerStyle(.graphical)
            } header: {
                Text(template.category.endLabel)
                    .font(.caption.monospaced())
                    .textCase(nil)
            } footer: {
                Text("Reminds you 30, 7 and 1 days before it ends, and on the day.")
            }
        }
        .navigationTitle(Text(template.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Add") { add(date) }.fontWeight(.semibold)
            }
        }
    }
}

/// Anything that is not a ready-made item: a name, what kind of thing it is, and
/// when it runs out if that is known yet. Also the setup step's "Add another".
struct CustomTrackingForm: View {
    let vehicle: Vehicle
    let onAdd: (Obligation) -> Void

    @Environment(\.modelContext) private var context
    @State private var name = ""
    @State private var category = ObligationCategory.other
    @State private var dueDate: Date?
    @FocusState private var nameFocused: Bool

    var body: some View {
        Form {
            Section {
                TextField("Name", text: $name, prompt: Text("Motorway vignette, personal accident…"))
                    .focused($nameFocused)
                Picker("Category", selection: $category) {
                    ForEach(ObligationCategory.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowSeparator(.hidden, edges: .top)
            } footer: {
                Text("The category only decides the icon and what the fields are called.")
            }
            Section {
                OptionalDateRow(title: category.endLabel, date: $dueDate)
            }
        }
        .navigationTitle("Other…")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Add", action: add)
                    .fontWeight(.semibold)
                    .disabled(name.trimmed.isEmpty)
            }
        }
        .onAppear { nameFocused = true }
    }

    private func add() {
        onAdd(vehicle.track(named: name, category: category, until: dueDate, in: context))
    }
}
