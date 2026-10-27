import SwiftUI

/// A labelled field in a form: the label on the left, what you type on the
/// right, and its unit or currency after it. Not `LabeledContent`, which is for
/// values you only read — its content does not take taps.
struct FieldRow<Field: View>: View {
    let title: LocalizedStringKey
    var suffix: String?
    @ViewBuilder let field: Field

    var body: some View {
        HStack(spacing: 8) {
            Text(title).layoutPriority(1)
            field
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
            if let suffix {
                Text(suffix).foregroundStyle(.secondary)
            }
        }
    }
}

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
