import CloudKit
import CoreData
import Foundation
import MotloKit
import Observation

/// On a new phone the store opens empty and fills in the background. Until the
/// first import finishes a pill says so, so a car on its way isn't added again.
/// Not waited for without sync or an iCloud account, and given up after a while.
@MainActor @Observable
final class CloudImport {
    private(set) var isWaiting: Bool

    /// Long enough for a first import on a slow connection to show its first
    /// vehicle; after it, an empty Garage is taken to be empty.
    private static let patience: Duration = .seconds(30)

    @ObservationIgnored private var observer: (any NSObjectProtocol)?

    init(sync: MotloStore.Sync?) {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--waiting-for-icloud") {
            isWaiting = true
            return
        }
        #endif
        isWaiting = sync == .iCloud && !UserDefaults.standard.bool(forKey: PreferenceKey.cloudImportDone)
        guard isWaiting else { return }

        observer = NotificationCenter.default.addObserver(
            forName: NSPersistentCloudKitContainer.eventChangedNotification, object: nil, queue: .main
        ) { [weak self] note in
            let key = NSPersistentCloudKitContainer.eventNotificationUserInfoKey
            guard let event = note.userInfo?[key] as? NSPersistentCloudKitContainer.Event,
                  event.type == .import, event.endDate != nil, event.succeeded else { return }
            MainActor.assumeIsolated { self?.finish(remembered: true) }
        }
        Task { [weak self] in
            // No account: nothing will come down.
            if (try? await CKContainer(identifier: MotloStore.cloudKitContainer).accountStatus()) != .available {
                self?.finish(remembered: false)
                return
            }
            try? await Task.sleep(for: Self.patience)
            self?.finish(remembered: false)
        }
    }

    /// Remembered only once an import has really finished.
    private func finish(remembered: Bool) {
        if remembered { UserDefaults.standard.set(true, forKey: PreferenceKey.cloudImportDone) }
        isWaiting = false
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
    }
}
