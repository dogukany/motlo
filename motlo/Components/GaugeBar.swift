//
//  GaugeBar.swift
//  motlo
//
//  How much of a period has gone by, as a thin bar: ink while there is time,
//  amber when it is close, red and full once it has passed. Decorative — the
//  row it sits in says the same thing in words.
//

import MotloDomain
import SwiftUI

struct GaugeBar: View {
    /// 0…1.
    let progress: Double
    let status: DueStatus

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color(.systemFill))
                Capsule()
                    .fill(status.color)
                    .frame(width: proxy.size.width * filled)
            }
        }
        .frame(height: 3)
        .accessibilityHidden(true)
    }

    private var filled: Double {
        status == .overdue ? 1 : min(max(progress, 0), 1)
    }
}
