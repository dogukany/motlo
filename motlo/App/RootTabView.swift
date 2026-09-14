//
//  RootTabView.swift
//  motlo
//
//  Gezinme iskeleti — §8: beş sekme + kalıcı hızlı ekleme çubuğu.
//

import SwiftUI

struct RootTabView: View {
    @State private var selection: MotloTab = .garage

    var body: some View {
        TabView(selection: $selection) {
            Tab("Garaj", systemImage: "car.fill", value: MotloTab.garage) {
                NavigationStack {
                    GarageView()
                }
            }

            Tab("Geçmiş", systemImage: "clock.arrow.circlepath", value: MotloTab.history) {
                NavigationStack {
                    HistoryView()
                }
            }

            Tab("Belgeler", systemImage: "doc.text.fill", value: MotloTab.documents) {
                NavigationStack {
                    DocumentsView()
                }
            }

            Tab("Masraf", systemImage: "chart.pie.fill", value: MotloTab.expenses) {
                NavigationStack {
                    ExpensesView()
                }
            }

            Tab(value: MotloTab.search, role: .search) {
                NavigationStack {
                    SearchView()
                }
            } label: {
                Label("Ara", systemImage: "magnifyingglass")
            }
        }
        .tint(MotloColor.accent)
        .tabViewBottomAccessory {
            QuickAddBar()
        }
    }
}

#Preview {
    RootTabView()
}
