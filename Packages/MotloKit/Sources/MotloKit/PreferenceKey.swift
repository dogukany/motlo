/// Every `UserDefaults` key in one place, so moving them to an App Group (when
/// widgets come) is one change. Only small per-device preferences live here.
public enum PreferenceKey {
    /// An opened notification sets it too.
    public static let selectedVehicleID = "selectedVehicleID"
    public static let selectedTab = "selectedTab"
    public static let currency = "currencyCode"
    /// The last-known Pro state, so a Pro owner's second car isn't shown
    /// locked before the App Store answers.
    public static let isPro = "isPro"
    /// Settings' iCloud switch, read at launch (`MotloStore.syncIsOn`); also
    /// kept under the same key in iCloud's key-value store for a new phone.
    public static let iCloudSync = "iCloudSync"
    public static let cloudImportDone = "cloudImportDone"
    public static let onboardingDone = "onboardingDone"
}
