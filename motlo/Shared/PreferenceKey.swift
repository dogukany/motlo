

nonisolated enum PreferenceKey {
    /// The car the tabs show (`@AppStorage`); an opened notification sets it too.
    static let selectedVehicleID = "selectedVehicleID"
    /// The tab that was up, for the next launch.
    static let selectedTab = "selectedTab"
    /// The currency every amount is in, chosen in Settings.
    static let currency = "currencyCode"
    /// The last-known Pro state, so the right store opens on the first frame.
    static let isPro = "isPro"
    /// A first import from iCloud has finished on this device.
    static let cloudImportDone = "cloudImportDone"
    /// The onboarding was seen on this device.
    static let onboardingDone = "onboardingDone"
}
