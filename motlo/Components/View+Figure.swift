//
//  View+Figure.swift
//  motlo
//
//  Numbers that line up in a column and roll as they change.
//

import SwiftUI

extension View {
    /// A figure that should line up and not jump as it changes.
    func figure() -> some View {
        monospacedDigit().contentTransition(.numericText())
    }
}
