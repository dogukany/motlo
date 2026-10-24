//
//  PlacePicker.swift
//  motlo
//
//  Choosing where a trip starts or goes: Apple Maps' own search as you type,
//  anywhere in the world, with no location permission and nothing kept by
//  motlo but the chosen name and its coordinates. What was typed can be kept
//  as it is, without a place on the map.
//

import MapKit
import SwiftUI

/// A trip's end: its name, and where it is when it was found on the map.
struct Place: Equatable {
    var name: String
    var coordinate: CLLocationCoordinate2D?

    static func == (lhs: Place, rhs: Place) -> Bool {
        lhs.name == rhs.name
            && lhs.coordinate?.latitude == rhs.coordinate?.latitude
            && lhs.coordinate?.longitude == rhs.coordinate?.longitude
    }
}

struct PlacePicker: View {
    let title: LocalizedStringKey
    let place: Place
    let onPick: (Place) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var completer = PlaceCompleter()
    @State private var query: String
    @State private var resolving: MKLocalSearchCompletion?
    @FocusState private var focused: Bool

    init(title: LocalizedStringKey, place: Place, onPick: @escaping (Place) -> Void) {
        self.title = title
        self.place = place
        self.onPick = onPick
        _query = State(initialValue: place.name)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Search for a place", text: $query)
                        .focused($focused)
                        .submitLabel(.done)
                        .autocorrectionDisabled()
                        .onSubmit(keepTyped)
                }
                if let typed = query.nonEmpty {
                    Section {
                        Button(action: keepTyped) {
                            Label {
                                Text("Use “\(typed)”").foregroundStyle(Color.ink)
                            } icon: {
                                Image(systemName: "text.cursor")
                            }
                        }
                    } footer: {
                        Text("Kept as written, without a place on the map.")
                    }
                }
                if !completer.results.isEmpty {
                    Section {
                        ForEach(completer.results, id: \.self) { result in
                            Button { pick(result) } label: { row(result) }
                                .disabled(resolving != nil)
                        }
                    }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }
                }
            }
            .onChange(of: query, initial: true) { completer.search(query) }
            .onAppear { focused = true }
        }
    }

    private func row(_ result: MKLocalSearchCompletion) -> some View {
        HStack(spacing: 12) {
            RowIcon(systemName: "mappin.and.ellipse")
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: result.title)
                    .font(.subheadline.weight(.semibold))
                if !result.subtitle.isEmpty {
                    Text(verbatim: result.subtitle)
                        .font(.footnote)
                        .foregroundStyle(Color.inkMuted)
                }
            }
            .lineLimit(1)
            Spacer(minLength: 0)
            if resolving == result { ProgressView() }
        }
        .foregroundStyle(Color.ink)
        .contentShape(.rect)
    }

    private func keepTyped() {
        guard let typed = query.nonEmpty else { return }
        onPick(Place(name: typed, coordinate: typed == place.name ? place.coordinate : nil))
        dismiss()
    }

    /// Finds where the suggestion is; if that fails, keeps its name alone.
    private func pick(_ result: MKLocalSearchCompletion) {
        resolving = result
        Task {
            onPick(await PlaceCompleter.place(for: result))
            dismiss()
        }
    }
}

/// Apple Maps' suggestions for what is typed: places and addresses.
@MainActor @Observable
final class PlaceCompleter: NSObject {
    private(set) var results: [MKLocalSearchCompletion] = []
    @ObservationIgnored private let completer = MKLocalSearchCompleter()

    override init() {
        super.init()
        completer.delegate = self
        completer.resultTypes = [.address, .pointOfInterest]
    }

    func search(_ text: String) {
        if text.trimmed.isEmpty {
            completer.cancel()
            results = []
        } else {
            completer.queryFragment = text
        }
    }

    /// The place a suggestion stands for: its short name ("İstanbul", not
    /// "İstanbul, İstanbul, Türkiye") and where it is.
    static func place(for completion: MKLocalSearchCompletion) async -> Place {
        let search = MKLocalSearch(request: MKLocalSearch.Request(completion: completion))
        let item = try? await search.start().mapItems.first
        let name = item?.name?.nonEmpty ?? completion.title.components(separatedBy: ",").first?.nonEmpty
        return Place(name: name ?? completion.title, coordinate: item?.placemark.coordinate)
    }
}

extension PlaceCompleter: @preconcurrency MKLocalSearchCompleterDelegate {
    func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        results = completer.results
    }

    func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        results = []
    }
}
