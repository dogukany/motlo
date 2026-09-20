//
//  Rows.swift
//  motlo
//
//  The two rows motlo shows most: a reminder and a record. A reminder's icon
//  carries its status colour because that is the signal; a record's is plain,
//  so a long history stays calm and the amounts are what stand out.
//

import MotloData
import MotloDomain
import SwiftUI

struct ReminderRow: View {
    let due: DueEvaluation
    let unit: DistanceUnit

    var body: some View {
        HStack(spacing: 12) {
            RowIcon(systemName: due.reminder.kind.symbol, tint: due.status.color)
            VStack(alignment: .leading, spacing: 2) {
                Text(due.title)
                    .font(.body)
                    .foregroundStyle(.primary)
                Text(due.detail(unit: unit))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Text(due.value(unit: unit))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(due.status == .upcoming ? .secondary : due.status.color)
                .figure()
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}

struct RecordRow: View {
    let record: VehicleRecord
    var showsVehicle = false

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

    private var symbol: String {
        switch record.kind {
        case .expense: (record.expenseCategory ?? .other).symbol
        case .fuel: record.vehicle?.fuel?.isElectric == true ? "bolt.car" : "fuelpump"
        default: record.kind.symbol
        }
    }

    /// The day, then whatever else this kind actually knows.
    private var detail: String {
        let unit = record.vehicle?.distanceUnit ?? .kilometers
        var parts: [String] = [record.date.short]
        if record.kind.isObligation, let end = record.validUntil {
            parts[0] += " – " + end.short
        }
        if let mileage = record.mileage { parts.append(unit.format(mileage)) }
        if let quantity = record.quantity, record.kind == .fuel {
            let fuelUnit = record.vehicle?.fuel ?? .petrol
            parts.append("\(quantity.formatted(.number.precision(.fractionLength(0...2)))) \(String(localized: fuelUnit.quantityUnit))")
        }
        if let provider = record.providerName, !provider.isEmpty { parts.append(provider) }
        if showsVehicle, let vehicle = record.vehicle { parts.append(vehicle.displayName) }
        return parts.joined(separator: " · ")
    }
}

extension VehicleRecord {
    /// What the record is, in the owner's words.
    var title: String {
        switch kind {
        case .insurance: String(localized: (coverage ?? .other).title)
        case .expense: String(localized: (expenseCategory ?? .other).title)
        default: String(localized: kind.title)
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
