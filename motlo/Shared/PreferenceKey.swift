//
//  PreferenceKey.swift
//  motlo
//
//  Every key motlo keeps in `UserDefaults`, in one place, so two screens never
//  spell one differently and moving them to a shared App Group container
//  (when widgets come) is one change. Only small per-device preferences live
//  here; everything the owner writes down is in the store.
//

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
    /// The onboarding was seen (or there was no need for it) on this device.
    static let onboardingDone = "onboardingDone"
}
