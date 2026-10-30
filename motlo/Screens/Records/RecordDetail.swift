import MotloKit
import SwiftUI

struct RecordDetail: View {
    let record: VehicleRecord

    @Environment(\.dismiss) private var dismiss
    @Environment(\.currency) private var currency
    @Environment(AppRouter.self) private var router
    @State private var deleting: VehicleRecord?

    var body: some View {
        List {
            Section {
                // The cost large when it is known; otherwise what happened.
                DetailSummary(systemImage: record.kind.systemImage,
                              kind: record.amount == nil && record.notes == nil ? nil : Text(record.kind.title)) {
                    if let amount = record.amount {
                        Text(verbatim: Money.format(amount, currency: currency)).heroFigure()
                    } else {
                        Text(verbatim: record.displayTitle).detailTitle()
                    }
                }
            }

            Section {
                LabeledContent("Date", value: record.date.formatted(date: .long, time: .omitted))
                if let reading = record.odometer, let unit = record.vehicle?.distanceUnit {
                    LabeledContent("Odometer", value: unit.format(reading))
                }
            }

            if let notes = record.notes, record.amount != nil {
                Section {
                    Text(notes)
                } header: { SectionTitle("Note") }
            }

            AttachmentsSection(attachments: record.attachments, owner: .record(record))

            Section {
                Button("Delete Record", role: .destructive) { deleting = record }
            }
        }
        .screenList()
        .navigationTitle(Text(record.kind.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { router.sheet = .editingRecord(record) }
            }
        }
        .confirmsDelete($deleting) { dismiss() }
    }
}
