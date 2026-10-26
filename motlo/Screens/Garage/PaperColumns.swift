import SwiftUI

/// The car's papers under the Garage header, soonest end first: each ring is
/// what is left of its period. No fixed slots, since no two countries have the
/// same papers.
struct PaperColumns: View {
    let vehicle: Vehicle

    @Environment(AppRouter.self) private var router

    private static let columns = 5

    var body: some View {
        let papers = vehicle.documentsByEnd
        Group {
            if papers.isEmpty {
                emptyLine
            } else {
                columns(papers)
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
    }

    /// Three papers, "Add" and "All"; with four or more, four papers and "All".
    private func columns(_ papers: [Document]) -> some View {
        let addsSlot = papers.count < Self.columns - 1
        let shown = Array(papers.prefix(addsSlot ? Self.columns - 2 : Self.columns - 1))
        let blanks = Self.columns - shown.count - (addsSlot ? 2 : 1)
        return HStack(alignment: .top, spacing: 0) {
            ForEach(shown, id: \.id) { document in
                NavigationLink(value: document) { paperSlot(document) }
                    .contextMenu {
                        if document.canRenew {
                            Button("Renew", systemImage: "arrow.triangle.2.circlepath") {
                                router.sheet = .renewing(document)
                            }
                        }
                    }
            }
            if addsSlot {
                addMenu {
                    slot(systemImage: "plus", ring: .dashed, name: String(localized: "Add"),
                         detail: String(localized: "New paper"))
                }
            }
            NavigationLink(value: Route.documents(vehicle)) {
                slot(systemImage: "square.grid.2x2", ring: .track, name: String(localized: "All"),
                     detail: String(localized: "\(papers.count) papers"))
            }
            ForEach(0..<max(blanks, 0), id: \.self) { _ in
                Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
            }
        }
    }

    /// No papers yet: the "Add" disc, and beside it what goes here and why.
    private var emptyLine: some View {
        addMenu {
            HStack(spacing: 12) {
                PaperDisc(systemImage: "plus", ring: .dashed)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Add a policy, inspection or registration")
                        .font(.subheadline.weight(.semibold))
                    Text("motlo reminds you before any of them ends.")
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.75))
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .contentShape(.rect)
        }
    }

    private func addMenu(@ViewBuilder label: () -> some View) -> some View {
        Menu {
            NewDocumentButtons(vehicle: vehicle, includesOthers: true)
        } label: {
            label()
        }
    }

    private func paperSlot(_ document: Document) -> some View {
        guard let end = document.validUntil else {
            return slot(systemImage: document.kind.systemImage, ring: .track, name: Self.shortName(document),
                        detail: String(localized: "No end"))
        }
        let days = Due.daysLeft(until: end, now: .now)
        let status = Due.status(daysLeft: days)
        let color: Color = switch status {
        case .overdue: .overdue
        case .soon: .attention
        case .upcoming: .white
        }
        let left = status == .overdue ? 1 : Self.leftOfPeriod(document, end: end)
        return slot(systemImage: document.kind.systemImage, ring: .left(left, color), name: Self.shortName(document),
                    detail: Due.remainingText(daysLeft: days, until: end),
                    detailColor: status == .upcoming ? .white.opacity(0.75) : color)
    }

    /// How much of the period is left, 0 to 1; a period with no start is taken as a year.
    private static func leftOfPeriod(_ document: Document, end: Date) -> Double {
        let start = document.validFrom ?? Calendar.current.date(byAdding: .year, value: -1, to: end) ?? end
        let total = end.timeIntervalSince(start)
        guard total > 0 else { return 0 }
        return min(1, max(0, end.timeIntervalSinceNow / total))
    }

    private func slot(systemImage: String, ring: PaperDisc.Ring, name: String, detail: String,
                      detailColor: Color = .white.opacity(0.75)) -> some View {
        VStack(spacing: 6) {
            PaperDisc(systemImage: systemImage, ring: ring)
            VStack(spacing: 1) {
                Text(verbatim: name)
                    .font(.caption.weight(.semibold))
                Text(verbatim: detail)
                    .font(.caption2)
                    .foregroundStyle(detailColor)
                    .monospacedDigit()
            }
            .lineLimit(1)
            .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    /// The owner's own name for it ("Kasko"), otherwise its kind's, short.
    private static func shortName(_ document: Document) -> String {
        if let title = document.title?.nonEmpty { return title }
        // "Other Document" is too long for a column.
        return document.kind == .other ? String(localized: "Other") : String(localized: document.kind.title)
    }
}

private struct PaperDisc: View {
    enum Ring {
        /// The bare track: no period to show.
        case track
        /// The track dashed: something to add.
        case dashed
        /// What is left of a period, 0 to 1, in the paper's status colour.
        case left(Double, Color)
    }

    let systemImage: String
    let ring: Ring

    static let size: CGFloat = 46
    private static let lineWidth: CGFloat = 2.5

    var body: some View {
        Image(systemName: systemImage)
            .font(.body.weight(.semibold))
            .frame(width: Self.size, height: Self.size)
            .background(.white.opacity(0.12), in: .circle)
            .overlay {
                ZStack {
                    switch ring {
                    case .dashed:
                        Circle().stroke(.white.opacity(0.6),
                                        style: StrokeStyle(lineWidth: Self.lineWidth / 1.6, dash: [3, 3.5]))
                    case .track:
                        Circle().stroke(.white.opacity(0.22), lineWidth: Self.lineWidth)
                    case let .left(left, color):
                        Circle().stroke(.white.opacity(0.22), lineWidth: Self.lineWidth)
                        Circle()
                            .trim(from: 0, to: max(0.04, left))
                            .stroke(color, style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    }
                }
                .padding(Self.lineWidth / 2)
            }
    }
}
