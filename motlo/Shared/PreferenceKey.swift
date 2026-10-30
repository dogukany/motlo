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
    /// Settings' iCloud switch, for this iPhone only; read at launch (`MotloStore`).
    static let iCloudSync = "iCloudSync"
    static let cloudImportDone = "cloudImportDone"
    static let onboardingDone = "onboardingDone"
    /// The trip under way that this iPhone records; one started on another iPhone syncs but isn't recorded here.
    static let recordedTripID = "recordedTripID"
}
