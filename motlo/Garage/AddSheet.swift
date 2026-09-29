//
//  AddSheet.swift
//  motlo
//
//  Everything that can be added to a vehicle, in the order it is usually
//  needed: renewing one of its own items, by name and nearest first; logging a
//  service, a repair, an expense or the mileage; and, last, tracking something
//  new. A sheet rather than a menu, so the items can say how long they have left.
//

import MotloData
import MotloDomain
import SwiftUI

/// What was picked. The Garage opens the matching form once this sheet is gone.
enum AddAction {
    case renew(Obligation)
    case editObligation(Obligation)
    case record(RecordKind)
    case mileage
    case track
}

struct AddSheet: View {
    let vehicle: Vehicle
    let onPick: (AddAction) -> Void

    @Distance private var unit

    var body: some View {
        let tracked = vehicle.trackedObligations
        let due = vehicle.dueItems()
        let undated = tracked.filter { $0.dueDate == nil }

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if !tracked.isEmpty {
                    SheetHeader(title: "Renew")
                    ForEach(due) { item in
                        if let obligation = tracked.first(where: { $0.id == item.obligationID }) {
                            SheetRow(symbol: obligation.category.symbol, title: obligation.name) {
                                Text(item.remaining.text)
                                    .fontWeight(item.status == .upcoming ? .regular : .semibold)
                                    .foregroundStyle(item.status == .upcoming ? Color.secondary : item.status.color)
                                    .figure()
                            } action: {
                                onPick(.renew(obligation))
                            }
                        }
                    }
                    ForEach(undated) { obligation in
                        SheetRow(symbol: obligation.category.symbol, title: obligation.name) {
                            Text("Add date").foregroundStyle(Color.accentColor)
                        } action: {
                            onPick(.editObligation(obligation))
                        }
                    }
                }

                SheetHeader(title: "Log")
                ForEach([RecordKind.maintenance, .repair, .expense], id: \.self) { kind in
                    SheetRow(symbol: kind.symbol, title: String(localized: kind.title)) {
                        EmptyView()
                    } action: {
                        onPick(.record(kind))
                    }
                }
                SheetRow(symbol: "gauge.with.dots.needle.33percent", title: String(localized: "Mileage")) {
                    if let latest = vehicle.latestMileage {
                        Text(verbatim: unit.format(latest))
                            .font(.subheadline.monospaced())
                            .foregroundStyle(.secondary)
                    }
                } action: {
                    onPick(.mileage)
                }

                Button { onPick(.track) } label: {
                    Label("Track Something New", systemImage: "plus")
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 14)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

/// A section's label: mono, over a hairline.
private struct SheetHeader: View {
    let title: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
            Divider()
        }
        .padding(.top, 18)
        .accessibilityAddTraits(.isHeader)
    }
}

/// One thing to add: a plain symbol, its name, and on the right whatever is
/// worth knowing before tapping it.
private struct SheetRow<Trailing: View>: View {
    let symbol: String
    let title: String
    @ViewBuilder let trailing: Trailing
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Image(systemName: symbol)
                        .font(.body)
                        .frame(width: 22)
                        .accessibilityHidden(true)
                    Text(verbatim: title)
                    Spacer(minLength: 8)
                    trailing
                }
                .padding(.vertical, 12)
                Divider()
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .lineLimit(1)
    }
}
