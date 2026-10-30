import UIKit

/// For what happens as a screen goes away (a save, a delete): a view's
/// `sensoryFeedback` could leave with it before it plays. What changes on
/// screen uses `sensoryFeedback` where it changes.
@MainActor
enum Haptics {
    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func delete() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }
}
