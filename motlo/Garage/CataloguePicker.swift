//
//  CataloguePicker.swift
//  motlo
//
//  One searchable list, used for both the make and the model. Whatever is typed
//  into the search field can always be kept as it is, so a car motlo has never
//  heard of is still one tap away from being entered correctly.
//

import SwiftUI

struct CataloguePicker: View {
    let title: LocalizedStringKey
    let searchPrompt: LocalizedStringKey
    let options: [String]
    @Binding var selection: String

    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    var body: some View {
        List {
            ForEach(matches, id: \.self) { option in
                row(option)
            }
            keepTypedRow
        }
        .overlay {
            if matches.isEmpty, search.isEmpty {
                ContentUnavailableView("Nothing to choose from", systemImage: "magnifyingglass",
                                       description: Text("Type the name and motlo will keep it."))
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, prompt: Text(searchPrompt))
        .autocorrectionDisabled()
    }

    private var matches: [String] {
        guard !search.isEmpty else { return options }
        return options.filter { $0.localizedCaseInsensitiveContains(search) }
    }

    private func row(_ option: String) -> some View {
        Button {
            selection = option
            dismiss()
        } label: {
            HStack {
                Text(option)
                Spacer()
                if selection == option {
                    Image(systemName: "checkmark")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tint)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    /// Whatever the owner typed into the search field, kept as it is.
    @ViewBuilder
    private var keepTypedRow: some View {
        let entered = search.trimmed
        if !entered.isEmpty, !options.contains(where: { $0.caseInsensitiveCompare(entered) == .orderedSame }) {
            Button {
                selection = entered
                dismiss()
            } label: {
                Label {
                    Text("Use “\(entered)”")
                } icon: {
                    Image(systemName: "plus")
                }
                .foregroundStyle(.tint)
            }
        }
    }
}
