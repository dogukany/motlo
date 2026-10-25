//
//  PaperDisc.swift
//  motlo
//
//  A paper as a disc on the blue: its symbol on a faint ground, in a ring.
//  The ring fills with what is left of the paper's period, emptying from the
//  top as the end comes; a bare track when there is no period, dashed for
//  something to add. The Garage's papers and the onboarding draw the same one.
//

import SwiftUI

struct PaperDisc: View {
    /// What the ring shows.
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
