# motlo MVP Aşama 2–3 — Takip modeli ve takip akışları

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ayrı hatırlatma kavramını kaldırıp yükümlülükleri aracın adlandırılmış kalemlerine (`Obligation`) çevirmek; kurulum adımı, + sayfası, yeni takip, kalem detayı, yenileme formu ve düzenle/takibi bırak akışlarını bu modelin üstüne kurmak.

**Architecture:** Önce `MotloDomain`'e yeni saf hesaplar eklenir (kalem, vade, yenileme önerisi, bildirim planı), eski API'nin yanına; testler önce yazılır. Sonra `MotloData` tek adımda yeni modele geçer ve eski hatırlatma API'si iki katmandan birden silinir. Ardından uygulama hedefi yeni modele geçer; en son yeni ekranlar tek tek eklenir. Hesaplar değer (`ObligationSnapshot`) alır, SwiftData'yı bilmez; dönüşüm `MotloData`'da tek yerde.

**Tech Stack:** Swift 6, SwiftUI, SwiftData, Swift Testing, `MotloKit` (`MotloDomain`, `MotloData`), String Catalog.

**Spec:** `docs/superpowers/specs/2026-09-28-motlo-mvp-design.md` (§4 takip edilenler, §5 kurallar, §6 ekranlar, §9 veri modeli, §10 hesaplar, §11 bildirimler, §13 testler, §15 Aşama 2 ve 3). Maket: `design/mvp/tracking.html` (ekran 1, 3–6).

## Global Constraints

- Swift 6 dil modu, tam eşzamanlılık denetimi; yeni uyarı yok. `MotloDomain` nonisolated ve `Sendable`; `MotloData` ve uygulama hedefi varsayılan olarak `MainActor`.
- Yalnızca iPhone, iOS 17.0+, dikey. iOS 18+/26+ API'si yalnızca `if #available` ile ve eski sürüm karşılığıyla.
- Kod yorumları ve tanımlayıcılar İngilizce; arayüz metinleri String Catalog'da, kaynak dil İngilizce. Yeni ya da değişen her İngilizce metnin Türkçesi aynı commit'te kataloğa girer.
- Marka adı her yerde küçük harfle: **motlo**. Ülkeye özgü hiçbir tablo, takvim ya da ad yok.
- Tarihe bağlı her hesap `now` ve `calendar` alır; testler İstanbul saat dilimini sabitler (yaz saati testi New York).
- SwiftData: her alanın varsayılanı var ya da opsiyonel; ilişkiler opsiyonel ve `inverse` tanımlı; `unique` yok; enum'lar ham `String`. Migration kodu yazılmaz.
- Hatırlatmalar hiçbir zaman Pro'ya bağlanmaz.
- `swiftlint` temiz.
- Bu planın dışında kalanlar (Aşama 4): renk token'ları, sayaç hücreleri, tek yığınlı gezinme (sekmeler kalır), Garaj'ın mavi başlığı, servis formu ve Geçmiş'in yeniden çizimi, "Bildirimler kapalı" satırı.

**Spec'ten sapma:** Spec §15, Aşama 2 ve 3 için ayrı planlar öngörüyor. İkisi tek planda: Aşama 2 tek başına bittiğinde kalem eklemenin, yenilemenin ve Garaj'dan açmanın bir yolu olmalı; o yol Aşama 3'ün ekranları. Ayrı yapılsa Aşama 2 sonunda atılacak bir köprü arayüz yazmak gerekirdi. Görev 10, spec §15'i buna göre günceller.

**Uygulama hedefi derlenmez:** Görev 4 (veri modeli geçişi) ile Görev 5 (uygulama geçişi) arasında uygulama hedefi derlenmez; paket testleri yeşildir. Görev 5 sonunda uygulama yeniden derlenir ve çalışır. Görev 5'ten itibaren her görev çalışan bir uygulamayla biter.

**Arayüz görevleri:** Görev 1–4 (paket) tam kodu ve testleriyle yazılıdır. Görev 5–9 (ekranlar) dosya dosya davranışı, metinleri, bağlantıları ve kabul ölçütlerini verir; görünüm kodu maketten yazılır. Uygulama hedefinin test hedefi yoktur (spec §13); ekranlar simülatörde maketle karşılaştırılır.

## Review Focus

1. **Telefondaki mevcut depo:** Eski build'in deposunda `VehicleReminder` satırları ve `inspection`/`insurance`/`tax`/`other` türünde kayıtlar var. Yeni build üstüne kurulunca uygulama açılmalı; eski yükümlülük kayıtları masraf olarak görünür, hatırlatmalar gider. Test: Görev 4 `kindsThatNoLongerExistReadAsExpense`. Elle: Görev 10'da simülatördeki eski veriyle açılış.
2. **Tarihi olmayan kalem:** Kurulumda tarihsiz eklenmez, ama "Diğer…" ve düzenleme yoluyla tarihsiz kalem olabilir. Vadede ve planda yer almamalı, Garaj'da "Tarih ekle" satırı olmalı, dokununca düzenleme açılmalı. Test: Görev 4 `dueItemsCoverOnlyTrackedAndDated`. Elle: Görev 6.
3. **Yenileme formunda tarih sınırları:** Bitiş başlangıçtan sonra değilse Kaydet pasif; sigorta dışında başlangıç bugünden ileri olamaz; öneri her zaman bitiş > başlangıç verir. Test: Görev 2 `aDraftAlwaysEndsAfterItStarts`. Elle: Görev 5.
4. **Takibi bırakılan şablonun geri gelmesi:** Yeni takip listesinde bırakılmış şablon seçilebilir olmalı; seçilince aynı kalem geçmişiyle döner, ikinci kalem oluşmaz. Test: Görev 4 `lettingGoKeepsHistoryAndTakingUpBringsItBack`. Elle: Görev 6.
5. **Araç silinince bildirimler:** Araç silinince kalemleri de silinir ve plan yeniden hesaplanır; silinmiş aracın bildirimi kalmamalı. Test: Görev 4 `deletingAVehicleTakesEverythingItOwns` (kalemler dahil). Plan araç listesinden hesaplandığı için ayrıca kod gerekmez.

## Ortak komutlar

```bash
# Paket testleri (Mac)
cd /Users/dogukany/Documents/motlo/MotloKit && swift test 2>&1 | grep -E 'Test run with|failed|error:' | tail -8
```
Beklenen: iki satır `Test run with N tests in M suites passed` (MotloDomain ve MotloData).

```bash
# Uygulama derlemesi (simülatör)
cd /Users/dogukany/Documents/motlo && xcodebuild -project motlo.xcodeproj -scheme motlo -destination 'id=1CF425A8-239C-4001-BF72-D69694FDA3FE' -derivedDataPath build/sim build 2>&1 | grep -E 'error:|warning: .*\.swift|\*\* BUILD' | sort -u | tail -20
```
Beklenen: `** BUILD SUCCEEDED **`, `.swift` uyarısı yok.

```bash
# Lint
cd /Users/dogukany/Documents/motlo && swiftlint --quiet
```

```bash
# Simülatörde çalıştırma (Türkçe)
xcrun simctl install 1CF425A8-239C-4001-BF72-D69694FDA3FE build/sim/Build/Products/Debug-iphonesimulator/motlo.app && xcrun simctl launch --terminate-running-process 1CF425A8-239C-4001-BF72-D69694FDA3FE com.motlo.app -AppleLanguages "(tr)" -AppleLocale tr_TR
```

String Catalog yardımcı betiği (`build/` git'e girmez; yoksa oluştur). Aşama 1'dekine çoğul eylemi eklendi:

```bash
cd /Users/dogukany/Documents/motlo && mkdir -p build && cat > build/xcstrings.py <<'EOF'
# Usage:
#   python3 build/xcstrings.py add    <catalog> "English key" "Türkçe" ["Key 2" "Türkçe 2" ...]
#   python3 build/xcstrings.py plural <catalog> "Key with %lld" "English one" "English other" "Türkçe"
#   python3 build/xcstrings.py remove <catalog> "Key" ["Key 2" ...]
import json, re, sys
action, path, args = sys.argv[1], sys.argv[2], sys.argv[3:]
d = json.load(open(path, encoding="utf-8"))
unit = lambda v: {"stringUnit": {"state": "translated", "value": v}}
if action == "add":
    for key, tr in zip(args[::2], args[1::2]):
        d["strings"][key] = {"localizations": {"tr": unit(tr)}}
elif action == "plural":
    key, one, other, tr = args
    d["strings"][key] = {"localizations": {
        "en": {"variations": {"plural": {"one": unit(one), "other": unit(other)}}},
        "tr": unit(tr)}}
else:
    for key in args:
        d["strings"].pop(key, None)
out = json.dumps(d, ensure_ascii=False, indent=2, separators=(",", " : "))
out = re.sub(r'^( *)(.* : )\{\}', lambda m: m.group(1) + m.group(2) + "{\n\n" + m.group(1) + "}", out, flags=re.M)
open(path, "w", encoding="utf-8").write(out)
EOF
```

---

### Task 1: Kalemler ve vade hesabı (MotloDomain)

**Files:**
- Create: `MotloKit/Sources/MotloDomain/Obligations.swift`
- Modify: `MotloKit/Sources/MotloDomain/DueCalculator.swift` (eklenir; eski API Görev 4'te silinir)
- Create: `MotloKit/Tests/MotloDomainTests/Fixture.swift` (`DueCalculatorTests.swift`'teki `Fixture` buraya taşınır)
- Create: `MotloKit/Tests/MotloDomainTests/DueItemTests.swift`
- Modify: `MotloKit/Tests/MotloDomainTests/DueCalculatorTests.swift` (yalnızca `Fixture` tanımı çıkar)

**Interfaces:**
- Produces:
  - `enum ObligationCategory: String { inspection, insurance, tax, other }`, `renewsFromPreviousEnd: Bool`
  - `enum ObligationTemplate: String { inspection, liabilityInsurance, comprehensiveInsurance, vehicleTax }`, `category`, `isOnByDefault`
  - `enum ObligationName { custom(String), template(ObligationTemplate), category(ObligationCategory) }`
  - `struct RenewalSnapshot(date:validUntil:providerName:)`
  - `struct ObligationSnapshot(id:vehicleID:category:isTracked:createdAt:setupDueDate:renewals:)`, `currentRenewal`, `dueDate`
  - `struct VehicleDueSnapshot(vehicleID:items:)`
  - `enum Remaining { overdue(days:), today, tomorrow, days(Int), months(Int) }`
  - `struct DueItem { obligationID, vehicleID, date, periodStart, daysLeft, status, elapsed, remaining }`
  - `DueCalculator.soonWithin = 30`, `DueCalculator.item(for:now:calendar:) -> DueItem?`, `DueCalculator.items(for:now:calendar:) -> [DueItem]`

- [ ] **Step 1: `Fixture`'ı kendi dosyasına taşı ve genişlet**

`DueCalculatorTests.swift`'in başındaki `enum Fixture { ... }` bloğunu sil (dosya `import`'larla ve `@Suite("Due status")` ile başlar). `MotloKit/Tests/MotloDomainTests/Fixture.swift`:

```swift
import Foundation
import MotloDomain

/// Dates from strings in a fixed time zone, and the values the calculations read.
enum Fixture {
    static let calendar = calendar(in: "Europe/Istanbul")

    static func calendar(in zone: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }

    static func date(_ string: String, in calendar: Calendar = Fixture.calendar) -> Date {
        let parts = string.split(separator: "-").compactMap { Int($0) }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))!
    }

    static func day(_ date: Date?, in calendar: Calendar = Fixture.calendar) -> String? {
        date.map { calendar.dateComponents([.year, .month, .day], from: $0) }
            .map { String(format: "%04d-%02d-%02d", $0.year!, $0.month!, $0.day!) }
    }

    static let vehicleID = UUID()

    static func reminder(_ kind: ReminderKind = .inspection, coverage: InsuranceCoverage? = nil,
                         due: String? = nil, target: Int? = nil, done: Bool = false) -> ReminderSnapshot {
        ReminderSnapshot(id: UUID(), vehicleID: vehicleID, kind: kind, coverage: coverage,
                         dueDate: due.map { date($0) }, targetMileage: target, isDone: done)
    }

    static func renewal(_ start: String, _ end: String, provider: String? = nil) -> RenewalSnapshot {
        RenewalSnapshot(date: date(start), validUntil: date(end), providerName: provider)
    }

    static func obligation(_ category: ObligationCategory = .inspection, setup: String? = nil,
                           renewals: [RenewalSnapshot] = [], tracked: Bool = true,
                           created: String = "2025-01-01", vehicle: UUID = vehicleID) -> ObligationSnapshot {
        ObligationSnapshot(id: UUID(), vehicleID: vehicle, category: category, isTracked: tracked,
                           createdAt: date(created), setupDueDate: setup.map { date($0) }, renewals: renewals)
    }
}
```

- [ ] **Step 2: Vade testlerini yaz**

`MotloKit/Tests/MotloDomainTests/DueItemTests.swift`:

```swift
import Foundation
import MotloDomain
import Testing

@Suite("Due items")
struct DueItemTests {
    let now = Fixture.date("2026-09-18")

    func item(_ obligation: ObligationSnapshot, now: Date? = nil, calendar: Calendar = Fixture.calendar) -> DueItem? {
        DueCalculator.item(for: obligation, now: now ?? self.now, calendar: calendar)
    }

    @Test func theFurthestRenewalSetsTheDate() throws {
        let obligation = Fixture.obligation(renewals: [
            Fixture.renewal("2024-10-01", "2025-10-01"),
            Fixture.renewal("2025-10-01", "2026-10-01"),
        ])
        let due = try #require(item(obligation))
        #expect(Fixture.day(due.date) == "2026-10-01")
        #expect(Fixture.day(due.periodStart) == "2025-10-01")
    }

    @Test func anOlderRenewalEnteredLaterDoesNotPullTheDateBack() throws {
        let obligation = Fixture.obligation(renewals: [
            Fixture.renewal("2025-10-01", "2026-10-01"),
            Fixture.renewal("2023-10-01", "2024-10-01"),
        ])
        #expect(Fixture.day(try #require(item(obligation)).date) == "2026-10-01")
    }

    @Test func withoutRenewalsTheSetupDateCountsForAYear() throws {
        let due = try #require(item(Fixture.obligation(setup: "2027-03-01")))
        #expect(Fixture.day(due.date) == "2027-03-01")
        #expect(Fixture.day(due.periodStart) == "2026-03-01")
    }

    @Test func withNeitherItWaitsForADate() {
        #expect(item(Fixture.obligation()) == nil)
    }

    @Test func anUntrackedObligationIsLeftOut() {
        let untracked = Fixture.obligation(setup: "2026-12-01", tracked: false)
        #expect(item(untracked) == nil)
        #expect(DueCalculator.items(for: [untracked], now: now, calendar: Fixture.calendar).isEmpty)
    }

    @Test func thirtyDaysOutIsSoon() throws {
        #expect(try #require(item(Fixture.obligation(setup: "2026-10-18"))).status == .soon)
        #expect(try #require(item(Fixture.obligation(setup: "2026-10-19"))).status == .upcoming)
    }

    @Test func todayIsSoonAndYesterdayIsOverdue() throws {
        let today = try #require(item(Fixture.obligation(setup: "2026-09-18")))
        #expect(today.status == .soon)
        #expect(today.remaining == .today)
        let yesterday = try #require(item(Fixture.obligation(setup: "2026-09-17")))
        #expect(yesterday.status == .overdue)
        #expect(yesterday.daysLeft == -1)
        #expect(yesterday.remaining == .overdue(days: 1))
    }

    @Test func remainingReadsInDaysThenMonths() throws {
        func remaining(_ day: String) throws -> Remaining {
            try #require(item(Fixture.obligation(setup: day))).remaining
        }
        #expect(try remaining("2026-09-19") == .tomorrow)
        #expect(try remaining("2026-09-20") == .days(2))
        #expect(try remaining("2026-10-18") == .days(30))
        #expect(try remaining("2026-10-19") == .months(1))
        #expect(try remaining("2027-03-17") == .months(5))
        #expect(try remaining("2027-03-18") == .months(6))
    }

    @Test func daysCountFromLocalMidnight() throws {
        let lateEvening = Fixture.calendar.date(bySettingHour: 23, minute: 30, second: 0, of: now)!
        let due = try #require(item(Fixture.obligation(setup: "2026-09-19"), now: lateEvening))
        #expect(due.daysLeft == 1)
        #expect(due.remaining == .tomorrow)
    }

    @Test func daylightSavingDoesNotChangeTheCount() throws {
        let newYork = Fixture.calendar(in: "America/New_York")
        func daysLeft(from start: String, to end: String) throws -> Int {
            let noon = newYork.date(bySettingHour: 12, minute: 0, second: 0, of: Fixture.date(start, in: newYork))!
            let obligation = ObligationSnapshot(id: UUID(), vehicleID: Fixture.vehicleID, category: .tax,
                                                isTracked: true, createdAt: noon,
                                                setupDueDate: Fixture.date(end, in: newYork), renewals: [])
            return try #require(item(obligation, now: noon, calendar: newYork)).daysLeft
        }
        #expect(try daysLeft(from: "2026-03-07", to: "2026-03-09") == 2)   // clocks go forward on the 8th
        #expect(try daysLeft(from: "2026-10-31", to: "2026-11-02") == 2)   // and back on 1 November
    }

    @Test func elapsedIsTheShareOfThePeriodGone() throws {
        let halfway = try #require(item(Fixture.obligation(setup: "2027-03-18")))
        #expect(abs(halfway.elapsed - 184.0 / 365.0) < 0.01)
        #expect(try #require(item(Fixture.obligation(setup: "2026-09-01"))).elapsed == 1)
        let notStarted = Fixture.obligation(.insurance, renewals: [Fixture.renewal("2026-10-01", "2027-10-01")])
        #expect(try #require(item(notStarted)).elapsed == 0)
    }

    @Test func nearestFirstThenTheOlderItem() {
        let later = Fixture.obligation(setup: "2026-12-01", created: "2025-02-01")
        let nearest = Fixture.obligation(setup: "2026-10-01", created: "2025-03-01")
        let sameDayOlder = Fixture.obligation(setup: "2026-12-01", created: "2025-01-01")
        let items = DueCalculator.items(for: [later, nearest, sameDayOlder], now: now, calendar: Fixture.calendar)
        #expect(items.map(\.obligationID) == [nearest.id, sameDayOlder.id, later.id])
    }
}
```

- [ ] **Step 3: Kırmızıyı gör**

Ortak "Paket testleri". Beklenen: derleme hatası, `cannot find 'ObligationSnapshot' in scope` (ve benzerleri).

- [ ] **Step 4: Kavramları ekle**

`MotloKit/Sources/MotloDomain/Obligations.swift`:

```swift
//
//  Obligations.swift
//  MotloDomain
//
//  What a vehicle is kept up to date on: its inspection, its policies, its tax,
//  and anything else the owner names. Each one is the vehicle's own item; the
//  category only decides its icon, its field labels and where a renewal starts.
//

import Foundation

public enum ObligationCategory: String, CaseIterable, Sendable {
    case inspection, insurance, tax, other

    /// A new policy starts when the old one ends; an inspection or a payment
    /// starts the day it is done.
    public var renewsFromPreviousEnd: Bool { self == .insurance }
}

/// The ready-made items. Their names are translations; none belongs to one country.
public enum ObligationTemplate: String, CaseIterable, Sendable {
    case inspection, liabilityInsurance, comprehensiveInsurance, vehicleTax

    public var category: ObligationCategory {
        switch self {
        case .inspection: .inspection
        case .liabilityInsurance, .comprehensiveInsurance: .insurance
        case .vehicleTax: .tax
        }
    }

    /// Switched on in the setup step. Tax starts off because not every country has one.
    public var isOnByDefault: Bool { self == .inspection || self == .liabilityInsurance }
}

/// Where an obligation's name comes from. The app turns the last two into words.
public enum ObligationName: Hashable, Sendable {
    case custom(String)
    case template(ObligationTemplate)
    case category(ObligationCategory)
}

/// One period of an obligation, as the calculations read it.
public struct RenewalSnapshot: Hashable, Sendable {
    public let date: Date
    public let validUntil: Date
    public let providerName: String?

    public init(date: Date, validUntil: Date, providerName: String? = nil) {
        self.date = date
        self.validUntil = validUntil
        self.providerName = providerName
    }
}

public struct ObligationSnapshot: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let vehicleID: UUID
    public let category: ObligationCategory
    public let isTracked: Bool
    public let createdAt: Date
    public let setupDueDate: Date?
    public let renewals: [RenewalSnapshot]

    public init(id: UUID, vehicleID: UUID, category: ObligationCategory, isTracked: Bool,
                createdAt: Date, setupDueDate: Date?, renewals: [RenewalSnapshot]) {
        self.id = id
        self.vehicleID = vehicleID
        self.category = category
        self.isTracked = isTracked
        self.createdAt = createdAt
        self.setupDueDate = setupDueDate
        self.renewals = renewals
    }

    /// The period that reaches furthest. A policy entered late for an earlier
    /// year never pulls the date back.
    public var currentRenewal: RenewalSnapshot? {
        renewals.max { $0.validUntil < $1.validUntil }
    }

    /// When it runs out: the furthest renewal, or the date given when tracking
    /// started. nil means it is waiting for a date.
    public var dueDate: Date? { currentRenewal?.validUntil ?? setupDueDate }
}

/// A vehicle's due items: everything the notification plan needs to know.
public struct VehicleDueSnapshot: Hashable, Sendable {
    public let vehicleID: UUID
    public let items: [DueItem]

    public init(vehicleID: UUID, items: [DueItem]) {
        self.vehicleID = vehicleID
        self.items = items
    }
}
```

- [ ] **Step 5: Vade hesabını ekle**

`DueCalculator.swift`'in sonuna ekle (eski `DueEvaluation` ve `DueCalculator` yapısı Görev 4'e kadar yerinde kalır):

```swift
/// How far away a date is, in the words the owner reads.
public enum Remaining: Hashable, Sendable {
    case overdue(days: Int)
    case today
    case tomorrow
    case days(Int)
    case months(Int)
}

/// A tracked obligation measured against today.
public struct DueItem: Identifiable, Hashable, Sendable {
    public let obligationID: UUID
    public let vehicleID: UUID
    public let date: Date
    /// Where the current period began: the renewal that set the date, or a year
    /// before a date given at setup.
    public let periodStart: Date
    /// Negative once the date has passed.
    public let daysLeft: Int
    public let status: DueStatus
    /// How much of the period has gone by, 0…1.
    public let elapsed: Double
    public let remaining: Remaining

    public var id: UUID { obligationID }
}

extension DueCalculator {
    /// Within this many days an obligation is `soon`. Matches the first notification.
    public static let soonWithin = 30

    /// nil when it is not tracked or has no date yet.
    public static func item(for obligation: ObligationSnapshot, now: Date,
                            calendar: Calendar = .current) -> DueItem? {
        guard obligation.isTracked, let due = obligation.dueDate else { return nil }
        let today = calendar.startOfDay(for: now)
        let end = calendar.startOfDay(for: due)
        let start = calendar.startOfDay(for: obligation.currentRenewal?.date
            ?? calendar.date(byAdding: .year, value: -1, to: due) ?? due)
        let daysLeft = calendar.dateComponents([.day], from: today, to: end).day ?? 0
        return DueItem(obligationID: obligation.id, vehicleID: obligation.vehicleID, date: due,
                       periodStart: start, daysLeft: daysLeft, status: status(daysLeft: daysLeft),
                       elapsed: elapsed(from: start, to: end, now: today),
                       remaining: remaining(daysLeft: daysLeft, from: today, to: end, calendar: calendar))
    }

    /// Every tracked obligation with a date, nearest first; on the same day, the
    /// one tracked first.
    public static func items(for obligations: [ObligationSnapshot], now: Date,
                             calendar: Calendar = .current) -> [DueItem] {
        obligations
            .compactMap { obligation in
                item(for: obligation, now: now, calendar: calendar).map { (obligation.createdAt, $0) }
            }
            .sorted { lhs, rhs in
                let left = calendar.startOfDay(for: lhs.1.date)
                let right = calendar.startOfDay(for: rhs.1.date)
                return left != right ? left < right : lhs.0 < rhs.0
            }
            .map(\.1)
    }

    private static func status(daysLeft: Int) -> DueStatus {
        if daysLeft < 0 { return .overdue }
        return daysLeft <= soonWithin ? .soon : .upcoming
    }

    private static func remaining(daysLeft: Int, from today: Date, to end: Date,
                                  calendar: Calendar) -> Remaining {
        switch daysLeft {
        case ..<0: return .overdue(days: -daysLeft)
        case 0: return .today
        case 1: return .tomorrow
        case 2...soonWithin: return .days(daysLeft)
        default:
            let months = calendar.dateComponents([.month], from: today, to: end).month ?? 1
            return .months(max(1, months))
        }
    }

    private static func elapsed(from start: Date, to end: Date, now: Date) -> Double {
        let total = end.timeIntervalSince(start)
        guard total > 0 else { return 1 }
        return min(max(now.timeIntervalSince(start) / total, 0), 1)
    }
}
```

- [ ] **Step 6: Yeşili gör**

Ortak "Paket testleri". Beklenen: MotloDomain `Test run with 41 tests in 6 suites passed` (29 + 12), MotloData 25 test geçer.

- [ ] **Step 7: Commit**

```bash
cd /Users/dogukany/Documents/motlo && git add MotloKit && git commit -q -m "feat: Measure named obligations against today

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 2: Yenileme önerisi (MotloDomain)

**Files:**
- Create: `MotloKit/Sources/MotloDomain/RenewalSuggestion.swift`
- Create: `MotloKit/Tests/MotloDomainTests/RenewalSuggestionTests.swift`

**Interfaces:**
- Consumes: `ObligationSnapshot`, `RenewalSnapshot`, `ObligationCategory.renewsFromPreviousEnd` (Görev 1)
- Produces:
  - `enum RenewalPeriod { months(Int), days(Int) }`, `end(from:calendar:) -> Date`, `static between(_:_:calendar:) -> RenewalPeriod?`
  - `struct RenewalDraft { start, end, providerName, period, isRepeatedPeriod }`
  - `RenewalSuggestion.defaultPeriod = .months(12)`, `period(for:calendar:) -> RenewalPeriod?`, `draft(for:now:calendar:) -> RenewalDraft`, `end(from:for:calendar:) -> Date`

- [ ] **Step 1: Testleri yaz**

```swift
import Foundation
import MotloDomain
import Testing

@Suite("Renewal suggestion")
struct RenewalSuggestionTests {
    let now = Fixture.date("2026-09-18")

    func draft(_ obligation: ObligationSnapshot) -> RenewalDraft {
        RenewalSuggestion.draft(for: obligation, now: now, calendar: Fixture.calendar)
    }

    @Test func theLastPeriodRepeats() {
        let yearly = draft(Fixture.obligation(renewals: [Fixture.renewal("2025-09-10", "2026-09-10")]))
        #expect(yearly.period == .months(12))
        #expect(yearly.isRepeatedPeriod)
        #expect(Fixture.day(yearly.start) == "2026-09-18")
        #expect(Fixture.day(yearly.end) == "2027-09-18")

        let everyTwoYears = draft(Fixture.obligation(renewals: [Fixture.renewal("2024-09-10", "2026-09-10")]))
        #expect(everyTwoYears.period == .months(24))
        #expect(Fixture.day(everyTwoYears.end) == "2028-09-18")

        let halfYearly = draft(Fixture.obligation(.tax, renewals: [Fixture.renewal("2026-03-01", "2026-09-01")]))
        #expect(halfYearly.period == .months(6))
        #expect(Fixture.day(halfYearly.end) == "2027-03-18")
    }

    @Test func aYearFromTheLeapDayIsStillAYear() {
        let policy = Fixture.obligation(.insurance, renewals: [Fixture.renewal("2024-02-29", "2025-02-28")])
        let next = draft(policy)
        #expect(next.period == .months(12))
        #expect(Fixture.day(next.start) == "2025-02-28")
        #expect(Fixture.day(next.end) == "2026-02-28")
    }

    @Test func anOddLengthIsKeptInDays() {
        let odd = draft(Fixture.obligation(.other, renewals: [Fixture.renewal("2026-01-01", "2026-04-15")]))
        #expect(odd.period == .days(104))
        #expect(Fixture.day(odd.end) == "2026-12-31")
    }

    @Test func withoutAPreviousPeriodItIsAYear() {
        let first = draft(Fixture.obligation(setup: "2026-11-05"))
        #expect(first.period == .months(12))
        #expect(!first.isRepeatedPeriod)
        #expect(Fixture.day(first.start) == "2026-09-18")
        #expect(Fixture.day(first.end) == "2027-09-18")
    }

    @Test func insuranceStartsWhereTheOldPolicyEnds() {
        let renewed = draft(Fixture.obligation(.insurance, renewals: [Fixture.renewal("2025-10-10", "2026-10-10")]))
        #expect(Fixture.day(renewed.start) == "2026-10-10")
        #expect(Fixture.day(renewed.end) == "2027-10-10")

        let fromSetup = draft(Fixture.obligation(.insurance, setup: "2026-11-05"))
        #expect(Fixture.day(fromSetup.start) == "2026-11-05")
        #expect(Fixture.day(fromSetup.end) == "2027-11-05")
    }

    @Test func everythingElseStartsToday() {
        let tax = draft(Fixture.obligation(.tax, renewals: [Fixture.renewal("2025-10-10", "2026-10-10")]))
        #expect(Fixture.day(tax.start) == "2026-09-18")
    }

    @Test func theProviderComesFromTheCurrentPeriod() {
        let policy = Fixture.obligation(.insurance, renewals: [
            Fixture.renewal("2025-10-10", "2026-10-10", provider: "Anadolu Sigorta"),
            Fixture.renewal("2024-10-10", "2025-10-10", provider: "Axa"),
        ])
        #expect(draft(policy).providerName == "Anadolu Sigorta")
        #expect(draft(Fixture.obligation()).providerName == nil)
    }

    @Test func theEndFollowsANewStart() {
        let inspection = Fixture.obligation(renewals: [Fixture.renewal("2024-09-10", "2026-09-10")])
        let end = RenewalSuggestion.end(from: Fixture.date("2026-12-01"), for: inspection, calendar: Fixture.calendar)
        #expect(Fixture.day(end) == "2028-12-01")
    }

    @Test func aDraftAlwaysEndsAfterItStarts() {
        let cases = [
            Fixture.obligation(),
            Fixture.obligation(.insurance, setup: "2026-01-01"),
            Fixture.obligation(.tax, renewals: [Fixture.renewal("2026-09-18", "2026-09-18")]),
        ]
        for obligation in cases {
            let next = draft(obligation)
            #expect(next.end > next.start)
        }
    }
}
```

- [ ] **Step 2: Kırmızıyı gör**

Beklenen: `cannot find 'RenewalSuggestion' in scope`.

- [ ] **Step 3: Uygula**

`MotloKit/Sources/MotloDomain/RenewalSuggestion.swift`:

```swift
//
//  RenewalSuggestion.swift
//  MotloDomain
//
//  What a new period of an obligation starts as. An inspection is good for a
//  year in one country and two in another, and tax is paid once or twice a year,
//  so motlo repeats the owner's last period instead of keeping a table of
//  countries. The first time, it is a year; the owner corrects it.
//

import Foundation

public enum RenewalPeriod: Hashable, Sendable {
    case months(Int)
    case days(Int)

    public func end(from start: Date, calendar: Calendar) -> Date {
        switch self {
        case let .months(count): calendar.date(byAdding: .month, value: count, to: start) ?? start
        case let .days(count): calendar.date(byAdding: .day, value: count, to: start) ?? start
        }
    }

    /// The length of a period, in whole calendar months when it is that — a year
    /// from 29 February ends on 28 February — and in days otherwise. nil when it
    /// does not run forwards.
    public static func between(_ start: Date, _ end: Date, calendar: Calendar) -> RenewalPeriod? {
        let first = calendar.startOfDay(for: start)
        let last = calendar.startOfDay(for: end)
        guard last > first else { return nil }
        let months = calendar.dateComponents([.month], from: first, to: last).month ?? 0
        for candidate in [months, months + 1] where candidate > 0 {
            if let date = calendar.date(byAdding: .month, value: candidate, to: first),
               calendar.isDate(date, inSameDayAs: last) {
                return .months(candidate)
            }
        }
        return .days(calendar.dateComponents([.day], from: first, to: last).day ?? 0)
    }
}

public struct RenewalDraft: Hashable, Sendable {
    public let start: Date
    public let end: Date
    /// The insurer or station of the period before, if there was one.
    public let providerName: String?
    public let period: RenewalPeriod
    /// Whether the period repeats the one before rather than the one-year default.
    public let isRepeatedPeriod: Bool
}

public enum RenewalSuggestion {
    public static let defaultPeriod = RenewalPeriod.months(12)

    /// The length of the current period; nil before the first renewal.
    public static func period(for obligation: ObligationSnapshot, calendar: Calendar = .current) -> RenewalPeriod? {
        guard let current = obligation.currentRenewal else { return nil }
        return RenewalPeriod.between(current.date, current.validUntil, calendar: calendar)
    }

    /// A policy starts where the old one ends; anything else starts today. The
    /// amount is left for the owner.
    public static func draft(for obligation: ObligationSnapshot, now: Date,
                             calendar: Calendar = .current) -> RenewalDraft {
        let repeated = period(for: obligation, calendar: calendar)
        let period = repeated ?? defaultPeriod
        let today = calendar.startOfDay(for: now)
        let start = obligation.category.renewsFromPreviousEnd
            ? obligation.dueDate.map { calendar.startOfDay(for: $0) } ?? today
            : today
        return RenewalDraft(start: start, end: period.end(from: start, calendar: calendar),
                            providerName: obligation.currentRenewal?.providerName,
                            period: period, isRepeatedPeriod: repeated != nil)
    }

    /// The end for a start the owner changed, the same period later.
    public static func end(from start: Date, for obligation: ObligationSnapshot,
                           calendar: Calendar = .current) -> Date {
        (period(for: obligation, calendar: calendar) ?? defaultPeriod)
            .end(from: calendar.startOfDay(for: start), calendar: calendar)
    }
}
```

- [ ] **Step 4: Yeşili gör**

Beklenen: MotloDomain `Test run with 50 tests in 7 suites passed` (41 + 9).

- [ ] **Step 5: Commit**

```bash
cd /Users/dogukany/Documents/motlo && git add MotloKit && git commit -q -m "feat: Suggest a renewal from the obligation's last period

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 3: Bildirim planı kalemlerden (MotloDomain)

**Files:**
- Modify: `MotloKit/Sources/MotloDomain/NotificationPlan.swift`
- Create: `MotloKit/Tests/MotloDomainTests/ObligationNotificationTests.swift`

**Interfaces:**
- Consumes: `VehicleDueSnapshot`, `DueItem`, `DueCalculator.items` (Görev 1)
- Produces: `PlannedNotification.obligationIDs: [UUID]` (saklanan alan; `reminderIDs` Görev 4'e kadar takma ad), `NotificationPlan.plan(for vehicles: [VehicleDueSnapshot], at minutes: Int = 540, now: Date, calendar: Calendar = .current, limit: Int = 64) -> [PlannedNotification]`

- [ ] **Step 1: Testleri yaz**

```swift
import Foundation
import MotloDomain
import Testing

@Suite("Obligation notifications")
struct ObligationNotificationTests {
    let now = Fixture.date("2026-09-18")

    func vehicle(_ obligations: ObligationSnapshot..., id: UUID = Fixture.vehicleID) -> VehicleDueSnapshot {
        VehicleDueSnapshot(vehicleID: id, items: DueCalculator.items(for: obligations, now: now, calendar: Fixture.calendar))
    }

    func plan(_ vehicles: [VehicleDueSnapshot], at minutes: Int = 9 * 60) -> [PlannedNotification] {
        NotificationPlan.plan(for: vehicles, at: minutes, now: now, calendar: Fixture.calendar)
    }

    @Test func thirtySevenAndOneDaysBeforeAndTheDayItself() {
        let obligation = Fixture.obligation(setup: "2026-12-01")
        let notifications = plan([vehicle(obligation)])
        #expect(notifications.map(\.daysBefore) == [30, 7, 1, 0])
        #expect(notifications.map { Fixture.day($0.date) } == ["2026-11-01", "2026-11-24", "2026-11-30", "2026-12-01"])
        #expect(notifications.allSatisfy { $0.obligationIDs == [obligation.id] && $0.vehicleID == Fixture.vehicleID })
    }

    @Test func theOwnersTimeOfDay() throws {
        let fire = try #require(plan([vehicle(Fixture.obligation(setup: "2026-12-01"))], at: 20 * 60 + 30).first?.date)
        let time = Fixture.calendar.dateComponents([.hour, .minute], from: fire)
        #expect(time.hour == 20)
        #expect(time.minute == 30)
    }

    @Test func momentsThatHavePassedAreSkipped() {
        #expect(plan([vehicle(Fixture.obligation(setup: "2026-09-19"))]).map(\.daysBefore) == [1, 0])
    }

    @Test func whatFallsOnTheSameDayArrivesTogether() throws {
        let policy = Fixture.obligation(.insurance, setup: "2026-12-01", created: "2025-01-01")
        let tax = Fixture.obligation(.tax, setup: "2026-12-01", created: "2025-02-01")
        let notifications = plan([vehicle(policy, tax)])
        #expect(notifications.count == 4)
        #expect(try #require(notifications.first).obligationIDs == [policy.id, tax.id])
    }

    @Test func differentVehiclesStayApart() {
        let other = UUID()
        let mine = vehicle(Fixture.obligation(.tax, setup: "2026-12-01"))
        let theirs = vehicle(Fixture.obligation(.tax, setup: "2026-12-01", vehicle: other), id: other)
        #expect(plan([mine, theirs]).count == 8)
    }

    @Test func untrackedAndUndatedObligationsAreSilent() {
        let quiet = vehicle(Fixture.obligation(setup: "2026-12-01", tracked: false), Fixture.obligation())
        #expect(plan([quiet]).isEmpty)
    }

    @Test func idsAreStable() {
        let fleet = [vehicle(Fixture.obligation(setup: "2026-12-01"))]
        #expect(plan(fleet).map(\.id) == plan(fleet).map(\.id))
    }

    @Test func onlyTheNearestSixtyFour() {
        let fleet = (0..<40).map { index in
            let id = UUID()
            let due = Fixture.day(Fixture.calendar.date(byAdding: .day, value: 60 + index * 10, to: now))!
            return vehicle(Fixture.obligation(setup: due, vehicle: id), id: id)
        }
        let notifications = plan(fleet)
        #expect(notifications.count == NotificationPlan.limit)
        #expect(notifications == notifications.sorted { $0.date < $1.date })
    }
}
```

- [ ] **Step 2: Kırmızıyı gör**

Beklenen: `extra argument 'at' in call` ya da `value of type 'PlannedNotification' has no member 'obligationIDs'`.

- [ ] **Step 3: Uygula**

`NotificationPlan.swift`'te `PlannedNotification`'ı şu hale getir (saklanan alan `obligationIDs`; eski çağıranlar için geçici takma ad):

```swift
/// One notification: everything due on the same vehicle, on the same day, at the
/// same remove, arrives together.
public struct PlannedNotification: Identifiable, Hashable, Sendable {
    public let id: String
    public let vehicleID: UUID
    /// The obligations it speaks for, nearest and oldest first.
    public let obligationIDs: [UUID]
    /// 30, 7, 1 or 0 — 0 being the day itself.
    public let daysBefore: Int
    public let date: Date

    public init(id: String, vehicleID: UUID, obligationIDs: [UUID], daysBefore: Int, date: Date) {
        self.id = id
        self.vehicleID = vehicleID
        self.obligationIDs = obligationIDs
        self.daysBefore = daysBefore
        self.date = date
    }

    /// Until the reminders are gone.
    public var reminderIDs: [UUID] { obligationIDs }
}
```

Eski `plan(for reminders:...)` içindeki `PlannedNotification(... reminderIDs: ids ...)` çağrısını `obligationIDs: ids` yap. `NotificationPlan`'a yeni fonksiyonu ekle:

```swift
    /// Every alert for the vehicles' due items, nearest first. `minutes` is the
    /// time of day, counted from midnight. Moments that have passed are skipped,
    /// so an obligation due tomorrow only gets its remaining alerts.
    public static func plan(for vehicles: [VehicleDueSnapshot], at minutes: Int = 9 * 60, now: Date,
                            calendar: Calendar = .current, limit: Int = limit) -> [PlannedNotification] {
        var groups: [Key: [UUID]] = [:]
        for vehicle in vehicles {
            for item in vehicle.items {
                for days in daysBefore {
                    guard let day = calendar.date(byAdding: .day, value: -days, to: calendar.startOfDay(for: item.date)),
                          let fire = calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day),
                          fire > now
                    else { continue }
                    groups[Key(vehicleID: vehicle.vehicleID, daysBefore: days, date: fire), default: []]
                        .append(item.obligationID)
                }
            }
        }
        return groups
            .map { key, ids in
                PlannedNotification(id: key.identifier, vehicleID: key.vehicleID,
                                    obligationIDs: ids, daysBefore: key.daysBefore, date: key.date)
            }
            .sorted { ($0.date, $0.id) < ($1.date, $1.id) }
            .prefix(limit)
            .map { $0 }
    }
```

- [ ] **Step 4: Yeşili gör**

Beklenen: MotloDomain `Test run with 58 tests in 8 suites passed` (50 + 8).

- [ ] **Step 5: Commit**

```bash
cd /Users/dogukany/Documents/motlo && git add MotloKit && git commit -q -m "feat: Plan notifications from due obligations

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 4: Veri modeli kalemlere geçer, hatırlatmalar kalkar (MotloKit)

**Files:**
- Create: `MotloKit/Sources/MotloData/Obligation.swift`
- Delete: `MotloKit/Sources/MotloData/VehicleReminder.swift`
- Modify: `MotloKit/Sources/MotloData/Vehicle.swift`, `VehicleRecord.swift`, `MotloStore.swift`
- Modify: `MotloKit/Sources/MotloDomain/Kinds.swift`, `Snapshots.swift`, `DueCalculator.swift`, `NotificationPlan.swift`
- Delete: `MotloKit/Tests/MotloDomainTests/DueCalculatorTests.swift`, `NotificationPlanTests.swift`
- Modify: `MotloKit/Tests/MotloDomainTests/Fixture.swift` (`reminder(...)` çıkar)
- Modify: `MotloKit/Tests/MotloDataTests/StoreTests.swift`

**Interfaces:**
- Consumes: Görev 1–3'ün tamamı
- Produces:
  - `RecordKind = maintenance, repair, expense, renewal`; `needsAmount` yalnızca `expense`; bilinmeyen ham değer → `.expense`
  - `@Model Obligation(category:template:vehicle:)`: `id, categoryRaw, templateRaw?, customName?, setupDueDate?, isTracked, createdAt, vehicle?, records?`; `category`, `template`, `nameSource: ObligationName`, `rename(_:)`, `renewals: [VehicleRecord]` (en yeni önce), `snapshot`, `dueDate`, `renew(from:until:in:) -> VehicleRecord`
  - `VehicleRecord.obligation: Obligation?`, `enforceKindRules()`; `coverageRaw`/`coverage` yok
  - `Vehicle.obligations`, `trackedObligations`, `obligation(for:)`, `track(_:until:in:)`, `track(named:category:until:in:)`, `dueItems(now:calendar:)`, `dueSnapshot(now:calendar:)`
  - `DueCalculator` artık yalnızca statik (enum); `DueEvaluation`, `ReminderSnapshot`, `ReminderKind`, `InsuranceCoverage`, `VehicleReminder`, `Upcoming`, `openReminders`, `upcoming()`, `lastValidityPeriod(for:)`, `PlannedNotification.reminderIDs`, eski `NotificationPlan.plan(for: [ReminderSnapshot]...)` yok
  - `MotloStore.schema = [Vehicle, VehicleRecord, Obligation, OdometerReading]`

- [ ] **Step 1: Depo testlerini yeni modele göre yaz**

`StoreTests.swift`:
- `Store`'a yardımcı ekle:

```swift
    func renewal(of obligation: Obligation, from start: String, until end: String) -> VehicleRecord {
        obligation.renew(from: Fixture.date(start), until: Fixture.date(end), in: context)
    }
```

(Dosyanın sonundaki `Fixture` `Store`'dan önce tanımlı değil ama aynı modülde; sorun değil.)
- `@Suite("Reminder lifecycle")` ve `@Suite("Validity period")` bloklarını tamamen sil.
- `DeletionTests`'i şununla değiştir:

```swift
@MainActor
@Suite("Deletion")
struct DeletionTests {
    let store: Store

    init() throws {
        store = try Store()
    }

    @Test func deletingAVehicleTakesEverythingItOwns() throws {
        let vehicle = store.vehicle(mileage: 40_000)
        store.record(.maintenance, mileage: 48_000, of: vehicle)
        let policy = vehicle.track(.liabilityInsurance, until: Fixture.date("2027-01-01"), in: store.context)
        store.renewal(of: policy, from: "2026-01-01", until: "2027-01-01")
        try store.context.save()

        store.context.delete(vehicle)
        try store.context.save()

        #expect(try store.count(Vehicle.self) == 0)
        #expect(try store.count(VehicleRecord.self) == 0)
        #expect(try store.count(Obligation.self) == 0)
        #expect(try store.count(OdometerReading.self) == 0)
    }

    @Test func deletingARenewalKeepsItsObligation() throws {
        let vehicle = store.vehicle()
        let inspection = vehicle.track(.inspection, in: store.context)
        let renewal = store.renewal(of: inspection, from: "2026-01-01", until: "2028-01-01")
        renewal.setMileage(52_000, in: store.context)
        try store.context.save()

        store.context.delete(renewal)
        try store.context.save()

        #expect(try store.count(Obligation.self) == 1)
        #expect(try store.count(OdometerReading.self) == 0)
        #expect(inspection.renewals.isEmpty)
    }
}
```

- `StoredValueTests`'te `rawStringsSurviveAReload`, `theDefaultsMatchTheDomainEnums`, `aKindThatNoLongerExistsReadsAsOther` testlerini şunlarla değiştir (`aNewRecordInheritsTheVehiclesCurrency` ve `aVehicleReadsAsItsNickname` kalır):

```swift
    @Test func rawStringsSurviveAReload() throws {
        let vehicle = store.vehicle()
        let policy = vehicle.track(.comprehensiveInsurance, in: store.context)
        store.renewal(of: policy, from: "2026-01-01", until: "2027-01-01")
        try store.context.save()

        let reloaded = try #require(try store.context.fetch(FetchDescriptor<VehicleRecord>()).first)
        #expect(reloaded.kind == .renewal)
        #expect(reloaded.obligation?.template == .comprehensiveInsurance)
        #expect(reloaded.obligation?.category == .insurance)
    }

    @Test func theDefaultsMatchTheDomainEnums() {
        // The models spell their defaults as literals; these are the strings they mean.
        #expect(RecordKind.expense.rawValue == "expense")
        #expect(ObligationCategory.other.rawValue == "other")
        #expect(VehicleRecord(kindRaw: "nonsense").kind == .expense)
        let unknown = Obligation(category: .tax)
        unknown.categoryRaw = "nonsense"
        unknown.templateRaw = "nonsense"
        #expect(unknown.category == .other)
        #expect(unknown.template == nil)
    }

    @Test func kindsThatNoLongerExistReadAsExpense() {
        // Records logged before obligations had names must still open.
        for raw in ["fuel", "inspection", "insurance", "tax", "other"] {
            #expect(VehicleRecord(kindRaw: raw).kind == .expense)
        }
    }

    @Test func onlyARenewalBelongsToAnObligation() {
        let vehicle = store.vehicle()
        let tax = vehicle.track(.vehicleTax, in: store.context)
        let expense = store.record(.expense, of: vehicle)
        expense.obligation = tax
        expense.validUntil = Fixture.date("2027-01-01")
        expense.expenseCategory = .parking
        expense.enforceKindRules()
        #expect(expense.obligation == nil)
        #expect(expense.validUntil == nil)
        #expect(expense.expenseCategory == .parking)

        let renewal = store.renewal(of: tax, from: "2026-01-01", until: "2027-01-01")
        renewal.enforceKindRules()
        #expect(renewal.obligation?.id == tax.id)
        #expect(renewal.validUntil != nil)
    }
```

- Yeni suite ekle:

```swift
@MainActor
@Suite("Obligations")
struct ObligationTests {
    let store: Store

    init() throws {
        store = try Store()
    }

    @Test func trackingATemplateStartsFromItsSetupDate() throws {
        let vehicle = store.vehicle()
        let inspection = vehicle.track(.inspection, until: Fixture.date("2027-11-19"), in: store.context)
        #expect(vehicle.trackedObligations.map(\.id) == [inspection.id])
        #expect(inspection.category == .inspection)
        #expect(inspection.nameSource == .template(.inspection))
        #expect(Fixture.day(inspection.dueDate) == "2027-11-19")
    }

    @Test func aTemplateIsTrackedOnce() {
        let vehicle = store.vehicle()
        let first = vehicle.track(.vehicleTax, in: store.context)
        let second = vehicle.track(.vehicleTax, until: Fixture.date("2027-01-31"), in: store.context)
        #expect(first.id == second.id)
        #expect((vehicle.obligations ?? []).count == 1)
        #expect(Fixture.day(first.setupDueDate) == "2027-01-31")
    }

    @Test func lettingGoKeepsHistoryAndTakingUpBringsItBack() throws {
        let vehicle = store.vehicle()
        let policy = vehicle.track(.liabilityInsurance, in: store.context)
        store.renewal(of: policy, from: "2026-03-15", until: "2027-03-15")
        policy.isTracked = false

        #expect(vehicle.trackedObligations.isEmpty)
        #expect(vehicle.dueItems().isEmpty)
        #expect((vehicle.records ?? []).count == 1)

        let back = vehicle.track(.liabilityInsurance, until: Fixture.date("2030-01-01"), in: store.context)
        #expect(back.id == policy.id)
        #expect(back.isTracked)
        #expect(back.renewals.count == 1)
        // Its history decides the date, not the one offered when taking it up.
        #expect(Fixture.day(back.dueDate) == "2027-03-15")
    }

    @Test func renamingAndClearingTheName() {
        let vehicle = store.vehicle()
        let tax = vehicle.track(.vehicleTax, in: store.context)
        tax.rename("  MTV ")
        #expect(tax.nameSource == .custom("MTV"))
        tax.rename("   ")
        #expect(tax.nameSource == .template(.vehicleTax))
    }

    @Test func somethingTheOwnerNames() {
        let vehicle = store.vehicle()
        let vignette = vehicle.track(named: "Otoyol vinyeti", category: .other,
                                     until: Fixture.date("2027-01-31"), in: store.context)
        #expect(vignette.nameSource == .custom("Otoyol vinyeti"))
        #expect(vignette.template == nil)
        #expect(vehicle.obligation(for: .vehicleTax) == nil)
        let unnamed = Obligation(category: .insurance)
        #expect(unnamed.nameSource == .category(.insurance))
    }

    @Test func aRenewalIsAPeriodOfItsObligation() {
        let vehicle = store.vehicle()
        let inspection = vehicle.track(.inspection, until: Fixture.date("2026-10-01"), in: store.context)
        let renewal = store.renewal(of: inspection, from: "2026-09-20", until: "2028-09-20")
        #expect(renewal.kind == .renewal)
        #expect(renewal.vehicle?.id == vehicle.id)
        #expect(renewal.currencyCode == vehicle.currencyCode)
        #expect(Fixture.day(inspection.dueDate) == "2028-09-20")
        #expect(inspection.renewals.map(\.id) == [renewal.id])
    }

    @Test func dueItemsCoverOnlyTrackedAndDated() {
        let vehicle = store.vehicle()
        let dated = vehicle.track(.inspection, until: Fixture.date("2027-01-01"), in: store.context)
        vehicle.track(.vehicleTax, in: store.context)
        let dropped = vehicle.track(.liabilityInsurance, until: Fixture.date("2027-02-01"), in: store.context)
        dropped.isTracked = false
        #expect(vehicle.dueItems().map(\.obligationID) == [dated.id])
        #expect(vehicle.dueSnapshot().vehicleID == vehicle.id)
    }
}
```

- [ ] **Step 2: Kırmızıyı gör**

Beklenen: `cannot find 'Obligation' in scope`.

- [ ] **Step 3: Domain'den eski hatırlatma API'sini sil**

`Kinds.swift`: `RecordKind`'ı şununla değiştir, `ReminderKind` ve `InsuranceCoverage` bloklarını sil:

```swift
/// What happened. One record type covers services, expenses and the periods of
/// obligations; the kind decides which of its fields carry meaning.
public enum RecordKind: String, CaseIterable, Sendable {
    case maintenance     // a logged service, no catalogue behind it
    case repair
    case expense         // see ExpenseCategory
    case renewal         // one period of an obligation: a policy, an inspection, a tax payment

    /// Kinds whose amount is the point of the record, not an optional detail.
    public var needsAmount: Bool { self == .expense }
}
```

`Snapshots.swift`: `ReminderSnapshot`'ı sil, `OdometerSnapshot` kalır; başındaki yorum aynı.

`DueCalculator.swift`'i tamamen şuna çevir: başlık yorumu, `DueStatus`, `Remaining`, `DueItem` ve `public enum DueCalculator { ... }` (Görev 1'deki `extension DueCalculator` gövdesi artık enum'un gövdesi). `DueEvaluation` ve eski yapı gider. Başlık yorumu:

```swift
//
//  DueCalculator.swift
//  MotloDomain
//
//  How close each tracked obligation is. Pure: the same obligations on the same
//  day always give the same answer, so the Garage, the add sheet and the
//  notifications never disagree.
//
```

`NotificationPlan.swift`: eski `plan(for reminders: [ReminderSnapshot], ...)` fonksiyonunu ve `reminderIDs` takma adını sil; başlık yorumunu şuna çevir:

```swift
//
//  NotificationPlan.swift
//  motlo
//
//  When the owner hears about a tracked obligation: 30, 7 and 1 days before its
//  date and on the day, at the time set in Settings. Everything due on the same
//  vehicle on the same day arrives in one notification.
//
```

(ikinci satır `MotloDomain` olmalı.)

`Tests/MotloDomainTests/DueCalculatorTests.swift` ve `NotificationPlanTests.swift`'i sil; `Fixture.swift`'ten `reminder(...)`'ı sil.

- [ ] **Step 4: `Obligation` modelini ekle**

`MotloKit/Sources/MotloData/Obligation.swift`:

```swift
//
//  Obligation.swift
//  MotloData
//
//  Something the vehicle is kept up to date on — its inspection, a policy, its
//  tax, a vignette — and the renewals that carried it from period to period.
//  An obligation is never deleted on its own: letting it go stops tracking it
//  and keeps its history.
//

import Foundation
import MotloDomain
import SwiftData

@Model
public final class Obligation {
    public var id: UUID = UUID()
    public var categoryRaw: String = "other"
    /// Set for the ready-made items, whose names come from the translation.
    public var templateRaw: String?
    /// The owner's own name. Items without a template always have one.
    public var customName: String?
    /// The end date given when tracking started; used until the first renewal.
    public var setupDueDate: Date?
    public var isTracked: Bool = true
    public var createdAt: Date = Date.now

    public var vehicle: Vehicle?
    @Relationship(deleteRule: .nullify, inverse: \VehicleRecord.obligation)
    public var records: [VehicleRecord]? = []

    public init(category: ObligationCategory, template: ObligationTemplate? = nil, vehicle: Vehicle? = nil) {
        self.id = UUID()
        self.categoryRaw = category.rawValue
        self.templateRaw = template?.rawValue
        self.vehicle = vehicle
        self.createdAt = .now
    }
}

extension Obligation {
    public var category: ObligationCategory {
        get { ObligationCategory(rawValue: categoryRaw) ?? .other }
        set { categoryRaw = newValue.rawValue }
    }

    public var template: ObligationTemplate? { templateRaw.flatMap(ObligationTemplate.init) }

    public var nameSource: ObligationName {
        if let customName, !customName.isEmpty { return .custom(customName) }
        if let template { return .template(template) }
        return .category(category)
    }

    /// A blank name goes back to the template's.
    public func rename(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        customName = trimmed.isEmpty ? nil : trimmed
    }

    /// Its periods, newest first.
    public var renewals: [VehicleRecord] {
        (records ?? [])
            .filter { $0.kind == .renewal && $0.validUntil != nil }
            .sorted { ($0.date, $0.id.uuidString) > ($1.date, $1.id.uuidString) }
    }

    public var snapshot: ObligationSnapshot {
        ObligationSnapshot(
            id: id, vehicleID: vehicle?.id ?? id, category: category, isTracked: isTracked,
            createdAt: createdAt, setupDueDate: setupDueDate,
            renewals: renewals.compactMap { record in
                record.validUntil.map { RenewalSnapshot(date: record.date, validUntil: $0, providerName: record.providerName) }
            })
    }

    /// When it runs out; nil while it waits for a date.
    public var dueDate: Date? { snapshot.dueDate }

    /// Logs one period. The record takes the vehicle's currency like any other.
    @discardableResult
    public func renew(from start: Date, until end: Date, in context: ModelContext) -> VehicleRecord {
        let record = VehicleRecord(kindRaw: RecordKind.renewal.rawValue, date: start, vehicle: vehicle)
        context.insert(record)
        record.validUntil = end
        record.obligation = self
        return record
    }
}
```

- [ ] **Step 5: `VehicleRecord`, `Vehicle` ve depoyu güncelle**

`VehicleRecord.swift`:
- `kindRaw` varsayılanı `"expense"`; `coverageRaw` ve `coverage` silinir.
- `validUntil` yorumu: `/// Renewals only: how far this period reaches — the policy's end, the inspection's validity, the next tax payment.`
- `vehicle`'ın altına:

```swift
    /// Renewals only: the obligation this period belongs to.
    public var obligation: Obligation?
```

- `kind` getter: `RecordKind(rawValue: kindRaw) ?? .expense`.
- `extension VehicleRecord`'a ekle:

```swift
    /// Clears what this kind does not carry: only a renewal belongs to an
    /// obligation and covers a period, and only an expense has a category.
    public func enforceKindRules() {
        if kind != .renewal {
            obligation = nil
            validUntil = nil
        }
        if kind != .expense { expenseCategory = nil }
    }
```

- Dosya başı yorumu: `//  Something that happened and was paid for: a service, a repair, an expense,` / `//  or one period of an obligation. The kind decides which fields carry meaning.`

`Vehicle.swift`:
- `reminders` ilişkisi yerine:

```swift
    @Relationship(deleteRule: .cascade, inverse: \Obligation.vehicle)
    public var obligations: [Obligation]? = []
```

- `openReminders`, `upcoming(now:calculator:)`, `lastValidityPeriod(for:calendar:)` ve dosya sonundaki `Upcoming` yapısını sil; `extension Vehicle`'a ekle:

```swift
    /// What the vehicle is kept up to date on, in the order it was added.
    public var trackedObligations: [Obligation] {
        (obligations ?? []).filter(\.isTracked).sorted { $0.createdAt < $1.createdAt }
    }

    /// The template's item, tracked or not. A template is never tracked twice.
    public func obligation(for template: ObligationTemplate) -> Obligation? {
        (obligations ?? []).first { $0.template == template }
    }

    /// Starts tracking a template, or takes up one that was let go, with its history.
    @discardableResult
    public func track(_ template: ObligationTemplate, until dueDate: Date? = nil,
                      in context: ModelContext) -> Obligation {
        if let existing = obligation(for: template) {
            existing.isTracked = true
            if existing.renewals.isEmpty, let dueDate { existing.setupDueDate = dueDate }
            return existing
        }
        let obligation = Obligation(category: template.category, template: template, vehicle: self)
        obligation.setupDueDate = dueDate
        context.insert(obligation)
        return obligation
    }

    /// Starts tracking something the owner names themselves.
    @discardableResult
    public func track(named name: String, category: ObligationCategory, until dueDate: Date?,
                      in context: ModelContext) -> Obligation {
        let obligation = Obligation(category: category, vehicle: self)
        obligation.rename(name)
        obligation.setupDueDate = dueDate
        context.insert(obligation)
        return obligation
    }

    /// Tracked obligations with a date, nearest first.
    public func dueItems(now: Date = .now, calendar: Calendar = .current) -> [DueItem] {
        DueCalculator.items(for: (obligations ?? []).map(\.snapshot), now: now, calendar: calendar)
    }

    public func dueSnapshot(now: Date = .now, calendar: Calendar = .current) -> VehicleDueSnapshot {
        VehicleDueSnapshot(vehicleID: id, items: dueItems(now: now, calendar: calendar))
    }
```

- `latestMileage` yorumundan "Reminders are measured against this, never against an estimate." cümlesini çıkar.

`MotloStore.swift`: şema `Schema([Vehicle.self, VehicleRecord.self, Obligation.self, OdometerReading.self])`; model listesi:

```swift
//    Vehicle           the car, and what can be read off it
//    VehicleRecord     something that happened and was paid for
//    Obligation        something the vehicle is kept up to date on
//    OdometerReading   one mileage entry — the only place a mileage is stored
```

`git rm MotloKit/Sources/MotloData/VehicleReminder.swift`.

- [ ] **Step 6: Yeşili gör**

Ortak "Paket testleri". Beklenen: MotloDomain `Test run with 38 tests in 5 suites passed` (58 − eski 20), MotloData `Test run with 20 tests in 4 suites passed`. Uygulama hedefi bu noktada derlenmez (Görev 5).

- [ ] **Step 7: Commit**

```bash
cd /Users/dogukany/Documents/motlo && git add -A MotloKit && git commit -q -m "feat: Keep obligations as the vehicle's named items

Reminders are gone: a tracked obligation is reminded about by itself, and
each of its periods is a renewal record. The app target builds again with
the next commit.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 5: Uygulama yeni modele geçer; yenileme formu

**Files:**
- Delete: `motlo/Reminders/RemindersView.swift`, `motlo/Reminders/ReminderEditor.swift`
- Create: `motlo/Tracking/RenewalEditor.swift`, `motlo/Components/GaugeBar.swift`
- Modify: `Shared/Titles.swift`, `Shared/DueDisplay.swift`, `motlo/Support/Notifications.swift`, `motlo/Components/Rows.swift`, `motlo/Garage/GarageView.swift`, `motlo/Records/RecordEditor.swift`, `motlo/Records/RecordDetailView.swift`, `motlo/History/HistoryView.swift`, `motlo/History/Export.swift`, `motlo/Garage/EmptyGarage.swift` (metin), `Shared/Localizable.xcstrings`

**Interfaces:**
- Consumes: Görev 4'ün tamamı
- Produces (uygulama içi):
  - `extension Obligation { var name: String }` ve `extension ObligationName { var text: String }` (`Shared/Titles.swift`)
  - `ObligationCategory.title/symbol/amountLabel/startLabel/endLabel/providerLabel: LocalizedStringKey?`, `ObligationTemplate.title`
  - `Remaining.text: String`, `RenewalPeriod.text: String` (`Shared/DueDisplay.swift`)
  - `GaugeBar(progress: Double, status: DueStatus)` — 3 pt, yakında amber, gecikmiş kırmızı ve dolu, ileride `primary`
  - `DueRow(name:item:)` ve `UndatedRow(name:)` (`Rows.swift`)
  - `RenewalEditor(obligation: Obligation, record: VehicleRecord? = nil)`
  - `GarageSheet` vakaları: `.vehicle(Vehicle?)`, `.mileage(Vehicle)`, `.record(RecordKind, Vehicle)`, `.renewal(Obligation)`, `.paywall` (Görev 6–9 ekler)

Adımlar:

- [ ] **Step 1: Adlar ve simgeler (`Shared/Titles.swift`)**
  - `RecordKind.title`: Service, Repair, Expense, Renewal. `symbol`: wrench.and.screwdriver, hammer, creditcard, arrow.triangle.2.circlepath. `addTitle` yalnızca maintenance/repair/expense için anlamlı: renewal için "Renew".
  - `ObligationCategory.title`: Inspection, Insurance, Tax, Other. `symbol`: checkmark.seal, shield.lefthalf.filled, building.columns, ellipsis.circle.
  - Kategori alan etiketleri (spec §5 "Alan etiketleri"): amount Fee/Premium/Amount/Amount; start Inspected on/Starts/Paid on/Date; end Valid until/Policy ends/Next payment/Ends; provider Station/Insurer/nil/Place.
  - `ObligationTemplate.title`: Inspection, Liability insurance, Comprehensive insurance, Vehicle tax.
  - `ObligationName.text` ve `Obligation.name` (`import MotloData` eklenir).
  - `ReminderKind` ve `InsuranceCoverage` uzantıları silinir.
- [ ] **Step 2: Kalan süre metni (`Shared/DueDisplay.swift`)** — dosya yeniden yazılır: `Remaining.text` → "%lld days late" (mevcut, tr "gün geçti"), "Today", "Tomorrow", "%lld days", "%lld months"; `RenewalPeriod.text` → ay 12'nin katıysa "%lld years" (yeni çoğul), değilse "%lld months"; günse "%lld days".
- [ ] **Step 3: `GaugeBar`, `DueRow`, `UndatedRow`** — `ReminderRow` silinir. `DueRow`: solda ad, sağda kalan süre (`figure()`, yakında/gecikmişte durum rengi ve kalın), altında `GaugeBar`; tek erişilebilirlik öğesi: "Kasko, 12 gün". `UndatedRow`: ad soluk, sağda "Add date" (vurgulu). `RecordRow`'da yenilemenin simgesi kalemin kategorisinden; `VehicleRecord.title` yenilemede `obligation?.name`.
- [ ] **Step 4: Bildirimler** — `Notifications.plan(for:at:now:)` araçların `dueSnapshot(now:)`'ından `NotificationPlan.plan(for:at:now:)`'ı çağırır; başlık kalem adlarının `ListFormatter` birleşimi (plandaki sırayla), metin mevcut üç anahtar. Dosya başı yorumu kalemlere göre.
- [ ] **Step 5: `RenewalEditor`** (maket ekran 6):
  - Başlık kalemin adı; Vazgeç · Kaydet. Form düz satırlar.
  - Üstte büyük, ortalı tutar alanı (para birimi sembolüyle, isteğe bağlı), altında mono kategori etiketi (Prim/Ücret/Tutar).
  - Başlangıç (`startLabel`) ve bitiş (`endLabel`) `DatePicker`; başlangıç sigortada serbest, diğerlerinde `...Date.now`. Yeni kayıtta başlangıç değişince bitiş `RenewalSuggestion.end(from:for:)` ile yeniden hesaplanır.
  - Bitişin altında 0 dolulukta `GaugeBar` ve mono açıklama: "`period.text` · same as before" (`isRepeatedPeriod`) ya da yalnızca `period.text`; kullanıcı bitişi değiştirince açıklama `RenewalPeriod.between` ile güncellenir, "same as before" yalnızca öneriyle aynıysa.
  - Yer (`providerLabel` varsa) önceki kayıttan dolu; muayenede "Mileage" (isteğe bağlı); Not.
  - Kaydet: bitiş > başlangıç değilse pasif. Yeni kayıt `obligation.renew(from:until:in:)`; düzenlemede alanlar yazılır ve `enforceKindRules()` çağrılır; tutar `Money.minor`; kilometre `setMileage`.
  - Düzenlerken en altta "Delete Record" (onay).
  - Altta not: "Reminds you 30, 7 and 1 days before it ends, and on the day." (yeni anahtar).
- [ ] **Step 6: `RecordEditor` yalnızca servis türleri** — `coverage`, `validUntil`, `remindMe`, `reminderSection`, `reminderCaption`, `updateReminder`, `prefill`'deki dönem ve sigorta satırları kalkar; `whenSection` masrafta kategori + tarih, diğerlerinde tarih; `showsMileage` maintenance/repair; `providerPrompt` maintenance/repair "Workshop", expense "Place"; `canSave` masrafta tutar > 0. Kaydederken `enforceKindRules()`. Dosya başı yorumu güncellenir.
- [ ] **Step 7: `RecordDetailView`** — etiketler yenilemede kalemin kategorisinden; başlığın simgesi aynı; "Edit" yenilemede `RenewalEditor(obligation:record:)`, diğerlerinde `RecordEditor`.
- [ ] **Step 8: Garaj** — `GarageRoute.reminders` ve `RemindersView` kalkar. "Upcoming" bölümü: `vehicle.dueItems()`'tan `DueRow`'lar (tümü, kısaltma yok) ve ardından tarihsiz takip edilen kalemler `UndatedRow`; satıra dokununca `.renewal(obligation)` (Görev 7'de kalem detayına döner). Bağlam menüsü kalkar. Hiç kalem yoksa `EmptyRow` "Nothing tracked yet" / "motlo reminds you 30, 7 and 1 days before a date, and on the day itself." (mevcut) — eylem Görev 6'da bağlanır; bu görevde eylemsiz. + menüsü geçici olarak: takip edilen her tarihli kalem için "Renew <ad>" (kalemin simgesiyle), ardından Service/Repair/Expense, ardından "Update Mileage". (Görev 8 menüyü sayfayla değiştirir.)
- [ ] **Step 9: Geçmiş ve CSV** — `RecordFilter.obligations` başlığı "Renewals" (yeni), eşleşme `.renewal`; `.service` yalnızca maintenance/repair. CSV'de başlık sütunu yenilemede kalemin adı (mevcut `record.title` üstünden kendiliğinden).
- [ ] **Step 10: Metinler** — yeni anahtarların Türkçesi: "Renewal" Yenileme, "Tax" Vergi, "Fee" Ücret, "Policy ends" Poliçe bitişi, "Renewals" Yenilemeler, "Add date" Tarih ekle, "Nothing tracked yet" Takip edilen bir şey yok, "same as before" öncekiyle aynı, "Reminds you 30, 7 and 1 days before it ends, and on the day." Bitişten 30, 7 ve 1 gün önce ve bitiş günü hatırlatır., "%@, %@" gibi erişilebilirlik birleşimleri anahtara dönüşmez (`Text(verbatim:)` ya da `accessibilityLabel` birleşimi). Çoğul: `python3 build/xcstrings.py plural Shared/Localizable.xcstrings "%lld years" "%lld year" "%lld years" "%lld yıl"`. Silinen ekranların anahtarları katalogda kalır (Aşama 6).
- [ ] **Step 11: Derle, test et, lint** — Beklenen: `BUILD SUCCEEDED`, paket testleri yeşil, lint temiz. `grep -rn 'Reminder\|reminder' motlo Shared --include='*.swift'` yalnızca Ayarlar'daki hatırlatma saati, `reminderMinutes`, `NotificationDelegate`'teki genel yorumlar ve "Reminders" başlığını gösterir.
- [ ] **Step 12: Elle kontrol** — Simülatörde Türkçe: eski verili depo açılır (Review Focus 1). + menüsünden Bakım ekle çalışır. (Kalem ekleme Görev 6'da.)
- [ ] **Step 13: Commit** — `feat: Show and renew obligations in the app`

---

### Task 6: Yeni takip ve kalem düzenleme

**Files:**
- Create: `motlo/Tracking/NewTrackingView.swift`, `motlo/Tracking/ObligationEditor.swift`
- Modify: `motlo/Garage/GarageView.swift`, `Shared/Localizable.xcstrings`

**Interfaces:**
- Consumes: `Vehicle.track(_:until:in:)`, `track(named:category:until:in:)`, `obligation(for:)`, `Obligation.rename`, `isTracked`, `setupDueDate`, `renewals` (Görev 4); `ObligationCategory`/`ObligationTemplate` adları (Görev 5)
- Produces: `NewTrackingView(vehicle:)` (kendi `NavigationStack`'i olan sheet kökü), `CustomTrackingForm(vehicle:onDone:)` (Görev 9 kullanır), `ObligationEditor(obligation:)`; `GarageSheet.newTracking(Vehicle)`, `.editObligation(Obligation)`

Davranış (maket ekran 4, spec §4 "Akışlar"):
- **NewTrackingView:** "Templates" (mono bölüm başlığı) altında dört şablon. Takipte olan soluk, sağda mono "tracking", seçilemez. Takipte olmayan satıra dokununca: kalemin geçmişi (bırakılmış ve kaydı olan) varsa hemen `track(template)` ve kapanır; yoksa aynı yığında tarih adımı: tek `DatePicker` (etiket kategorinin `endLabel`'ı), "Add" düğmesi → `track(template, until:)`. En altta "Other…" → `CustomTrackingForm`: ad (zorunlu, "Name · Motorway vignette, personal accident…"), kategori segmentli (Inspection · Insurance · Tax · Other, varsayılan Other), bitiş (isteğe bağlı "Choose date" → tarih). "Add" ad boşken pasif.
- **ObligationEditor:** Ad (şablonluda boşaltınca şablon adına döner; ipucu şablonun adı), kategori segmentli yalnızca şablonsuzda, kaydı yoksa bitiş (setupDueDate; "No date" seçeneğiyle), en altta "Stop Tracking" (yıkıcı, onay: "Stop tracking %@?" / "Its records stay in History. You won't be reminded about it."). Kaydet: şablonsuz kalemde ad boşsa pasif.
- **Garaj:** `EmptyRow` eylemi Görev 9'a kadar "Track Something" → `.newTracking`. `UndatedRow`'a dokununca `.editObligation`. Geçici + menüsüne "Track Something New" (mavi değil; menü) eklenir.
- Metinlerin Türkçesi: Templates Şablonlar, tracking takipte, Other… Diğer…, New Tracking Yeni takip, Add Ekle, Name Ad, Category Kategori, Choose date Tarih seç, No date Tarih yok, Stop Tracking Takibi bırak, onay metinleri, Track Something Takip ekle, Track Something New Yeni takip ekle.

Adımlar: görünümleri yaz → Garaj bağlantıları → metinler → derle/test/lint → elle kontrol (Review Focus 2 ve 4: Vergi'yi tarihsiz "Diğer…" gibi ekleyip "Tarih ekle" satırının düzenlemeyi açtığını; Kasko'yu takibi bırakıp yeniden ekleyince geçmişinin geldiğini gör) → commit `feat: Track a new obligation and edit one`.

---

### Task 7: Kalem detayı

**Files:**
- Create: `motlo/Tracking/ObligationDetailView.swift`
- Modify: `motlo/Garage/GarageView.swift`, `Shared/Localizable.xcstrings`

**Interfaces:**
- Consumes: `Obligation.snapshot/renewals/name`, `DueCalculator.item`, `RenewalEditor`, `ObligationEditor`, `RecordDetailView`
- Produces: `ObligationDetailView(obligation:)`; Garaj satırı artık bunu push eder (`NavigationLink(value: obligation)` + `navigationDestination(for: Obligation.self)`)

Davranış (maket ekran 5): Büyük başlık ad; mono alt satır "Kategori · son yer". Satır: solda mono `endLabel`, sağda büyük kalın kalan süre (durum rengi); altında `GaugeBar`; altında mono dönem başlangıcı ve bitişi `dd.MM.yyyy` (sağa yaslı ikisi). Tarihsizse bu blok yerine "Waiting for a date" ve "Add date" (→ düzenleme). Mavi tam genişlik "Renew" (→ `RenewalEditor`). "History" mono başlık, sağda `amountLabel`; satırlar dönem (yıllar farklıysa "2025–26", aynıysa "2026"), yer, tutar; dokununca `RecordDetailView`. Altta not: "Reminds you 30, 7 and 1 days before it ends, and on the day, at %@." (saat Ayarlar'dan, `reminderMinutes`). Sağ üst "Edit" → `ObligationEditor`. Takibi bırakılınca (düzenlemeden) detay geri döner.

Metinler: Waiting for a date Tarih bekleniyor, History Geçmiş (mevcut), "Reminds you … at %@." Türkçesi "Bitişten 30, 7 ve 1 gün önce ve bitiş günü %@'da hatırlatır." Commit `feat: Show an obligation's period and history`.

---

### Task 8: + sayfası

**Files:**
- Create: `motlo/Garage/AddSheet.swift`
- Modify: `motlo/Garage/GarageView.swift`, `Shared/Localizable.xcstrings`

**Interfaces:**
- Consumes: `Vehicle.dueItems`, `trackedObligations`, `latestMileage`, `Obligation.name/category`
- Produces: `AddSheet(vehicle:onPick:)` ve `enum AddAction { renew(Obligation), record(RecordKind), mileage, track }`; Garaj'da `pendingSheet` + `.sheet(item:onDismiss:)` ile sayfa kapanınca seçilen form açılır.

Davranış (maket ekran 3, spec §6 "+ sayfası"): alt sayfa, `presentationDetents([.medium, .large])`, tutamaçlı. Başlık yok; bölümler mono etiketli ince çizgili satırlar:
- **Renew:** takip edilen kalemler (tarihliler en yakın üstte, sonra tarihsizler), solda kategori simgesi (tek renk), ad, sağda kalan süre; yalnızca yakında/gecikmişte durum renginde, aksi `secondary`. Tarihsiz kalemde sağda "Add date" ve seçilince düzenleme.
- **Log:** Service, Repair, Expense, Mileage (sağda mono son değer).
- En altta mavi "+ Track Something New".
- Kalem yoksa "Renew" bölümü görünmez.
Garaj'ın + düğmesi menü değil, bu sayfayı açar. Geçici menü tamamen kalkar.

Metinler: Renew Yenile (mevcut), Log Kaydet, Mileage Kilometre (mevcut kontrol et). Commit `feat: Replace the add menu with a sheet`.

---

### Task 9: Kurulum adımı

**Files:**
- Create: `motlo/Tracking/TrackingSetupView.swift`
- Modify: `motlo/Garage/VehicleEditor.swift`, `motlo/Garage/GarageView.swift`, `Shared/Localizable.xcstrings`

**Interfaces:**
- Consumes: `ObligationTemplate.allCases/isOnByDefault/category`, `Vehicle.track`, `CustomTrackingForm` (Görev 6)
- Produces: `TrackingSetupView(vehicle:)`; `VehicleEditor` yeni araçta "Save" sonrası aynı sheet'te bu adıma geçer; `GarageSheet.setup(Vehicle)`

Davranış (maket ekran 1, spec §4 "Kurulum"): Üst çubuk "Skip for now" (soluk) · araç adı · "Done" (kalın). Başlık "What should we track?"; açıklama "Enter the end dates and we'll remind you in time. You can add more later." Dört şablon anahtarlı; Muayene ve Trafik sigortası açık gelir. Açık kalemin altında mono etiketli tek satır: `endLabel` ve "Choose date" (dokununca satır içi grafik tarih seçici). "Add another" → aynı yığında `CustomTrackingForm` (eklenen kalem hemen oluşturulur ve listede takipte görünür). "Done": tarihi seçilmiş açık şablonlar `track(_:until:)`; tarihsiz açık olanlar eklenmez; sheet kapanır. "Skip for now": hiçbir şablon eklenmez. Altta not: "Each item only asks for its end date. The amount, the company and the start come later, when you renew."
- `VehicleEditor`: yeni araçta `save()` aracı ekler ve `onCreate`'i çağırır, sonra `TrackingSetupView`'a push eder (geri düğmesi gizli, "Cancel" yok); düzenlemede eskisi gibi kapanır.
- Garaj: kalem yokken "Upcoming" bölümündeki boş satır "What should we track?" → `.setup(vehicle)` (kendi `NavigationStack`'i içinde).

Metinler: Skip for now Şimdilik geç, Done Bitti, What should we track? Neleri takip edelim?, açıklama ve not (maketteki Türkçe), Add another Başka ekle. Commit `feat: Ask what to track right after adding a vehicle`.

---

### Task 10: Aşamayı kapat

**Files:**
- Modify: `docs/superpowers/specs/2026-09-28-motlo-mvp-design.md` (§15: Aşama 2 ve 3 tek planda)

- [ ] **Step 1: Spec** — §15 tablosunun altına: "Aşama 2 ve 3 tek planla yapıldı (`docs/superpowers/plans/2026-09-29-motlo-mvp-stage2-3-tracking.md`): model tek başına kullanılamıyordu, ayrı yapılsa arada atılacak bir köprü arayüz gerekirdi."
- [ ] **Step 2: Tam doğrulama** — `rm -rf build/sim` ile temiz derleme, paket testleri, lint.
- [ ] **Step 3: Simülatör** — Türkçe, açık mod: kurulum (1), Garaj (2, mavi başlık Aşama 4'e kadar kalır), + sayfası (3), yeni takip (4), kalem detayı (5), yenileme formu (6). Her birinin ekran görüntüsü maketle karşılaştırılır. Kurulumdan kaleme, yenilemeye, bildirim planına kadar akış: bir kalemin bitişini 2 gün sonraya koyup `UNUserNotificationCenter` bekleyen isteklerini simülatörde saymak yerine plan fonksiyonu testlerle kapsandığı için yalnızca uygulamanın izin istediği görülür.
- [ ] **Step 4: iPhone** — mevcut verinin üstüne kur ve aç (telefon açıksa).
- [ ] **Step 5: Commit** — `docs: Record that stages 2 and 3 shipped together`
