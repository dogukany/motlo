//
//  NextWidget.swift
//  motloWidget
//
//  The most urgent item across vehicles: on the Home Screen, and on the Lock
//  Screen as a ring that fills over its last 30 days.
//

import MotloDomain
import SwiftUI
import WidgetKit

struct NextWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Next", provider: Provider()) { entry in
            NextView(entry: entry)
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Next up")
        .description("The next date or service coming up.")
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular])
    }
}

private struct NextView: View {
    let entry: DueEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let next = entry.upcoming.first {
            Group {
                switch family {
                case .accessoryCircular: ring(next)
                case .accessoryRectangular: rectangular(next)
                default: small(next)
                }
            }
            .widgetURL(AppLink.vehicle(next.item.vehicleID))
        } else {
            nothingDue
        }
    }

    private func small(_ next: Upcoming) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Label("Next up", systemImage: next.item.subject.systemImage)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            Text(next.item.subject.title)
                .font(.headline)
                .lineLimit(2)
            Text(next.vehicleName)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(next.item.value(in: next.unit))
                .font(.title2.weight(.bold))
                .fontDesign(.rounded)
                .foregroundStyle(next.item.status == .ok ? .accentColor : next.item.tint)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func ring(_ next: Upcoming) -> some View {
        let days = next.daysLeft ?? 0
        return Gauge(value: 1 - Double(min(max(days, 0), 30)) / 30) {
            Image(systemName: next.item.subject.systemImage)
        } currentValueLabel: {
            if days < 0 {
                Image(systemName: "exclamationmark")
            } else {
                Text(verbatim: days < 100 ? "\(days)" : "99+")
            }
        }
        .gaugeStyle(.accessoryCircular)
    }

    private func rectangular(_ next: Upcoming) -> some View {
        VStack(alignment: .leading) {
            Text(next.item.subject.title)
                .font(.headline)
                .widgetAccentable()
            Text(next.item.value(in: next.unit))
            Text(next.vehicleName)
                .foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var nothingDue: some View {
        let message: LocalizedStringKey = entry.hasVehicles ? "Nothing due" : "Add your vehicle in motlo."
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "checkmark")
            }
        case .accessoryRectangular:
            Text(message)
        default:
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.tint)
                Spacer(minLength: 0)
                Text(message).font(.headline)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }
}

#Preview(as: .systemSmall) {
    NextWidget()
} timeline: {
    DueEntry.sample
}
