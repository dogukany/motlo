//
//  CloudImport.swift
//  motlo
//
//  Whether motlo is still bringing the owner's data down from iCloud for the
//  first time on this device. Installed afresh on a new phone, the store opens
//  empty and fills in the background, in seconds or minutes; until the first
//  import has finished, a pill above the tab bar says the data is on its way
//  (`SyncPill`), so a car about to arrive is not added again.
//  Not waited for when the store does not sync or there is no iCloud account,
//  and given up after a while, so someone new to motlo is never kept waiting.
//  Once an import has finished it is not waited for again on this device.
//  A debug build launched with `--waiting-for-icloud` shows the wait.
//

import CloudKit
import CoreData
import Foundation
import Observation

@MainActor @Observable
final class CloudImport {
    /// True while the first import may still bring vehicles down.
    private(set) var isWaiting: Bool

    private static let doneKey = "cloudImportDone"
    /// Long enough for a first import on a slow connection to show its first
    /// vehicle; after it, an empty Garage is taken to be empty.
    private static let patience: Duration = .seconds(30)

    @ObservationIgnored private var observer: (any NSObjectProtocol)?

    init(sync: MotloStore.Sync) {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--waiting-for-icloud") {
            isWaiting = true
            return
        }
        #endif
        isWaiting = sync == .iCloud && !UserDefaults.standard.bool(forKey: Self.doneKey)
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

    /// Stops waiting; remembered once an import has really finished.
    private func finish(remembered: Bool) {
        if remembered { UserDefaults.standard.set(true, forKey: Self.doneKey) }
        isWaiting = false
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
    }
}
