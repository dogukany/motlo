//
//  PersistenceErrorHandling.swift
//  motlo
//
//  Saving and deleting so that a failure is never silent: on any error every
//  unsaved change is put back and the error is handed to the screen, which
//  stays open and says what went wrong.
//

import SwiftData
import SwiftUI

extension ModelContext {
    /// Deletes a record and saves at once, or puts it back and throws.
    func deleteAndSave(_ model: some PersistentModel) throws {
        delete(model)
        do {
            try save()
        } catch {
            rollback()
            throw error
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
        if let rule = error as? DomainError {
            message = rule.message
        } else {
            #if DEBUG
            message = String(describing: error)
            #else
            message = String(localized: "Please try again.")
            #endif
        }
    }
}

extension DomainError {
    var message: String {
        switch self {
        case .noVehicle: String(localized: "Choose a vehicle for it.")
        case .amountNotPositive: String(localized: "Enter an amount above zero.")
        case .costWithoutCurrency: String(localized: "A cost needs a currency.")
        case .readingMissing: String(localized: "Enter the odometer reading.")
        case .readingNotPositive: String(localized: "Odometer readings must be above zero.")
        case .otherVehicle: String(localized: "It's linked to a record of another vehicle.")
        case .attachmentOwner: String(localized: "A file must belong to one record or document.")
        case .tripEndsBeforeStart: String(localized: "A trip can't end before it starts.")
        case .tripReadingsBackwards: String(localized: "The odometer at the end can't be lower than at the start.")
        case .tripAlreadyUnderWay: String(localized: "This vehicle already has a trip under way. End it first.")
        case .secondRegistration: String(localized: "This vehicle already has a registration.")
        case .reminderNotDue: String(localized: "Set a due date or an odometer reading.")
        case .intervalNotPositive: String(localized: "Repeat intervals must be above zero.")
        }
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
