//
//  SearchView.swift
//  motlo
//
//  Ara sekmesi — araçlar, servis kayıtları ve belgelerin içinde arar. Faz 3.
//

import SwiftUI

struct SearchView: View {
    @State private var query = ""

    var body: some View {
        VStack {
            Spacer()
            if query.isEmpty {
                EmptyStateView(
                    systemImage: "magnifyingglass",
                    title: "Aramak için yaz",
                    message: "Plaka, servis notu ya da belge içinde ara."
                )
            } else {
                EmptyStateView(
                    systemImage: "magnifyingglass",
                    title: "Sonuç yok",
                    message: "“\(query)” için bir şey bulamadık."
                )
            }
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .background(MotloColor.paper)
        .navigationTitle("Ara")
        .searchable(text: $query, prompt: "Plaka, belge, not…")
    }
}

#Preview {
    NavigationStack {
        SearchView()
    }
}
