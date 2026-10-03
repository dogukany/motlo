# motlo masraf odaklı yeniden yazım — Uygulama Planı

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** motlo'yu sıfırdan araç + masraf + motlo Pro uygulaması olarak yazmak: Garaj, Masraflar, Masraf/Araç düzenleyicileri, Paywall, Ayarlar ve yalnızca Pro'da açılan iCloud eşitleme.

**Architecture:** İş kuralları `MotloKit/MotloDomain`'de saf Swift (harcama özetleri, para aritmetiği, plan kuralları), modeller ve depo `MotloKit/MotloData`'da SwiftData. Depo tek dosya, iki kip: Pro'da `cloudKitDatabase: .private`, değilse `.none`; `StoreHost` Pro değişince depoyu kapatıp yeni kiple yeniden açar. Ekranlar a4aa0b7'deki görsel dili (mavi başlık, plaka, göstergeler, gri zemin üstünde kartlar) yeniden kurar.

**Tech Stack:** Swift 6.4 (dil modu 6), SwiftUI, SwiftData + CloudKit, StoreKit 2, PhotosUI, ImageIO, Swift Testing, SwiftLint. iOS 17.0+, yalnızca iPhone, dikey.

**Spec:** `docs/superpowers/specs/2026-10-03-motlo-expenses-design.md` · Maket: `design/expenses/screens.html`

## Global Constraints

- Swift 6 dil modu, tam eşzamanlılık denetimi. Uygulama hedefi ve `MotloData` varsayılan `MainActor`; `MotloDomain` nonisolated ve `Sendable`.
- iOS 17.0+, yalnızca iPhone, dikey. iOS 18+/26+ API'si yalnızca `if #available` ile ve sade karşılığıyla.
- Üçüncü taraf SDK yok. App Store gizlilik etiketi "Data Not Collected" kalır.
- Kod yorumları ve tanımlayıcılar İngilizce. Arayüz metni doğal dille (`Text("Garage")`), kaynak dil İngilizce, Türkçe `Shared/Localizable.xcstrings`'te. Paket (`MotloKit`) metin içermez.
- Marka adı her yerde küçük harf: **motlo**, `Text(verbatim: "motlo Pro")`.
- `MotloKit` dışına açılan her şey `public`; testler yalnızca public API kullanır.
- SwiftData modelleri CloudKit'e uygun: her alanın varsayılanı var ya da opsiyonel; ilişkiler opsiyonel ve `inverse` tanımlı; `unique` yok; enum'lar ham `String`.
- Tutarlar para biriminin en küçük biriminde `Int`; para birimi araçta (`Vehicle.currencyCode`).
- Ürün kimlikleri: `com.motlo.app.pro.yearly` (1 hafta deneme), `com.motlo.app.pro.lifetime`. App Group `group.com.motlo.app`, CloudKit `iCloud.com.motlo.app`.
- `swiftlint` temiz kalır (kurallar `.swiftlint.yml`: çok satırlı dizi/sözlük sonunda virgül zorunlu, satır ≤ 140, tanımlayıcılar ≥ 3 harf, `id x y km to ok` hariç).
- Simülatör: `1CF425A8-239C-4001-BF72-D69694FDA3FE` (iPhone 18 Pro, iOS 27); komutlarda cihaz hep açıkça verilir.

## Review Focus

1. **Farklı para birimli araçlar** — "Tüm araçlar"da ay toplamı `₺3.110 + €120` olur, asla toplanmaz. Task 2 `totalsKeepCurrenciesApart` ve `monthsRunNewestFirstWithTheirOwnTotals`.
2. **Kuruşsuz para birimleri (JPY) ve virgüllü giriş** — ¥1500 1500 olarak saklanır, 150000 değil. Task 1 `fractionDigitsComeFromTheCurrency` ve `zeroDigitCurrencyStaysWhole`.
3. **Ayın son gecesi girilen masraf** — 30 Eylül 23:30 Eylül'de kalır. Task 2 `aLateEveningExpenseStaysInItsOwnMonth`.
4. **Çok büyük ya da bozuk fiş görseli** — en uzun kenar 2048'e iner, bozuk veri sessizce yok sayılır. Task 3 `ReceiptImageTests`.
5. **Seçili araç silindi (başka cihazdan da)** — uygulama ilk araca düşer; Pro bitince ilk araç silinirse sıradaki düzenlenebilir olur. Task 3 `selectedFallsBackToTheFirstVehicle` ve `lockFollowsPositionInTheGarage`.

---

## Dosya haritası

```
MotloKit/Package.swift                                 Task 1 (yalnız Domain), Task 3 (Data eklenir)
MotloKit/Sources/MotloDomain/ExpenseCategory.swift     Task 1
MotloKit/Sources/MotloDomain/MinorUnits.swift          Task 1
MotloKit/Sources/MotloDomain/FreePlan.swift            Task 1
MotloKit/Sources/MotloDomain/Rules.swift               Task 1  SyncPolicy, Odometer
MotloKit/Sources/MotloDomain/Text.swift                Task 1  String.trimmed / nonEmpty
MotloKit/Sources/MotloDomain/Spending.swift            Task 2
MotloKit/Sources/MotloData/Vehicle.swift               Task 3
MotloKit/Sources/MotloData/Expense.swift               Task 3
MotloKit/Sources/MotloData/Garage.swift                Task 3  [Vehicle].selected / isLocked
MotloKit/Sources/MotloData/ReceiptImage.swift          Task 3
MotloKit/Sources/MotloData/MotloStore.swift            Task 3
MotloKit/Tests/MotloDomainTests/*.swift                Task 1–2
MotloKit/Tests/MotloDataTests/*.swift                  Task 3
Shared/Palette.swift                                   Task 4
Shared/Formatting.swift                                Task 4  Money, Distance, Date.short
Shared/ExpenseCategory+Display.swift                   Task 4
Shared/Links.swift                                     Task 4
motlo/motloApp.swift                                   Task 4
motlo/RootView.swift                                   Task 4
motlo/StoreHost.swift                                  Task 4
motlo/Pro/PremiumStore.swift                           Task 4
motlo/Components/Theme.swift                           Task 4  RowIcon, figure(), FieldRow
motlo/Components/PlateView.swift                       Task 4
motlo/Components/Cards.swift                           Task 4  CardSection, Rows, EmptyRow, MoreLabel
motlo/Components/Dial.swift                            Task 4
motlo/Components/MascotBadge.swift                     Task 4
motlo/Assets.xcassets/Mascot.imageset/                 Task 4
motlo/Garage/GarageView.swift                          Task 4 (geçici), Task 8
motlo/Expenses/ExpensesView.swift                      Task 4 (geçici), Task 9
motlo/Pro/PaywallView.swift                            Task 5
motlo/Settings/SettingsView.swift                      Task 5
motlo/Vehicles/VehicleEditor.swift                     Task 6
motlo/Vehicles/CurrencyPicker.swift                    Task 6
motlo/Expenses/ExpenseEditor.swift                     Task 7
motlo/Expenses/ReceiptField.swift                      Task 7
motlo/Expenses/CameraPicker.swift                      Task 7
Config/Info.plist, motlo/InfoPlist.xcstrings           Task 7  kamera izni
motlo/Components/ExpenseRow.swift                      Task 8
motlo/Garage/VehicleHome.swift                         Task 8
motlo/Garage/GarageParts.swift                         Task 8  NameHiddenKey, BarButton, YearCard, ShareBar
motlo/Garage/VehicleSwitcher.swift                     Task 8
motlo/Garage/EmptyGarage.swift                         Task 8
motlo/Expenses/DatedExpenseRow.swift                   Task 9
motlo/Expenses/FilterPill.swift                        Task 9
Shared/Localizable.xcstrings                           Task 1 (boşaltılır), Task 10 (Türkçe)
CLAUDE.md                                              Task 10
```

Proje `PBXFileSystemSynchronizedRootGroup` kullanır: `motlo/` ve `Shared/` altına konan dosya hedefe kendiliğinden girer, `project.pbxproj`'a dokunulmaz.

---

### Task 1: Temiz sayfa ve temel kurallar

**Files:**
- Delete: commit'lenmemiş taslak (`motlo/Expenses`, `motlo/Garage`, `motlo/Pro`, `motlo/motloApp.swift`, `Shared/ExpenseCategory+Display.swift`, `Shared/Formatting.swift`, `MotloKit/Sources`, `MotloKit/Tests`)
- Modify: `MotloKit/Package.swift`, `Shared/Localizable.xcstrings`
- Create: `MotloKit/Sources/MotloDomain/{ExpenseCategory,MinorUnits,FreePlan,Rules,Text}.swift`
- Test: `MotloKit/Tests/MotloDomainTests/{MinorUnitsTests,RulesTests}.swift`

**Interfaces:**
- Produces:
  - `enum ExpenseCategory: String, CaseIterable, Sendable { fuel, maintenance, repair, insurance, tax, parking, other }`
  - `MinorUnits.from(_ amount: Decimal, fractionDigits: Int) -> Int`
  - `MinorUnits.decimal(_ minor: Int, fractionDigits: Int) -> Decimal`
  - `MinorUnits.fractionDigits(currency: String) -> Int`
  - `MinorUnits.isWhole(_ minor: Int, fractionDigits: Int) -> Bool`
  - `FreePlan.vehicleLimit`, `FreePlan.canAddVehicle(toExisting: Int, isPro: Bool) -> Bool`, `FreePlan.isLocked(position: Int, isPro: Bool) -> Bool`
  - `SyncPolicy.isCloudEnabled(isPro: Bool) -> Bool`
  - `Odometer.raised(current: Int?, by reading: Int?) -> Int?`
  - `String.trimmed: String`, `String.nonEmpty: String?`

Bu task'tan sonra uygulama hedefi derlenmez (ekranlar Task 4'te gelir); doğrulama `swift test` ile yapılır.

- [ ] **Step 1: Taslağı sil, kataloğu boşalt**

Eski uygulamanın silinmesi zaten index'te (`D`). Commit'lenmemiş taslak dosyalarını da sil:

```bash
cd /Users/dogukany/Documents/motlo
rm -rf motlo/Expenses motlo/Garage motlo/Pro motlo/motloApp.swift \
       Shared/ExpenseCategory+Display.swift Shared/Formatting.swift \
       MotloKit/Sources MotloKit/Tests
```

`Shared/Localizable.xcstrings` içeriğini tamamen şununla değiştir (Task 10'da koddan yeniden doldurulur):

```json
{
  "sourceLanguage" : "en",
  "strings" : {

  },
  "version" : "1.0"
}
```

Dokunulmayanlar: `Config/` (entitlement, `Info.plist`, `motlo.storekit`), `motlo.xcodeproj` (widget kaldırma ve `INFOPLIST_FILE` değişiklikleri), `.gitignore`, `motlo/AppIcon.icon`, `motlo/Assets.xcassets`, `motlo/InfoPlist.xcstrings`, `Shared/Colors.xcassets/AccentColor.colorset`.

- [ ] **Step 2: Paketi yalnız Domain ile kur**

`MotloKit/Package.swift`:

```swift
// swift-tools-version: 6.2
//
// motlo's app-independent layers. The app target holds only the entry point and
// screens; business rules and data live here and are tested on the Mac with `swift test`.

import PackageDescription

let package = Package(
    name: "MotloKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "MotloDomain", targets: ["MotloDomain"]),
    ],
    targets: [
        // Pure Swift: categories, money, spending summaries and plan rules. No UI, no persistence.
        .target(name: "MotloDomain"),
        .testTarget(name: "MotloDomainTests", dependencies: ["MotloDomain"]),
    ]
)
```

- [ ] **Step 3: Başarısız testleri yaz**

`MotloKit/Tests/MotloDomainTests/MinorUnitsTests.swift`:

```swift
import Foundation
import MotloDomain
import Testing

struct MinorUnitsTests {
    @Test(arguments: [
        ("12.34", 2, 1234),
        ("12.345", 2, 1235),
        ("-12.345", 2, -1235),
        ("1500", 0, 1500),
        ("1.2345", 3, 1235),
        ("0", 2, 0),
    ])
    func convertsToMinorUnits(amount: String, digits: Int, minor: Int) throws {
        let decimal = try #require(Decimal(string: amount, locale: Locale(identifier: "en_US_POSIX")))
        #expect(MinorUnits.from(decimal, fractionDigits: digits) == minor)
    }

    @Test func roundTrips() {
        for minor in [0, 1, 99, 1234, 420_000] {
            let decimal = MinorUnits.decimal(minor, fractionDigits: 2)
            #expect(MinorUnits.from(decimal, fractionDigits: 2) == minor)
        }
    }

    @Test func fractionDigitsComeFromTheCurrency() {
        #expect(MinorUnits.fractionDigits(currency: "TRY") == 2)
        #expect(MinorUnits.fractionDigits(currency: "EUR") == 2)
        #expect(MinorUnits.fractionDigits(currency: "JPY") == 0)
    }

    @Test func zeroDigitCurrencyStaysWhole() {
        let digits = MinorUnits.fractionDigits(currency: "JPY")
        #expect(MinorUnits.from(1500, fractionDigits: digits) == 1500)
        #expect(MinorUnits.decimal(1500, fractionDigits: digits) == 1500)
    }

    @Test func wholeAmountsHaveNoFraction() {
        #expect(MinorUnits.isWhole(420_000, fractionDigits: 2))
        #expect(!MinorUnits.isWhole(420_050, fractionDigits: 2))
        #expect(MinorUnits.isWhole(1501, fractionDigits: 0))
    }

    @Test func categoryRawValuesAreStable() {
        // Stored in the database and synced; renaming one orphans existing expenses.
        #expect(ExpenseCategory.allCases.map(\.rawValue)
            == ["fuel", "maintenance", "repair", "insurance", "tax", "parking", "other"])
    }
}
```

`MotloKit/Tests/MotloDomainTests/RulesTests.swift`:

```swift
import MotloDomain
import Testing

struct RulesTests {
    @Test func freePlanAddsOnlyTheFirstVehicle() {
        #expect(FreePlan.canAddVehicle(toExisting: 0, isPro: false))
        #expect(!FreePlan.canAddVehicle(toExisting: 1, isPro: false))
        #expect(FreePlan.canAddVehicle(toExisting: 5, isPro: true))
    }

    @Test func withoutProOnlyTheOldestVehicleStaysEditable() {
        #expect(!FreePlan.isLocked(position: 0, isPro: false))
        #expect(FreePlan.isLocked(position: 1, isPro: false))
        #expect(FreePlan.isLocked(position: 3, isPro: false))
        #expect(!FreePlan.isLocked(position: 3, isPro: true))
    }

    @Test func onlyProSyncs() {
        #expect(SyncPolicy.isCloudEnabled(isPro: true))
        #expect(!SyncPolicy.isCloudEnabled(isPro: false))
    }

    @Test func odometerOnlyMovesForward() {
        #expect(Odometer.raised(current: nil, by: nil) == nil)
        #expect(Odometer.raised(current: nil, by: 48_213) == 48_213)
        #expect(Odometer.raised(current: 48_213, by: 48_500) == 48_500)
        #expect(Odometer.raised(current: 48_213, by: 47_900) == 48_213)
        #expect(Odometer.raised(current: 48_213, by: nil) == 48_213)
        #expect(Odometer.raised(current: 48_213, by: 0) == 48_213)
    }

    @Test func textIsTrimmedAndEmptyBecomesNil() {
        #expect("  34 ABC 123 \n".trimmed == "34 ABC 123")
        #expect("   ".nonEmpty == nil)
        #expect(" Beyaz ".nonEmpty == "Beyaz")
    }
}
```

- [ ] **Step 4: Testlerin başarısız olduğunu gör**

Run: `cd MotloKit && swift test`
Expected: derleme hatası — `cannot find 'MinorUnits' in scope` (kaynak dosya yok).

- [ ] **Step 5: Kuralları yaz**

`MotloKit/Sources/MotloDomain/ExpenseCategory.swift`:

```swift
//
//  ExpenseCategory.swift
//  MotloDomain
//
//  What an expense was for. The concepts are English; local names such as
//  "Kasko" or "MTV" are translations in the app's String Catalog.
//

public enum ExpenseCategory: String, CaseIterable, Sendable {
    case fuel, maintenance, repair, insurance, tax, parking, other
}
```

`MotloKit/Sources/MotloDomain/MinorUnits.swift`:

```swift
//
//  MinorUnits.swift
//  MotloDomain
//
//  Amounts are stored as whole numbers in the currency's smallest unit (kuruş,
//  cent), so sums never drift. How many digits a currency has comes from the
//  system: 2 for TRY and EUR, 0 for JPY.
//

import Foundation

public enum MinorUnits {
    /// An entered amount in minor units, rounded half away from zero.
    public static func from(_ amount: Decimal, fractionDigits: Int) -> Int {
        var scaled = amount * pow(10, fractionDigits)
        var rounded = Decimal()
        NSDecimalRound(&rounded, &scaled, 0, .plain)
        return NSDecimalNumber(decimal: rounded).intValue
    }

    /// A stored amount back as the number the owner typed.
    public static func decimal(_ minor: Int, fractionDigits: Int) -> Decimal {
        Decimal(minor) / pow(10, fractionDigits)
    }

    /// Digits after the decimal point in the currency's own notation.
    public static func fractionDigits(currency: String) -> Int {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currency
        return formatter.maximumFractionDigits
    }

    /// True when the amount has nothing after the decimal point: ₺4.200 rather than ₺4.200,50.
    public static func isWhole(_ minor: Int, fractionDigits: Int) -> Bool {
        var scale = 1
        for _ in 0..<max(fractionDigits, 0) { scale *= 10 }
        return minor % scale == 0
    }
}
```

`MotloKit/Sources/MotloDomain/FreePlan.swift`:

```swift
//
//  FreePlan.swift
//  MotloDomain
//
//  What motlo does without Pro: one vehicle, fully. Vehicles added under Pro
//  stay readable when it ends — nothing is ever deleted — but only the oldest
//  one can change until Pro is back. Deleting is always allowed.
//

public enum FreePlan {
    public static let vehicleLimit = 1

    /// Whether another vehicle can be added to `count` existing ones.
    public static func canAddVehicle(toExisting count: Int, isPro: Bool) -> Bool {
        isPro || count < vehicleLimit
    }

    /// Whether the vehicle at `position` (oldest first, from 0) is read-only.
    public static func isLocked(position: Int, isPro: Bool) -> Bool {
        !isPro && position >= vehicleLimit
    }
}
```

`MotloKit/Sources/MotloDomain/Rules.swift`:

```swift
//
//  Rules.swift
//  MotloDomain
//
//  Small rules the screens and the store share.
//

/// Sync is a Pro feature: with Pro the store mirrors to the owner's private
/// iCloud database, without it everything stays on this device.
public enum SyncPolicy {
    public static func isCloudEnabled(isPro: Bool) -> Bool { isPro }
}

/// A vehicle's reading after an expense: only ever forward. An older or
/// mistyped reading on an expense never pulls the vehicle back; the owner
/// corrects the vehicle itself in its editor.
public enum Odometer {
    public static func raised(current: Int?, by reading: Int?) -> Int? {
        guard let reading, reading > 0 else { return current }
        guard let current else { return reading }
        return max(current, reading)
    }
}
```

`MotloKit/Sources/MotloDomain/Text.swift`:

```swift
//
//  Text.swift
//  MotloDomain
//
//  Typed text as it is stored: trimmed, and nil rather than empty.
//

import Foundation

extension String {
    public var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }

    public var nonEmpty: String? {
        let value = trimmed
        return value.isEmpty ? nil : value
    }
}
```

- [ ] **Step 6: Testlerin geçtiğini gör**

Run: `cd MotloKit && swift test`
Expected: tüm `MinorUnitsTests` ve `RulesTests` PASS. `fractionDigitsComeFromTheCurrency` JPY için 0 vermezse `NumberFormatter`'a `formatter.locale = Locale(identifier: "en_US_POSIX")` eklenir ve tekrar koşulur.

- [ ] **Step 7: Lint ve commit**

```bash
cd /Users/dogukany/Documents/motlo && swiftlint
git add -A .gitignore Config MotloKit Shared motlo motlo.xcodeproj docs
git commit -m "chore: Start motlo over around vehicles and expenses

Removes the obligation tracker and its reminders, keeps the icon, the
entitlements and the project, and lays down the pure rules: categories,
money in minor units, the free plan, the sync policy and the odometer.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

Expected: `swiftlint` 0 violation; commit eski dosyaların silinmesini, entitlement/Info.plist/pbxproj değişikliklerini ve yeni Domain dosyalarını içerir. `git status --short` yalnızca `.superpowers/` dışında temiz.

---

### Task 2: Harcama özetleri

**Files:**
- Create: `MotloKit/Sources/MotloDomain/Spending.swift`
- Test: `MotloKit/Tests/MotloDomainTests/SpendingTests.swift`

**Interfaces:**
- Consumes: `ExpenseCategory` (Task 1)
- Produces:
  - `struct SpendingEntry: Hashable, Sendable { date: Date; amountMinor: Int; currencyCode: String; category: ExpenseCategory }` + `init(date:amountMinor:currencyCode:category:)`
  - `typealias CurrencyTotals = [String: Int]`
  - `struct SpendingMonth<Item> { start: Date; items: [Item]; totals: CurrencyTotals }`
  - `struct CategoryShare: Hashable, Sendable { category: ExpenseCategory; amountMinor: Int }` + `init(category:amountMinor:)`
  - `Spending.totals(_ entries: [SpendingEntry]) -> CurrencyTotals`
  - `Spending.months<Item>(_ items: [Item], calendar: Calendar = .current, entry: (Item) -> SpendingEntry) -> [SpendingMonth<Item>]`
  - `Spending.within(_ entries: [SpendingEntry], same component: Calendar.Component, as date: Date, calendar: Calendar = .current) -> [SpendingEntry]`
  - `Spending.breakdown(_ entries: [SpendingEntry], currency: String, top: Int = 3) -> [CategoryShare]`

- [ ] **Step 1: Başarısız testleri yaz**

`MotloKit/Tests/MotloDomainTests/SpendingTests.swift`:

```swift
import Foundation
import MotloDomain
import Testing

struct SpendingTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return calendar
    }()

    private func day(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    private func entry(_ amount: Int, _ date: Date, _ category: ExpenseCategory = .fuel,
                       currency: String = "TRY") -> SpendingEntry {
        SpendingEntry(date: date, amountMinor: amount, currencyCode: currency, category: category)
    }

    @Test func totalsKeepCurrenciesApart() {
        let totals = Spending.totals([
            entry(100, day(2026, 10, 1)),
            entry(250, day(2026, 10, 2)),
            entry(40, day(2026, 10, 2), currency: "EUR"),
        ])
        #expect(totals == ["TRY": 350, "EUR": 40])
    }

    @Test func monthsRunNewestFirstWithTheirOwnTotals() {
        let entries = [
            entry(100, day(2026, 9, 3)),
            entry(200, day(2026, 10, 1)),
            entry(300, day(2026, 9, 28)),
            entry(50, day(2026, 10, 1), currency: "EUR"),
        ]
        let months = Spending.months(entries, calendar: calendar) { $0 }
        #expect(months.map(\.start) == [day(2026, 10, 1, hour: 0), day(2026, 9, 1, hour: 0)])
        #expect(months[0].totals == ["TRY": 200, "EUR": 50])
        #expect(months[1].items.map(\.amountMinor) == [300, 100])
        #expect(months[1].totals == ["TRY": 400])
    }

    @Test func aLateEveningExpenseStaysInItsOwnMonth() {
        let months = Spending.months([entry(100, day(2026, 9, 30, hour: 23, minute: 30))], calendar: calendar) { $0 }
        #expect(months.map(\.start) == [day(2026, 9, 1, hour: 0)])
    }

    @Test func sameDayItemsKeepTheirGivenOrder() {
        let date = day(2026, 10, 1)
        let months = Spending.months([entry(1, date), entry(2, date), entry(3, date)], calendar: calendar) { $0 }
        #expect(months[0].items.map(\.amountMinor) == [1, 2, 3])
    }

    @Test func noItemsMakeNoMonths() {
        #expect(Spending.months([SpendingEntry](), calendar: calendar) { $0 }.isEmpty)
    }

    @Test func withinPicksTheMonthOrTheYear() {
        let entries = [entry(100, day(2026, 10, 2)), entry(200, day(2026, 9, 30)), entry(300, day(2025, 10, 2))]
        let october = Spending.within(entries, same: .month, as: day(2026, 10, 15), calendar: calendar)
        let year = Spending.within(entries, same: .year, as: day(2026, 1, 1), calendar: calendar)
        #expect(october.map(\.amountMinor) == [100])
        #expect(year.map(\.amountMinor) == [100, 200])
    }

    @Test func breakdownShowsTheTopThreeAndFoldsTheRestIntoOther() {
        let date = day(2026, 5, 1)
        let entries = [
            entry(500, date, .fuel),
            entry(400, date, .insurance),
            entry(300, date, .maintenance),
            entry(200, date, .parking),
            entry(100, date, .other),
            entry(999, date, .tax, currency: "EUR"),
        ]
        #expect(Spending.breakdown(entries, currency: "TRY") == [
            CategoryShare(category: .fuel, amountMinor: 500),
            CategoryShare(category: .insurance, amountMinor: 400),
            CategoryShare(category: .maintenance, amountMinor: 300),
            CategoryShare(category: .other, amountMinor: 300),
        ])
    }

    @Test func breakdownBreaksTiesInCategoryOrder() {
        let date = day(2026, 5, 1)
        let shares = Spending.breakdown([entry(100, date, .tax), entry(100, date, .fuel)], currency: "TRY")
        #expect(shares.map(\.category) == [.fuel, .tax])
    }

    @Test func fewCategoriesNeedNoOther() {
        let date = day(2026, 5, 1)
        let shares = Spending.breakdown([entry(100, date, .fuel), entry(50, date, .fuel), entry(70, date, .tax)],
                                        currency: "TRY")
        #expect(shares == [CategoryShare(category: .fuel, amountMinor: 150), CategoryShare(category: .tax, amountMinor: 70)])
    }

    @Test func breakdownOfNothingIsEmpty() {
        #expect(Spending.breakdown([], currency: "TRY").isEmpty)
    }
}
```

- [ ] **Step 2: Başarısız olduğunu gör**

Run: `cd MotloKit && swift test --filter SpendingTests`
Expected: derleme hatası — `cannot find 'SpendingEntry' in scope`.

- [ ] **Step 3: Özetleri yaz**

`MotloKit/Sources/MotloDomain/Spending.swift`:

```swift
//
//  Spending.swift
//  MotloDomain
//
//  What was spent, summed the ways the screens show it: by month, by currency
//  and by category. Amounts in different currencies are never added together;
//  a total is one sum per currency.
//

import Foundation

/// One expense as the sums see it.
public struct SpendingEntry: Hashable, Sendable {
    public var date: Date
    public var amountMinor: Int
    public var currencyCode: String
    public var category: ExpenseCategory

    public init(date: Date, amountMinor: Int, currencyCode: String, category: ExpenseCategory) {
        self.date = date
        self.amountMinor = amountMinor
        self.currencyCode = currencyCode
        self.category = category
    }
}

/// A sum per currency code, each in that currency's minor units.
public typealias CurrencyTotals = [String: Int]

/// A calendar month of items, newest first, and what they add up to.
public struct SpendingMonth<Item> {
    public let start: Date
    public let items: [Item]
    public let totals: CurrencyTotals
}

extension SpendingMonth: Sendable where Item: Sendable {}

/// A category's part of a period. `.other` also holds everything outside the top few.
public struct CategoryShare: Hashable, Sendable {
    public let category: ExpenseCategory
    public let amountMinor: Int

    public init(category: ExpenseCategory, amountMinor: Int) {
        self.category = category
        self.amountMinor = amountMinor
    }
}

public enum Spending {
    public static func totals(_ entries: [SpendingEntry]) -> CurrencyTotals {
        entries.reduce(into: [:]) { $0[$1.currencyCode, default: 0] += $1.amountMinor }
    }

    /// Items grouped by calendar month, newest month first; inside a month newest
    /// first, and items on the same date keep the order they were given in.
    public static func months<Item>(_ items: [Item], calendar: Calendar = .current,
                                    entry: (Item) -> SpendingEntry) -> [SpendingMonth<Item>] {
        let dated = items.enumerated()
            .map { (offset: $0.offset, item: $0.element, entry: entry($0.element)) }
            .sorted { $0.entry.date != $1.entry.date ? $0.entry.date > $1.entry.date : $0.offset < $1.offset }

        var groups: [(start: Date, items: [Item], entries: [SpendingEntry])] = []
        for element in dated {
            let start = calendar.dateInterval(of: .month, for: element.entry.date)?.start ?? element.entry.date
            if let last = groups.indices.last, groups[last].start == start {
                groups[last].items.append(element.item)
                groups[last].entries.append(element.entry)
            } else {
                groups.append((start, [element.item], [element.entry]))
            }
        }
        return groups.map { SpendingMonth(start: $0.start, items: $0.items, totals: totals($0.entries)) }
    }

    /// The entries in the same month or year as `date`.
    public static func within(_ entries: [SpendingEntry], same component: Calendar.Component, as date: Date,
                              calendar: Calendar = .current) -> [SpendingEntry] {
        entries.filter { calendar.isDate($0.date, equalTo: date, toGranularity: component) }
    }

    /// Where the money in one currency went: the `top` largest categories, largest
    /// first, then everything else — `.other` included — as one `.other` share.
    public static func breakdown(_ entries: [SpendingEntry], currency: String, top: Int = 3) -> [CategoryShare] {
        var sums: [ExpenseCategory: Int] = [:]
        for entry in entries where entry.currencyCode == currency {
            sums[entry.category, default: 0] += entry.amountMinor
        }
        let order = ExpenseCategory.allCases
        let ranked = sums
            .filter { $0.key != .other && $0.value > 0 }
            .sorted {
                $0.value != $1.value
                    ? $0.value > $1.value
                    : (order.firstIndex(of: $0.key) ?? 0) < (order.firstIndex(of: $1.key) ?? 0)
            }
        let shown = ranked.prefix(top).map { CategoryShare(category: $0.key, amountMinor: $0.value) }
        let rest = ranked.dropFirst(top).reduce(sums[.other] ?? 0) { $0 + $1.value }
        return rest > 0 ? shown + [CategoryShare(category: .other, amountMinor: rest)] : shown
    }
}
```

- [ ] **Step 4: Testlerin geçtiğini gör**

Run: `cd MotloKit && swift test`
Expected: tüm testler PASS.

- [ ] **Step 5: Lint ve commit**

```bash
cd /Users/dogukany/Documents/motlo && swiftlint
git add MotloKit && git commit -m "feat: Sum spending by month, currency and category

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 3: Veri katmanı ve depo

**Files:**
- Modify: `MotloKit/Package.swift`
- Create: `MotloKit/Sources/MotloData/{Vehicle,Expense,Garage,ReceiptImage,MotloStore}.swift`
- Test: `MotloKit/Tests/MotloDataTests/{StoreTests,ReceiptImageTests}.swift`

**Interfaces:**
- Consumes: `ExpenseCategory`, `SpendingEntry`, `Odometer`, `FreePlan`, `String.trimmed/nonEmpty` (Task 1–2)
- Produces:
  - `@Model final class Vehicle`: `id, nickname, make, model, modelYear, plate, currencyCode, odometer, createdAt, expenses`; `init(make: String = "", currencyCode: String = Vehicle.localCurrencyCode)`
  - `Vehicle.localCurrencyCode: String` (static), `displayName`, `subtitle`, `sortedExpenses`, `canChangeCurrency`, `spending: [SpendingEntry]`, `lastReadingDate: Date?`, `noteReading(_ reading: Int?)`
  - `@Model final class Expense`: `id, date, amountMinor, categoryRaw, notes, odometer, receipt (externalStorage), createdAt, vehicle`; `init(category: ExpenseCategory = .other, amountMinor: Int = 0, date: Date = .now, vehicle: Vehicle? = nil)`
  - `Expense.category: ExpenseCategory { get set }`, `Expense.entry: SpendingEntry`
  - `[Vehicle].selected(_ id: String) -> Vehicle?`, `[Vehicle].isLocked(_ vehicle: Vehicle, isPro: Bool) -> Bool`
  - `ReceiptImage.prepare(_ data: Data, maxPixelSize: Int = 2048, quality: Double = 0.7) -> Data?` (nonisolated)
  - `MotloStore.appGroup`, `MotloStore.cloudKitContainer`, `MotloStore.schema`, `MotloStore.container(cloud: Bool, inMemory: Bool = false) throws -> ModelContainer`

- [ ] **Step 1: Paketi tamamla**

`MotloKit/Package.swift` (tamamı):

```swift
// swift-tools-version: 6.2
//
// motlo's app-independent layers. The app target holds only the entry point and
// screens; business rules and data live here and are tested on the Mac with `swift test`.

import PackageDescription

let package = Package(
    name: "MotloKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "MotloDomain", targets: ["MotloDomain"]),
        .library(name: "MotloData", targets: ["MotloData"]),
    ],
    targets: [
        // Pure Swift: categories, money, spending summaries and plan rules. No UI, no persistence.
        .target(name: "MotloDomain"),
        // SwiftData models, the store and receipt images.
        .target(
            name: "MotloData",
            dependencies: ["MotloDomain"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .testTarget(name: "MotloDomainTests", dependencies: ["MotloDomain"]),
        .testTarget(
            name: "MotloDataTests",
            dependencies: ["MotloData"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
    ]
)
```

- [ ] **Step 2: Başarısız testleri yaz**

`MotloKit/Tests/MotloDataTests/StoreTests.swift`:

```swift
import Foundation
import MotloData
import MotloDomain
import SwiftData
import Testing

struct StoreTests {
    private let container: ModelContainer
    private var context: ModelContext { container.mainContext }

    init() throws {
        container = try MotloStore.container(cloud: false, inMemory: true)
    }

    private func vehicle(make: String = "Toyota", createdAt: TimeInterval = 0) -> Vehicle {
        let vehicle = Vehicle(make: make, currencyCode: "EUR")
        vehicle.createdAt = Date(timeIntervalSince1970: createdAt)
        context.insert(vehicle)
        return vehicle
    }

    @discardableResult
    private func expense(_ amount: Int, on day: Int, of vehicle: Vehicle,
                         category: ExpenseCategory = .fuel, odometer: Int? = nil) -> Expense {
        let date = Date(timeIntervalSince1970: TimeInterval(day) * 86_400)
        let expense = Expense(category: category, amountMinor: amount, date: date, vehicle: vehicle)
        expense.odometer = odometer
        context.insert(expense)
        return expense
    }

    @Test func displayNamePrefersNicknameThenMakeAndModelThenPlate() {
        let car = vehicle(make: "")
        car.plate = " 34 ABC 123 "
        #expect(car.displayName == "34 ABC 123")

        car.make = "Toyota"
        car.model = "Corolla"
        #expect(car.displayName == "Toyota Corolla")
        #expect(car.subtitle.isEmpty)

        car.nickname = "Beyaz"
        car.modelYear = 2019
        #expect(car.displayName == "Beyaz")
        #expect(car.subtitle == "Toyota Corolla · 2019")
    }

    @Test func expensesSortNewestFirstAndBecomeEntries() throws {
        let car = vehicle()
        expense(1000, on: 1, of: car)
        let latest = expense(2550, on: 3, of: car, category: .maintenance)
        expense(450, on: 2, of: car)
        try context.save()

        #expect(car.sortedExpenses.first === latest)
        #expect(car.sortedExpenses.map(\.amountMinor) == [2550, 450, 1000])
        #expect(Spending.totals(car.spending) == ["EUR": 4000])
        #expect(latest.entry.category == .maintenance)
        #expect(latest.entry.currencyCode == "EUR")
    }

    @Test func currencyIsFixedOnceThereAreExpenses() throws {
        let car = vehicle()
        #expect(car.canChangeCurrency)
        expense(100, on: 1, of: car)
        try context.save()
        #expect(!car.canChangeCurrency)
    }

    @Test func deletingAVehicleDeletesItsExpenses() throws {
        let car = vehicle()
        let other = vehicle(make: "Honda")
        expense(100, on: 1, of: car)
        expense(200, on: 2, of: car)
        expense(300, on: 3, of: other)
        try context.save()

        context.delete(car)
        try context.save()

        let left = try context.fetch(FetchDescriptor<Expense>())
        #expect(left.map(\.amountMinor) == [300])
    }

    @Test func unknownCategoryReadsAsOther() {
        let car = vehicle()
        let entry = expense(100, on: 1, of: car)
        entry.categoryRaw = "spaceship"
        #expect(entry.category == .other)
    }

    @Test func aReceiptIsKeptWithItsExpense() throws {
        let car = vehicle()
        let entry = expense(100, on: 1, of: car)
        entry.receipt = Data([0xFF, 0xD8, 0xFF, 0xD9])
        try context.save()

        let stored = try #require(try context.fetch(FetchDescriptor<Expense>()).first)
        #expect(stored.receipt == Data([0xFF, 0xD8, 0xFF, 0xD9]))
    }

    @Test func expenseReadingsMoveTheVehicleForward() throws {
        let car = vehicle()
        car.odometer = 48_000
        car.noteReading(48_213)
        #expect(car.odometer == 48_213)
        car.noteReading(47_900)
        #expect(car.odometer == 48_213)

        expense(100, on: 1, of: car, odometer: 47_900)
        expense(100, on: 5, of: car)
        expense(100, on: 3, of: car, odometer: 48_213)
        try context.save()
        #expect(car.lastReadingDate == Date(timeIntervalSince1970: 3 * 86_400))
    }

    @Test func selectedFallsBackToTheFirstVehicle() {
        let first = vehicle(createdAt: 1)
        let second = vehicle(make: "Honda", createdAt: 2)
        let garage = [first, second]
        #expect(garage.selected(second.id.uuidString) === second)
        #expect(garage.selected(UUID().uuidString) === first)
        #expect(garage.selected("") === first)
        #expect([Vehicle]().selected(first.id.uuidString) == nil)
    }

    @Test func lockFollowsPositionInTheGarage() {
        let first = vehicle(createdAt: 1)
        let second = vehicle(make: "Honda", createdAt: 2)
        #expect(![first, second].isLocked(first, isPro: false))
        #expect([first, second].isLocked(second, isPro: false))
        #expect(![first, second].isLocked(second, isPro: true))
        // The oldest one gone, the next one becomes the free vehicle.
        #expect(![second].isLocked(second, isPro: false))
    }
}
```

`MotloKit/Tests/MotloDataTests/ReceiptImageTests.swift`:

```swift
import CoreGraphics
import Foundation
import ImageIO
import MotloData
import Testing
import UniformTypeIdentifiers

struct ReceiptImageTests {
    private func png(width: Int, height: Int) throws -> Data {
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(CGColor(red: 0.2, green: 0.4, blue: 0.9, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = try #require(context.makeImage())
        let data = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        #expect(CGImageDestinationFinalize(destination))
        return data as Data
    }

    private func pixelSize(of data: Data) throws -> (width: Int, height: Int) {
        let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
        let properties = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        let width = try #require(properties[kCGImagePixelWidth] as? Int)
        let height = try #require(properties[kCGImagePixelHeight] as? Int)
        return (width, height)
    }

    @Test func largePhotosComeDownToTheLongestEdge() throws {
        let prepared = try #require(ReceiptImage.prepare(try png(width: 4000, height: 3000)))
        let size = try pixelSize(of: prepared)
        #expect(size.width == 2048)
        #expect(size.height == 1536)
        #expect(prepared.prefix(2) == Data([0xFF, 0xD8]))  // JPEG
    }

    @Test func smallPhotosAreNotBlownUp() throws {
        let prepared = try #require(ReceiptImage.prepare(try png(width: 300, height: 200)))
        let size = try pixelSize(of: prepared)
        #expect(size.width == 300)
        #expect(size.height == 200)
    }

    @Test func unreadableDataGivesNothing() {
        #expect(ReceiptImage.prepare(Data("not an image".utf8)) == nil)
        #expect(ReceiptImage.prepare(Data()) == nil)
    }
}
```

- [ ] **Step 3: Başarısız olduğunu gör**

Run: `cd MotloKit && swift test --filter MotloDataTests`
Expected: derleme hatası — `no such module 'MotloData'` ya da `cannot find 'MotloStore'`.

- [ ] **Step 4: Modelleri ve depoyu yaz**

`MotloKit/Sources/MotloData/Vehicle.swift`:

```swift
//
//  Vehicle.swift
//  MotloData
//
//  The car itself: what to call it, how far it has gone and what currency its
//  expenses are in.
//

import Foundation
import MotloDomain
import SwiftData

@Model
public final class Vehicle {
    public var id: UUID = UUID()
    public var nickname: String?
    public var make: String = ""
    public var model: String?
    public var modelYear: Int?
    public var plate: String?
    /// Every expense on this vehicle is in this currency. A car kept abroad
    /// keeps the currency it was bought in, so it belongs to the vehicle and
    /// not to the app. Fixed once the vehicle has expenses.
    public var currencyCode: String = "USD"
    /// The latest reading as the owner typed it — kilometres or miles, whichever
    /// their region uses. Nothing is converted.
    public var odometer: Int?
    public var createdAt: Date = Date.now

    @Relationship(deleteRule: .cascade, inverse: \Expense.vehicle)
    public var expenses: [Expense]? = []

    public init(make: String = "", currencyCode: String = Vehicle.localCurrencyCode) {
        self.id = UUID()
        self.make = make
        self.currencyCode = currencyCode
        self.createdAt = .now
    }
}

extension Vehicle {
    /// What a new vehicle starts in: whatever the owner's region spends.
    public static var localCurrencyCode: String {
        Locale.current.currency?.identifier ?? "USD"
    }

    /// The nickname if there is one, otherwise the make and model, otherwise the plate.
    public var displayName: String {
        if let nickname = nickname?.nonEmpty { return nickname }
        if !makeAndModel.isEmpty { return makeAndModel }
        return plate?.trimmed ?? ""
    }

    /// Make, model and year, without repeating whatever the name already says.
    public var subtitle: String {
        let hasNickname = nickname?.nonEmpty != nil
        return [hasNickname ? makeAndModel : nil, modelYear.map(String.init)]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }

    /// Newest first; same-day expenses newest entered first.
    public var sortedExpenses: [Expense] {
        (expenses ?? []).sorted { ($0.date, $0.createdAt) > ($1.date, $1.createdAt) }
    }

    /// The currency can change only while there is nothing to convert.
    public var canChangeCurrency: Bool { (expenses ?? []).isEmpty }

    /// Every expense as the sums see it.
    public var spending: [SpendingEntry] { (expenses ?? []).map(\.entry) }

    /// When an expense last carried a reading.
    public var lastReadingDate: Date? {
        sortedExpenses.first { $0.odometer != nil }?.date
    }

    /// Takes a reading from an expense; the vehicle's own only moves forward.
    public func noteReading(_ reading: Int?) {
        odometer = Odometer.raised(current: odometer, by: reading)
    }

    private var makeAndModel: String {
        [make, model ?? ""].map(\.trimmed).filter { !$0.isEmpty }.joined(separator: " ")
    }
}
```

`MotloKit/Sources/MotloData/Expense.swift`:

```swift
//
//  Expense.swift
//  MotloData
//
//  Something paid for a vehicle: when, how much, what for, and optionally the
//  odometer at the time and a photo of the receipt.
//

import Foundation
import MotloDomain
import SwiftData

@Model
public final class Expense {
    public var id: UUID = UUID()
    public var date: Date = Date.now
    /// In the vehicle's currency, in its minor unit (kuruş, cent).
    public var amountMinor: Int = 0
    public var categoryRaw: String = "other"
    public var notes: String?
    public var odometer: Int?
    /// A JPEG, kept beside the store rather than in it; synced as a CloudKit asset.
    @Attribute(.externalStorage) public var receipt: Data?
    public var createdAt: Date = Date.now

    public var vehicle: Vehicle?

    public init(category: ExpenseCategory = .other, amountMinor: Int = 0,
                date: Date = .now, vehicle: Vehicle? = nil) {
        self.id = UUID()
        self.categoryRaw = category.rawValue
        self.amountMinor = amountMinor
        self.date = date
        self.vehicle = vehicle
        self.createdAt = .now
    }
}

extension Expense {
    public var category: ExpenseCategory {
        get { ExpenseCategory(rawValue: categoryRaw) ?? .other }
        set { categoryRaw = newValue.rawValue }
    }

    public var entry: SpendingEntry {
        SpendingEntry(date: date, amountMinor: amountMinor,
                      currencyCode: vehicle?.currencyCode ?? "", category: category)
    }
}
```

`MotloKit/Sources/MotloData/Garage.swift`:

```swift
//
//  Garage.swift
//  MotloData
//
//  The vehicles as the screens hold them: oldest first, as `@Query(sort: \Vehicle.createdAt)`
//  returns them.
//

import Foundation
import MotloDomain

extension Array where Element == Vehicle {
    /// The vehicle with this stored id, or the first one when it is gone —
    /// deleted here or on another device.
    public func selected(_ id: String) -> Vehicle? {
        first { $0.id.uuidString == id } ?? first
    }

    /// Without Pro only the oldest vehicle can change.
    public func isLocked(_ vehicle: Vehicle, isPro: Bool) -> Bool {
        guard let position = firstIndex(where: { $0.id == vehicle.id }) else { return false }
        return FreePlan.isLocked(position: position, isPro: isPro)
    }
}
```

`MotloKit/Sources/MotloData/ReceiptImage.swift`:

```swift
//
//  ReceiptImage.swift
//  MotloData
//
//  A receipt photo as it is kept: no longer than 2048 pixels on its longest
//  side, as a JPEG. Enough to read the smallest print, small enough to sync.
//

import Foundation
import ImageIO
import UniformTypeIdentifiers

public nonisolated enum ReceiptImage {
    /// The prepared JPEG, or nil when the data isn't an image.
    public static func prepare(_ data: Data, maxPixelSize: Int = 2048, quality: Double = 0.7) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(destination, image,
                                   [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return output as Data
    }
}
```

`MotloKit/Sources/MotloData/MotloStore.swift`:

```swift
//
//  MotloStore.swift
//  MotloData
//
//  The app's single store, kept in the App Group:
//
//    Vehicle   the car
//    Expense   something paid for it
//
//  One file, two ways of opening it. With Pro it mirrors to the owner's
//  private iCloud database; without, it stays on this device. SwiftData keeps
//  persistent history either way, so data entered before Pro uploads once sync
//  is turned on.
//
//  The schema is not versioned: motlo has never shipped, so the models change
//  freely. From the first App Store release on, this becomes a `VersionedSchema`
//  and further changes come with a `SchemaMigrationPlan`.
//
//  Models follow CloudKit's rules: every attribute has a default or is
//  optional, every relationship is optional and has an inverse, and there are
//  no unique constraints. Enums are stored as raw strings with typed accessors.
//

import Foundation
import SwiftData

public enum MotloStore {
    public static let appGroup = "group.com.motlo.app"
    public static let cloudKitContainer = "iCloud.com.motlo.app"

    public static var schema: Schema {
        Schema([Vehicle.self, Expense.self])
    }

    /// `cloud` mirrors to iCloud; `inMemory` is for tests and previews and never syncs.
    public static func container(cloud: Bool, inMemory: Bool = false) throws -> ModelContainer {
        let schema = schema
        let configuration = inMemory
            ? ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
            : ModelConfiguration(schema: schema, groupContainer: .identifier(appGroup),
                                 cloudKitDatabase: cloud ? .private(cloudKitContainer) : .none)
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}
```

- [ ] **Step 5: Testlerin geçtiğini gör**

Run: `cd MotloKit && swift test`
Expected: tüm testler PASS. `smallPhotosAreNotBlownUp` 300'den büyük dönerse `prepare` içinde `maxPixelSize` görüntünün kendi uzun kenarıyla sınırlanır: `kCGImageSourceThumbnailMaxPixelSize: min(maxPixelSize, longestEdge)` (uzun kenar `CGImageSourceCopyPropertiesAtIndex`'ten okunur) ve test yeniden koşulur.

- [ ] **Step 6: Lint ve commit**

```bash
cd /Users/dogukany/Documents/motlo && swiftlint
git add MotloKit && git commit -m "feat: Store vehicles and expenses, synced only when asked

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 4: Uygulama iskeleti, Pro ve iki kipli depo

**Files:**
- Create: `Shared/{Palette,Formatting,ExpenseCategory+Display,Links}.swift`, `motlo/{motloApp,RootView,StoreHost}.swift`, `motlo/Pro/PremiumStore.swift`, `motlo/Components/{Theme,PlateView,Cards,Dial,MascotBadge}.swift`, `motlo/Assets.xcassets/Mascot.imageset/{Contents.json,mascot@2x.png,mascot@3x.png}`, `motlo/Garage/GarageView.swift` (geçici), `motlo/Expenses/ExpensesView.swift` (geçici)
- Keep: `Config/motlo.storekit` (yıllık + ömür boyu; dokunma)

**Interfaces:**
- Consumes: `MotloStore.container(cloud:)`, `SyncPolicy`, `MinorUnits`, `CurrencyTotals`, `ExpenseCategory`
- Produces:
  - `Color.brand`, `Color.brandLight`, `Color.canvas`, `Color.surface`, `LinearGradient.brand`
  - `Money.format(_ minor: Int, currency: String) -> String`, `Money.format(_ totals: CurrencyTotals, fallback currency: String) -> String`, `Money.decimal(_:currency:) -> Decimal`, `Money.minor(_:currency:) -> Int`, `Money.name(_ currency: String) -> String`, `Money.symbol(_ currency: String) -> String`
  - `Distance.symbol: String`, `Distance.format(_ reading: Int) -> String`, `Date.short: String`
  - `ExpenseCategory.title: LocalizedStringResource`, `ExpenseCategory.systemImage: String`
  - `URL.privacy`, `URL.terms`, `URL.support`
  - `PremiumStore` (`isPro`, `activePlan`, `products`, `productsUnavailable`, `trialDays`, `isWorking`, `outcome`, `start()`, `loadProducts()`, `purchase(_:)`, `restore() -> Bool`), `PremiumStore.Plan.title`, `PremiumStore.Outcome.message`
  - `enum SyncState { local, cloud, cloudFailed }`, `EnvironmentValues.syncState`
  - `StoreHost<Content>(content:)`, `enum RootTab: String { garage, expenses }`, `RootView`
  - Bileşenler: `RowIcon(systemName:tint:)`, `View.figure()`, `FieldRow(title:suffix:field:)`, `PlateView(text:height:)`, `CardSection(title:content:)`, `Rows(_:row:)`, `EmptyRow(title:detail:action:perform:)`, `MoreLabel(title:)`, `Dial(symbol:title:value:caption:)`, `MascotBadge(size:)`
  - AppStorage anahtarları: `"selectedTab"` (`RootTab`), `"selectedVehicleID"` (String), `"expensesVehicleID"` (String, "" = tüm araçlar), `"isPro"` (Bool, `PremiumStore` içinde)

- [ ] **Step 1: Ortak biçimler**

`Shared/Palette.swift`:

```swift
//
//  Palette.swift
//  motlo
//
//  motlo's colours: the brand blue the Garage wears, the lighter blue its
//  gradient starts from (the icon's), and the neutral pair every screen sits on
//  — cooler and cleaner than the system's grouped grey.
//

import SwiftUI

extension Color {
    /// The fixed brand value. The asset catalogue's accent is close to it,
    /// adjusted for dark mode.
    static let brand = Color(red: 0x2E / 255, green: 0x6F / 255, blue: 0xE8 / 255)
    static let brandLight = Color(red: 0x4B / 255, green: 0x9D / 255, blue: 0xFD / 255)

    static let canvas = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.047, green: 0.051, blue: 0.063, alpha: 1)
            : UIColor(red: 0.949, green: 0.957, blue: 0.969, alpha: 1)
    })

    /// What a card is on that canvas.
    static let surface = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.105, green: 0.113, blue: 0.129, alpha: 1)
            : .white
    })
}

extension LinearGradient {
    /// The icon's blue, top to bottom. Only behind the mascot.
    static let brand = LinearGradient(colors: [.brandLight, .brand], startPoint: .top, endPoint: .bottom)
}
```

`Shared/Formatting.swift`:

```swift
//
//  Formatting.swift
//  motlo
//
//  Money, distances and dates as the owner reads them, in their locale.
//

import Foundation
import MotloDomain

enum Money {
    /// An amount stored in minor units: "₺4.200" when whole, "₺4.200,50" when not.
    static func format(_ minor: Int, currency: String) -> String {
        let digits = MinorUnits.fractionDigits(currency: currency)
        let shown = MinorUnits.isWhole(minor, fractionDigits: digits) ? 0 : digits
        return decimal(minor, currency: currency)
            .formatted(.currency(code: currency).precision(.fractionLength(shown)))
    }

    /// Sums in several currencies, largest first: "₺3.110 + €120". Never added together.
    static func format(_ totals: CurrencyTotals, fallback currency: String) -> String {
        guard !totals.isEmpty else { return format(0, currency: currency) }
        return totals
            .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
            .map { format($0.value, currency: $0.key) }
            .joined(separator: " + ")
    }

    /// A stored amount back as the number the owner typed.
    static func decimal(_ minor: Int, currency: String) -> Decimal {
        MinorUnits.decimal(minor, fractionDigits: MinorUnits.fractionDigits(currency: currency))
    }

    /// An entered amount in minor units.
    static func minor(_ amount: Decimal, currency: String) -> Int {
        MinorUnits.from(amount, fractionDigits: MinorUnits.fractionDigits(currency: currency))
    }

    /// "Turkish Lira (TRY)", for picking a vehicle's currency.
    static func name(_ currency: String) -> String {
        let name = Locale.current.localizedString(forCurrencyCode: currency) ?? currency
        return "\(name) (\(currency))"
    }

    /// "₺", "€", "US$".
    static func symbol(_ currency: String) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currency
        return formatter.currencySymbol
    }
}

/// Readings are stored as typed; the unit only labels them, from the region's
/// measurement system.
enum Distance {
    static var symbol: String {
        Locale.current.measurementSystem == .metric ? UnitLength.kilometers.symbol : UnitLength.miles.symbol
    }

    /// "48.213 km"
    static func format(_ reading: Int) -> String {
        "\(reading.formatted()) \(symbol)"
    }
}

extension Date {
    /// "7 Eki", with the year when it isn't this year.
    var short: String {
        Calendar.current.isDate(self, equalTo: .now, toGranularity: .year)
            ? formatted(.dateTime.day().month(.abbreviated))
            : formatted(.dateTime.day().month(.abbreviated).year())
    }
}
```

`Shared/ExpenseCategory+Display.swift`:

```swift
//
//  ExpenseCategory+Display.swift
//  motlo
//
//  What each category is called and shown with. The names are translated in
//  the String Catalog: "Tax" → "Vergi".
//

import MotloDomain
import SwiftUI

extension ExpenseCategory {
    var title: LocalizedStringResource {
        switch self {
        case .fuel: "Fuel"
        case .maintenance: "Maintenance"
        case .repair: "Repair"
        case .insurance: "Insurance"
        case .tax: "Tax"
        case .parking: "Parking"
        case .other: "Other"
        }
    }

    var systemImage: String {
        switch self {
        case .fuel: "fuelpump"
        case .maintenance: "wrench.and.screwdriver"
        case .repair: "hammer"
        case .insurance: "shield"
        case .tax: "building.columns"
        case .parking: "parkingsign"
        case .other: "ellipsis"
        }
    }
}
```

`Shared/Links.swift`:

```swift
//
//  Links.swift
//  motlo
//
//  motlo's pages on the web, kept in the separate motlo-web repository.
//

import Foundation

extension URL {
    static let privacy = URL(string: "https://motlo.app/privacy")!
    static let terms = URL(string: "https://motlo.app/terms")!
    static let support = URL(string: "https://motlo.app/support")!
}
```

- [ ] **Step 2: Bileşenler (a4aa0b7'den)**

`motlo/Components/Theme.swift`:

```swift
//
//  Theme.swift
//  motlo
//
//  The few shared looks. Everything else is a standard control: lists, sheets
//  and menus carry iOS's own appearance, in both light and dark.
//

import SwiftUI

/// A row's leading symbol, at a consistent size. Tinted when it carries a signal,
/// plain and secondary when it only says what kind of thing a row is.
struct RowIcon: View {
    let systemName: String
    var tint: Color?

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(tint ?? .secondary)
            .frame(width: 29, height: 29)
            .background {
                if let tint {
                    RoundedRectangle(cornerRadius: 8, style: .continuous).fill(tint.opacity(0.14))
                }
            }
            .accessibilityHidden(true)
    }
}

/// A figure that should line up and not jump as it changes.
extension View {
    func figure() -> some View {
        monospacedDigit().contentTransition(.numericText())
    }
}

/// A labelled field in a form: the label on the left, what you type on the
/// right, and its unit or currency after it. Not `LabeledContent`, which is for
/// values you only read — its content does not take taps.
struct FieldRow<Field: View>: View {
    let title: LocalizedStringKey
    var suffix: String?
    @ViewBuilder let field: Field

    var body: some View {
        HStack(spacing: 8) {
            Text(title).layoutPriority(1)
            field
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
            if let suffix {
                Text(suffix).foregroundStyle(.secondary)
            }
        }
    }
}
```

`motlo/Components/PlateView.swift`:

```swift
//
//  PlateView.swift
//  motlo
//
//  The vehicle's plate, drawn as the plate it is: white, black lettering, the
//  proportions of a European plate. No country band — plates differ from
//  country to country and motlo only shows what the owner typed. The width
//  follows from the height, so every plate comes out the same size.
//

import SwiftUI

struct PlateView: View {
    let text: String
    var height: CGFloat = 36

    /// Close to real plate lettering; ships with iOS.
    static let fontName = "DINAlternate-Bold"
    /// 520 × 110 mm.
    private static let aspectRatio = 520.0 / 110

    private var corner: CGFloat { height * 0.16 }

    var body: some View {
        Text(verbatim: text)
            .font(.custom(Self.fontName, fixedSize: height * 0.58))
            .foregroundStyle(Color.plateInk)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(.horizontal, height * 0.14)
            .frame(width: height * Self.aspectRatio, height: height)
            .background(.white)
            .clipShape(.rect(cornerRadius: corner))
            .overlay {
                RoundedRectangle(cornerRadius: corner)
                    .strokeBorder(Color.plateInk.opacity(0.85), lineWidth: max(1, height * 0.03))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Plate \(text)"))
    }
}

// A plate is a physical object: its colours don't follow the theme.
private extension Color {
    static let plateInk = Color(red: 0.11, green: 0.11, blue: 0.12)
}
```

`motlo/Components/Cards.swift`:

```swift
//
//  Cards.swift
//  motlo
//
//  A titled card of rows on the canvas, the way a grouped list draws one, and
//  the rows that go in it.
//

import SwiftUI

struct CardSection<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.horizontal, 20)

            VStack(spacing: 0) { content }
                .background(Color.surface, in: .rect(cornerRadius: 16, style: .continuous))
                .padding(.horizontal, 16)
        }
    }
}

/// Rows with a hairline between them, like a list's.
struct Rows<Element: Identifiable, Row: View>: View {
    let elements: [Element]
    @ViewBuilder let row: (Element) -> Row

    init(_ elements: [Element], @ViewBuilder row: @escaping (Element) -> Row) {
        self.elements = elements
        self.row = row
    }

    var body: some View {
        ForEach(Array(elements.enumerated()), id: \.element.id) { index, element in
            if index > 0 { Divider().padding(.leading, 16) }
            row(element)
        }
    }
}

struct EmptyRow: View {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    var action: LocalizedStringKey?
    var perform: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline.weight(.medium))
            Text(detail)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let action {
                Button(action, action: perform)
                    .font(.subheadline.weight(.medium))
                    .padding(.top, 4)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct MoreLabel: View {
    let title: LocalizedStringKey

    var body: some View {
        HStack {
            Text(title).font(.subheadline.weight(.medium)).foregroundStyle(.tint)
            Spacer()
            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(.rect)
    }
}
```

`motlo/Components/Dial.swift`:

```swift
//
//  Dial.swift
//  motlo
//
//  A gauge in the Garage's blue header: what it measures, where it stands, and
//  the line under it that says since when or compared to what.
//

import SwiftUI

struct Dial: View {
    let symbol: String
    let title: String
    let value: String
    var caption: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 5) {
                Image(systemName: symbol).font(.caption2.weight(.semibold))
                Text(verbatim: title)
                    .font(.caption2.weight(.semibold))
                    .textCase(.uppercase)
                    .kerning(0.4)
            }
            .foregroundStyle(.white.opacity(0.8))
            Text(verbatim: value)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
                .figure()
                .minimumScaleFactor(0.6)
            Text(verbatim: caption ?? " ")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.7))
        }
        .lineLimit(1)
        .padding(.horizontal, 13)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.16), in: .rect(cornerRadius: 16, style: .continuous))
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
```

`motlo/Components/MascotBadge.swift`:

```swift
//
//  MascotBadge.swift
//  motlo
//
//  The smiling car on the icon's blue. Only in empty states; the paywall shows
//  the car on its own gradient.
//

import SwiftUI

struct MascotBadge: View {
    var size: CGFloat = 112

    var body: some View {
        Image("Mascot")
            .resizable()
            .scaledToFit()
            .padding(size * 0.12)
            .frame(width: size, height: size)
            .background(LinearGradient.brand, in: .rect(cornerRadius: size * 0.28, style: .continuous))
            .accessibilityHidden(true)
    }
}
```

- [ ] **Step 3: Maskot görseli**

```bash
cd /Users/dogukany/Documents/motlo
mkdir -p motlo/Assets.xcassets/Mascot.imageset
SCRATCH=$(mktemp -d)
qlmanage -t -s 480 -o "$SCRATCH" design/expenses/car.svg >/dev/null 2>&1
cp "$SCRATCH/car.svg.png" motlo/Assets.xcassets/Mascot.imageset/mascot@3x.png
sips -z 320 320 "$SCRATCH/car.svg.png" --out motlo/Assets.xcassets/Mascot.imageset/mascot@2x.png >/dev/null
sips -g hasAlpha motlo/Assets.xcassets/Mascot.imageset/mascot@3x.png
```

Expected: `hasAlpha: yes`. (Kaynak 160 pt'lik bir görsel; @3x 480 px, @2x 320 px.)

`motlo/Assets.xcassets/Mascot.imageset/Contents.json`:

```json
{
  "images" : [
    { "idiom" : "universal", "scale" : "1x" },
    { "filename" : "mascot@2x.png", "idiom" : "universal", "scale" : "2x" },
    { "filename" : "mascot@3x.png", "idiom" : "universal", "scale" : "3x" }
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}
```

- [ ] **Step 4: PremiumStore**

`motlo/Pro/PremiumStore.swift`:

```swift
//
//  PremiumStore.swift
//  motlo
//
//  motlo Pro with StoreKit 2: a yearly subscription with a week's free trial and
//  a one-time lifetime unlock; either unlocks Pro. Pro lifts the one-vehicle
//  limit (see `FreePlan`) and turns on iCloud sync (see `SyncPolicy`). The last
//  known state is kept so the right store opens on the first frame, before the
//  App Store answers.
//

import Foundation
import Observation
import StoreKit

@MainActor
@Observable
final class PremiumStore {
    enum Plan: String, CaseIterable {
        case yearly = "com.motlo.app.pro.yearly"
        case lifetime = "com.motlo.app.pro.lifetime"
    }

    /// What the paywall says after an attempt.
    enum Outcome {
        case pending, failed, unavailable
    }

    private(set) var isPro: Bool
    /// The plan that unlocks Pro, when known.
    private(set) var activePlan: Plan?
    private(set) var products: [Plan: Product] = [:]
    /// The App Store gave no products: offline, or not set up yet.
    private(set) var productsUnavailable = false
    /// The yearly plan's free trial, while this Apple Account can still take it.
    private(set) var trialDays: Int?
    /// A purchase or restore is in flight.
    private(set) var isWorking = false
    var outcome: Outcome?

    #if DEBUG
    /// Launching with `-motloPro` unlocks Pro without a purchase, to try Pro in the simulator.
    private static let forcesPro = CommandLine.arguments.contains("-motloPro")
    #else
    private static let forcesPro = false
    #endif

    init() {
        isPro = UserDefaults.standard.bool(forKey: "isPro") || Self.forcesPro
    }

    /// Called once at launch. Listens for transactions that arrive on their own
    /// (renewals, Ask to Buy, purchases on another device) and checks what is owned.
    func start() async {
        Task {
            for await result in Transaction.updates {
                await result.unsafePayloadValue.finish()
                await refresh()
            }
        }
        await refresh()
    }

    func loadProducts() async {
        guard products.isEmpty else { return }
        let loaded = (try? await Product.products(for: Plan.allCases.map(\.rawValue))) ?? []
        productsUnavailable = loaded.isEmpty
        products = Dictionary(uniqueKeysWithValues: loaded.compactMap { product in
            Plan(rawValue: product.id).map { ($0, product) }
        })
        if let yearly = products[.yearly], let offer = yearly.subscription?.introductoryOffer,
           await yearly.subscription?.isEligibleForIntroOffer == true {
            trialDays = offer.period.days
        }
    }

    func purchase(_ plan: Plan) async {
        guard let product = products[plan] else {
            outcome = .unavailable
            return
        }
        isWorking = true
        defer { isWorking = false }
        do {
            switch try await product.purchase() {
            case let .success(result):
                // Finished either way so it doesn't come back on every launch;
                // only a verified one unlocks.
                await result.unsafePayloadValue.finish()
                if case .unverified = result {
                    outcome = .failed
                } else {
                    await refresh()
                }
            case .pending:
                outcome = .pending
            case .userCancelled:
                break
            @unknown default:
                outcome = .failed
            }
        } catch {
            outcome = .failed
        }
    }

    /// Asks the App Store for this account's purchases; true when Pro is unlocked.
    @discardableResult
    func restore() async -> Bool {
        isWorking = true
        defer { isWorking = false }
        try? await AppStore.sync()
        await refresh()
        return isPro
    }

    private func refresh() async {
        var plan: Plan?
        for await result in Transaction.currentEntitlements {
            guard case let .verified(transaction) = result, transaction.revocationDate == nil,
                  let owned = Plan(rawValue: transaction.productID) else { continue }
            // Lifetime wins over a subscription bought before it.
            if plan != .lifetime { plan = owned }
        }
        activePlan = plan
        isPro = plan != nil || Self.forcesPro
        UserDefaults.standard.set(plan != nil, forKey: "isPro")
    }
}

extension PremiumStore.Plan {
    var title: LocalizedStringResource {
        switch self {
        case .yearly: "Yearly"
        case .lifetime: "Lifetime"
        }
    }
}

extension PremiumStore.Outcome {
    var message: LocalizedStringResource {
        switch self {
        case .pending: "Waiting for approval. Pro unlocks as soon as the purchase goes through."
        case .failed: "The purchase didn't go through. Please try again."
        case .unavailable: "The App Store can't be reached right now. Please try again later."
        }
    }
}

extension Product.SubscriptionPeriod {
    var days: Int {
        switch unit {
        case .day: value
        case .week: value * 7
        case .month: value * 30
        case .year: value * 365
        @unknown default: value
        }
    }
}
```

- [ ] **Step 5: İki kipli depo, kök ve giriş noktası**

`motlo/StoreHost.swift`:

```swift
//
//  StoreHost.swift
//  motlo
//
//  Opens the store the way Pro says — mirrored to iCloud or kept on this
//  device — and reopens it when Pro starts or ends. The screens are let go
//  before the new container opens, so the file is never open twice.
//

import MotloData
import MotloDomain
import SwiftData
import SwiftUI

/// What Settings says about sync.
enum SyncState: Equatable {
    /// Free plan: only on this device.
    case local
    /// Pro: mirrored to the private iCloud database.
    case cloud
    /// Pro, but the synced store didn't open; working on this device for now.
    case cloudFailed
}

extension EnvironmentValues {
    @Entry var syncState = SyncState.local
}

struct StoreHost<Content: View>: View {
    @Environment(PremiumStore.self) private var premium
    @ViewBuilder let content: () -> Content
    @State private var store: OpenStore?

    var body: some View {
        Group {
            if let store {
                content()
                    .modelContainer(store.container)
                    .environment(\.syncState, store.state)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.canvas)
            }
        }
        .task(id: premium.isPro) {
            await open(cloud: SyncPolicy.isCloudEnabled(isPro: premium.isPro))
        }
    }

    private func open(cloud: Bool) async {
        if store?.requestedCloud == cloud { return }
        if store != nil {
            store = nil
            // A frame for the screens holding the old container to go away.
            try? await Task.sleep(for: .milliseconds(150))
        }
        store = OpenStore.open(cloud: cloud)
    }
}

private struct OpenStore {
    let container: ModelContainer
    let requestedCloud: Bool
    let state: SyncState

    static func open(cloud: Bool) -> OpenStore {
        guard cloud else { return OpenStore(container: local(), requestedCloud: false, state: .local) }
        if let container = try? MotloStore.container(cloud: true) {
            return OpenStore(container: container, requestedCloud: true, state: .cloud)
        }
        return OpenStore(container: local(), requestedCloud: true, state: .cloudFailed)
    }

    private static func local() -> ModelContainer {
        do {
            return try MotloStore.container(cloud: false)
        } catch {
            // Without the store there is nothing meaningful to show.
            fatalError("motlo: data store could not be opened: \(error)")
        }
    }
}
```

`motlo/RootView.swift`:

```swift
//
//  RootView.swift
//  motlo
//
//  The two tabs. The selected vehicle is shared between them through
//  `selectedVehicleID`; the Expenses tab's vehicle filter through `expensesVehicleID`.
//

import SwiftUI

enum RootTab: String {
    case garage, expenses
}

struct RootView: View {
    @AppStorage("selectedTab") private var tab = RootTab.garage

    var body: some View {
        TabView(selection: $tab) {
            GarageView()
                .tabItem { Label("Garage", systemImage: "car.fill") }
                .tag(RootTab.garage)
            ExpensesView()
                .tabItem { Label("Expenses", systemImage: "list.bullet.rectangle") }
                .tag(RootTab.expenses)
        }
    }
}
```

`motlo/motloApp.swift`:

```swift
//
//  MotloApp.swift
//  motlo
//
//  Entry point: Pro first, because whether the store syncs depends on it, then
//  the store, then the tabs. Everything that isn't a screen lives in MotloKit.
//

import SwiftUI

@main
struct MotloApp: App {
    @State private var premium = PremiumStore()

    var body: some Scene {
        WindowGroup {
            StoreHost { RootView() }
                .environment(premium)
                .task { await premium.start() }
        }
    }
}
```

Geçici ekranlar (Task 8 ve 9'da tamamen değiştirilir):

`motlo/Garage/GarageView.swift`:

```swift
import SwiftUI

struct GarageView: View {
    var body: some View {
        NavigationStack { Color.canvas.navigationTitle("Garage") }
    }
}
```

`motlo/Expenses/ExpensesView.swift`:

```swift
import SwiftUI

struct ExpensesView: View {
    var body: some View {
        NavigationStack { Color.canvas.navigationTitle("Expenses") }
    }
}
```

- [ ] **Step 6: Derle, çalıştır, gör**

```bash
cd /Users/dogukany/Documents/motlo
xcodebuild -project motlo.xcodeproj -scheme motlo -destination 'id=1CF425A8-239C-4001-BF72-D69694FDA3FE' -derivedDataPath build/sim build -quiet
xcrun simctl uninstall 1CF425A8-239C-4001-BF72-D69694FDA3FE com.motlo.app
xcrun simctl install 1CF425A8-239C-4001-BF72-D69694FDA3FE build/sim/Build/Products/Debug-iphonesimulator/motlo.app
xcrun simctl launch 1CF425A8-239C-4001-BF72-D69694FDA3FE com.motlo.app -AppleLanguages "(tr)" -AppleLocale tr_TR
xcrun simctl io 1CF425A8-239C-4001-BF72-D69694FDA3FE screenshot build/task4.png
```

Expected: `BUILD SUCCEEDED`; ekran görüntüsünde iki sekme (Garaj ve Masraflar henüz İngilizce olabilir), çökme yok. `-motloPro` ile tekrar başlatıldığında da açılır (iCloud kipinde depo).

- [ ] **Step 7: Lint ve commit**

```bash
swiftlint
git add Shared motlo Config && git commit -m "feat: Open the store by plan and lay out the two tabs

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 5: Paywall ve Ayarlar

**Files:**
- Create: `motlo/Pro/PaywallView.swift`, `motlo/Settings/SettingsView.swift`

**Interfaces:**
- Consumes: `PremiumStore`, `SyncState`/`\.syncState`, `MotloStore.cloudKitContainer`, `LinearGradient.brand`, `Color.surface/.canvas`, `URL.privacy/terms/support`, `View.figure()`
- Produces: `PaywallView()`, `SettingsView()` (her ikisi kendi `NavigationStack`'iyle, sheet olarak sunulur)

- [ ] **Step 1: Paywall**

`motlo/Pro/PaywallView.swift`:

```swift
//
//  PaywallView.swift
//  motlo
//
//  The one upgrade screen, shown where Pro is reached: a second vehicle, a
//  locked vehicle, and the Pro and iCloud rows in Settings. Price, period and
//  renewal sit right under the button, as App Review asks.
//

import StoreKit
import SwiftUI

struct PaywallView: View {
    @Environment(PremiumStore.self) private var premium
    @Environment(\.dismiss) private var dismiss
    @State private var plan = PremiumStore.Plan.yearly

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                header
                VStack(spacing: 22) {
                    features
                    plans
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 22)
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color.canvas)
        .overlay(alignment: .topTrailing) { closeButton }
        .safeAreaInset(edge: .bottom) { purchaseArea }
        .task { await premium.loadProducts() }
        .onAppear { premium.outcome = nil }
        .onChange(of: premium.isPro) { _, isPro in
            if isPro { dismiss() }
        }
    }

    // MARK: - Content

    private var header: some View {
        VStack(spacing: 6) {
            Image("Mascot")
                .resizable()
                .scaledToFit()
                .frame(width: 128)
                .accessibilityHidden(true)
            Text(verbatim: "motlo Pro")
                .font(.largeTitle.weight(.heavy))
            Text("Your first car and its expenses are always free. Pro is for every car in the household, on every device.")
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundStyle(.white.opacity(0.9))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 28)
        .padding(.top, 40)
        .padding(.bottom, 28)
        .frame(maxWidth: .infinity)
        .background(LinearGradient.brand)
    }

    private var closeButton: some View {
        Button { dismiss() } label: {
            Image(systemName: "xmark")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(.white.opacity(0.22), in: .circle)
        }
        .accessibilityLabel(Text("Close"))
        .padding(16)
    }

    private var features: some View {
        VStack(spacing: 0) {
            Feature(systemImage: "car.2", title: "Unlimited vehicles",
                    detail: "Every car in the household in one place.")
            Divider().padding(.leading, 52)
            Feature(systemImage: "icloud", title: "iCloud sync",
                    detail: "Your cars and expenses on all your iPhones, in your own iCloud.")
        }
        .background(Color.surface, in: .rect(cornerRadius: 16, style: .continuous))
    }

    @ViewBuilder
    private var plans: some View {
        if premium.productsUnavailable {
            VStack(spacing: 8) {
                Text("Prices couldn't be loaded.").foregroundStyle(.secondary)
                Button("Try Again") { Task { await premium.loadProducts() } }
            }
            .frame(height: 120)
        } else if premium.products.isEmpty {
            ProgressView().frame(height: 120)
        } else {
            HStack(spacing: 10) {
                ForEach(PremiumStore.Plan.allCases, id: \.self) { option in
                    if let product = premium.products[option] {
                        PlanCard(plan: option, product: product,
                                 trialDays: option == .yearly ? premium.trialDays : nil,
                                 isSelected: plan == option) { plan = option }
                    }
                }
            }
        }
    }

    // MARK: - Purchase

    private var purchaseArea: some View {
        VStack(spacing: 10) {
            Button {
                Task { await premium.purchase(plan) }
            } label: {
                Group {
                    if premium.isWorking {
                        ProgressView()
                    } else if plan == .yearly, premium.trialDays != nil {
                        Text("Start Free Trial")
                    } else {
                        Text("Continue")
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .disabled(premium.isWorking || premium.products[plan] == nil)

            if let terms {
                Text(terms)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            if let outcome = premium.outcome {
                Text(outcome.message)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            HStack(spacing: 16) {
                Button("Restore Purchases") { Task { await premium.restore() } }
                Link("Terms of Use", destination: .terms)
                Link("Privacy Policy", destination: .privacy)
            }
            .font(.caption)
            .disabled(premium.isWorking)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .background(.bar)
    }

    private var terms: String? {
        guard let price = premium.products[plan]?.displayPrice else { return nil }
        return switch plan {
        case .yearly:
            if let days = premium.trialDays {
                String(localized: "\(days) days free, then \(price) a year. Cancel anytime in Settings.")
            } else {
                String(localized: "\(price) a year. Renews automatically until you cancel in Settings.")
            }
        case .lifetime: String(localized: "\(price) once. No subscription.")
        }
    }
}

private struct Feature: View {
    let systemImage: String
    let title: LocalizedStringKey
    let detail: LocalizedStringKey

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(.tint)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold))
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
    }
}

private struct PlanCard: View {
    let plan: PremiumStore.Plan
    let product: Product
    let trialDays: Int?
    let isSelected: Bool
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            VStack(alignment: .leading, spacing: 4) {
                Text(plan.title).font(.subheadline.weight(.semibold))
                Text(badge)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(trialDays != nil ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                Text(product.displayPrice)
                    .font(.title3.weight(.bold))
                    .figure()
                    .padding(.top, 6)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Color.surface, in: .rect(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(Color(.separator)),
                                  lineWidth: isSelected ? 2 : 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var badge: String {
        switch plan {
        case .yearly:
            if let trialDays { String(localized: "\(trialDays) days free") } else { String(localized: "Billed yearly") }
        case .lifetime: String(localized: "One-time")
        }
    }

    private var detail: String {
        switch plan {
        case .yearly:
            String(localized: "about \((product.price / 12).formatted(product.priceFormatStyle)) a month")
        case .lifetime:
            String(localized: "No subscription")
        }
    }
}
```

- [ ] **Step 2: Ayarlar**

`motlo/Settings/SettingsView.swift`:

```swift
//
//  SettingsView.swift
//  motlo
//
//  A small sheet from the Garage: Pro, where the data lives, and the legal
//  pages. Language comes from iOS Settings and distances from the region, so
//  neither has a switch here.
//

import CloudKit
import MotloData
import StoreKit
import SwiftUI

struct SettingsView: View {
    @Environment(PremiumStore.self) private var premium
    @Environment(\.syncState) private var syncState
    @Environment(\.dismiss) private var dismiss
    @State private var showingPaywall = false
    @State private var managingSubscription = false
    @State private var nothingRestored = false
    @State private var account: CKAccountStatus?

    var body: some View {
        NavigationStack {
            Form {
                Section { proRow }

                Section {
                    iCloudRow
                } header: {
                    Text(verbatim: "iCloud")
                } footer: {
                    iCloudFooter
                }

                Section {
                    Button("Restore Purchases") {
                        Task { nothingRestored = await !premium.restore() }
                    }
                    .disabled(premium.isWorking)
                    Link("Support", destination: .support)
                    Link("Privacy Policy", destination: .privacy)
                    Link("Terms of Use", destination: .terms)
                } footer: {
                    Text(verbatim: "motlo \(version)")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(isPresented: $showingPaywall) { PaywallView() }
            .manageSubscriptionsSheet(isPresented: $managingSubscription)
            .alert("No purchases to restore", isPresented: $nothingRestored) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("This Apple Account hasn't bought motlo Pro.")
            }
            .task(id: syncState) {
                guard syncState == .cloud else { return }
                account = try? await CKContainer(identifier: MotloStore.cloudKitContainer).accountStatus()
            }
        }
    }

    @ViewBuilder
    private var proRow: some View {
        if premium.isPro {
            LabeledContent {
                if let plan = premium.activePlan { Text(plan.title) }
            } label: {
                Label { Text(verbatim: "motlo Pro") } icon: { Image(systemName: "checkmark.seal.fill") }
            }
            if premium.activePlan == .yearly {
                Button("Manage Subscription") { managingSubscription = true }
            }
        } else {
            Button { showingPaywall = true } label: {
                HStack(spacing: 14) {
                    MascotBadge(size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: "motlo Pro").font(.body.weight(.semibold))
                        Text("Unlimited vehicles and iCloud sync.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .foregroundStyle(.primary)
        }
    }

    @ViewBuilder
    private var iCloudRow: some View {
        switch syncState {
        case .local:
            Button { showingPaywall = true } label: {
                LabeledContent {
                    Text("Sync with Pro").foregroundStyle(.tint)
                } label: {
                    Label("Only on this iPhone", systemImage: "iphone")
                }
            }
            .foregroundStyle(.primary)
        case .cloud:
            switch account {
            case .noAccount:
                Label("Not signed in to iCloud", systemImage: "exclamationmark.icloud")
            case .restricted, .temporarilyUnavailable, .couldNotDetermine:
                Label("iCloud isn't available right now", systemImage: "exclamationmark.icloud")
            default:
                Label("Syncing with iCloud", systemImage: "checkmark.icloud")
            }
        case .cloudFailed:
            Label("Couldn't connect to iCloud", systemImage: "exclamationmark.icloud")
        }
    }

    @ViewBuilder
    private var iCloudFooter: some View {
        switch syncState {
        case .local:
            Text("Your cars and expenses are kept on this iPhone. With Pro they sync through your own iCloud.")
        case .cloud:
            if account == .noAccount {
                Text("Sign in to iCloud in iOS Settings. Until then everything is kept on this iPhone.")
            } else {
                Text("Your cars and expenses are in your private iCloud. motlo can't see them.")
            }
        case .cloudFailed:
            Text("Everything is safe on this iPhone. motlo tries iCloud again the next time it opens.")
        }
    }

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? ""
        let build = info?["CFBundleVersion"] as? String ?? ""
        return "\(short) (\(build))"
    }
}
```

- [ ] **Step 3: Derle**

Run: `xcodebuild -project motlo.xcodeproj -scheme motlo -destination 'id=1CF425A8-239C-4001-BF72-D69694FDA3FE' -derivedDataPath build/sim build -quiet`
Expected: `BUILD SUCCEEDED`, uyarı yok. (Görsel doğrulama Task 8'de dişli ve ikinci araç üzerinden.)

- [ ] **Step 4: Lint ve commit**

```bash
swiftlint
git add motlo && git commit -m "feat: Offer Pro for more cars and iCloud sync, and show where data lives

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 6: Araç düzenleyici

**Files:**
- Create: `motlo/Vehicles/VehicleEditor.swift`, `motlo/Vehicles/CurrencyPicker.swift`

**Interfaces:**
- Consumes: `Vehicle` (Task 3), `Money.name`, `Distance.symbol`, `FieldRow`, `String.trimmed/nonEmpty`
- Produces: `VehicleEditor(vehicle: Vehicle?, onSave: (Vehicle) -> Void = { _ in })`, `CurrencyPicker(code: Binding<String>)`

- [ ] **Step 1: Para birimi seçici**

`motlo/Vehicles/CurrencyPicker.swift`:

```swift
//
//  CurrencyPicker.swift
//  motlo
//
//  Every currency, the region's own first, searchable by name or code.
//

import MotloData
import SwiftUI

struct CurrencyPicker: View {
    @Binding var code: String
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    private static let all: [String] = {
        let local = Vehicle.localCurrencyCode
        let others = Locale.commonISOCurrencyCodes
            .filter { $0 != local }
            .sorted { Money.name($0).localizedStandardCompare(Money.name($1)) == .orderedAscending }
        return [local] + others
    }()

    var body: some View {
        List(filtered, id: \.self) { candidate in
            Button {
                code = candidate
                dismiss()
            } label: {
                HStack {
                    Text(Money.name(candidate)).foregroundStyle(.primary)
                    Spacer()
                    if candidate == code {
                        Image(systemName: "checkmark").foregroundStyle(.tint)
                    }
                }
            }
        }
        .searchable(text: $search, prompt: Text("Search currencies"))
        .navigationTitle("Currency")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var filtered: [String] {
        guard let query = search.nonEmpty else { return Self.all }
        return Self.all.filter { Money.name($0).localizedCaseInsensitiveContains(query) }
    }
}
```

- [ ] **Step 2: Araç formu**

`motlo/Vehicles/VehicleEditor.swift`:

```swift
//
//  VehicleEditor.swift
//  motlo
//
//  Adds a vehicle or edits one. Only the make is required. The currency is
//  fixed once the vehicle has expenses, so totals never mix currencies.
//  Deleting asks first: the expenses go with it, on every synced device.
//

import MotloData
import MotloDomain
import SwiftData
import SwiftUI

struct VehicleEditor: View {
    let vehicle: Vehicle?
    var onSave: (Vehicle) -> Void = { _ in }

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var make = ""
    @State private var model = ""
    @State private var modelYear: Int?
    @State private var nickname = ""
    @State private var plate = ""
    @State private var odometer: Int?
    @State private var currencyCode = Vehicle.localCurrencyCode
    @State private var confirmingDeletion = false
    @State private var saveFailed = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Make", text: $make, prompt: Text(verbatim: "Toyota"))
                    TextField("Model", text: $model, prompt: Text(verbatim: "Corolla"))
                    TextField("Year", value: $modelYear, format: .number.grouping(.never))
                        .keyboardType(.numberPad)
                }
                Section {
                    TextField("Nickname", text: $nickname, prompt: Text("Optional"))
                    TextField("Plate", text: $plate, prompt: Text("Optional"))
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                }
                Section {
                    FieldRow(title: "Odometer", suffix: Distance.symbol) {
                        TextField("Odometer", value: $odometer, format: .number, prompt: Text(verbatim: "0"))
                            .keyboardType(.numberPad)
                    }
                    NavigationLink {
                        CurrencyPicker(code: $currencyCode)
                    } label: {
                        LabeledContent("Currency", value: Money.name(currencyCode))
                    }
                    .disabled(vehicle?.canChangeCurrency == false)
                } footer: {
                    if vehicle?.canChangeCurrency == false {
                        Text("The currency can't change once the vehicle has expenses.")
                    }
                }
                if vehicle != nil {
                    Section {
                        Button("Delete Vehicle", role: .destructive) { confirmingDeletion = true }
                    }
                }
            }
            .navigationTitle(vehicle == nil ? "New Vehicle" : "Edit Vehicle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(make.nonEmpty == nil)
                }
            }
            .confirmationDialog("Delete this vehicle?", isPresented: $confirmingDeletion, titleVisibility: .visible) {
                Button("Delete Vehicle and Expenses", role: .destructive, action: delete)
            } message: {
                Text("Its expenses are deleted too, on every device that syncs with it.")
            }
            .alert("Couldn't save", isPresented: $saveFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Please try again.")
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        guard let vehicle else { return }
        make = vehicle.make
        model = vehicle.model ?? ""
        modelYear = vehicle.modelYear
        nickname = vehicle.nickname ?? ""
        plate = vehicle.plate ?? ""
        odometer = vehicle.odometer
        currencyCode = vehicle.currencyCode
    }

    private func save() {
        let target = vehicle ?? Vehicle()
        if vehicle == nil { context.insert(target) }
        target.make = make.trimmed
        target.model = model.nonEmpty
        target.modelYear = modelYear
        target.nickname = nickname.nonEmpty
        target.plate = plate.nonEmpty?.uppercased()
        target.odometer = odometer.flatMap { $0 > 0 ? $0 : nil }
        if target.canChangeCurrency { target.currencyCode = currencyCode }
        do {
            try context.save()
            onSave(target)
            dismiss()
        } catch {
            context.rollback()
            saveFailed = true
        }
    }

    private func delete() {
        guard let vehicle else { return }
        context.delete(vehicle)
        try? context.save()
        dismiss()
    }
}
```

- [ ] **Step 3: Derle**

Run: `xcodebuild -project motlo.xcodeproj -scheme motlo -destination 'id=1CF425A8-239C-4001-BF72-D69694FDA3FE' -derivedDataPath build/sim build -quiet`
Expected: `BUILD SUCCEEDED`.

- [ ] **Step 4: Lint ve commit**

```bash
swiftlint
git add motlo && git commit -m "feat: Add and edit a vehicle, its odometer and currency

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 7: Masraf düzenleyici ve fiş

**Files:**
- Create: `motlo/Expenses/ExpenseEditor.swift`, `motlo/Expenses/ReceiptField.swift`, `motlo/Expenses/CameraPicker.swift`
- Modify: `Config/Info.plist` (kamera izni), `motlo/InfoPlist.xcstrings` (izin metninin Türkçesi)

**Interfaces:**
- Consumes: `Vehicle`, `Expense`, `Vehicle.noteReading`, `[Vehicle].isLocked`, `ReceiptImage.prepare`, `Money.*`, `Distance.symbol`, `ExpenseCategory.title/systemImage`, `FieldRow`, `PremiumStore.isPro`
- Produces: `ExpenseEditor(vehicle: Vehicle, expense: Expense?)`, `ReceiptField(data: Binding<Data?>)`, `CameraPicker(onPick: (UIImage) -> Void)`

- [ ] **Step 1: Kamera**

`motlo/Expenses/CameraPicker.swift`:

```swift
//
//  CameraPicker.swift
//  motlo
//
//  The system camera, for photographing a receipt on the spot. SwiftUI has no
//  camera view of its own, so this wraps UIKit's.
//

import SwiftUI
import UIKit

struct CameraPicker: UIViewControllerRepresentable {
    let onPick: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker

        init(parent: CameraPicker) {
            self.parent = parent
        }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { parent.onPick(image) }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
```

`Config/Info.plist` (tamamı):

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>NSCameraUsageDescription</key>
	<string>Take a photo of a receipt to keep it with the expense.</string>
	<key>UIBackgroundModes</key>
	<array>
		<string>remote-notification</string>
	</array>
</dict>
</plist>
```

`motlo/InfoPlist.xcstrings` içinde `"strings"` sözlüğüne ekle (mevcut `CFBundleDisplayName`/`CFBundleName` girdileri kalır):

```json
    "NSCameraUsageDescription" : {
      "comment" : "Privacy - Camera Usage Description",
      "extractionState" : "extracted_with_value",
      "localizations" : {
        "en" : {
          "stringUnit" : {
            "state" : "new",
            "value" : "Take a photo of a receipt to keep it with the expense."
          }
        },
        "tr" : {
          "stringUnit" : {
            "state" : "translated",
            "value" : "Fişin fotoğrafını çekip masrafla birlikte saklamak için."
          }
        }
      }
    },
```

- [ ] **Step 2: Fiş alanı**

`motlo/Expenses/ReceiptField.swift`:

```swift
//
//  ReceiptField.swift
//  motlo
//
//  A receipt for an expense: photographed or picked from Photos, shrunk to
//  what is worth keeping (see `ReceiptImage`), shown as a thumbnail that opens
//  full screen. An image that can't be read is quietly not added.
//

import MotloData
import PhotosUI
import SwiftUI

struct ReceiptField: View {
    @Binding var data: Data?

    @State private var photo: PhotosPickerItem?
    @State private var choosingPhoto = false
    @State private var usingCamera = false
    @State private var viewing = false
    @State private var isPreparing = false

    var body: some View {
        Group {
            if let data, let image = UIImage(data: data) {
                HStack(spacing: 12) {
                    Button { viewing = true } label: {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 56, height: 56)
                            .clipShape(.rect(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Receipt"))
                    Text("Receipt")
                    Spacer()
                    Button("Remove", role: .destructive) { self.data = nil }
                        .buttonStyle(.borderless)
                }
            } else if isPreparing {
                HStack {
                    Text("Adding receipt…").foregroundStyle(.secondary)
                    Spacer()
                    ProgressView()
                }
            } else {
                Menu {
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button("Take Photo", systemImage: "camera") { usingCamera = true }
                    }
                    Button("Choose from Photos", systemImage: "photo.on.rectangle") { choosingPhoto = true }
                } label: {
                    Label("Add Receipt", systemImage: "doc.text.viewfinder")
                }
            }
        }
        .photosPicker(isPresented: $choosingPhoto, selection: $photo, matching: .images)
        .fullScreenCover(isPresented: $usingCamera) {
            CameraPicker { image in
                let raw = image.jpegData(compressionQuality: 1)
                Task { await use(raw) }
            }
            .ignoresSafeArea()
        }
        .sheet(isPresented: $viewing) { ReceiptViewer(data: data) }
        .onChange(of: photo) { _, item in
            guard let item else { return }
            photo = nil
            Task { await use(try? await item.loadTransferable(type: Data.self)) }
        }
    }

    private func use(_ raw: Data?) async {
        guard let raw else { return }
        isPreparing = true
        defer { isPreparing = false }
        let prepared = await Task.detached(priority: .userInitiated) { ReceiptImage.prepare(raw) }.value
        if let prepared { data = prepared }
    }
}

private struct ReceiptViewer: View {
    let data: Data?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if let data, let image = UIImage(data: data) {
                    Image(uiImage: image).resizable().scaledToFit()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.black)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
```

- [ ] **Step 3: Masraf formu**

`motlo/Expenses/ExpenseEditor.swift`:

```swift
//
//  ExpenseEditor.swift
//  motlo
//
//  Adds an expense or edits one. The amount comes first and the keyboard opens
//  with it; the category is one tap, defaulting to whatever this vehicle was
//  last spent on. A reading entered here moves the vehicle's odometer forward.
//

import MotloData
import MotloDomain
import SwiftData
import SwiftUI

struct ExpenseEditor: View {
    let expense: Expense?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(PremiumStore.self) private var premium
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @State private var vehicle: Vehicle
    @State private var amount: Decimal?
    @State private var category: ExpenseCategory
    @State private var date = Date.now
    @State private var odometer: Int?
    @State private var notes = ""
    @State private var receipt: Data?
    @State private var saveFailed = false
    @FocusState private var amountFocused: Bool

    init(vehicle: Vehicle, expense: Expense?) {
        self.expense = expense
        _vehicle = State(initialValue: expense?.vehicle ?? vehicle)
        _category = State(initialValue: expense?.category ?? vehicle.sortedExpenses.first?.category ?? .fuel)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    amountField
                    if expense == nil && choices.count > 1 { vehiclePicker }
                }
                .listRowBackground(Color.clear)

                Section {
                    categoryGrid
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))

                Section {
                    DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
                    FieldRow(title: "Odometer", suffix: Distance.symbol) {
                        TextField("Odometer", value: $odometer, format: .number,
                                  prompt: Text(vehicle.odometer.map { $0.formatted() } ?? "0"))
                            .keyboardType(.numberPad)
                    }
                    TextField("Note", text: $notes, prompt: Text("Station, workshop, anything"), axis: .vertical)
                        .lineLimit(1...4)
                }

                Section {
                    ReceiptField(data: $receipt)
                }

                if let expense {
                    Section {
                        Button("Delete Expense", role: .destructive) {
                            context.delete(expense)
                            try? context.save()
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(expense == nil ? "New Expense" : "Edit Expense")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(minorAmount <= 0)
                }
            }
            .alert("Couldn't save", isPresented: $saveFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Please try again.")
            }
            .onAppear(perform: load)
        }
    }

    // MARK: - Fields

    private var amountField: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(verbatim: Money.symbol(vehicle.currencyCode))
                .font(.system(size: 30, weight: .semibold, design: .rounded))
                .foregroundStyle(.tertiary)
            TextField("Amount", value: $amount,
                      format: .number.precision(.fractionLength(0...MinorUnits.fractionDigits(currency: vehicle.currencyCode))),
                      prompt: Text(verbatim: "0"))
                .font(.system(size: 44, weight: .bold, design: .rounded))
                .monospacedDigit()
                .keyboardType(.decimalPad)
                .focused($amountFocused)
                .fixedSize()
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }

    private var vehiclePicker: some View {
        Picker("Vehicle", selection: $vehicle) {
            ForEach(choices) { Text($0.displayName).tag($0) }
        }
        .pickerStyle(.menu)
        .frame(maxWidth: .infinity)
    }

    private var categoryGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
            ForEach(ExpenseCategory.allCases, id: \.self) { option in
                Button { category = option } label: {
                    VStack(spacing: 5) {
                        Image(systemName: option.systemImage).font(.system(size: 17, weight: .medium))
                        Text(option.title).font(.caption2.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .foregroundStyle(category == option ? Color(.systemBackground) : .primary)
                    .background(category == option ? Color.primary : Color(.secondarySystemGroupedBackground),
                                in: .rect(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(category == option ? .isSelected : [])
            }
        }
    }

    /// Vehicles an expense can go on: those the plan lets change.
    private var choices: [Vehicle] {
        vehicles.filter { !vehicles.isLocked($0, isPro: premium.isPro) }
    }

    private var minorAmount: Int {
        amount.map { Money.minor($0, currency: vehicle.currencyCode) } ?? 0
    }

    // MARK: - Load and save

    private func load() {
        guard let expense else {
            amountFocused = true
            return
        }
        amount = Money.decimal(expense.amountMinor, currency: vehicle.currencyCode)
        date = expense.date
        odometer = expense.odometer
        notes = expense.notes ?? ""
        receipt = expense.receipt
    }

    private func save() {
        let target = expense ?? Expense(vehicle: vehicle)
        if expense == nil { context.insert(target) }
        target.category = category
        target.amountMinor = minorAmount
        target.date = date
        target.odometer = odometer.flatMap { $0 > 0 ? $0 : nil }
        target.notes = notes.nonEmpty
        if target.receipt != receipt { target.receipt = receipt }
        vehicle.noteReading(target.odometer)
        do {
            try context.save()
            dismiss()
        } catch {
            context.rollback()
            saveFailed = true
        }
    }
}
```

- [ ] **Step 4: Derle**

Run: `xcodebuild -project motlo.xcodeproj -scheme motlo -destination 'id=1CF425A8-239C-4001-BF72-D69694FDA3FE' -derivedDataPath build/sim build -quiet`
Expected: `BUILD SUCCEEDED`. `Picker(selection: $vehicle)` için `Vehicle` `Hashable` olmalı; `@Model` sınıfları `PersistentModel` üzerinden `Hashable`'dır — derleyici itiraz ederse seçim `UUID` üzerinden yapılır (`@State private var vehicleID: UUID` ve `vehicle` hesaplanan özellik olarak `vehicles.first { $0.id == vehicleID }`).

- [ ] **Step 5: Lint ve commit**

```bash
swiftlint
git add motlo Config && git commit -m "feat: Log an expense with its odometer and a receipt photo

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 8: Garaj

**Files:**
- Create: `motlo/Components/ExpenseRow.swift`, `motlo/Garage/VehicleHome.swift`, `motlo/Garage/GarageParts.swift`, `motlo/Garage/VehicleSwitcher.swift`, `motlo/Garage/EmptyGarage.swift`
- Modify: `motlo/Garage/GarageView.swift` (geçici olanın tamamı değişir)

**Interfaces:**
- Consumes: Task 3–7'nin tamamı; `Spending.within/totals/breakdown`; AppStorage `selectedVehicleID`, `selectedTab`, `expensesVehicleID`
- Produces: `GarageView`, `enum GarageSheet`, `ExpenseRow(expense:)`, `VehicleSwitcher(vehicles:current:selectedVehicleID:)`, `EmptyGarage(add:settings:)`, `YearCard(shares:currency:)`, `NameHiddenKey`, `BarButton(systemImage:label:prominent:action:)`

- [ ] **Step 1: Ortak satır ve parçalar**

`motlo/Components/ExpenseRow.swift`:

```swift
//
//  ExpenseRow.swift
//  motlo
//
//  An expense in the Garage's recent list: what for, when, and how much. Plain,
//  so a long list stays calm and the amounts are what stand out.
//

import MotloData
import MotloDomain
import SwiftUI

struct ExpenseRow: View {
    let expense: Expense

    var body: some View {
        HStack(spacing: 12) {
            RowIcon(systemName: expense.category.systemImage)
            VStack(alignment: .leading, spacing: 2) {
                Text(expense.category.title)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Text(Money.format(expense.amountMinor, currency: expense.vehicle?.currencyCode ?? ""))
                .font(.subheadline.weight(.medium))
                .figure()
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    private var detail: String {
        var parts = [expense.date.short]
        if let reading = expense.odometer { parts.append(Distance.format(reading)) }
        if let notes = expense.notes { parts.append(notes) }
        return parts.joined(separator: " · ")
    }
}
```

`motlo/Garage/GarageParts.swift`:

```swift
//
//  GarageParts.swift
//  motlo
//
//  The pieces the Garage is drawn from: the buttons in its blue bar, the
//  measurement that hands the vehicle's name over to the bar, and the year's
//  breakdown card.
//

import MotloDomain
import SwiftUI

/// True once the hero's name has scrolled under the bar.
struct NameHiddenKey: PreferenceKey {
    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

/// A round button on the blue bar: glassy white, or solid white for the main action.
struct BarButton: View {
    let systemImage: String
    let label: LocalizedStringKey
    var prominent = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(prominent ? Color.brand : .white)
                .frame(width: 36, height: 36)
                .background(prominent ? AnyShapeStyle(.white) : AnyShapeStyle(.white.opacity(0.2)), in: .circle)
        }
        .accessibilityLabel(Text(label))
    }
}

/// The year so far: its total, one stacked bar in greys, and the categories under it.
struct YearCard: View {
    let shares: [CategoryShare]
    let currency: String

    private var total: Int { shares.reduce(0) { $0 + $1.amountMinor } }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(Money.format(total, currency: currency))
                .font(.title2.weight(.semibold))
                .figure()
            ShareBar(shares: shares, total: total)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible())], alignment: .leading, spacing: 8) {
                ForEach(Array(shares.enumerated()), id: \.element.category) { index, share in
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 2).fill(ShareBar.shade(index)).frame(width: 8, height: 8)
                        Text(share.category.title).foregroundStyle(.secondary)
                        Spacer(minLength: 4)
                        Text(Money.format(share.amountMinor, currency: currency)).figure()
                    }
                    .font(.footnote)
                    .lineLimit(1)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ShareBar: View {
    let shares: [CategoryShare]
    let total: Int

    /// Darkest for the largest; colour stays for actions and warnings.
    static func shade(_ index: Int) -> Color {
        [Color.primary, .primary.opacity(0.6), .primary.opacity(0.35), .primary.opacity(0.15)][min(index, 3)]
    }

    var body: some View {
        GeometryReader { proxy in
            let gaps = CGFloat(max(shares.count - 1, 0)) * 2
            HStack(spacing: 2) {
                ForEach(Array(shares.enumerated()), id: \.element.category) { index, share in
                    Self.shade(index)
                        .frame(width: (proxy.size.width - gaps) * CGFloat(share.amountMinor) / CGFloat(max(total, 1)))
                }
            }
        }
        .frame(height: 8)
        .clipShape(.capsule)
        .accessibilityHidden(true)
    }
}
```

`motlo/Garage/VehicleSwitcher.swift`:

```swift
//
//  VehicleSwitcher.swift
//  motlo
//
//  The vehicles in a menu, the current one checked, each with its plate under it.
//

import MotloData
import SwiftUI

struct VehicleSwitcher: View {
    let vehicles: [Vehicle]
    let current: Vehicle
    @Binding var selectedVehicleID: String

    var body: some View {
        // Buttons rather than a Picker: a menu shows a Button's second Text as a subtitle.
        ForEach(vehicles) { vehicle in
            Button { selectedVehicleID = vehicle.id.uuidString } label: {
                if vehicle.id == current.id {
                    Label(vehicle.displayName, systemImage: "checkmark")
                } else {
                    Text(vehicle.displayName)
                }
                if let plate = vehicle.plate { Text(verbatim: plate) }
            }
        }
    }
}
```

`motlo/Garage/EmptyGarage.swift`:

```swift
//
//  EmptyGarage.swift
//  motlo
//
//  The Garage with no vehicle in it: what motlo is for and the one button that
//  starts it. Settings stays reachable, so a new phone can restore Pro first.
//

import SwiftUI

struct EmptyGarage: View {
    let add: () -> Void
    let settings: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            MascotBadge(size: 112)
            VStack(spacing: 6) {
                Text("Your garage is empty").font(.title2.weight(.semibold))
                Text("Add your car to keep track of what it costs.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Button("Add Vehicle", action: add)
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.canvas)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Settings", systemImage: "gearshape", action: settings)
            }
        }
    }
}
```

- [ ] **Step 2: Garaj ve araç sayfası**

`motlo/Garage/GarageView.swift` (tamamı):

```swift
//
//  GarageView.swift
//  motlo
//
//  Home: the selected vehicle on motlo's blue, what it cost this month and this
//  year, and what was last paid. Without a vehicle, the way to add one.
//

import MotloData
import MotloDomain
import SwiftData
import SwiftUI

/// Every sheet the Garage opens. The editors themselves are shared with the Expenses tab.
enum GarageSheet: Identifiable {
    case vehicle(Vehicle?)
    case expense(Vehicle)
    case editExpense(Expense)
    case settings
    case paywall

    var id: String {
        switch self {
        case let .vehicle(vehicle): "vehicle-\(vehicle?.id.uuidString ?? "new")"
        case let .expense(vehicle): "expense-\(vehicle.id)"
        case let .editExpense(expense): "edit-\(expense.id)"
        case .settings: "settings"
        case .paywall: "paywall"
        }
    }
}

struct GarageView: View {
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage("selectedVehicleID") private var selectedVehicleID = ""
    @Environment(PremiumStore.self) private var premium
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sheet: GarageSheet?

    var body: some View {
        NavigationStack {
            Group {
                if let vehicle = vehicles.selected(selectedVehicleID) {
                    VehicleHome(vehicle: vehicle, vehicles: vehicles,
                                isLocked: vehicles.isLocked(vehicle, isPro: premium.isPro),
                                selectedVehicleID: $selectedVehicleID, sheet: $sheet)
                        .id(vehicle.id)
                        .transition(.opacity)
                } else {
                    EmptyGarage { sheet = .vehicle(nil) } settings: { sheet = .settings }
                }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: selectedVehicleID)
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case let .vehicle(vehicle):
                VehicleEditor(vehicle: vehicle) { selectedVehicleID = $0.id.uuidString }
            case let .expense(vehicle):
                ExpenseEditor(vehicle: vehicle, expense: nil)
            case let .editExpense(expense):
                if let vehicle = expense.vehicle { ExpenseEditor(vehicle: vehicle, expense: expense) }
            case .settings:
                SettingsView()
            case .paywall:
                PaywallView()
            }
        }
    }
}
```

`motlo/Garage/VehicleHome.swift`:

```swift
//
//  VehicleHome.swift
//  motlo
//
//  One vehicle on motlo's blue: its name and plate, how far it has gone and
//  what it cost this month, then the year's breakdown and the latest expenses
//  on the canvas. As the name scrolls away the bar takes it over, so you always
//  know which car you are looking at. A vehicle the free plan doesn't cover is
//  readable; changing it opens the paywall. Deleting is always allowed.
//

import MotloData
import MotloDomain
import SwiftData
import SwiftUI

struct VehicleHome: View {
    let vehicle: Vehicle
    let vehicles: [Vehicle]
    let isLocked: Bool
    @Binding var selectedVehicleID: String
    @Binding var sheet: GarageSheet?

    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(PremiumStore.self) private var premium
    @AppStorage("selectedTab") private var tab = RootTab.garage
    @AppStorage("expensesVehicleID") private var expensesVehicleID = ""
    @State private var barShowsName = false

    private static let scrollSpace = "garage"

    var body: some View {
        let entries = vehicle.spending
        let now = Date.now
        let lastMonthDate = Calendar.current.date(byAdding: .month, value: -1, to: now) ?? now
        let thisMonth = Spending.totals(Spending.within(entries, same: .month, as: now))[vehicle.currencyCode] ?? 0
        let lastMonth = Spending.totals(Spending.within(entries, same: .month, as: lastMonthDate))[vehicle.currencyCode] ?? 0
        let year = Spending.within(entries, same: .year, as: now)
        let recent = Array(vehicle.sortedExpenses.prefix(5))

        ScrollView {
            VStack(spacing: 0) {
                hero(thisMonth: thisMonth, lastMonth: lastMonth, now: now, lastMonthDate: lastMonthDate)
                VStack(spacing: 22) {
                    if !year.isEmpty {
                        CardSection(title: "This Year") {
                            YearCard(shares: Spending.breakdown(year, currency: vehicle.currencyCode),
                                     currency: vehicle.currencyCode)
                        }
                    }
                    recentSection(recent)
                }
                .padding(.top, 22)
                .padding(.bottom, 32)
            }
        }
        .coordinateSpace(name: Self.scrollSpace)
        .background(Color.canvas)
        .safeAreaInset(edge: .top, spacing: 0) { bar }
        .toolbar(.hidden, for: .navigationBar)
        .animation(reduceMotion ? nil : .default, value: recent.map(\.id))
    }

    // MARK: - The bar

    /// Blue throughout, carrying motlo's colour up through the status bar. The
    /// name and plate arrive once the hero's name has tucked under it. Its
    /// height is fixed, so nothing below moves when they do.
    private var bar: some View {
        HStack(spacing: 10) {
            if barShowsName {
                HStack(spacing: 10) {
                    Text(vehicle.displayName)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    if let plate = vehicle.plate { PlateView(text: plate, height: 22) }
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            Spacer(minLength: 8)
            BarButton(systemImage: "gearshape", label: "Settings") { sheet = .settings }
            BarButton(systemImage: "plus", label: "Add Expense", prominent: true) {
                change { sheet = .expense(vehicle) }
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
        .clipped()
        .background(Color.brand.ignoresSafeArea(edges: .top))
    }

    // MARK: - The hero

    private func hero(thisMonth: Int, lastMonth: Int, now: Date, lastMonthDate: Date) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .center, spacing: 14) {
                Menu {
                    VehicleSwitcher(vehicles: vehicles, current: vehicle, selectedVehicleID: $selectedVehicleID)
                    Divider()
                    Button("Edit Vehicle", systemImage: "pencil") { change { sheet = .vehicle(vehicle) } }
                    Button("Add Vehicle", systemImage: "plus", action: addVehicle)
                } label: {
                    identity
                }
                .accessibilityLabel(Text("Vehicle, \(vehicle.displayName)"))
                .accessibilityHint(Text("Switches vehicles"))
                .background {
                    GeometryReader { proxy in
                        Color.clear.preference(key: NameHiddenKey.self,
                                               value: proxy.frame(in: .named(Self.scrollSpace)).maxY < 8)
                    }
                }

                Spacer(minLength: 8)
                if let plate = vehicle.plate { PlateView(text: plate, height: 36) }
            }

            HStack(spacing: 10) {
                Button { change { sheet = .vehicle(vehicle) } } label: {
                    Dial(symbol: "gauge.with.dots.needle.33percent",
                         title: String(localized: "Odometer"),
                         value: vehicle.odometer.map(Distance.format) ?? String(localized: "Not set"),
                         caption: vehicle.lastReadingDate?.short)
                }
                .buttonStyle(.plain)
                Dial(symbol: "creditcard",
                     title: now.formatted(.dateTime.month(.wide)),
                     value: Money.format(thisMonth, currency: vehicle.currencyCode),
                     caption: "\(lastMonthDate.formatted(.dateTime.month(.wide))) \(Money.format(lastMonth, currency: vehicle.currencyCode))")
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .padding(.bottom, 24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            // Pulled down past the top, the blue grows with the pull rather than
            // showing the canvas behind it.
            GeometryReader { proxy in
                let pulled = max(0, proxy.frame(in: .named(Self.scrollSpace)).minY)
                Color.brand
                    .frame(height: proxy.size.height + pulled)
                    .offset(y: -pulled)
            }
        }
        .onPreferenceChange(NameHiddenKey.self) { hidden in
            guard hidden != barShowsName else { return }
            guard !reduceMotion else { return barShowsName = hidden }
            withAnimation(.snappy(duration: 0.24)) { barShowsName = hidden }
        }
    }

    /// The name with the switcher's chevrons, a lock when the plan doesn't cover
    /// it, and under it the make, model and year.
    private var identity: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(vehicle.displayName)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if isLocked {
                    Image(systemName: "lock.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.8))
                        .accessibilityLabel(Text("Locked"))
                }
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.7))
            }
            if !vehicle.subtitle.isEmpty {
                Text(vehicle.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.8))
                    .lineLimit(1)
            }
        }
        .contentShape(.rect)
    }

    // MARK: - Recent

    @ViewBuilder
    private func recentSection(_ expenses: [Expense]) -> some View {
        CardSection(title: "Recent Expenses") {
            if expenses.isEmpty {
                EmptyRow(title: "No expenses yet",
                         detail: "Fuel, service, insurance — everything you pay for this car.",
                         action: "Add Expense") { change { sheet = .expense(vehicle) } }
            } else {
                Rows(expenses) { expense in
                    Button { change { sheet = .editExpense(expense) } } label: {
                        ExpenseRow(expense: expense)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 11)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            context.delete(expense)
                            try? context.save()
                        }
                    }
                }
                Divider().padding(.leading, 16)
                Button {
                    expensesVehicleID = vehicle.id.uuidString
                    tab = .expenses
                } label: {
                    MoreLabel(title: "See All")
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Actions

    /// Runs a change, or offers Pro when the plan doesn't cover this vehicle.
    private func change(_ action: () -> Void) {
        if isLocked { sheet = .paywall } else { action() }
    }

    /// The free plan keeps one vehicle; a second one is what Pro is for.
    private func addVehicle() {
        sheet = FreePlan.canAddVehicle(toExisting: vehicles.count, isPro: premium.isPro) ? .vehicle(nil) : .paywall
    }
}
```

- [ ] **Step 3: Derle ve simülatörde dene**

```bash
cd /Users/dogukany/Documents/motlo
xcodebuild -project motlo.xcodeproj -scheme motlo -destination 'id=1CF425A8-239C-4001-BF72-D69694FDA3FE' -derivedDataPath build/sim build -quiet
xcrun simctl uninstall 1CF425A8-239C-4001-BF72-D69694FDA3FE com.motlo.app
xcrun simctl install 1CF425A8-239C-4001-BF72-D69694FDA3FE build/sim/Build/Products/Debug-iphonesimulator/motlo.app
xcrun simctl launch 1CF425A8-239C-4001-BF72-D69694FDA3FE com.motlo.app -AppleLanguages "(tr)" -AppleLocale tr_TR
```

Simülatörü `mcp__Claude_Code_iOS_Simulator__control` (tap/text/screenshot) ile sür ve her adımda ekran görüntüsü al:

1. Boş garaj: maskot, "Add Vehicle" ve sağ üstte dişli görünür.
2. Araç ekle: Marka "Hyundai", Model "Sonata", Yıl 2021, Plaka "34 abc 123", Kilometre 48213 → Kaydet. Başlıkta ad, sağda plaka `34 ABC 123`, Kilometre göstergesi `48.213 km`.
3. **+** → tutar 1640, Yakıt, Kaydet; tekrar **+** → 2450, Bakım, kilometre 48500, Kaydet. "Bu ay" göstergesi `₺4.090`, kilometre `48.500 km`, "Bu yıl" kartında çubuk ve iki kategori, "Son masraflar"da iki satır.
4. Aşağı kaydır: ad ve plaka mavi çubuğa çıkar.
5. Araç menüsü → "Add Vehicle": ücretsiz planda paywall açılır (fiyatlar `simctl` ile yüklenmez; "Prices couldn't be loaded." görünmesi beklenir).
6. Dişli → Ayarlar: iCloud satırı "Only on this iPhone".
7. Uygulamayı `-motloPro` ile yeniden başlat: veri yerinde kalır (aynı dosya, CloudKit kipinde), Ayarlar'da iCloud satırı değişir, ikinci araç eklenebilir.

Görüntüleri `design/expenses/screens.html` Garaj maketiyle karşılaştır: başlık sırası (ad/plaka, iki gösterge), kartlar, gri döküm çubuğu.

- [ ] **Step 4: Lint ve commit**

```bash
swiftlint
git add motlo && git commit -m "feat: Show the vehicle, this month and the year in the Garage

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 9: Masraflar sekmesi

**Files:**
- Create: `motlo/Expenses/DatedExpenseRow.swift`, `motlo/Expenses/FilterPill.swift`
- Modify: `motlo/Expenses/ExpensesView.swift` (geçici olanın tamamı değişir)

**Interfaces:**
- Consumes: `Spending.months`, `Expense.entry`, `Money.format(_:fallback:)`, `[Vehicle].selected/isLocked`, `ExpenseEditor`, `PaywallView`, `VehicleEditor`, `MascotBadge`, AppStorage `expensesVehicleID`, `selectedVehicleID`, `selectedTab`
- Produces: `ExpensesView`, `DatedExpenseRow(expense:showsVehicle:)`, `FilterPill(title:isActive:)`

- [ ] **Step 1: Satır ve süzgeç hapı**

`motlo/Expenses/DatedExpenseRow.swift`:

```swift
//
//  DatedExpenseRow.swift
//  motlo
//
//  An expense in the full list: its day in a column, what it was for and the
//  details under it, the amount on the right and a paperclip when there is a receipt.
//

import MotloData
import MotloDomain
import SwiftUI

struct DatedExpenseRow: View {
    let expense: Expense
    let showsVehicle: Bool

    var body: some View {
        HStack(spacing: 12) {
            VStack(spacing: 0) {
                Text(expense.date, format: .dateTime.month(.abbreviated))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(expense.date, format: .dateTime.day(.twoDigits))
                    .font(.title3.weight(.semibold))
                    .figure()
            }
            .frame(width: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(expense.category.title)
                if !detail.isEmpty {
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            HStack(spacing: 4) {
                Text(Money.format(expense.amountMinor, currency: expense.vehicle?.currencyCode ?? ""))
                    .font(.subheadline.weight(.semibold))
                    .figure()
                if expense.receipt != nil {
                    Image(systemName: "paperclip")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(Text("Has receipt"))
                }
            }
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    private var detail: String {
        var parts: [String] = []
        if showsVehicle, let name = expense.vehicle?.displayName { parts.append(name) }
        if let reading = expense.odometer { parts.append(Distance.format(reading)) }
        if let notes = expense.notes { parts.append(notes) }
        return parts.joined(separator: " · ")
    }
}
```

`motlo/Expenses/FilterPill.swift`:

```swift
//
//  FilterPill.swift
//  motlo
//
//  A filter's label under the Expenses title: grey when it shows everything,
//  ink when it narrows the list.
//

import SwiftUI

struct FilterPill: View {
    let title: String
    let isActive: Bool

    var body: some View {
        HStack(spacing: 5) {
            Text(verbatim: title)
            Image(systemName: "chevron.down").font(.caption2.weight(.bold))
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(isActive ? Color(.systemBackground) : .primary)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(isActive ? Color.primary : Color(.tertiarySystemFill), in: .capsule)
    }
}
```

- [ ] **Step 2: Liste**

`motlo/Expenses/ExpensesView.swift` (tamamı):

```swift
//
//  ExpensesView.swift
//  motlo
//
//  Every expense, newest month first with the month's total in its header.
//  Narrowed by vehicle (when there is more than one) and by category. Totals in
//  different currencies stay apart: "₺3.110 + €120".
//

import MotloData
import MotloDomain
import SwiftData
import SwiftUI

private enum ExpensesSheet: Identifiable {
    case add(Vehicle)
    case edit(Expense)
    case paywall

    var id: String {
        switch self {
        case let .add(vehicle): "add-\(vehicle.id)"
        case let .edit(expense): "edit-\(expense.id)"
        case .paywall: "paywall"
        }
    }
}

struct ExpensesView: View {
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @Query(sort: [SortDescriptor(\Expense.date, order: .reverse), SortDescriptor(\Expense.createdAt, order: .reverse)])
    private var expenses: [Expense]
    @AppStorage("expensesVehicleID") private var vehicleFilter = ""
    @AppStorage("selectedVehicleID") private var selectedVehicleID = ""
    @AppStorage("selectedTab") private var tab = RootTab.garage
    @Environment(\.modelContext) private var context
    @Environment(PremiumStore.self) private var premium
    @State private var category: ExpenseCategory?
    @State private var sheet: ExpensesSheet?

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Expenses")
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Add Expense", systemImage: "plus", action: add)
                            .disabled(vehicles.isEmpty)
                    }
                }
                .sheet(item: $sheet) { sheet in
                    switch sheet {
                    case let .add(vehicle): ExpenseEditor(vehicle: vehicle, expense: nil)
                    case let .edit(expense):
                        if let vehicle = expense.vehicle { ExpenseEditor(vehicle: vehicle, expense: expense) }
                    case .paywall: PaywallView()
                    }
                }
        }
    }

    @ViewBuilder
    private var content: some View {
        if expenses.isEmpty {
            empty
        } else {
            List {
                Section {
                    filters
                }
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))

                ForEach(months, id: \.start) { month in
                    Section {
                        ForEach(month.items) { expense in
                            Button { edit(expense) } label: {
                                DatedExpenseRow(expense: expense, showsVehicle: filteredVehicle == nil && vehicles.count > 1)
                                    .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            .swipeActions(edge: .trailing) {
                                Button("Delete", systemImage: "trash", role: .destructive) {
                                    context.delete(expense)
                                    try? context.save()
                                }
                            }
                        }
                    } header: {
                        HStack {
                            Text(month.start, format: .dateTime.month(.wide).year())
                            Spacer()
                            Text(Money.format(month.totals, fallback: Vehicle.localCurrencyCode))
                                .figure()
                                .textCase(nil)
                        }
                    }
                }
            }
            .listStyle(.plain)
            .overlay {
                if months.isEmpty {
                    ContentUnavailableView("No matching expenses", systemImage: "line.3.horizontal.decrease.circle",
                                           description: Text("Try another vehicle or category."))
                }
            }
        }
    }

    private var empty: some View {
        VStack(spacing: 18) {
            MascotBadge(size: 96)
            VStack(spacing: 6) {
                Text("No expenses yet").font(.title2.weight(.semibold))
                Text(vehicles.isEmpty
                     ? "Add your car in the Garage first."
                     : "Fuel, service, insurance — everything you pay for your car.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            if vehicles.isEmpty {
                Button("Go to Garage") { tab = .garage }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
            } else {
                Button("Add Expense", action: add)
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var filters: some View {
        HStack(spacing: 8) {
            if vehicles.count > 1 {
                Menu {
                    Picker("Vehicle", selection: $vehicleFilter) {
                        Text("All Vehicles").tag("")
                        ForEach(vehicles) { Text($0.displayName).tag($0.id.uuidString) }
                    }
                } label: {
                    FilterPill(title: filteredVehicle?.displayName ?? String(localized: "All Vehicles"),
                               isActive: filteredVehicle != nil)
                }
            }
            Menu {
                Picker("Category", selection: $category) {
                    Text("All Categories").tag(ExpenseCategory?.none)
                    ForEach(ExpenseCategory.allCases, id: \.self) { option in
                        Label { Text(option.title) } icon: { Image(systemName: option.systemImage) }
                            .tag(ExpenseCategory?.some(option))
                    }
                }
            } label: {
                FilterPill(title: category.map { String(localized: $0.title) } ?? String(localized: "Category"),
                           isActive: category != nil)
            }
            Spacer()
        }
    }

    // MARK: - Filtering

    /// The vehicle the list is narrowed to; nil for all, or when it is gone.
    private var filteredVehicle: Vehicle? {
        vehicles.first { $0.id.uuidString == vehicleFilter }
    }

    private var months: [SpendingMonth<Expense>] {
        let vehicleID = filteredVehicle?.id
        let shown = expenses.filter { expense in
            (vehicleID == nil || expense.vehicle?.id == vehicleID) && (category == nil || expense.category == category)
        }
        return Spending.months(shown) { $0.entry }
    }

    // MARK: - Actions

    private func add() {
        guard let vehicle = filteredVehicle ?? vehicles.selected(selectedVehicleID) else { return }
        sheet = vehicles.isLocked(vehicle, isPro: premium.isPro) ? .paywall : .add(vehicle)
    }

    private func edit(_ expense: Expense) {
        guard let vehicle = expense.vehicle else { return }
        sheet = vehicles.isLocked(vehicle, isPro: premium.isPro) ? .paywall : .edit(expense)
    }
}
```

- [ ] **Step 3: Derle ve simülatörde dene**

Task 8 Step 3'teki derleme/kurma/başlatma komutlarını `-motloPro` ile çalıştır (`xcrun simctl launch ... com.motlo.app -motloPro -AppleLanguages "(tr)" -AppleLocale tr_TR`). Sonra:

1. Masraflar sekmesi boşken maskot ve "Go to Garage"; araç varken "Add Expense".
2. İki araç ekle; ikincisinin para birimini Euro yap; her ikisine masraf gir (birine fişli: Fotoğraflar'dan seç — simülatörün örnek fotoğrafları).
3. Masraflar: "Tüm araçlar" hapında ay başlığı `₺… + €…`, satırlarda araç adı, fişli satırda ataç.
4. Araç hapıyla bir araca daralt: araç adları satırlardan kalkar. Kategori hapıyla Yakıt: yalnız yakıt satırları; eşleşme yoksa "No matching expenses".
5. Satırı sola kaydırıp sil; satıra dokunup düzenle.
6. Garaj'da "See All" → Masraflar o araca süzülmüş açılır.

- [ ] **Step 4: Lint ve commit**

```bash
swiftlint
git add motlo && git commit -m "feat: List every expense by month, by vehicle and by category

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 10: Türkçe, belgeler ve son doğrulama

**Files:**
- Modify: `Shared/Localizable.xcstrings`, `CLAUDE.md`, `docs/superpowers/specs/2026-10-03-motlo-expenses-design.md` (yalnızca §9 kaydetme hatası satırı)
- Create: `build/l10n/` (geçici, `.gitignore`'da `build/` zaten var)

- [ ] **Step 1: Kataloğu koddan eşitle**

```bash
cd /Users/dogukany/Documents/motlo
xcodebuild -exportLocalizations -project motlo.xcodeproj -localizationPath build/l10n -exportLanguage tr
python3 - <<'EOF'
import json
catalog = json.load(open("Shared/Localizable.xcstrings"))
missing = [key for key, value in catalog["strings"].items()
           if value.get("shouldTranslate", True) and "tr" not in value.get("localizations", {})]
print(len(catalog["strings"]), "keys,", len(missing), "without Turkish")
for key in sorted(missing): print(repr(key))
EOF
```

Expected: anahtarlar listelenir (Step 2'deki sözlükle aynı küme).

- [ ] **Step 2: Türkçe karşılıkları yaz**

```bash
python3 - <<'EOF'
import json
path = "Shared/Localizable.xcstrings"
catalog = json.load(open(path))
tr = {
    # Tabs and titles
    "Garage": "Garaj",
    "Expenses": "Masraflar",
    "Settings": "Ayarlar",
    "New Vehicle": "Yeni araç",
    "Edit Vehicle": "Aracı düzenle",
    "New Expense": "Yeni masraf",
    "Edit Expense": "Masrafı düzenle",
    "Currency": "Para birimi",
    "This Year": "Bu yıl",
    "Recent Expenses": "Son masraflar",
    # Categories
    "Fuel": "Yakıt",
    "Maintenance": "Bakım",
    "Repair": "Tamir",
    "Insurance": "Sigorta",
    "Tax": "Vergi",
    "Parking": "Otopark",
    "Other": "Diğer",
    # Common actions
    "Add Vehicle": "Araç ekle",
    "Add Expense": "Masraf ekle",
    "Cancel": "Vazgeç",
    "Save": "Kaydet",
    "Done": "Bitti",
    "Delete": "Sil",
    "OK": "Tamam",
    "Close": "Kapat",
    "See All": "Tümü",
    "Remove": "Kaldır",
    "Try Again": "Tekrar dene",
    "Go to Garage": "Garaja git",
    "Couldn't save": "Kaydedilemedi",
    "Please try again.": "Lütfen tekrar dene.",
    # Vehicle editor
    "Make": "Marka",
    "Model": "Model",
    "Year": "Yıl",
    "Nickname": "Takma ad",
    "Plate": "Plaka",
    "Plate %@": "Plaka %@",
    "Optional": "İsteğe bağlı",
    "Odometer": "Kilometre",
    "Search currencies": "Para birimi ara",
    "The currency can't change once the vehicle has expenses.": "Araçta masraf varken para birimi değişmez.",
    "Delete Vehicle": "Aracı sil",
    "Delete this vehicle?": "Bu araç silinsin mi?",
    "Delete Vehicle and Expenses": "Aracı ve masraflarını sil",
    "Its expenses are deleted too, on every device that syncs with it.": "Masrafları da silinir; eşitlenen her cihazdan.",
    # Expense editor
    "Amount": "Tutar",
    "Vehicle": "Araç",
    "Date": "Tarih",
    "Note": "Not",
    "Station, workshop, anything": "İstasyon, servis, ne olursa",
    "Delete Expense": "Masrafı sil",
    "Receipt": "Fiş",
    "Add Receipt": "Fiş ekle",
    "Adding receipt…": "Fiş ekleniyor…",
    "Take Photo": "Fotoğraf çek",
    "Choose from Photos": "Fotoğraflardan seç",
    "Has receipt": "Fiş var",
    # Garage
    "Your garage is empty": "Garajın boş",
    "Add your car to keep track of what it costs.": "Aracını ekle, sana neye mal olduğunu takip et.",
    "Vehicle, %@": "Araç, %@",
    "Switches vehicles": "Araç değiştirir",
    "Locked": "Kilitli",
    "Not set": "Girilmedi",
    "No expenses yet": "Henüz masraf yok",
    "Fuel, service, insurance — everything you pay for this car.": "Yakıt, servis, sigorta: bu araç için ödediğin her şey.",
    # Expenses tab
    "All Vehicles": "Tüm araçlar",
    "All Categories": "Tüm kategoriler",
    "Category": "Kategori",
    "No matching expenses": "Eşleşen masraf yok",
    "Try another vehicle or category.": "Başka bir araç ya da kategori dene.",
    "Add your car in the Garage first.": "Önce aracını Garaj'a ekle.",
    "Fuel, service, insurance — everything you pay for your car.": "Yakıt, servis, sigorta: aracın için ödediğin her şey.",
    # Pro
    "Yearly": "Yıllık",
    "Lifetime": "Ömür boyu",
    "Your first car and its expenses are always free. Pro is for every car in the household, on every device.":
        "İlk aracın ve masrafları her zaman ücretsiz. Pro, evdeki her araç ve her cihazın için.",
    "Unlimited vehicles": "Sınırsız araç",
    "Every car in the household in one place.": "Evdeki tüm araçlar tek yerde.",
    "iCloud sync": "iCloud eşitleme",
    "Your cars and expenses on all your iPhones, in your own iCloud.": "Araçların ve masrafların tüm iPhone'larında, kendi iCloud'unda.",
    "Prices couldn't be loaded.": "Fiyatlar yüklenemedi.",
    "Start Free Trial": "Ücretsiz denemeyi başlat",
    "Continue": "Devam et",
    "Restore Purchases": "Satın alımları geri yükle",
    "Terms of Use": "Kullanım koşulları",
    "Privacy Policy": "Gizlilik politikası",
    "%lld days free, then %@ a year. Cancel anytime in Settings.": "%lld gün ücretsiz, sonra yılda %@. İstediğin an Ayarlar'dan iptal et.",
    "%@ a year. Renews automatically until you cancel in Settings.": "Yılda %@. Ayarlar'dan iptal edene kadar kendiliğinden yenilenir.",
    "%@ once. No subscription.": "Tek seferlik %@. Abonelik yok.",
    "%lld days free": "%lld gün ücretsiz",
    "Billed yearly": "Yıllık ödeme",
    "One-time": "Tek seferlik",
    "about %@ a month": "ayda ~%@",
    "No subscription": "Abonelik yok",
    "Waiting for approval. Pro unlocks as soon as the purchase goes through.": "Onay bekleniyor. Satın alma tamamlanınca Pro açılır.",
    "The purchase didn't go through. Please try again.": "Satın alma tamamlanmadı. Lütfen tekrar dene.",
    "The App Store can't be reached right now. Please try again later.": "App Store'a şu an ulaşılamıyor. Lütfen daha sonra tekrar dene.",
    # Settings
    "Manage Subscription": "Aboneliği yönet",
    "Unlimited vehicles and iCloud sync.": "Sınırsız araç ve iCloud eşitleme.",
    "Sync with Pro": "Pro ile eşitle",
    "Only on this iPhone": "Yalnızca bu iPhone'da",
    "Not signed in to iCloud": "iCloud'a giriş yapılmamış",
    "iCloud isn't available right now": "iCloud şu an kullanılamıyor",
    "Syncing with iCloud": "iCloud ile eşitleniyor",
    "Couldn't connect to iCloud": "iCloud'a bağlanılamadı",
    "Your cars and expenses are kept on this iPhone. With Pro they sync through your own iCloud.":
        "Araçların ve masrafların bu iPhone'da duruyor. Pro ile kendi iCloud'un üzerinden eşitlenir.",
    "Sign in to iCloud in iOS Settings. Until then everything is kept on this iPhone.":
        "iOS Ayarları'ndan iCloud'a giriş yap. O zamana kadar her şey bu iPhone'da durur.",
    "Your cars and expenses are in your private iCloud. motlo can't see them.":
        "Araçların ve masrafların kendi özel iCloud'unda. motlo onları göremez.",
    "Everything is safe on this iPhone. motlo tries iCloud again the next time it opens.":
        "Her şey bu iPhone'da güvende. motlo bir sonraki açılışta iCloud'u yeniden dener.",
    "Support": "Destek",
    "No purchases to restore": "Geri yüklenecek satın alma yok",
    "This Apple Account hasn't bought motlo Pro.": "Bu Apple Hesabı motlo Pro satın almamış.",
}
missing = []
for key, value in catalog["strings"].items():
    if not value.get("shouldTranslate", True):
        continue
    if key in tr:
        value.setdefault("localizations", {})["tr"] = {"stringUnit": {"state": "translated", "value": tr[key]}}
    elif "tr" not in value.get("localizations", {}):
        missing.append(key)
json.dump(catalog, open(path, "w"), ensure_ascii=False, indent=2, separators=(",", " : "))
open(path, "a").write("\n")
print("still missing:", missing)
EOF
```

Expected: `still missing: []`. Liste boş değilse, eksik anahtar koddaki metindir; Türkçesi bu sözlüğe aynı üslupla (kısa, doğal, "sen" hitabı) eklenir ve betik yeniden koşulur. Yalnızca biçim karakteri olan anahtarlar (ör. `"%@"`) için `"shouldTranslate" : false` konur.

- [ ] **Step 3: Spec düzeltmesi**

`docs/superpowers/specs/2026-10-03-motlo-expenses-design.md` §9 tablosunda şu satırı:

```
| Kaydetme hatası (`context.save`) | Form kapanmaz; alt kısımda "Kaydedilemedi, tekrar dene" |
```

şununla değiştir:

```
| Kaydetme hatası (`context.save`) | Değişiklik geri alınır, form açık kalır; "Kaydedilemedi" uyarısı |
```

ve §7'deki "`Color.brand` (#2E6FE8, asset'teki accent ile aynı)" ifadesini "`Color.brand` (#2E6FE8; asset'teki accent buna yakın, koyu modda açılır)" yap.

- [ ] **Step 4: CLAUDE.md'yi yeniden yaz**

`CLAUDE.md` (tamamı):

````markdown
# motlo

Araç sahiplerinin araçlarına ne harcadığını tuttuğu iOS uygulaması. **Her ülkede çalışır, hiçbir ülkeyi tanımadan:** ülke seçimi, plaka formatı ya da ülkeye özel kural yoktur. Ülkeye göre değişen üç şey dallanma olmadan çözülür: mesafe birimi cihazın ölçü sisteminden (km/mi; değer olduğu gibi saklanır, dönüştürülmez), para birimi araçta (varsayılanı `Locale.current.currency`), adlandırma String Catalog'da ("Tax" → "Vergi"). Marka adı her yerde küçük harfle yazılır: **motlo**. Marka mavisi `#2E6FE8` (ikon degradesi `#4B9DFD → #1E6DE9`), ikon gülen beyaz araba (`motlo/AppIcon.icon`, kaynakları `design/app-icon/araba/`; maskot `Mascot` asset'i).

## Mimari

```
motlo/            Uygulama: giriş noktası, ekranlar, Pro (StoreKit 2), ikon ve asset'ler
Shared/           Biçimlendirme, renkler, kategori görünümü, String Catalog
Config/           Entitlement'lar, Info.plist, StoreKit test dosyası
MotloKit/         Yerel Swift paketi — iş kuralları ve veri, Mac'te test edilir
  MotloDomain     Saf Swift: kategori, tutar aritmetiği, harcama özetleri, ücretsiz plan, eşitleme kuralı
  MotloData       SwiftData modelleri, depo (MotloStore) ve fiş görseli hazırlama
```

- **İki sekme:** Garaj (seçili araç: ad, plaka, kilometre ve bu ay; altında yılın dökümü ve son masraflar) ve Masraflar (tüm masraflar aylara göre, araca ve kategoriye göre süzülür). Ayarlar, Garaj'daki dişliden açılan küçük bir sayfadır. Görsel dil: `design/expenses/screens.html`.
- **Kavramlar İngilizce, arayüz Türkçe/İngilizce.** Veritabanında yerel ad yok: `ExpenseCategory.tax`, `.insurance`; "Vergi", "Sigorta" String Catalog çevirisi. Hatırlatma, yükümlülük takvimi ya da tahmini tarih yok.
- **Harcama hesapları `Spending`'de** (aylar, para birimi başına toplam, kategori dökümü). Farklı para birimleri hiçbir zaman toplanmaz: `₺3.110 + €120`.
- **Depo tek dosya, iki kip.** `MotloStore.container(cloud:)` App Group'taki (`group.com.motlo.app`) aynı dosyayı Pro'da `cloudKitDatabase: .private("iCloud.com.motlo.app")`, değilse `.none` ile açar (`SyncPolicy`). `StoreHost` Pro değişince ekranları bırakıp depoyu yeni kiple yeniden açar; CloudKit kipi açılamazsa yerel kiple açar ve Ayarlar bunu söyler.
- **motlo Pro** (`PremiumStore`): `com.motlo.app.pro.yearly` (1 hafta deneme) ve `com.motlo.app.pro.lifetime`; hangisi alınmışsa Pro. Ücretsiz planda 1 araç ve yalnızca bu cihaz; Pro'da sınırsız araç ve iCloud eşitleme. Pro bitince en eski araç dışındakiler salt okunur kalır (`FreePlan`), hiçbir veri silinmez. Masraf girmek ve fiş eklemek hiçbir zaman Pro'ya bağlanmaz. Debug build `-motloPro` argümanıyla açılırsa Pro açık olur; gerçek satın alma denemesi Xcode'da ⌘R ile (paylaşılan scheme `Config/motlo.storekit`'i kullanır).
- **Tutarlar** para biriminin en küçük biriminde `Int`; para birimi araçta, araçta masraf varken değişmez.
- **Fiş** `Expense.receipt`'te, `@Attribute(.externalStorage)`; `ReceiptImage.prepare` en uzun kenarı 2048 px'e indirir ve JPEG 0.7 olarak saklar. Kamera ya da Fotoğraflar.
- **Kilometre** araçta (`Vehicle.odometer`); masrafa girilen okuma aracı yalnızca ileri götürür (`Odometer.raised`).
- **SwiftData modelleri CloudKit'e uygun:** her alanın varsayılanı var ya da opsiyonel; ilişkiler opsiyonel ve `inverse` tanımlı; `unique` kısıtı yok; enum'lar ham `String` olarak saklanır, tipli erişim extension'da.
- **Şema henüz sürümlenmiyor.** İlk App Store sürümüne kadar modeller serbestçe değişir, migration kodu yazılmaz. Yayından sonra `VersionedSchema`/`MotloSchemaV1` olarak sabitlenir; sonraki değişiklikler `MotloSchemaV2` ve bir `SchemaMigrationPlan` aşamasıyla gelir. CloudKit şeması Production'a gönderildikten sonra alan silinmez ve yeniden adlandırılmaz.
- **Üçüncü taraf SDK yok** (analitik, reklam, RevenueCat…). Satın almalar StoreKit 2 ile; veri yalnızca kullanıcının özel iCloud veritabanına gider; App Store gizlilik etiketi "Data Not Collected" kalmalı.

## Kurallar

- Swift 6 dil modu, tam eşzamanlılık denetimi. Uygulama hedefi ve `MotloData` varsayılan olarak `MainActor`; `MotloDomain` nonisolated ve `Sendable`.
- Yalnızca iPhone, iOS 17.0+, dikey. Standart bileşenler iOS 26'da Liquid Glass görünümünü kendiliğinden alır; iOS 18+/26+ API'si ancak gerçekten gerekiyorsa `if #available` ile tek yerde sarılır ve eski sürüm için sade bir karşılığı olur.
- Kod yorumları ve tanımlayıcılar İngilizce.
- Metinler String Catalog'da (`Shared/Localizable.xcstrings`; Info.plist için `motlo/InfoPlist.xcstrings`); paket metin içermez. Kaynak dil İngilizce, çeviriler katalogda. Arayüzde metin doğal dille yazılır (`Text("Garage")`), anahtar listesi ya da uygulama içi dil değiştirici yok: dil seçimi iOS'un Ayarlar › motlo › Dil ekranından.
- Renk yalnızca eylemde ve uyarıda; döküm ve listeler gri tonlarda. Maskot yalnızca boş durumlarda, Ayarlar'daki Pro satırında ve Pro ekranında.
- `MotloKit` dışına açılan her şey `public`; testler yalnızca public API'yi kullanır.
- Kural değişikliği = test. `Spending`, `FreePlan`, `Odometer`, `SyncPolicy`, `MinorUnits` ve modeller için `MotloKit/Tests` altında Swift Testing.
- Yeni kod eklemeden önce `swiftlint` temiz kalmalı.

## Komutlar

```bash
cd MotloKit && swift test                      # iş kuralı ve veri testleri (Mac)
swiftlint                                      # lint, repo kökünden
xcodebuild -project motlo.xcodeproj -scheme motlo -destination 'generic/platform=iOS' -allowProvisioningUpdates build
# String Catalog'ları koddan eşitler. Xcode'da build bunu kendisi yapar; komut satırı build'i yapmaz.
xcodebuild -exportLocalizations -project motlo.xcodeproj -localizationPath build/l10n -exportLanguage tr
```

Simülatör: günlük çalışma iPhone 18 Pro, iOS 27 (`1CF425A8-239C-4001-BF72-D69694FDA3FE`). Başka cihaz ve sürümlere mağaza gönderiminden önce bakılır; aynı anda başka simülatörler de açık olabilir, komutlarda cihaz her zaman açıkça verilir. iCloud eşitlemesi simülatörde güvenilir değildir; gerçek cihazda denenir.

```bash
xcodebuild -project motlo.xcodeproj -scheme motlo -destination 'id=1CF425A8-239C-4001-BF72-D69694FDA3FE' -derivedDataPath build/sim build
xcrun simctl install 1CF425A8-239C-4001-BF72-D69694FDA3FE build/sim/Build/Products/Debug-iphonesimulator/motlo.app
xcrun simctl launch 1CF425A8-239C-4001-BF72-D69694FDA3FE com.motlo.app -AppleLanguages "(tr)" -AppleLocale tr_TR
```

Cihaza kurma (geliştiricinin iPhone'u):

```bash
xcodebuild -project motlo.xcodeproj -scheme motlo -configuration Debug -destination 'id=00008140-00046C100E39801C' -allowProvisioningUpdates build
xcrun devicectl device install app --device 00008140-00046C100E39801C ~/Library/Developer/Xcode/DerivedData/motlo-*/Build/Products/Debug-iphoneos/motlo.app
xcrun devicectl device process launch --terminate-existing --device 00008140-00046C100E39801C com.motlo.app
```

## Yayın

- Bundle ID `com.motlo.app`, App Group `group.com.motlo.app`, iCloud container `iCloud.com.motlo.app`, takım `NKULW643BF`. Önceki kimlik `com.app.motlo`'ydu (TestFlight build 3'e kadar); proje yayında olmadığı için App Store Connect'te bu yeni kimlikle sıfırdan bir uygulama kaydı açılır, eski TestFlight geçmişi taşınmaz.
- iCloud container ve CloudKit yeteneği Developer hesabında `com.motlo.app` kimliğine eklenir; yayından önce CloudKit Console'da şema Development'tan Production'a gönderilir.
- `MARKETING_VERSION` ve `CURRENT_PROJECT_VERSION` proje seviyesinde tanımlı. `CURRENT_PROJECT_VERSION` TestFlight'a her yüklemede artırılır (yeni bundle ID ile 1'den başlar).
- Uygulama içi satın alma ürünleri App Store Connect'te yukarıdaki kimliklerle açılır: bir abonelik grubunda yıllık (1 haftalık ücretsiz deneme), ayrıca tek seferlik ömür boyu. `Config/motlo.storekit`'teki fiyatlar yalnızca yerel test için.
- Web sitesi ayrı repoda: `~/Documents/motlo-web` (Vercel, motlo.app). Gizlilik, koşullar ve destek sayfaları orada; uygulamadaki veri pratiği değişirse `/privacy` da güncellenir (Pro'da iCloud eşitleme eklendiği için gözden geçirilmeli).
````

- [ ] **Step 5: Son doğrulama**

```bash
cd /Users/dogukany/Documents/motlo
(cd MotloKit && swift test)
swiftlint
xcodebuild -project motlo.xcodeproj -scheme motlo -destination 'generic/platform=iOS' -allowProvisioningUpdates build -quiet
xcodebuild -project motlo.xcodeproj -scheme motlo -destination 'id=1CF425A8-239C-4001-BF72-D69694FDA3FE' -derivedDataPath build/sim build -quiet
xcrun simctl uninstall 1CF425A8-239C-4001-BF72-D69694FDA3FE com.motlo.app
xcrun simctl install 1CF425A8-239C-4001-BF72-D69694FDA3FE build/sim/Build/Products/Debug-iphonesimulator/motlo.app
xcrun simctl launch 1CF425A8-239C-4001-BF72-D69694FDA3FE com.motlo.app -AppleLanguages "(tr)" -AppleLocale tr_TR
```

Expected: testler PASS, lint 0, iki build `BUILD SUCCEEDED`. Simülatörde Türkçe arayüzle Task 8 Step 3 ve Task 9 Step 3 senaryolarını tekrar koş; Garaj, Masraflar, Masraf ekle, Paywall ve Ayarlar'ın ekran görüntülerini al ve maketle karşılaştır. İngilizce kalan metin varsa Step 2'ye dön.

Kullanıcıya bırakılan elle doğrulamalar (rapor edilir, yapılmış sayılmaz):
- Xcode'da ⌘R ile StoreKit test dosyasıyla yıllık deneme ve ömür boyu satın alma.
- Gerçek cihazda iCloud eşitlemesi: Pro ile iki cihaz arasında araç ve fişli masraf.

- [ ] **Step 6: Commit**

```bash
git add Shared CLAUDE.md docs && git commit -m "docs: Translate the app into Turkish and describe the new motlo

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```
