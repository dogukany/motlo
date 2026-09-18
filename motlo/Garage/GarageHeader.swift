//
//  GarageHeader.swift
//  motlo
//
//  The top of the Garage: the plate on the brand blue, and mileage and this
//  year's spending read like an instrument cluster.
//

import MotloData
import MotloDomain
import SwiftUI

struct GarageHeader: View {
    let vehicle: Vehicle
    let enterMileage: () -> Void
    let showSpending: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            PlateView(text: vehicle.plate, bandCode: vehicle.country.plateBandCode, height: 50)
                .padding(.top, 12)
            if !details.isEmpty {
                Text(details)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(.top, 12)
            }
            HStack(alignment: .top, spacing: 0) {
                Button(action: enterMileage) { mileage }
                Rectangle()
                    .fill(.white.opacity(0.22))
                    .frame(width: 1)
                    .padding(.horizontal, 16)
                Button(action: showSpending) { spending }
            }
            .buttonStyle(.pressable)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 16)
            .overlay(alignment: .top) {
                Rectangle().fill(.white.opacity(0.22)).frame(height: 1)
            }
            .padding(.top, 24)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 24)
        // Room for the sheet's rounded top, which overlaps the header.
        .padding(.bottom, 60)
        .frame(maxWidth: .infinity)
        .background(.brandGradient)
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

    private var mileage: some View {
        let unit = vehicle.distanceUnit
        return Figure(title: "Mileage", systemImage: "gauge.with.dots.needle.33percent", accessory: "plus.circle.fill") {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(vehicle.lastOdometer.map { $0.value.formatted() } ?? "—")
                    .font(.figures(31))
                    .contentTransition(.numericText())
                    .animation(.snappy, value: vehicle.lastOdometer?.value)
                Text(unit.symbol)
                    .font(.figures(17))
                    .opacity(0.8)
            }
        } caption: {
            if let perDay = vehicle.dailyDistance() {
                Text("~\(unit.format(Int(perDay.rounded()))) a day")
            } else if let odometer = vehicle.lastOdometer {
                Text("Updated \(Text(odometer.date, format: .relative(presentation: .named)))")
            } else {
                Text("Tap to enter")
            }
        }
    }

    private var spending: some View {
        let currency = vehicle.country.currencyCode
        let spent = vehicle.spending(since: Calendar.current.dateInterval(of: .year, for: .now)?.start ?? .now)
        let months = Calendar.current.component(.month, from: .now)
        return Figure(title: "This year", systemImage: "creditcard", accessory: nil) {
            Text(Money.format(minor: spent, currency: currency, wholeUnits: true))
                .font(.figures(31))
                .contentTransition(.numericText())
                .animation(.snappy, value: spent)
        } caption: {
            Text("~\(Money.format(minor: spent / months, currency: currency, wholeUnits: true)) a month")
        }
    }
}

/// A labelled figure in the header.
private struct Figure<Value: View, Caption: View>: View {
    let title: LocalizedStringKey
    let systemImage: String
    let accessory: String?
    @ViewBuilder let value: Value
    @ViewBuilder let caption: Caption

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Label(title, systemImage: systemImage)
                Spacer(minLength: 0)
                if let accessory { Image(systemName: accessory) }
            }
            .font(.footnote)
            .opacity(0.85)
            value
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            caption
                .font(.footnote)
                .opacity(0.8)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
