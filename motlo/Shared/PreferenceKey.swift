/// Every `UserDefaults` key in one place, so moving them to an App Group (when
/// widgets come) is one change. Only small per-device preferences live here.
nonisolated enum PreferenceKey {
    /// An opened notification sets it too.
    static let selectedVehicleID = "selectedVehicleID"
    static let selectedTab = "selectedTab"
    static let currency = "currencyCode"
    /// The last-known Pro state, so a Pro owner's second car isn't shown
    /// locked before the App Store answers.
    static let isPro = "isPro"
    /// Settings' iCloud switch, read at launch (`MotloStore.syncIsOn`); also
    /// kept under the same key in iCloud's key-value store for a new phone.
    static let iCloudSync = "iCloudSync"
    static let cloudImportDone = "cloudImportDone"
    static let onboardingDone = "onboardingDone"
}
