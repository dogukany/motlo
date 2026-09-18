//
//  RootView.swift
//  motlo
//
//  Tab skeleton; screens plug in here.
//

import SwiftUI

struct RootView: View {
    @State private var selection = Section.garage

    var body: some View {
        TabView(selection: $selection) {
            ForEach(Section.allCases) { section in
                content(for: section)
                    .tabItem { Label(section.title, systemImage: section.systemImage) }
                    .tag(section)
            }
        }
    }

    @ViewBuilder
    private func content(for section: Section) -> some View {
        switch section {
        case .garage:
            GarageView()
        case .history:
            HistoryView()
        case .expenses:
            ExpensesView()
        case .documents:
            NavigationStack {
                ContentUnavailableView(section.title, systemImage: section.systemImage)
                    .navigationTitle(section.title)
            }
        }
    }
}

private enum Section: CaseIterable, Identifiable {
    case garage, history, documents, expenses

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .garage: "Garage"
        case .history: "History"
        case .documents: "Documents"
        case .expenses: "Expenses"
        }
    }

    var systemImage: String {
        switch self {
        case .garage: "car.fill"
        case .history: "clock.arrow.circlepath"
        case .documents: "doc.text.fill"
        case .expenses: "chart.pie.fill"
        }
    }
}
