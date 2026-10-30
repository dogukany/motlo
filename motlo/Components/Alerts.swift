import SwiftData
import SwiftUI

/// Every delete asks first, set off by setting the binding, and says what goes
/// with it. The wording is here once for each kind of thing, so a vehicle
/// deleted from Settings asks the same as one deleted from its form. `onDelete`
/// follows a delete that went through (a detail screen closes).
extension View {
    func confirmsDelete(_ vehicle: Binding<Vehicle?>, onDelete: @escaping () -> Void = {}) -> some View {
        confirmsDelete(vehicle, title: Text("Delete this vehicle?"),
                       message: Text("Everything written down for it is deleted too."),
                       button: Text("Delete Vehicle"), onDelete: onDelete)
    }

    func confirmsDelete(_ record: Binding<VehicleRecord?>, onDelete: @escaping () -> Void = {}) -> some View {
        confirmsDelete(record, title: Text("Delete this record?"), message: Text("Its files go with it."),
                       button: Text("Delete Record"), onDelete: onDelete)
    }

    func confirmsDelete(_ document: Binding<Document?>, onDelete: @escaping () -> Void = {}) -> some View {
        let isPolicy = document.wrappedValue?.kind == .insurance
        return confirmsDelete(document, title: isPolicy ? Text("Delete this policy?") : Text("Delete this document?"),
                              message: Text("Its files go with it."),
                              button: isPolicy ? Text("Delete Policy") : Text("Delete Document"), onDelete: onDelete)
    }

    func confirmsDelete(_ reminder: Binding<Reminder?>, onDelete: @escaping () -> Void = {}) -> some View {
        confirmsDelete(reminder, title: Text("Delete this reminder?"), message: Text("You won't be reminded of it again."),
                       button: Text("Delete Reminder"), onDelete: onDelete)
    }

    func confirmsDelete(_ trip: Binding<Trip?>, onDelete: @escaping () -> Void = {}) -> some View {
        confirmsDelete(trip, title: Text("Delete this trip?"),
                       message: Text("Its route goes; its expenses stay in the records."),
                       button: Text("Delete Trip"), onDelete: onDelete)
    }

    func confirmsDelete(_ file: Binding<Attachment?>, onDelete: @escaping () -> Void = {}) -> some View {
        confirmsDelete(file, title: Text("Delete this file?"), message: Text("It can't be brought back."),
                       button: Text("Delete File"), onDelete: onDelete)
    }

    private func confirmsDelete<Model: PersistentModel>(_ pending: Binding<Model?>, title: Text, message: Text,
                                                        button: Text, onDelete: @escaping () -> Void) -> some View {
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

struct PersistenceFailure: Identifiable {
    enum Action {
        case save, delete
    }

    let id = UUID()
    let action: Action
    let message: String

    init(_ error: any Error, action: Action = .save) {
        self.action = action
        message = Self.showsErrors ? String(describing: error) : String(localized: "Please try again.")
    }

    /// A debug build says what went wrong.
    #if DEBUG
    private static let showsErrors = true
    #else
    private static let showsErrors = false
    #endif
}

extension View {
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
