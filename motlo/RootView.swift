//
//  RootView.swift
//  motlo
//
//  Sekme iskeleti. Ekranlar arayüz yönü seçildikten sonra buraya bağlanacak.
//

import SwiftUI

struct RootView: View {
    @State private var selection = Section.garage

    var body: some View {
        TabView(selection: $selection) {
            ForEach(Section.allCases) { section in
                NavigationStack {
                    ContentUnavailableView(section.title, systemImage: section.systemImage)
                        .navigationTitle(section.title)
                }
                .tabItem { Label(section.title, systemImage: section.systemImage) }
                .tag(section)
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

#Preview {
    RootView()
}
