//
//  EmptyStateView.swift
//  motlo
//
//  Boş ekran öğretir — §8: kullanıcıya ne yapması gerektiğini söyler, eksiği suçlamaz.
//

import SwiftUI

struct EmptyStateView: View {
    let systemImage: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 34))
                .foregroundStyle(MotloColor.ink3)
            Text(title)
                .font(.headline)
                .foregroundStyle(MotloColor.ink)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(MotloColor.ink2)
                .multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: 320)
    }
}

#Preview {
    EmptyStateView(
        systemImage: "doc.text.viewfinder",
        title: "Henüz belge yok",
        message: "Poliçeni tara, bitiş tarihini senin için takip edelim."
    )
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(MotloColor.paper)
}
