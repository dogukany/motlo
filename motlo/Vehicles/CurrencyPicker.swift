//
//  CurrencyPicker.swift
//  motlo
//
//  Every currency, the region's own first, searchable by name or code.
//

import MotloData
import MotloDomain
import SwiftUI

struct CurrencyPicker: View {
    @Binding var code: String
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    private static let all: [String] = {
        let local = Vehicle.localCurrencyCode
        let others = Locale.commonISOCurrencyCodes
            .filter { $0 != local }
            .sorted { Money.name($0).localizedStandardCompare(Money.name($1)) == .orderedAscending }
        return [local] + others
    }()

    var body: some View {
        List(filtered, id: \.self) { candidate in
            Button {
                code = candidate
                dismiss()
            } label: {
                HStack {
                    Text(Money.name(candidate)).foregroundStyle(.primary)
                    Spacer()
                    if candidate == code {
                        Image(systemName: "checkmark").foregroundStyle(.tint)
                    }
                }
            }
        }
        .searchable(text: $search, prompt: Text("Search currencies"))
        .navigationTitle("Currency")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var filtered: [String] {
        guard let query = search.nonEmpty else { return Self.all }
        return Self.all.filter { Money.name($0).localizedCaseInsensitiveContains(query) }
    }
}
