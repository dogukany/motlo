import MotloKit
import SwiftUI

/// The top of a record's, document's or reminder's screen: its tile as in
/// the lists, what kind of thing it is, then what matters most, large.
struct DetailSummary<Value: View, Status: View>: View {
    let systemImage: String
    /// Left out where the value already is the kind's name.
    var kind: Text?
    @ViewBuilder let value: Value
    @ViewBuilder let status: Status

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                RowIcon(systemName: systemImage)
                if let kind {
                    kind
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.inkMuted)
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                value.foregroundStyle(Color.ink)
                status
                    .font(.subheadline.weight(.medium))
                    .labelStyle(StatusLabel())
            }
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// A status line's symbol small and close to its words: a list's label
/// sets them a column apart, as if the symbol were a row's icon.
private struct StatusLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) {
            configuration.icon.imageScale(.small)
            configuration.title
        }
    }
}

extension DetailSummary where Value == Text {
    /// A document's or reminder's: its name, large.
    init(item: UpcomingItem, @ViewBuilder status: () -> Status) {
        self.init(systemImage: item.systemImage, kind: item.namedKind.map { Text($0) },
                  value: { Text(verbatim: item.title).detailTitle() }, status: status)
    }
}

/// How long is left, and with the bell whether it reminds, in the colour
/// Coming Up gives it.
struct RemainingLabel: View {
    /// Nil for a document with no end.
    let end: Date?
    var reminds = true

    var body: some View {
        if let end {
            Label(Due.remainingText(until: end), systemImage: reminds ? "bell.fill" : "bell.slash")
                .foregroundStyle(Due.status(until: end).style)
        }
    }
}

extension DetailSummary where Status == EmptyView {
    init(systemImage: String, kind: Text? = nil, @ViewBuilder value: () -> Value) {
        self.init(systemImage: systemImage, kind: kind, value: value, status: { EmptyView() })
    }
}

extension Text {
    /// A detail's name when it has no figure to lead with.
    func detailTitle() -> Text {
        font(.title2.weight(.bold))
    }
}
