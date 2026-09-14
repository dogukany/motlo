//
//  DocumentsView.swift
//  motlo
//
//  Belgeler sekmesi — tür ve araç filtreli. Faz 1: BLG-01…04.
//

import SwiftUI

struct DocumentsView: View {
    var body: some View {
        VStack {
            Spacer()
            EmptyStateView(
                systemImage: "doc.text.viewfinder",
                title: "Henüz belge yok",
                message: "Poliçeni tara, bitiş tarihini senin için takip edelim."
            )
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .background(MotloColor.paper)
        .navigationTitle("Belgeler")
    }
}

#Preview {
    NavigationStack {
        DocumentsView()
    }
}
