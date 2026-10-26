/// Every `UserDefaults` key in one place, so moving them to an App Group (when
/// widgets come) is one change. Only small per-device preferences live here.
nonisolated enum PreferenceKey {
    /// An opened notification sets it too.
    static let selectedVehicleID = "selectedVehicleID"
    static let selectedTab = "selectedTab"
    static let currency = "currencyCode"
    /// The last-known Pro state, so the right store opens on the first frame.
    static let isPro = "isPro"
    /// Settings' iCloud switch, for this iPhone only; on unless turned off.
    static let iCloudSync = "iCloudSync"
    static let cloudImportDone = "cloudImportDone"
    static let onboardingDone = "onboardingDone"
}
