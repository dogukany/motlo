//
//  CloseButton.swift
//  motlo
//
//  The small round "xmark" that closes motlo Pro, as walti closes its own:
//  a muted cross on a white circle with a hairline edge, top left where the
//  HIG puts a sheet's Close.
//

import SwiftUI

struct CloseButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Color.inkMuted)
                .frame(width: 30, height: 30)
                .background(Color.surface, in: .circle)
                .overlay(Circle().strokeBorder(Color.hairline, lineWidth: 0.5))
                // Easier to hit than it looks.
                .padding(8)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Close"))
    }
}
