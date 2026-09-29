//
//  TrackingSetupView.swift
//  motlo
//
//  The step right after a vehicle is added: which of the ready-made items to
//  track, each asking only for its end date. The amount, the company and the
//  start come later, when the item is renewed. An item switched on without a
//  date is left out rather than holding up Done.
//

import MotloData
import MotloDomain
import SwiftData
import SwiftUI

struct TrackingSetupView: View {
    let vehicle: Vehicle
    /// Closes the whole sheet. Pushed after the vehicle form, `dismiss` alone would
    /// only go back to it.
    var onFinish: (() -> Void)?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var switchedOn = Set(ObligationTemplate.allCases.filter(\.isOnByDefault))
    @State private var dates: [ObligationTemplate: Date] = [:]
    @State private var addingOther = false

    /// What is left to offer; a template that is already tracked is not asked about again.
    private var templates: [ObligationTemplate] {
        ObligationTemplate.allCases.filter { vehicle.obligation(for: $0)?.isTracked != true }
    }

    /// Items added with "Add another" while this step is open.
    private var named: [Obligation] {
        vehicle.trackedObligations.filter { $0.template == nil }
    }

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text("What should we track?")
                        .font(.title2.weight(.bold))
                    Text("Enter the end dates and we'll remind you in time. You can add more later.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4))
                .listRowBackground(Color.clear)
            }

            Section {
                ForEach(templates, id: \.self) { template in
                    Toggle(isOn: isOn(template).animation()) { Text(template.title) }
                    if switchedOn.contains(template) {
                        OptionalDateRow(title: template.category.endLabel, date: date(for: template))
                            .font(.subheadline)
                    }
                }
                ForEach(named) { obligation in
                    LabeledContent {
                        Text(verbatim: obligation.dueDate?.numeric ?? "")
                            .font(.subheadline.monospaced())
                    } label: {
                        Label { Text(verbatim: obligation.name) } icon: {
                            Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                        }
                    }
                }
                Button { addingOther = true } label: {
                    Label("Add another", systemImage: "plus")
                }
            } footer: {
                Text("Each item only asks for its end date. The amount, the company and the start come later, when you renew.")
            }
        }
        .navigationTitle(Text(verbatim: vehicle.displayName))
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Skip for now", action: finish)
                    .foregroundStyle(.secondary)
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Done", action: done).fontWeight(.semibold)
            }
        }
        .navigationDestination(isPresented: $addingOther) {
            CustomTrackingForm(vehicle: vehicle) { _ in addingOther = false }
        }
    }

    private func isOn(_ template: ObligationTemplate) -> Binding<Bool> {
        Binding(get: { switchedOn.contains(template) }, set: { enabled in
            if enabled { switchedOn.insert(template) } else { switchedOn.remove(template) }
        })
    }

    private func date(for template: ObligationTemplate) -> Binding<Date?> {
        Binding(get: { dates[template] }, set: { dates[template] = $0 })
    }

    /// Only what is switched on and has a date is tracked.
    private func done() {
        for template in templates where switchedOn.contains(template) {
            guard let date = dates[template] else { continue }
            vehicle.track(template, until: date, in: context)
        }
        finish()
    }

    private func finish() {
        if let onFinish { onFinish() } else { dismiss() }
    }
}
