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
                VStack(alignment: .leading, spacing: 6) {
                    Label {
                        Text(record.kind.title)
                    } icon: {
                        Image(systemName: record.kind.systemImage)
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                    // The cost large when it is known; otherwise what happened.
                    if let amount = record.amount {
                        Text(verbatim: Money.format(amount, currency: currency))
                            .font(.largeTitle.weight(.semibold))
                            .figure()
                    } else {
                        Text(verbatim: record.notes ?? String(localized: record.kind.title))
                            .font(.title2.weight(.semibold))
                    }
                }
                .padding(.vertical, 6)
                .accessibilityElement(children: .combine)
            }

            Section {
                LabeledContent("Date", value: record.date.formatted(date: .long, time: .omitted))
                if let reading = record.odometer, let unit = record.vehicle?.distanceUnit {
                    LabeledContent("Odometer", value: unit.format(reading))
                }
                if let trip = record.trip {
                    if trip.isUnderWay {
                        Button { router.cover = .liveTrip(trip) } label: {
                            LabeledContent("Trip", value: trip.displayTitle)
                        }
                        .foregroundStyle(Color.ink)
                    } else {
                        NavigationLink(value: trip) {
                            LabeledContent("Trip", value: trip.displayTitle)
                        }
                    }
                }
            }

            if let notes = record.notes, record.amount != nil {
                Section("Note") {
                    Text(notes)
                }
            }

            AttachmentsSection(attachments: record.attachments, owner: .record(record))

            Section {
                Button("Delete Record", role: .destructive) { deleting = record }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.canvas)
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
