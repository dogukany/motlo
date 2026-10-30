import MotloKit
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

/// A list's or form's section name, small and quiet, as walti's: iOS 26's
/// own headers read as large as the rows under them.
struct SectionTitle: View {
    let title: LocalizedStringKey

    init(_ title: LocalizedStringKey) { self.title = title }

    var body: some View {
        Text(title)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color.inkMuted)
            .textCase(nil)
    }
}

extension View {
    /// Done over the number and phone pads, which have no return key.
    func keyboardDone(isShown: Bool, action: @escaping () -> Void) -> some View {
        toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                if isShown {
                    Spacer()
                    Button("Done", action: action)
                }
            }
        }
    }

    /// Cancel and Save where iOS puts them; Save stays off until the value fits.
    /// With something typed, the sheet doesn't swipe away and Cancel asks
    /// before throwing it out. `save` says whether it wrote: only then does
    /// the sheet close, and Save takes no second tap while it does.
    func entryToolbar(canSave: Bool, hasChanges: Bool, save: @escaping () -> Bool) -> some View {
        modifier(EntryToolbar(canSave: canSave, hasChanges: hasChanges, save: save))
    }

    /// A list or form under an inline title: on the app's grey, its first
    /// section close under the bar and the next ones close together.
    func screenList() -> some View {
        scrollContentBackground(.hidden)
            .background(Color.canvas)
            .listSectionSpacing(.compact)
            .contentMargins(.top, 8, for: .scrollContent)
    }
}

private struct EntryToolbar: ViewModifier {
    let canSave: Bool
    let hasChanges: Bool
    let save: () -> Bool

    @Environment(\.dismiss) private var dismiss
    @State private var asksToDiscard = false
    /// Saved and closing: a second tap would write it twice.
    @State private var saved = false

    func body(content: Content) -> some View {
        content
            .interactiveDismissDisabled(hasChanges && !saved)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) {
                        if hasChanges { asksToDiscard = true } else { dismiss() }
                    }
                    .sensoryFeedback(.warning, trigger: asksToDiscard) { _, asks in asks }
                    // From the bar's own button, iOS's place for it: Notes and Reminders ask the same.
                    .confirmationDialog("Discard your changes?", isPresented: $asksToDiscard,
                                        titleVisibility: .hidden) {
                        Button("Discard Changes", role: .destructive) { dismiss() }
                        Button("Keep Editing", role: .cancel) {}
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard !saved, save() else { return }
                        saved = true
                        Haptics.success()
                        dismiss()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.brand)
                    .disabled(!canSave || saved)
                }
            }
    }
}
