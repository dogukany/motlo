//
//  RootView.swift
//  motlo
//
//  The two tabs. The selected vehicle is shared between them through
//  `selectedVehicleID`; the Expenses tab's vehicle filter through `expensesVehicleID`.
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
