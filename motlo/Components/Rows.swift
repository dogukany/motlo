//
//  Rows.swift
//  motlo
//
//  The rows motlo shows most: a tracked obligation and a record. An obligation
//  carries its status colour because that is the signal; a record is plain, so
//  a long history stays calm and the amounts are what stand out.
//

import MotloData
import MotloDomain
import SwiftUI

/// A tracked obligation: its name, how long is left, and under them how much of
/// the period has gone by. Colour only when it is close or has passed.
struct DueRow: View {
    let name: String
    let item: DueItem

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(name)
                    .foregroundStyle(.primary)
                Spacer(minLength: 8)
                Text(item.remaining.text)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(item.status.color)
                    .figure()
            }
            GaugeBar(progress: item.elapsed, status: item.status)
        }
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(name), \(item.remaining.text)"))
    }
}

/// A tracked obligation still waiting for its date.
struct UndatedRow: View {
    let name: String

    var body: some View {
        HStack(spacing: 8) {
            Text(name)
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text("Add date")
                .foregroundStyle(.tint)
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}

struct RecordRow: View {
    let record: VehicleRecord
    @Distance private var unit

    var body: some View {
        HStack(spacing: 12) {
            RowIcon(systemName: symbol)
            VStack(alignment: .leading, spacing: 2) {
                Text(record.title)
                    .font(.body)
                    .foregroundStyle(.primary)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            if let amount = record.amountMinor, let currency = record.currencyCode {
                Text(Money.format(amount, currency: currency))
                    .font(.subheadline.weight(.medium))
                    .figure()
            }
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    private var symbol: String { record.symbol }

    /// The day, then whatever else this kind actually knows.
    private var detail: String {
        var parts: [String] = [record.date.short]
        if record.kind == .renewal, let end = record.validUntil {
            parts[0] += " – " + end.short
        }
        if let mileage = record.mileage { parts.append(unit.format(mileage)) }
        if let provider = record.providerName, !provider.isEmpty { parts.append(provider) }
        return parts.joined(separator: " · ")
    }
}

extension VehicleRecord {
    /// What the record is, in the owner's words.
    var title: String {
        switch kind {
        case .renewal: obligation?.name ?? String(localized: kind.title)
        case .expense: String(localized: (expenseCategory ?? .other).title)
        case .maintenance, .repair: String(localized: kind.title)
        }
    }

    /// An expense looks like its category, a renewal like its obligation.
    var symbol: String {
        switch kind {
        case .renewal: obligation?.category.symbol ?? kind.symbol
        case .expense: (expenseCategory ?? .other).symbol
        case .maintenance, .repair: kind.symbol
        }
    }
}

/// Switching vehicles from the tabs that are not the Garage. The title menu
/// carries the same list, but on a screen with a large title nothing shows that
/// the title can be tapped — this button does.
struct VehicleMenuButton: View {
    let vehicles: [Vehicle]
    let current: Vehicle
    @Binding var selectedVehicleID: String

    var body: some View {
        if vehicles.count > 1 {
            Menu {
                VehicleSwitcher(vehicles: vehicles, current: current, selectedVehicleID: $selectedVehicleID)
            } label: {
                Label(current.displayName, systemImage: "car.fill")
            }
            .accessibilityLabel(Text("Vehicle, \(current.displayName)"))
            .accessibilityHint(Text("Switches vehicles"))
        }
    }
}
