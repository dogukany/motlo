//
//  PaperColumns.swift
//  motlo
//
//  The car's papers at the foot of the Garage's blue header, as equal
//  columns, the way a bank's header sets its actions under the balance.
//  Only the papers the owner has added, nearest end first (papers with no
//  end last), up to four; then, if there is room, one dashed "Add" that
//  offers every kind, and all of them. No fixed slots: a country without
//  inspection or a separate comprehensive policy never sees one asked for.
//  Each a round symbol (orange when its end is close, red when past), its
//  short name and how long it has left. Five columns at most, so nothing
//  scrolls.
//

import SwiftUI

struct PaperColumns: View {
    let vehicle: Vehicle

    private static let columns = 5

    var body: some View {
        let papers = Array(sortedPapers.prefix(Self.columns - 1))
        let addsSlot = papers.count < Self.columns - 1
        let blanks = Self.columns - papers.count - (addsSlot ? 2 : 1)
        HStack(alignment: .top, spacing: 0) {
            ForEach(papers, id: \.id) { document in
                NavigationLink(value: document) { paperSlot(document) }
            }
            if addsSlot {
                Menu {
                    NewDocumentButtons(vehicle: vehicle, includesOthers: true)
                } label: {
                    slot(systemImage: "plus", name: String(localized: "Add"), detail: nil,
                         fill: .clear, dashed: true)
                }
            }
            NavigationLink(value: Route.documents(vehicle)) {
                slot(systemImage: "square.grid.2x2", name: String(localized: "All"), detail: nil,
                     fill: .white.opacity(0.16))
            }
            ForEach(0..<max(blanks, 0), id: \.self) { _ in
                Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
    }

    /// Nearest end first; papers with no end after them, in kind order.
    private var sortedPapers: [Document] {
        (vehicle.documents ?? []).sorted { lhs, rhs in
            switch (lhs.validUntil, rhs.validUntil) {
            case let (left?, right?): left < right
            case (.some, nil): true
            case (nil, .some): false
            case (nil, nil): Self.order(lhs.kind) < Self.order(rhs.kind)
            }
        }
    }

    private static func order(_ kind: DocumentKind) -> Int {
        DocumentKind.allCases.firstIndex(of: kind) ?? 0
    }

    private func paperSlot(_ document: Document) -> some View {
        let days = document.validUntil.map { Due.daysLeft(until: $0, now: .now) }
        let status = days.map(Due.status(daysLeft:)) ?? .upcoming
        let detail = document.validUntil.map { Due.remainingText(daysLeft: days ?? 0, until: $0) }
        return slot(systemImage: document.systemImage, name: Self.shortName(document),
                    detail: detail, fill: pillFill(status))
    }

    private func slot(systemImage: String, name: String, detail: String?, fill: Color,
                      dashed: Bool = false) -> some View {
        VStack(spacing: 5) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .background(fill, in: .circle)
                .overlay {
                    if dashed {
                        Circle().strokeBorder(.white.opacity(0.55), style: StrokeStyle(lineWidth: 1.2, dash: [3, 3]))
                    }
                }
            VStack(spacing: 1) {
                Text(verbatim: name)
                    .font(.caption.weight(.semibold))
                Text(verbatim: detail ?? " ")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.75))
                    .monospacedDigit()
            }
            .lineLimit(1)
            .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    /// The name that fits a column: "Liability", not "Liability Insurance";
    /// the owner's own name for any other policy or paper.
    private static func shortName(_ document: Document) -> String {
        switch (document.kind, document.coverage) {
        case (.insurance, .liability?): String(localized: "Liability")
        case (.insurance, .comprehensive?): String(localized: "Comprehensive")
        case (.inspection, _): String(localized: "Inspection")
        case (.registration, _): String(localized: "Registration")
        case (.insurance, _): document.title?.nonEmpty ?? String(localized: "Insurance")
        case (.other, _): document.title?.nonEmpty ?? String(localized: "Other")
        }
    }

    private func pillFill(_ status: Due.Status) -> Color {
        switch status {
        case .overdue: Color.overdue
        case .soon: Color.attention
        case .upcoming: .white.opacity(0.16)
        }
    }
}
