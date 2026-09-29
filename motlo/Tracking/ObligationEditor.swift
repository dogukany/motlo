//
//  ObligationEditor.swift
//  motlo
//
//  Changing a tracked item: its name, what kind of thing it is when the owner
//  made it up, and its date while no renewal has set one. Letting it go stops
//  the reminders and keeps its records in History.
//

import MotloData
import MotloDomain
import SwiftData
import SwiftUI

struct ObligationEditor: View {
    let obligation: Obligation

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var category = ObligationCategory.other
    @State private var dueDate: Date?
    @State private var loaded = false
    @State private var confirmingStop = false

    /// A ready-made item keeps its template's name when the field is left empty.
    private var templateName: String? { obligation.template.map { String(localized: $0.title) } }
    /// The setup date can be changed until a renewal has taken over from it.
    private var asksForDate: Bool { obligation.renewals.isEmpty || obligation.setupDueDate != nil }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name, prompt: Text(verbatim: templateName ?? ""))
                    if obligation.template == nil {
                        Picker("Category", selection: $category) {
                            ForEach(ObligationCategory.allCases, id: \.self) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .listRowSeparator(.hidden, edges: .top)
                    }
                } footer: {
                    if templateName != nil {
                        Text("Leave it empty to use the usual name.")
                    }
                }
                if asksForDate {
                    Section {
                        OptionalDateRow(title: category.endLabel, date: $dueDate)
                    }
                }
                Section {
                    Button("Stop Tracking", role: .destructive) { confirmingStop = true }
                }
            }
            .navigationTitle(Text(verbatim: obligation.name))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .fontWeight(.semibold)
                        .disabled(obligation.template == nil && name.trimmed.isEmpty)
                }
            }
            .confirmationDialog(Text("Stop tracking \(obligation.name)?"), isPresented: $confirmingStop,
                                titleVisibility: .visible) {
                Button("Stop Tracking", role: .destructive, action: stop)
            } message: {
                Text("Its records stay in History. You won't be reminded about it.")
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        name = obligation.customName ?? ""
        category = obligation.category
        dueDate = obligation.setupDueDate
    }

    private func save() {
        obligation.rename(name)
        if obligation.template == nil { obligation.category = category }
        if asksForDate { obligation.setDueDate(dueDate) }
        dismiss()
    }

    private func stop() {
        obligation.isTracked = false
        dismiss()
    }
}
