//
//  ExpensesView.swift
//  motlo
//
//  Masraf sekmesi — raporlar. Faz 2: MSF-02…05.
//

import SwiftUI

struct ExpensesView: View {
    var body: some View {
        VStack {
            Spacer()
            EmptyStateView(
                systemImage: "chart.pie",
                title: "Henüz masraf yok",
                message: "Yakıt, bakım ve sigorta masraflarını buradan izle."
            )
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .background(MotloColor.paper)
        .navigationTitle("Masraf")
    }
}

#Preview {
    NavigationStack {
        ExpensesView()
    }
}
