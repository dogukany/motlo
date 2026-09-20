//
//  MakePicker.swift
//  motlo
//
//  Choosing the make from a list instead of typing it, so "Mercedes-Benz",
//  "mercedes" and "Merecdes" don't end up as three different cars. The list is
//  what is actually on the road in Turkey; anything missing is typed by hand.
//

import SwiftUI

enum VehicleMakes {
    /// Alphabetical, in the spelling the manufacturer uses.
    static let all = [
        "Alfa Romeo", "Audi", "BMW", "BYD", "Chery", "Chevrolet", "Citroën", "Cupra", "Dacia",
        "DS", "Fiat", "Ford", "Honda", "Hyundai", "Isuzu", "Iveco", "Jaguar", "Jeep", "Kia",
        "Land Rover", "Lexus", "Mazda", "Mercedes-Benz", "MG", "Mini", "Mitsubishi", "Nissan",
        "Opel", "Peugeot", "Porsche", "Renault", "Seat", "Škoda", "Smart", "SsangYong", "Subaru",
        "Suzuki", "Tesla", "Togg", "Toyota", "Volkswagen", "Volvo",
    ]

    /// The ones most cars on Turkish roads carry, kept at the top of the list.
    static let common = ["Renault", "Fiat", "Volkswagen", "Ford", "Toyota", "Hyundai", "Opel", "Peugeot"]
}

struct MakePicker: View {
    @Binding var selection: String

    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var typed = ""
    @FocusState private var typing: Bool

    var body: some View {
        List {
            if search.isEmpty {
                Section {
                    ForEach(VehicleMakes.common, id: \.self) { make in
                        row(make)
                    }
                } header: {
                    Text("Common")
                }
            }

            Section {
                ForEach(matches, id: \.self) { make in
                    row(make)
                }
                if matches.isEmpty || !search.isEmpty {
                    otherRow
                }
            } header: {
                if search.isEmpty {
                    Text("All makes")
                }
            }
        }
        .navigationTitle("Make")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, prompt: Text("Search makes"))
        .autocorrectionDisabled()
    }

    private var matches: [String] {
        guard !search.isEmpty else { return VehicleMakes.all }
        return VehicleMakes.all.filter { $0.localizedCaseInsensitiveContains(search) }
    }

    private func row(_ make: String) -> some View {
        Button {
            selection = make
            dismiss()
        } label: {
            HStack {
                Text(make)
                Spacer()
                if selection == make {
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
    private var otherRow: some View {
        let entered = search.trimmed
        if !entered.isEmpty, !VehicleMakes.all.contains(where: { $0.caseInsensitiveCompare(entered) == .orderedSame }) {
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
