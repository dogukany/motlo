//
//  HistoryView.swift
//  motlo
//
//  Geçmiş sekmesi — tüm araçların zaman çizelgesi. Faz 1: SRV-01…02.
//

import SwiftUI

struct HistoryView: View {
    var body: some View {
        VStack {
            Spacer()
            EmptyStateView(
                systemImage: "clock.arrow.circlepath",
                title: "Henüz geçmiş yok",
                message: "Bir servis kaydı ekleyince zaman çizelgesi burada oluşur."
            )
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .background(MotloColor.paper)
        .navigationTitle("Geçmiş")
    }
}

#Preview {
    NavigationStack {
        HistoryView()
    }
}
