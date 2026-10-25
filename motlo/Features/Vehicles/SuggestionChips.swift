//
//  SuggestionChips.swift
//  motlo
//
//  Makes and models to pick under the vehicle form's fields.
//

import SwiftUI

/// Names to take instead of typing the rest, in one row that scrolls. Ignoring
/// them keeps what was typed.
struct SuggestionChips: View {
    let options: [String]
    let pick: (String) -> Void

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(options, id: \.self) { option in
                    Chip(title: Text(verbatim: option)) { pick(option) }
                }
            }
            .padding(.horizontal, 16)
        }
        .scrollIndicators(.hidden)
        // Edge to edge, past the form's margins.
        .padding(.horizontal, -16)
        .transition(.opacity)
    }
}
