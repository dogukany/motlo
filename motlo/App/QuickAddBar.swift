//
//  QuickAddBar.swift
//  motlo
//
//  Sekme çubuğunun üstünde kalıcı hızlı ekleme çubuğu — §8: "Hızlı ekle hep elinin altında."
//  Eylemler Faz 1'de bağlanacak (GAR-02, SRV-03, BLG-01); şimdilik iskelet.
//

import SwiftUI

struct QuickAddBar: View {
    private let actions: [(title: String, systemImage: String)] = [
        ("Ekle", "plus"),
        ("Tara", "doc.text.viewfinder"),
        ("Servis", "wrench.and.screwdriver"),
        ("Yakıt", "fuelpump"),
        ("Km", "gauge.with.dots.needle.33percent"),
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(actions, id: \.title) { action in
                Button {
                    // Faz 1'de bağlanacak.
                } label: {
                    Label(action.title, systemImage: action.systemImage)
                        .labelStyle(.titleOnly)
                        .font(.footnote.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .tint(MotloColor.accent)
                if action.title != actions.last?.title {
                    Divider().frame(height: 16)
                }
            }
        }
        .padding(.vertical, 2)
    }
}

#Preview {
    QuickAddBar()
        .padding()
        .background(MotloColor.surface)
}
