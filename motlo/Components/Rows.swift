//
//  Rows.swift
//  motlo
//
//  A card's rows, with a hairline between them.
//

import SwiftUI

/// Rows with a hairline between them, starting where the text does.
struct Rows<Element: Identifiable, Row: View>: View {
    let elements: [Element]
    @ViewBuilder let row: (Element) -> Row

    init(_ elements: [Element], @ViewBuilder row: @escaping (Element) -> Row) {
        self.elements = elements
        self.row = row
    }

    var body: some View {
        ForEach(Array(elements.enumerated()), id: \.element.id) { index, element in
            if index > 0 {
                Rectangle().fill(Color.hairline).frame(height: 0.5).padding(.leading, 64)
            }
            row(element)
        }
    }
}
