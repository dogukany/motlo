import MotloKit
import QuickLook
import SwiftUI

struct DocumentsView: View {
    var body: some View {
        VehicleTab(emptyDetail: "Add your car, then the documents you keep for it.") { vehicle in
            DocumentsList(vehicle: vehicle).pushDestinations()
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
                        Section {
                            ForEach(policies, id: \.id) { policy in
                                NavigationLink(value: policy) { PeriodRow(document: policy) }
                                    .listRowBackground(Color.surface)
                            }
                        } header: { SectionTitle("Policies") }
                    }
                    if !files.isEmpty {
                        Section {
                            ForEach(files) { file in
                                Button { preview = file.temporaryURL() } label: { FileRow(attachment: file) }
                                    .listRowBackground(Color.surface)
                                    // Not .destructive: that drops the row before the delete is confirmed.
                                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                        Button("Delete", systemImage: "trash") { deleting = file }.tint(.red)
                                    }
                            }
                        } header: { SectionTitle("Files") }
                    }
                }
                .screenList()
            }
        }
        .quickLookPreview($preview)
        .confirmsDelete($deleting)
        .navigationTitle("Documents")
        .navigationBarTitleDisplayMode(.inline)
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
        ItemRow(icon: { FileThumbnail(data: attachment.data, typeIdentifier: attachment.typeIdentifier) },
                title: Text(verbatim: attachment.name.nonEmpty ?? String(localized: "Untitled")),
                detail: Text(verbatim: [owner, attachment.createdAt.short].compactMap { $0 }.joined(separator: " · ")),
                trailing: { EmptyView() })
            .padding(.vertical, 2)
            .contentShape(.rect)
    }

    private var owner: String? { attachment.document?.displayTitle ?? attachment.record?.displayTitle }
}

private struct PeriodRow: View {
    let document: Document

    var body: some View {
        let status = document.validUntil.map { Due.status(until: $0) }
        HStack(alignment: .top, spacing: 12) {
            RowIcon(systemName: document.kind.systemImage)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(verbatim: document.displayTitle).font(.subheadline.weight(.semibold))
                    Spacer(minLength: 8)
                    if let end = document.validUntil, let status {
                        Text(verbatim: Due.remainingText(until: end))
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(status.style)
                            .figure()
                    }
                }
                PeriodBar(fraction: document.leftOfPeriod() ?? 0, tint: status == .overdue ? .overdue : .brand)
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
