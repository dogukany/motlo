//
//  NumberField.swift
//  motlo
//
//  A number typed into a form, kept as the text the owner typed and read from
//  it as they type, so Save can tell straight away whether there is one. Only
//  digits and one decimal separator get in; nothing is grouped, so "48500"
//  never comes back as "48.500" and reads wrong in a language that groups
//  with dots.
//

import SwiftUI

struct NumberField: View {
    let title: LocalizedStringKey
    @Binding var text: String
    var fractionDigits = 0
    var prompt: Text?

    var body: some View {
        TextField(title, text: $text, prompt: prompt)
            .keyboardType(fractionDigits > 0 ? .decimalPad : .numberPad)
            // Cleaned after the change lands, not inside the binding: there, a
            // rejected character leaves the text unchanged, so the field never
            // redraws and keeps showing it (a pasted "ö" or "TL").
            .onChange(of: text) { _, typed in
                let cleaned = NumberText.clean(typed, fractionDigits: fractionDigits)
                if cleaned != typed { text = cleaned }
            }
    }
}
