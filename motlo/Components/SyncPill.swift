//
//  SyncPill.swift
//  motlo
//
//  A small capsule above the tab bar while the owner's data
//  is first coming down from iCloud on a new device: a spinner and what is
//  happening, on a white capsule that reads on the grey canvas and on the
//  Garage's blue alike. It stops nothing; the screen under it
//  fills as the data arrives, the way Photos and Mail say they are syncing.
//

import SwiftUI

struct SyncPill: View {
    var body: some View {
        HStack(spacing: 6) {
            ProgressView().controlSize(.mini)
            Text("Syncing from iCloud")
                .font(.caption.weight(.semibold))
        }
        .foregroundStyle(Color.inkMuted)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.surface, in: .capsule)
        .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
        .accessibilityElement(children: .combine)
    }
}
