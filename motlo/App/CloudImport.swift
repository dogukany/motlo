import CloudKit
import CoreData
import Foundation
import MotloKit
import Observation

/// On a new phone the store opens empty and fills in the background. Until the
/// first import finishes a pill says so, so a car on its way isn't added again.
/// Not waited for without sync or an iCloud account, nor when no import starts.
@MainActor @Observable
final class CloudImport {
    private(set) var isWaiting: Bool

    /// How long an import may take to start (offline, it never does). Once it
    /// has, it is waited for to its end, however long a large library takes:
    /// iCloud says when an import starts and ends, never how much has come.
    private static let patience: Duration = .seconds(30)

    @ObservationIgnored private var observer: (any NSObjectProtocol)?
    @ObservationIgnored private var importStarted = false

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
                  event.type == .import else { return }
            let ended = event.endDate != nil
            let succeeded = event.succeeded
            MainActor.assumeIsolated {
                if ended {
                    // A failed import is tried again at the next launch.
                    self?.finish(remembered: succeeded)
                } else {
                    self?.importStarted = true
                }
            }
        }
        Task { [weak self] in
            // No account: nothing will come down.
            if (try? await CKContainer(identifier: MotloStore.cloudKitContainer).accountStatus()) != .available {
                self?.finish(remembered: false)
                return
            }
            try? await Task.sleep(for: Self.patience)
            if self?.importStarted == false { self?.finish(remembered: false) }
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
