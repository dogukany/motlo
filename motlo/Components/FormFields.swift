import SwiftUI

struct NumberField: View {
    let title: LocalizedStringKey
    @Binding var text: String
    var fractionDigits = 0
    /// A reading's 7 digits (`OdometerEditor.maxDigits`), so every form takes the same readings.
    var maxDigits = NumberText.maxWholeDigits
    var prompt: Text?

    var body: some View {
        TextField(title, text: $text, prompt: prompt)
            .keyboardType(fractionDigits > 0 ? .decimalPad : .numberPad)
            // Cleaned after the change lands, not inside the binding: there, a
            // rejected character leaves the text unchanged, so the field never
            // redraws and keeps showing it (a pasted "ö" or "TL").
            .onChange(of: text) { _, typed in
                let cleaned = NumberText.clean(typed, fractionDigits: fractionDigits, maxWholeDigits: maxDigits)
                if cleaned != typed { text = cleaned }
            }
    }
}
