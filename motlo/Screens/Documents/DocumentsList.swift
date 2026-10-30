import QuickLook
import SwiftData
import SwiftUI

/// The Documents tab: the selected car's documents and files.
struct DocumentsView: View {
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage(PreferenceKey.selectedVehicleID) private var selectedVehicleID = ""
    @Environment(AppRouter.self) private var router

    var body: some View {
        NavigationStack {
            if let vehicle = vehicles.selected(selectedVehicleID) {
                DocumentsList(vehicle: vehicle)
                    .id(vehicle.id)
                    .pushDestinations()
                    .toolbar {
                        if vehicles.count > 1 {
                            ToolbarItem(placement: .topBarLeading) {
                                Menu {
                                    VehicleSwitcher(vehicles: vehicles, current: vehicle,
                                                    selectedVehicleID: $selectedVehicleID)
                                } label: {
                                    Label(vehicle.displayName, systemImage: "car")
                                }
                            }
                        }
                    }
            } else {
                EmptyState(title: "No vehicle yet", systemImage: "car",
                           detail: "Add your car, then the documents you keep for it.") {
                    Button("Add Vehicle") { router.sheet = .vehicle(nil) }.emptyStateAction()
                }
            }
        }
    }
}

struct DocumentsList: View {
    let vehicle: Vehicle

    @State private var preview: URL?
    @State private var deleting: Attachment?

    var body: some View {
        let documents: [Document] = vehicle.sortedDocuments
        let papers = documents.filter { $0.kind != .insurance }
        let policies = documents.filter { $0.kind == .insurance }
        let files = vehicle.files

        Group {
            if documents.isEmpty && files.isEmpty {
                EmptyState(title: "No documents yet", systemImage: "doc.text",
                           detail: "Your policies, inspection, registration and the files you keep with your records appear here.") {
                    Menu("Add Document") { NewDocumentButtons(vehicle: vehicle, includesOthers: true) }
                        .emptyStateAction()
                }
            } else {
                List {
                    if !papers.isEmpty {
                        // No header: the screen's title already says what they are.
                        Section {
                            ForEach(papers, id: \.id) { paper in
                                NavigationLink(value: paper) { DocumentRow(document: paper) }
                                    .listRowBackground(Color.surface)
                            }
                        }
                    }
                    if !policies.isEmpty {
                        Section("Policies") {
                            ForEach(policies, id: \.id) { policy in
                                NavigationLink(value: policy) { PeriodRow(document: policy) }
                                    .listRowBackground(Color.surface)
                            }
                        }
                    }
                    if !files.isEmpty {
                        Section("Files") {
                            ForEach(files) { file in
                                Button { preview = file.temporaryURL() } label: { FileRow(attachment: file) }
                                    .listRowBackground(Color.surface)
                                    .swipeActions(edge: .trailing) {
                                        Button("Delete", systemImage: "trash", role: .destructive) { deleting = file }
                                    }
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .background(Color.canvas)
                .listSectionSpacing(.compact)
            }
        }
        .quickLookPreview($preview)
        .confirmsDelete($deleting)
        .navigationTitle("Documents")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    NewDocumentButtons(vehicle: vehicle, includesOthers: true)
                } label: {
                    Label("Add", systemImage: "plus")
                }
            }
        }
    }
}

private struct FileRow: View {
    let attachment: Attachment

    var body: some View {
        HStack(spacing: 12) {
            RowIcon(systemName: attachment.systemImage)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: attachment.name.nonEmpty ?? String(localized: "Untitled"))
                    .font(.subheadline.weight(.semibold))
                Text(verbatim: [owner, attachment.createdAt.short].compactMap { $0 }.joined(separator: " · "))
                    .font(.footnote)
                    .foregroundStyle(Color.inkMuted)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
        }
        .foregroundStyle(Color.ink)
        .padding(.vertical, 2)
        .contentShape(.rect)
    }

    private var owner: String? {
        if let document = attachment.document { return document.displayTitle }
        if let record = attachment.record {
            return record.notes ?? String(localized: record.kind.title)
        }
        return nil
    }
}

private struct PeriodRow: View {
    let document: Document

    var body: some View {
        let remaining = UpcomingItem.document(document).remaining
        HStack(alignment: .top, spacing: 12) {
            RowIcon(systemName: document.kind.systemImage)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(verbatim: document.displayTitle).font(.subheadline.weight(.semibold))
                    Spacer(minLength: 8)
                    if let remaining {
                        Text(verbatim: remaining.text)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(remaining.status.style)
                            .figure()
                    }
                }
                PeriodBar(fraction: document.leftOfPeriod() ?? 0, tint: remaining?.status.tint ?? .brand)
                Text(verbatim: detail).font(.footnote).foregroundStyle(Color.inkMuted)
            }
        }
        .lineLimit(1)
        .foregroundStyle(Color.ink)
        .accessibilityElement(children: .combine)
    }

    /// "Allianz · Until 12 Mar 2027".
    private var detail: String {
        let until = document.validUntil.map {
            String(localized: "Until \($0.formatted(date: .abbreviated, time: .omitted))")
        }
        return [document.issuer, until].compactMap { $0 }.joined(separator: " · ")
    }
}

/// What is left of a period, not a gauge to read.
private struct PeriodBar: View {
    let fraction: Double
    let tint: Color

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(tint.opacity(0.15))
                if fraction > 0 {
                    Capsule().fill(tint).frame(width: max(5, proxy.size.width * fraction))
                }
            }
        }
        .frame(height: 5)
        .accessibilityHidden(true)
    }
}
