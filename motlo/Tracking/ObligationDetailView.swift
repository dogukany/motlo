//
//  ObligationDetailView.swift
//  motlo
//
//  One tracked item: how long its current period has left and how much of it
//  has gone, the button that renews it, and every period before.
//

import MotloData
import MotloDomain
import SwiftData
import SwiftUI

struct ObligationDetailView: View {
    let obligation: Obligation

    @Environment(\.dismiss) private var dismiss
    @AppStorage("reminderMinutes") private var reminderMinutes = 9 * 60
    @State private var renewing = false
    @State private var editing = false

    var body: some View {
        let item = DueCalculator.item(for: obligation.snapshot, now: .now)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                if let item {
                    period(item)
                } else {
                    waiting
                }
                Button { renewing = true } label: {
                    Text("Renew")
                        .font(.body.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .padding(.top, 22)

                history
                    .padding(.top, 28)

                Text(reminderNote)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.top, 16)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
        }
        .background(Color(.systemBackground))
        .navigationTitle(Text(verbatim: obligation.name))
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { editing = true }
            }
        }
        .sheet(isPresented: $renewing) { RenewalEditor(obligation: obligation) }
        .sheet(isPresented: $editing) { ObligationEditor(obligation: obligation) }
        // Letting it go from the editor takes it off the Garage; this page goes with it.
        .onChange(of: obligation.isTracked) { _, tracked in
            if !tracked { dismiss() }
        }
    }

    // MARK: - Parts

    /// "Insurance · Anadolu Sigorta"
    private var header: some View {
        let provider = obligation.renewals.first?.providerName
        let parts = [String(localized: obligation.category.title), provider].compactMap { $0 }
        return Text(verbatim: parts.joined(separator: " · "))
            .font(.caption.monospaced())
            .foregroundStyle(.secondary)
    }

    private func period(_ item: DueItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .lastTextBaseline) {
                Text(obligation.category.endLabel)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                Spacer()
                Text(item.remaining.text)
                    .font(.title.weight(.bold))
                    .foregroundStyle(item.status.color)
                    .figure()
            }
            GaugeBar(progress: item.elapsed, status: item.status)
            HStack {
                Text(verbatim: item.periodStart.numeric)
                Spacer()
                Text(verbatim: item.date.numeric)
            }
            .font(.caption.monospaced())
            .foregroundStyle(.secondary)
        }
        .padding(.top, 18)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(String(localized: obligation.category.endLabel)) \(item.date.long), \(item.remaining.text)"))
    }

    private var waiting: some View {
        HStack {
            Text("Waiting for a date")
                .foregroundStyle(.secondary)
            Spacer()
            Button("Add date") { editing = true }
        }
        .padding(.top, 18)
    }

    @ViewBuilder
    private var history: some View {
        let renewals = obligation.renewals
        VStack(spacing: 0) {
            HStack {
                Text("History")
                Spacer()
                Text(obligation.category.amountLabel)
            }
            .font(.caption.monospaced())
            .foregroundStyle(.secondary)
            .padding(.bottom, 6)
            Divider()
            if renewals.isEmpty {
                Text("Renewals you log appear here.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 10)
            }
            ForEach(renewals) { record in
                NavigationLink(value: record) {
                    HistoryRow(record: record)
                }
                .buttonStyle(.plain)
                Divider()
            }
        }
    }

    private var reminderNote: String {
        let time = Calendar.current.date(bySettingHour: reminderMinutes / 60, minute: reminderMinutes % 60,
                                         second: 0, of: .now) ?? .now
        let clock = time.formatted(date: .omitted, time: .shortened)
        return String(localized: "Reminds you 30, 7 and 1 days before it ends, and on the day, at \(clock).")
    }
}

/// One past period: its years, who it was with, what it cost.
private struct HistoryRow: View {
    let record: VehicleRecord

    var body: some View {
        HStack(spacing: 12) {
            Text(verbatim: years)
                .font(.subheadline.monospaced())
                .foregroundStyle(.secondary)
            Text(verbatim: record.providerName ?? "")
                .lineLimit(1)
            Spacer(minLength: 8)
            if let amount = record.amountMinor, let currency = record.currencyCode {
                Text(Money.format(amount, currency: currency))
                    .figure()
            }
        }
        .padding(.vertical, 10)
        .contentShape(.rect)
    }

    /// "2025–26" for a period across two years, "2026" within one.
    private var years: String {
        let calendar = Calendar.current
        let start = calendar.component(.year, from: record.date)
        guard let end = record.validUntil.map({ calendar.component(.year, from: $0) }), end != start else {
            return String(start)
        }
        return "\(start)–\(String(format: "%02d", end % 100))"
    }
}
