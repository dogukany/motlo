import SwiftUI

struct SpendingCard: View {
    let vehicle: Vehicle

    @Environment(AppRouter.self) private var router
    @Environment(ProStore.self) private var pro
    @Environment(\.currency) private var currency

    /// How many months the bars go back, this one included.
    private static let monthCount = 6

    var body: some View {
        let now = Date.now
        let calendar = Calendar.current
        let months = (0..<Self.monthCount).reversed().compactMap { calendar.date(byAdding: .month, value: -$0, to: now) }
        let amounts = months.map { vehicle.spent(inMonthOf: $0) }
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
                    Text(verbatim: Money.format(vehicle.spent(inMonthOf: now), currency: currency))
                        .font(.title.weight(.bold))
                        .foregroundStyle(Color.ink)
                        .figure()
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(verbatim: [
                        line(lastMonth.formatted(.dateTime.month(.wide)), vehicle.spent(inMonthOf: lastMonth)),
                        line(now.formatted(.dateTime.year()), vehicle.spent(inYearOf: now)),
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

struct AttentionRow: View {
    let item: UpcomingItem

    @Environment(AppRouter.self) private var router

    private var isUrgent: Bool { item.status <= .soon }

    var body: some View {
        HStack(spacing: 12) {
            // Opens the document or the reminder.
            NavigationLink(value: item) {
                UpcomingRow(item: item, colorsStatus: isUrgent)
                    .padding(.leading, 16)
                    .padding(.vertical, 11)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)

            if isUrgent {
                Button(action: act) {
                    actionTitle
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.canvas, in: .capsule)
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.brand)
                .padding(.trailing, 16)
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var actionTitle: Text {
        switch item {
        case .reminder: Text("Complete")
        case .document: Text("Renew")
        }
    }

    private func act() {
        switch item {
        case let .reminder(reminder): router.sheet = .completing(reminder)
        case let .document(document): router.sheet = .renewing(document)
        }
    }
}

struct EmptyRow: View {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    var action: LocalizedStringKey?
    var perform: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.ink)
            Text(detail)
                .font(.footnote)
                .foregroundStyle(Color.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
            if let action {
                Button(action, action: perform)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.brand)
                    .padding(.top, 4)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
