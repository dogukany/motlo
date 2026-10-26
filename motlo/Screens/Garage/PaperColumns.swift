import SwiftUI

/// The car's papers under the Garage header, soonest end first: each ring is
/// what is left of its period. While there is room, the kinds the add menu
/// offers that the car doesn't have yet fill the row as dashed rings, so it is
/// never half empty. They aren't fixed slots: each goes once it is added.
struct PaperColumns: View {
    let vehicle: Vehicle

    @Environment(AppRouter.self) private var router

    private static let columns = 5

    private enum Slot: Identifiable {
        case paper(Document)
        case suggestion(DocumentKind)
        case add
        case all(count: Int)

        var id: String {
            switch self {
            case let .paper(document): document.id.uuidString
            case let .suggestion(kind): kind.rawValue
            case .add: "add"
            case .all: "all"
            }
        }
    }

    var body: some View {
        let papers = vehicle.documentsByEnd
        Group {
            if papers.isEmpty {
                emptyLine
            } else {
                row(papers)
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
    }

    /// Up to four papers, then what to add while there is room, and "All" last.
    /// Anything else is added from the + menu or from All.
    private func slots(_ papers: [Document]) -> [Slot] {
        let shown = papers.prefix(Self.columns - 1).map(Slot.paper)
        let missing = [DocumentKind.insurance, .inspection, .registration].filter { kind in
            !papers.contains { $0.kind == kind }
        }
        let room = Self.columns - shown.count - 1
        return shown + (missing.map(Slot.suggestion) + [.add]).prefix(room) + [.all(count: papers.count)]
    }

    private func row(_ papers: [Document]) -> some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(slots(papers)) { slot in
                switch slot {
                case let .paper(document):
                    NavigationLink(value: document) { paperSlot(document) }
                        .contextMenu {
                            if document.canRenew {
                                Button("Renew", systemImage: "arrow.triangle.2.circlepath") {
                                    router.sheet = .renewing(document)
                                }
                            }
                        }
                case let .suggestion(kind):
                    Button { router.sheet = .document(vehicle, kind) } label: {
                        column(PaperDisc(systemImage: kind.systemImage, ring: .dashed, badge: .add),
                               name: String(localized: kind.title), detail: String(localized: "Add"))
                    }
                case .add:
                    addMenu {
                        column(PaperDisc(systemImage: "plus", ring: .dashed),
                               name: String(localized: "Add"),
                               detail: String(localized: "New paper", comment: "Under a ring; keep it short"))
                    }
                case let .all(count):
                    NavigationLink(value: Route.documents(vehicle)) {
                        column(PaperDisc(systemImage: "square.grid.2x2", ring: .track),
                               name: String(localized: "All"),
                               detail: String(localized: "\(count) papers", comment: "Under a ring; keep it short"))
                    }
                }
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
            return column(PaperDisc(systemImage: document.kind.systemImage, ring: .track),
                          name: Self.shortName(document),
                          detail: String(localized: "No end", comment: "Under a ring; keep it short"))
        }
        let days = Due.daysLeft(until: end, now: .now)
        let status = Due.status(daysLeft: days)
        let badge: PaperDisc.Badge? = switch status {
        case .overdue: .overdue
        case .soon: .soon
        case .upcoming: nil
        }
        return column(PaperDisc(systemImage: document.kind.systemImage,
                                ring: .left(Self.leftOfPeriod(document, end: end)), badge: badge),
                      name: Self.shortName(document), detail: Due.remainingText(daysLeft: days, until: end),
                      isUrgent: status != .upcoming)
    }

    /// 0 to 1; a period with no start is taken as a year.
    private static func leftOfPeriod(_ document: Document, end: Date) -> Double {
        let start = document.validFrom ?? Calendar.current.date(byAdding: .year, value: -1, to: end) ?? end
        let total = end.timeIntervalSince(start)
        guard total > 0 else { return 0 }
        return min(1, max(0, end.timeIntervalSinceNow / total))
    }

    /// Urgent, the second line is white and bold: orange or red text would vanish on the blue.
    private func column(_ disc: PaperDisc, name: String, detail: String, isUrgent: Bool = false) -> some View {
        VStack(spacing: 6) {
            disc
            // One line, as under the tab bar's icons: a long name shrinks a
            // little, then is cut short with "…", never broken mid-word, and
            // is read in full on its own screen and by VoiceOver.
            VStack(spacing: 1) {
                Text(verbatim: name)
                    .font(.caption.weight(.semibold))
                Text(verbatim: detail)
                    .font(.caption2.weight(isUrgent ? .semibold : .regular))
                    .foregroundStyle(.white.opacity(isUrgent ? 1 : 0.75))
                    .monospacedDigit()
            }
            .lineLimit(1)
            .minimumScaleFactor(0.9)
            .allowsTightening(true)
        }
        .padding(.horizontal, 2)
        // Zero minimum: every column gets the same width, whatever its text.
        .frame(minWidth: 0, maxWidth: .infinity)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private static func shortName(_ document: Document) -> String {
        if let title = document.title?.nonEmpty { return title }
        // "Other Document" is too long for a column.
        return document.kind == .other ? String(localized: "Other", comment: "Under a ring; keep it short")
            : String(localized: document.kind.title)
    }
}

private struct PaperDisc: View {
    enum Ring {
        /// No period to show.
        case track
        /// Something to add.
        case dashed
        /// What is left of a period, 0 to 1; empty once it has passed.
        case left(Double)
    }

    /// One badge language at the disc's corner: a plus to add, bottom right;
    /// a status, top right, as on an app icon.
    enum Badge {
        case add, soon, overdue

        var symbol: String {
            switch self {
            case .add: "plus"
            case .soon: "clock"
            case .overdue: "exclamationmark"
            }
        }
    }

    let systemImage: String
    let ring: Ring
    var badge: Badge?

    private static let size: CGFloat = 46
    private static let lineWidth: CGFloat = 2.5
    private static let badgeSize: CGFloat = 18

    var body: some View {
        Image(systemName: systemImage)
            .font(.body.weight(.semibold))
            .frame(width: Self.size, height: Self.size)
            .background(.white.opacity(ringIsDashed ? 0.06 : 0.12), in: .circle)
            .overlay {
                ZStack {
                    switch ring {
                    case .dashed:
                        Circle().stroke(.white.opacity(0.6),
                                        style: StrokeStyle(lineWidth: Self.lineWidth / 1.6, dash: [3, 3.5]))
                    case .track:
                        Circle().stroke(.white.opacity(0.22), lineWidth: Self.lineWidth)
                    case let .left(left):
                        Circle().stroke(.white.opacity(0.22), lineWidth: Self.lineWidth)
                        if left > 0 {
                            Circle()
                                .trim(from: 0, to: max(0.04, left))
                                .stroke(.white, style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                        }
                    }
                }
                .padding(Self.lineWidth / 2)
            }
            .overlay(alignment: badge == .add ? .bottomTrailing : .topTrailing) {
                if let badge { badgeView(badge) }
            }
    }

    /// Orange and red have the brand blue's own lightness and vanish on it, so
    /// a status sits in a dot ringed in white, never as coloured text or ring.
    private func badgeView(_ badge: Badge) -> some View {
        let fill: Color = switch badge {
        case .add: .white
        case .soon: .attention
        case .overdue: .overdue
        }
        return Image(systemName: badge.symbol)
            .font(.system(size: 9, weight: .heavy))
            .foregroundStyle(badge == .add ? Color.brand : .white)
            .frame(width: Self.badgeSize, height: Self.badgeSize)
            .background(fill, in: .circle)
            .overlay {
                if badge != .add { Circle().strokeBorder(.white, lineWidth: 1.5) }
            }
            // The blue doesn't change with the appearance, so neither does the
            // dot: always the vivid variant, not the deeper one made for white.
            .environment(\.colorScheme, .dark)
            .offset(x: 2, y: badge == .add ? 2 : -2)
    }

    private var ringIsDashed: Bool {
        if case .dashed = ring { true } else { false }
    }
}
