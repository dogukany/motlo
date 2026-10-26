import SwiftUI

/// Rows with a hairline between them, starting where the text does.
struct Rows<Element: Identifiable, Row: View>: View {
    let elements: [Element]
    @ViewBuilder let row: (Element) -> Row

    init(_ elements: [Element], @ViewBuilder row: @escaping (Element) -> Row) {
        self.elements = elements
        self.row = row
    }

    var body: some View {
        ForEach(Array(elements.enumerated()), id: \.element.id) { index, element in
            if index > 0 {
                Rectangle().fill(Color.hairline).frame(height: 0.5).padding(.leading, 64)
            }
            row(element)
        }
    }
}

/// A row's leading symbol in a grey tile: an anchor for the eye down a list,
/// without colour, since it only says what kind of thing a row is.
struct RowIcon: View {
    let systemName: String

    @ScaledMetric(relativeTo: .body) private var size = 36.0

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.42, weight: .medium))
            .foregroundStyle(Color.ink)
            .frame(width: size, height: size)
            .background(Color.tile, in: .rect(cornerRadius: size * 0.25, style: .continuous))
            .accessibilityHidden(true)
    }
}

struct RecordRow: View {
    let record: VehicleRecord
    /// Which car it was for, when the list mixes several.
    var showsVehicle = false

    @Environment(\.currency) private var currency

    var body: some View {
        HStack(spacing: 12) {
            RowIcon(systemName: record.kind.systemImage)
            VStack(alignment: .leading, spacing: 2) {
                title.font(.subheadline.weight(.semibold))
                if !detail.isEmpty {
                    Text(detail).font(.footnote).foregroundStyle(Color.inkMuted)
                }
            }
            Spacer(minLength: 8)
            if let trailing {
                trailing
                    .figure()
                    // The amount is never the part that gets cut short.
                    .layoutPriority(1)
            }
        }
        .lineLimit(1)
        // Ink, not the tint, even as a button's label: a colour, since `.primary`
        // would resolve to the button's tint.
        .foregroundStyle(Color.ink)
        .accessibilityElement(children: .combine)
    }

    /// The note, or the document, says more than the kind the tile already shows.
    private var title: Text {
        if let notes = record.notes { return Text(verbatim: notes) }
        if let document = record.document { return Text(verbatim: document.displayTitle) }
        return Text(record.kind.title)
    }

    private var unit: DistanceUnit? { record.vehicle?.distanceUnit }

    private var detail: String {
        var parts: [String] = []
        if record.notes != nil || record.document != nil { parts.append(String(localized: record.kind.title)) }
        parts.append(record.date.short)
        if showsVehicle, let vehicle = record.vehicle { parts.append(vehicle.displayName) }
        if record.kind != .odometer, let reading = record.odometer, let unit { parts.append(unit.format(reading)) }
        if let quantity = record.quantity, let quantityUnit = record.quantityUnit {
            parts.append(quantityUnit.format(quantity))
        }
        return parts.joined(separator: " · ")
    }

    /// What it cost; for a bare reading, the reading, muted.
    private var trailing: Text? {
        if let amount = record.amount {
            return Text(Money.format(amount, currency: currency)).font(.subheadline.weight(.semibold))
        }
        if record.kind == .odometer, let reading = record.odometer, let unit {
            return Text(verbatim: unit.format(reading)).foregroundStyle(Color.inkMuted)
        }
        return nil
    }
}

struct RecordLink: View {
    let record: VehicleRecord

    @State private var deleting: VehicleRecord?

    var body: some View {
        Group {
            if record.kind == .odometer {
                label
            } else {
                NavigationLink(value: record) { label }
                    .buttonStyle(.plain)
            }
        }
        .contextMenu {
            Button("Delete", systemImage: "trash", role: .destructive) { deleting = record }
        }
        .confirmsDelete($deleting, title: Text("Delete this record?"), message: record.deletionNote,
                        button: Text("Delete Record"))
    }

    private var label: some View {
        RecordRow(record: record)
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .contentShape(.rect)
    }
}

struct DocumentRow: View {
    let document: Document

    var body: some View {
        HStack(spacing: 12) {
            RowIcon(systemName: document.kind.systemImage)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: document.displayTitle)
                    .font(.subheadline.weight(.semibold))
                if let number = document.number?.nonEmpty {
                    Text(verbatim: number)
                        .font(.footnote)
                        .foregroundStyle(Color.inkMuted)
                }
            }
            .lineLimit(1)
            Spacer(minLength: 8)
            if let end = document.validUntil {
                Text(verbatim: end.short)
                    .font(.footnote)
                    .foregroundStyle(Due.status(daysLeft: Due.daysLeft(until: end, now: .now)).style)
                    .figure()
                    .lineLimit(1)
            }
        }
        .foregroundStyle(Color.ink)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

struct UpcomingRow: View {
    let item: UpcomingItem
    /// Off where only what is due should stand out.
    var colorsStatus = true

    var body: some View {
        HStack(spacing: 12) {
            RowIcon(systemName: item.systemImage)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: item.title).font(.subheadline.weight(.semibold))
                subtitle.font(.footnote)
            }
            Spacer(minLength: 0)
        }
        .lineLimit(1)
        .foregroundStyle(Color.ink)
        .accessibilityElement(children: .combine)
    }

    /// "18 days · 10 Nov": how long is left, then when.
    private var subtitle: Text {
        let due = dueSummary
        guard let remaining = item.remaining else {
            return Text(verbatim: due).foregroundStyle(Color.inkMuted)
        }
        let left = Text(verbatim: remaining.text)
            .foregroundStyle(colorsStatus ? remaining.status.style : AnyShapeStyle(Color.inkMuted))
        return due.isEmpty ? left : left + Text(verbatim: " · \(due)").foregroundStyle(Color.inkMuted)
    }

    /// The day it is due.
    private var dueSummary: String {
        switch item {
        case let .document(document): document.validUntil?.short ?? ""
        case let .reminder(reminder): reminder.dueDate.short
        }
    }
}
