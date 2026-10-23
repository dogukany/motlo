//
//  DocumentEditor.swift
//  motlo
//
//  Adding a document, editing it, or starting its next period. The kind is one
//  tap; the name is the owner's own ("Comprehensive"), so no country's papers
//  are built in. A document with an end date can remind before it runs out; the
//  end follows the start a year on until it is set by hand. Files can be added
//  here or later from the document itself.
//

import SwiftData
import SwiftUI

struct DocumentEditor: View {
    enum Mode {
        case add, edit, renew
    }

    let vehicle: Vehicle
    let document: VehicleDocument?
    let mode: Mode

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var kind: DocumentKind
    @State private var name: String
    @State private var provider: String
    @State private var reference: String
    @State private var start: Date
    @State private var hasEnd: Bool
    @State private var end: Date
    /// Once the end date is set by hand, a new start no longer moves it.
    @State private var endIsSet: Bool
    @State private var reminds: Bool
    @State private var notes: String
    @State private var newFiles: [NewFile] = []
    @State private var removedFiles: Set<UUID> = []
    @State private var saveFailed = false

    init(vehicle: Vehicle, document: VehicleDocument? = nil, mode: Mode = .add) {
        self.vehicle = vehicle
        self.document = document
        self.mode = mode
        let kind = document?.kind ?? .insurance
        _kind = State(initialValue: kind)
        _name = State(initialValue: document?.name ?? "")
        _provider = State(initialValue: document?.provider ?? "")
        _reference = State(initialValue: mode == .renew ? "" : document?.reference ?? "")
        _notes = State(initialValue: mode == .renew ? "" : document?.notes ?? "")
        let start: Date = (mode == .renew ? document?.endDate : document?.startDate) ?? .now
        let setEnd: Date? = mode == .edit ? document?.endDate : nil
        _start = State(initialValue: start)
        _hasEnd = State(initialValue: document.map { $0.endDate != nil } ?? kind.usuallyEnds)
        _end = State(initialValue: setEnd ?? Self.yearAfter(start))
        _endIsSet = State(initialValue: setEnd != nil)
        _reminds = State(initialValue: document?.remindsBeforeEnd ?? true)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    if mode != .renew { kinds }
                    fields
                    endField
                    InputField(title: "Note") {
                        TextField("Note", text: $notes, prompt: Text("Optional"), axis: .vertical)
                            .padding(.vertical, 14)
                    }
                    if mode != .renew { filesField }
                }
                .padding(16)
                .animation(.snappy(duration: 0.2), value: hasEnd)
                .animation(.snappy(duration: 0.2), value: kind)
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
                    Button("Save", action: save)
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
            .onChange(of: kind) {
                if mode == .add { hasEnd = kind.usuallyEnds }
            }
        }
        .presentationBackground(Color.canvas)
    }

    private var title: Text {
        switch mode {
        case .add: Text("New Document")
        case .edit: Text("Edit Document")
        case .renew: Text("New Period")
        }
    }

    // MARK: - Fields

    /// The kinds as one row of chips, edge to edge.
    private var kinds: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(DocumentKind.allCases, id: \.self) { option in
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

    @ViewBuilder
    private var fields: some View {
        InputField(title: "Name") {
            TextField("Name", text: $name, prompt: Text(kind.title))
        }
        if kind.hasProvider {
            InputField(label: Text(kind.providerLabel)) {
                TextField(String(localized: kind.providerLabel), text: $provider, prompt: Text("Optional"))
            }
        }
        InputField(label: Text(kind.referenceLabel)) {
            TextField(String(localized: kind.referenceLabel), text: $reference, prompt: Text("Optional"))
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
        }
        InputField(label: Text(kind.startLabel)) { datePicker($start, label: kind.startLabel) }
    }

    /// The end date, if it has one, and whether to be reminded before it.
    private var endField: some View {
        VStack(alignment: .leading, spacing: 6) {
            InputField(label: Text(kind.endLabel)) {
                HStack {
                    if hasEnd {
                        datePicker(endBinding, label: kind.endLabel)
                    } else {
                        Text("None").foregroundStyle(.secondary)
                        Spacer()
                    }
                    Toggle(String(localized: kind.endLabel), isOn: $hasEnd).labelsHidden()
                }
                .frame(minHeight: 50)
            }
            if hasEnd {
                Toggle(isOn: $reminds) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Remind Me")
                        Text("30, 7 and 1 days before it ends, and on the day.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .tint(Color.brand)
                .padding(.horizontal, 14)
                .frame(minHeight: 60)
                .background(Color.surface, in: .rect(cornerRadius: 14, style: .continuous))
                .padding(.top, 6)
            }
        }
    }

    /// The files it keeps, those added here, and the way to add more.
    private var filesField: some View {
        InputField(title: "Files") {
            VStack(spacing: 0) {
                ForEach(keptFiles) { file in
                    fileRow(name: file.name, systemImage: file.systemImage) { removedFiles.insert(file.id) }
                }
                ForEach(newFiles) { file in
                    let type = DocumentFile(name: file.name, typeIdentifier: file.typeIdentifier, data: Data())
                    fileRow(name: file.name, systemImage: type.systemImage) {
                        newFiles.removeAll { $0.id == file.id }
                    }
                }
                FileAddMenu(onAdd: addFiles) {
                    Label("Add File", systemImage: "plus")
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                        .contentShape(.rect)
                }
            }
        }
    }

    private func addFiles(_ files: [NewFile]) {
        newFiles += files
    }

    private var keptFiles: [DocumentFile] {
        (document?.sortedFiles ?? []).filter { !removedFiles.contains($0.id) }
    }

    private func fileRow(name: String, systemImage: String, remove: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Image(systemName: systemImage).foregroundStyle(.secondary)
            Text(verbatim: name).lineLimit(1)
            Spacer()
            Button(role: .destructive, action: remove) {
                Image(systemName: "minus.circle.fill")
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.red)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Remove \(name)"))
        }
        .frame(minHeight: 44)
        .overlay(alignment: .bottom) { Divider() }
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

    // MARK: - Save

    private func save() {
        let calendar = Calendar.current
        let target = document ?? VehicleDocument(kind: kind, vehicle: vehicle)
        if document == nil { context.insert(target) }
        target.kind = kind
        target.name = name.nonEmpty
        target.provider = kind.hasProvider ? provider.nonEmpty : nil
        target.reference = reference.nonEmpty
        target.startDate = calendar.noon(of: start)
        target.endDate = hasEnd ? calendar.noon(of: max(end, start)) : nil
        target.remindsBeforeEnd = reminds
        target.notes = notes.nonEmpty
        for file in target.files ?? [] where removedFiles.contains(file.id) {
            context.delete(file)
        }
        for file in newFiles {
            let kept = DocumentFile(name: file.name, typeIdentifier: file.typeIdentifier, data: file.data)
            context.insert(kept)
            kept.document = target
        }
        do {
            try context.save()
            dismiss()
        } catch {
            context.rollback()
            saveFailed = true
        }
    }
}
