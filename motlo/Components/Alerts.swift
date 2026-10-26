import SwiftData
import SwiftUI

extension View {
    /// Asks before deleting the model `pending` is set to; `onDelete` follows
    /// a delete that went through (a detail screen closes).
    func confirmsDelete<Model: PersistentModel>(_ pending: Binding<Model?>, title: Text, message: Text,
                                                button: Text, onDelete: @escaping () -> Void = {}) -> some View {
        modifier(DeleteConfirmation(pending: pending, title: title, message: message, button: button,
                                    onDelete: onDelete))
    }
}

private struct DeleteConfirmation<Model: PersistentModel>: ViewModifier {
    @Binding var pending: Model?
    let title: Text
    let message: Text
    let button: Text
    let onDelete: () -> Void

    @Environment(\.modelContext) private var context
    @State private var failure: PersistenceFailure?

    func body(content: Content) -> some View {
        content
            .alert(title, isPresented: Binding { pending != nil } set: { if !$0 { pending = nil } },
                   presenting: pending) { model in
                Button(role: .destructive) { delete(model) } label: { button }
                Button("Cancel", role: .cancel) {}
            } message: { _ in
                message
            }
            .persistenceAlert($failure)
    }

    private func delete(_ model: Model) {
        do {
            try context.deleteAndSave(model)
            onDelete()
        } catch {
            failure = PersistenceFailure(error, action: .delete)
        }
    }
}

/// A save or delete that did not go through, as the owner reads it.
struct PersistenceFailure: Identifiable {
    enum Action {
        case save, delete
    }

    let id = UUID()
    let action: Action
    let message: String

    init(_ error: any Error, action: Action = .save) {
        self.action = action
        #if DEBUG
        message = String(describing: error)
        #else
        message = String(localized: "Please try again.")
        #endif
    }
}

extension View {
    /// Says why a save or delete did not go through.
    func persistenceAlert(_ failure: Binding<PersistenceFailure?>) -> some View {
        let isPresented = Binding { failure.wrappedValue != nil } set: { if !$0 { failure.wrappedValue = nil } }
        let title = failure.wrappedValue?.action == .delete ? Text("Couldn't delete") : Text("Couldn't save")
        return alert(title, isPresented: isPresented, presenting: failure.wrappedValue) { _ in
            Button("OK", role: .cancel) {}
        } message: { failure in
            Text(verbatim: failure.message)
        }
    }
}
