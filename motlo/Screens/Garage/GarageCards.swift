import MotloKit
import SwiftUI

struct SpendingCard: View {
    let vehicle: Vehicle

    @Environment(AppRouter.self) private var router
    @Environment(ProStore.self) private var pro
    @Environment(\.currency) private var currency

    private static let monthCount = 6

    var body: some View {
        let now = Date.now
        let calendar = Calendar.current
        let months = (0..<Self.monthCount).reversed().compactMap { calendar.date(byAdding: .month, value: -$0, to: now) }
        let amounts = months.map { vehicle.spent(in: .month, of: $0) }
        let lastMonth = calendar.date(byAdding: .month, value: -1, to: now) ?? now
        CardSection(title: "Spending") {
            if pro.isPro {
                NavigationLink("Report", value: Route.report(vehicle))
            } else {
                Button("Report") { router.sheet = .pro }
            }
        } content: {
            HStack(alignment: .bottom, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: now.formatted(.dateTime.month(.wide)))
                        .font(.footnote)
                        .foregroundStyle(Color.inkMuted)
                    Text(verbatim: Money.format(vehicle.spent(in: .month, of: now), currency: currency))
                        .foregroundStyle(Color.ink)
                        .heroFigure()
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(verbatim: [
                        line(lastMonth.formatted(.dateTime.month(.wide)), vehicle.spent(in: .month, of: lastMonth)),
                        line(now.formatted(.dateTime.year()), vehicle.spent(in: .year, of: now)),
                    ].joined(separator: " · "))
                    .font(.footnote)
                    .foregroundStyle(Color.inkMuted)
                    .figure()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
                bars(months: months, amounts: amounts)
            }
            .padding(.horizontal, 16)
            .padding(.top, 2)
            .padding(.bottom, 14)
        }
    }

    /// "September ₺1,250".
    private func line(_ title: String, _ amount: Int) -> String {
        "\(title) \(Money.format(amount, currency: currency))"
    }

    /// One bar a month, as tall as its share of the dearest month; a sliver
    /// for a month with nothing, so the six always read as a row.
    private func bars(months: [Date], amounts: [Int]) -> some View {
        let top = max(amounts.max() ?? 0, 1)
        return HStack(alignment: .bottom, spacing: 6) {
            ForEach(months.indices, id: \.self) { index in
                VStack(spacing: 4) {
                    Capsule()
                        .fill(index == months.count - 1 ? Color.ink : Color.tile)
                        .frame(width: 12, height: max(4, 48 * CGFloat(amounts[index]) / CGFloat(top)))
                        .frame(height: 48, alignment: .bottom)
                    Text(verbatim: String(months[index].formatted(.dateTime.month(.narrow))))
                        .font(.caption2)
                        .foregroundStyle(Color.inkMuted)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// What comes up; when it is due or close, with its one action.
struct AttentionRow: View {
    let item: UpcomingItem

    @Environment(AppRouter.self) private var router

    var body: some View {
        HStack(spacing: 12) {
            NavigationLink(value: item) {
                UpcomingRow(item: item)
                    .padding(.leading, 16)
                    .padding(.vertical, 11)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)

            if item.status.isPressing {
                Group {
                    switch item {
                    case let .reminder(reminder):
                        CompleteButton(reminder: reminder) { actionLabel(Text("Complete")) }
                    case let .document(document):
                        Button { router.sheet = .renewing(document) } label: { actionLabel(Text("Renew")) }
                    }
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.brand)
                .padding(.trailing, 16)
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// A size under the row's title, as the card's "All": the row says what, the button only acts.
    private func actionLabel(_ title: Text) -> some View {
        title
            .font(.footnote.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.canvas, in: .capsule)
            .contentShape(.capsule)
    }
}
