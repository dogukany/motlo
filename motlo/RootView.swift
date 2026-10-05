//
//  RootView.swift
//  motlo
//
//  The two tabs: the Garage for the selected vehicle, Expenses for everything.
//

import SwiftUI

enum RootTab: String {
    case garage, expenses
}

struct RootView: View {
    @AppStorage("selectedTab") private var tab = RootTab.garage

    var body: some View {
        TabView(selection: $tab) {
            GarageView()
                .tabItem { Label("Garage", systemImage: "car.fill") }
                .tag(RootTab.garage)
            ExpensesView()
                .tabItem { Label("Expenses", systemImage: "list.bullet.rectangle") }
                .tag(RootTab.expenses)
        }
    }
}
