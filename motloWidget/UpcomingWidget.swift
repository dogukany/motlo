//
//  UpcomingWidget.swift
//  motloWidget
//
//  motlo Pro: everything coming up for every vehicle, on a large widget.
//  Without Pro it says so and opens the paywall.
//

import MotloDomain
import SwiftUI
import WidgetKit

struct UpcomingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Upcoming", provider: Provider()) { entry in
            UpcomingView(entry: entry)
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Coming up")
        .description("Everything coming up for every vehicle. motlo Pro.")
        .supportedFamilies([.systemLarge])
    }
}

private struct UpcomingView: View {
    let entry: DueEntry

    var body: some View {
        if entry.isPro {
            VStack(alignment: .leading, spacing: 12) {
                Text("Coming up")
                    .font(.headline)
                if entry.upcoming.isEmpty {
                    Spacer()
                    Text(entry.hasVehicles ? "Nothing due" : "Add your vehicle in motlo.")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
                ForEach(entry.upcoming.prefix(6)) { upcoming in
                    Link(destination: AppLink.vehicle(upcoming.item.vehicleID)) { row(upcoming) }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            VStack(spacing: 8) {
                Image(systemName: "lock.fill")
                    .font(.title2)
                    .foregroundStyle(.tint)
                Text(verbatim: "motlo Pro")
                    .font(.title3.weight(.bold))
                Text("See everything coming up for every vehicle.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Text("Tap to unlock")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tint)
                    .padding(.top, 4)
            }
            .widgetURL(AppLink.pro)
        }
    }

    private func row(_ upcoming: Upcoming) -> some View {
        HStack(spacing: 12) {
            DateBadge(date: upcoming.item.effectiveDate)
            VStack(alignment: .leading, spacing: 1) {
                Text(upcoming.item.subject.title)
                    .font(.subheadline.weight(.semibold))
                Text(upcoming.vehicleName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            Spacer(minLength: 4)
            Text(upcoming.item.value(in: upcoming.unit))
                .font(.subheadline.weight(.semibold))
                .fontDesign(.rounded)
                .monospacedDigit()
                .foregroundStyle(upcoming.item.tint)
        }
    }
}

#Preview(as: .systemLarge) {
    UpcomingWidget()
} timeline: {
    DueEntry.sample
}
