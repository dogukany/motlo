import MotloKit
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

/// What every list row shares: the kind's symbol (a file's own picture), a
/// title with a muted line under it, and whatever stands on the right.
struct ItemRow<Icon: View, Trailing: View>: View {
    @ViewBuilder let icon: Icon
    let title: Text
    var detail: Text?
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 12) {
            icon
            VStack(alignment: .leading, spacing: 2) {
                title.font(.subheadline.weight(.semibold))
                if let detail {
                    detail.font(.footnote).foregroundStyle(Color.inkMuted)
                }
            }
            Spacer(minLength: Trailing.self == EmptyView.self ? 0 : 8)
            trailing
        }
        .lineLimit(1)
        // A colour, not `.primary`, which resolves to the tint inside a button.
        .foregroundStyle(Color.ink)
        .accessibilityElement(children: .combine)
    }
}

extension ItemRow where Icon == RowIcon {
    init(systemImage: String, title: Text, detail: Text? = nil, @ViewBuilder trailing: () -> Trailing) {
        self.init(icon: { RowIcon(systemName: systemImage) }, title: title, detail: detail, trailing: trailing)
    }
}

extension ItemRow where Icon == RowIcon, Trailing == EmptyView {
    init(systemImage: String, title: Text, detail: Text?) {
        self.init(systemImage: systemImage, title: title, detail: detail) { EmptyView() }
    }
}

struct RecordRow: View {
    let record: VehicleRecord
    /// Off where the day is already written beside the row.
    var showsDate = true

    @Environment(\.currency) private var currency

    var body: some View {
        ItemRow(systemImage: record.kind.systemImage, title: Text(verbatim: record.displayTitle),
                detail: detail.isEmpty ? nil : Text(detail)) {
            if let trailing {
                trailing
                    .figure()
                    // The amount is never the part cut short.
                    .layoutPriority(1)
            }
        }
    }

    private var unit: DistanceUnit? { record.vehicle?.distanceUnit }

    private var detail: String {
        var parts: [String] = []
        if record.notes != nil { parts.append(String(localized: record.kind.title)) }
        if showsDate { parts.append(record.date.short) }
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
        // Lifted with the card's white and corners, not as a bare cut-out.
        .background(Color.surface)
        .contentShape(.contextMenuPreview, .rect(cornerRadius: 16))
        .contextMenu {
            Button("Delete", systemImage: "trash", role: .destructive) { deleting = record }
        }
        .confirmsDelete($deleting)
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
        ItemRow(systemImage: document.kind.systemImage, title: Text(verbatim: document.displayTitle),
                detail: document.number?.nonEmpty.map { Text(verbatim: $0) }) {
            if let end = document.validUntil {
                Text(verbatim: end.short)
                    .font(.footnote)
                    .foregroundStyle(Due.status(until: end).style)
                    .figure()
            }
        }
        .contentShape(.rect)
    }
}

struct UpcomingRow: View {
    let item: UpcomingItem

    var body: some View {
        ItemRow(systemImage: item.systemImage, title: Text(verbatim: item.title), detail: subtitle)
    }

    /// "18 days · 10 Nov".
    private var subtitle: Text {
        Text(verbatim: Due.remainingText(until: item.date))
            .fontWeight(item.status.isPressing ? .medium : nil)
            .foregroundStyle(item.status.style)
            + Text(verbatim: " · \(item.date.short)").foregroundStyle(Color.inkMuted)
    }
}

/// A one-time reminder that is done: when, not how late it once was.
struct DoneReminderRow: View {
    let reminder: Reminder

    var body: some View {
        ItemRow(systemImage: reminder.kind.systemImage, title: Text(verbatim: reminder.title)) {
            Text(verbatim: reminder.completedAt?.short ?? "").foregroundStyle(Color.inkMuted)
        }
    }
}
