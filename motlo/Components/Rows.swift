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
            if index > 0 { Hairline(leading: 64) }
            row(element)
        }
    }
}

/// The line between two rows, from where their text starts.
struct Hairline: View {
    let leading: CGFloat

    var body: some View {
        Rectangle().fill(Color.hairline).frame(height: 0.5).padding(.leading, leading)
    }
}

/// A row's leading symbol in a grey tile. No colour: it only says what kind of thing a row is.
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
    /// When the list mixes several cars.
    var showsVehicle = false
    /// Off where the day is already written beside the row.
    var showsDate = true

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
                    // The amount is never the part cut short.
                    .layoutPriority(1)
            }
        }
        .lineLimit(1)
        // A colour, not `.primary`, which resolves to the tint inside a button.
        .foregroundStyle(Color.ink)
        .accessibilityElement(children: .combine)
    }

    /// The note says more than the kind the tile already shows.
    private var title: Text {
        if let notes = record.notes { return Text(verbatim: notes) }
        return Text(record.kind.title)
    }

    private var unit: DistanceUnit? { record.vehicle?.distanceUnit }

    private var detail: String {
        var parts: [String] = []
        if record.notes != nil { parts.append(String(localized: record.kind.title)) }
        if showsDate { parts.append(record.date.short) }
        if showsVehicle, let vehicle = record.vehicle { parts.append(vehicle.displayName) }
        if record.kind != .odometer, let reading = record.odometer, let unit { parts.append(unit.format(reading)) }
        return parts.joined(separator: " · ")
    }

    /// The cost; for a bare reading, the reading, muted.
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

/// A record row in a card: opens the record, deletes from its context menu.
/// A bare reading has nothing more to open.
struct RecordLink: View {
    let record: VehicleRecord
    /// Off beside a day column, which also takes the leading margin.
    var showsDate = true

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
        .confirmsDelete($deleting)
    }

    private var label: some View {
        RecordRow(record: record, showsDate: showsDate)
            .padding(.leading, showsDate ? 16 : 0)
            .padding(.trailing, 16)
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

    /// "18 days · 10 Nov".
    private var subtitle: Text {
        let due = item.date == .distantFuture ? "" : item.date.short
        guard let remaining = item.remaining else {
            return Text(verbatim: due).foregroundStyle(Color.inkMuted)
        }
        let left = Text(verbatim: remaining.text)
            .fontWeight(colorsStatus && remaining.status.isPressing ? .semibold : nil)
            .foregroundStyle(colorsStatus ? remaining.status.style : AnyShapeStyle(Color.inkMuted))
        return due.isEmpty ? left : left + Text(verbatim: " · \(due)").foregroundStyle(Color.inkMuted)
    }
}

/// A one-time reminder that is done: when, not how late it once was.
struct DoneReminderRow: View {
    let reminder: Reminder

    var body: some View {
        HStack(spacing: 12) {
            RowIcon(systemName: reminder.kind.systemImage)
            Text(verbatim: reminder.title).font(.subheadline.weight(.semibold))
            Spacer(minLength: 8)
            Text(verbatim: reminder.completedAt?.short ?? "")
                .foregroundStyle(Color.inkMuted)
        }
        .lineLimit(1)
        .foregroundStyle(Color.ink)
        .accessibilityElement(children: .combine)
    }
}
