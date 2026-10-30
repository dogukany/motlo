import MotloKit
import SwiftUI

struct CurrencyPicker: View {
    @AppStorage(PreferenceKey.currency) private var code = Money.localCurrency
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    private static let all: [String] = {
        let local = Money.localCurrency
        let others = Locale.commonISOCurrencyCodes
            .filter { $0 != local }
            .sorted { Money.name($0).localizedStandardCompare(Money.name($1)) == .orderedAscending }
        return [local] + others
    }()

    var body: some View {
        List(filtered, id: \.self) { candidate in
            Button {
                code = candidate
                Haptics.success()
                dismiss()
            } label: {
                HStack {
                    // A colour, not `.primary`, which resolves to the tint inside a button.
                    Text(Money.name(candidate)).foregroundStyle(Color.ink)
                    Spacer()
                    if candidate == code {
                        Image(systemName: "checkmark").foregroundStyle(.tint)
                    }
                }
            }
        }
        .screenList()
        .searchable(text: $search, prompt: Text("Search currencies"))
        .navigationTitle("Currency")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var filtered: [String] {
        guard let query = search.nonEmpty else { return Self.all }
        return Self.all.filter { Money.name($0).localizedCaseInsensitiveContains(query) }
    }
}
