//
//  GarageHeader.swift
//  motlo
//
//  The top of the Garage, on the brand gradient: the plate on the left,
//  mileage and this year's spending stacked on the right. Falls back to a
//  vertical layout at larger accessibility text sizes, where the two no
//  longer fit side by side.
//

import MotloData
import MotloDomain
import SwiftUI

struct GarageHeader: View {
    let vehicle: Vehicle
    let enterMileage: () -> Void
    let showSpending: () -> Void

    private static let plateHeight: CGFloat = 42

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 12) {
                identity
                Spacer(minLength: 12)
                VStack(alignment: .trailing, spacing: 14) {
                    mileage(alignment: .trailing)
                    spending(alignment: .trailing)
                }
                .buttonStyle(.pressable)
            }
            VStack(alignment: .leading, spacing: 16) {
                identity
                HStack(spacing: 24) {
                    mileage(alignment: .leading)
                    spending(alignment: .leading)
                }
                .buttonStyle(.pressable)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.brandGradient)
    }

    private var identity: some View {
        VStack(alignment: .leading, spacing: 10) {
            PlateView(text: vehicle.plate, bandCode: vehicle.country.plateBandCode, height: Self.plateHeight)
            if !details.isEmpty {
                Text(details)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    /// Model, year and fuel; the model is left out when it is already the title.
    private var details: String {
        let makeAndModel = [vehicle.make, vehicle.model].compactMap { $0 }.joined(separator: " ")
        let parts = [
            vehicle.nickname == nil ? nil : makeAndModel,
            vehicle.modelYear.map { String($0) },
            vehicle.fuel.map { String(localized: $0.title) },
        ]
        return parts.compactMap { $0 }
            .joined(separator: " · ")
    }

    private func mileage(alignment: HorizontalAlignment) -> some View {
        let unit = vehicle.distanceUnit
        return Button(action: enterMileage) {
            Stat(title: "Mileage", alignment: alignment) {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(vehicle.lastOdometer.map { $0.value.formatted() } ?? "—")
                        .contentTransition(.numericText())
                        .animation(.snappy, value: vehicle.lastOdometer?.value)
                    Text(unit.symbol)
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.8))
                }
            } caption: {
                if let perDay = vehicle.dailyDistance() {
                    Text("~\(unit.format(Int(perDay.rounded()))) a day")
                } else if vehicle.lastOdometer != nil {
                    Text("Tap to update")
                } else {
                    Text("Tap to enter")
                }
            }
        }
    }

    private func spending(alignment: HorizontalAlignment) -> some View {
        let currency = vehicle.country.currencyCode
        let spent = vehicle.spending(since: Calendar.current.dateInterval(of: .year, for: .now)?.start ?? .now)
        let months = Calendar.current.component(.month, from: .now)
        return Button(action: showSpending) {
            Stat(title: "This year", alignment: alignment) {
                Text(Money.format(minor: spent, currency: currency, wholeUnits: true))
                    .contentTransition(.numericText())
                    .animation(.snappy, value: spent)
            } caption: {
                Text("~\(Money.format(minor: spent / months, currency: currency, wholeUnits: true)) a month")
            }
        }
    }
}

/// A label, a bold figure and a small caption, in white on the gradient.
private struct Stat<Value: View, Caption: View>: View {
    let title: LocalizedStringKey
    var alignment: HorizontalAlignment = .trailing
    @ViewBuilder let value: Value
    @ViewBuilder let caption: Caption

    var body: some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(title)
                .font(.caption2.weight(.bold))
                .textCase(.uppercase)
                .kerning(0.3)
                .foregroundStyle(.white.opacity(0.8))
            value
                .font(.title3.weight(.bold))
                .fontDesign(.rounded)
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            caption
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.7))
                .lineLimit(1)
        }
        .frame(minHeight: 44, alignment: alignment == .trailing ? .trailing : .leading)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
