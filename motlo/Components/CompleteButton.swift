import SwiftData
import SwiftUI

/// Completes a reminder where it is shown, with no form. A vehicle the free
/// plan keeps read-only gets motlo Pro instead.
struct CompleteButton<Label: View>: View {
    let reminder: Reminder
    @ViewBuilder let label: Label

    @Environment(\.modelContext) private var context
    @Environment(AppRouter.self) private var router
    @Environment(ProStore.self) private var pro
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @State private var failure: PersistenceFailure?

    var body: some View {
        Button(action: complete) { label }
            // Done, not taken back ("Not Done Yet" has its own).
            .sensoryFeedback(.success, trigger: reminder.completedAt) { _, done in done != nil }
            .persistenceAlert($failure)
    }

    private func complete() {
        if let vehicle = reminder.vehicle, vehicles.isLocked(vehicle, isPro: pro.isPro) {
            router.sheet = .pro
            return
        }
        reminder.complete()
        do {
            try context.saveOrRollback()
        } catch {
            failure = PersistenceFailure(error)
        }
    }
}
