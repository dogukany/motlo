# motlo MVP Aşama 1 — Kırpma Planı

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Geri getirilen tam özellikli uygulamadan MVP dışındaki beş özelliği (oyun, PDF, Masraflar sekmesi, yakıt, belgeler) silmek; uygulama her adımda derlenir, testler yeşil kalır.

**Architecture:** Yalnızca silme ve bağlantı koparma. Yeni davranış yok. Her görev bir özelliği uçtan uca kaldırır (model → domain → ekran → metin → test) ve kendi commit'iyle biter. Derleyici eksik kalan her referansı hata olarak gösterir; bu plan hepsini önceden listeler.

**Tech Stack:** Swift 6, SwiftUI, SwiftData, Swift Testing, `MotloKit` yerel paketi (`MotloDomain`, `MotloData`), String Catalog.

**Spec:** `docs/superpowers/specs/2026-09-28-motlo-mvp-design.md` (§1 yaklaşım, §14 kırpma listesi, §15 Aşama 1)

## Global Constraints

- Swift 6 dil modu, tam eşzamanlılık denetimi; yeni uyarı yok.
- Yalnızca iPhone, iOS 17.0+, dikey.
- Kod yorumları ve tanımlayıcılar İngilizce; arayüz metinleri String Catalog'da (`Shared/Localizable.xcstrings`, Info.plist için `motlo/InfoPlist.xcstrings`), kaynak dil İngilizce. Değişen her İngilizce metnin Türkçe karşılığı aynı commit'te kataloğa girer.
- Marka adı her yerde küçük harfle: **motlo**.
- Şema sürümlenmiyor; migration kodu yazılmaz. SwiftData, kaldırılan alan ve modelleri hafif geçişle kendisi düşürür.
- `swiftlint` temiz kalır (repo kökünden `swiftlint`).
- Bu aşamada kalanlar: `VehicleReminder` ve hatırlatmalar, `InsuranceCoverage`, `RecordKind.other`, 5 sekmeli yapının geri kalanı (Garaj, Geçmiş, Ayarlar), Garaj'ın mavi tasarımı. Bunlar Aşama 2 ve 4'ün işi.

**Spec'ten sapma:** §15 Aşama 1, "diğer" kayıt türünü de kaldırıyor. `ReminderKind.other.recordKind` `.other`'a bağlı ve hatırlatmalar Aşama 2'de `Obligation`'a dönüşürken bu bağ zaten kopacak. `RecordKind.other` bu yüzden Aşama 2'ye bırakıldı; spec'in §15 satırı bu planla birlikte güncellenir (Task 6).

## Review Focus

1. **Telefondaki mevcut veri:** Geliştiricinin iPhone'undaki depo yakıt kayıtları, `fuelRaw` ve belge içeriyor olabilir. Yeni build üstüne kurulduğunda uygulama açılmalı, veriler durmalı. Yakıt kayıtları "Diğer" olarak görünebilir ama çökme olmamalı. Test: Task 4'te `VehicleRecord(kindRaw: "fuel").kind == .other`; elle kontrol: Task 6'da uygulamayı silmeden üstüne kurma.
2. **Kayıtlı sekme:** `selectedTab` UserDefaults'ta `"expenses"` ya da `"documents"` olarak kalmış olabilir. Uygulama bu durumda Garaj'da açılmalı. Elle kontrol: Task 3 ve Task 5'te `-selectedTab expenses` / `-selectedTab documents` argümanıyla başlatma.
3. **CSV sütunları:** Miktar sütunu kalkınca başlık ve satırlar aynı sayıda sütun taşımalı. Elle kontrol: Task 4'te dışa aktarılan dosyanın ilk iki satırındaki virgül sayısı.
4. **Kamera izni metni:** Belgeler gidince kamera kullanılmıyor; App Store incelemesi kullanılmayan izin açıklamasını sorabilir. Task 5'te build ayarından ve `InfoPlist.xcstrings`'ten kaldırılır; elle kontrol: derlenen `Info.plist`'te `NSCameraUsageDescription` yok.
5. **Boş Garaj ve boş Geçmiş metinleri:** "yakıt" geçen boş durum metinleri güncellenmeli, Türkçesi de. Elle kontrol: Task 4'te simülatörde Türkçe, araçsız ve kayıtsız ekran.

## Ortak komutlar

Her görevin doğrulama adımı bunları kullanır.

```bash
# Paket testleri (Mac)
cd /Users/dogukany/Documents/motlo/MotloKit && swift test 2>&1 | grep -E 'Test run|failed|error:' | tail -5
```
Beklenen: `Test run with N tests in M suites passed`.

```bash
# Uygulama derlemesi (simülatör)
cd /Users/dogukany/Documents/motlo && xcodebuild -project motlo.xcodeproj -scheme motlo -destination 'id=1CF425A8-239C-4001-BF72-D69694FDA3FE' -derivedDataPath build/sim build 2>&1 | grep -E 'error:|warning: .*\.swift|\*\* BUILD' | sort -u | tail -20
```
Beklenen: `** BUILD SUCCEEDED **`, `.swift` uyarısı yok.

```bash
# Lint (repo kökünden)
cd /Users/dogukany/Documents/motlo && swiftlint --quiet
```
Beklenen: çıktı yok.

```bash
# Simülatörde çalıştırma (Türkçe)
xcrun simctl boot 1CF425A8-239C-4001-BF72-D69694FDA3FE 2>/dev/null; xcrun simctl install 1CF425A8-239C-4001-BF72-D69694FDA3FE build/sim/Build/Products/Debug-iphonesimulator/motlo.app && xcrun simctl launch --terminate-running-process 1CF425A8-239C-4001-BF72-D69694FDA3FE com.motlo.app -AppleLanguages "(tr)" -AppleLocale tr_TR
```

String Catalog'ları düzenlemek için tek bir yardımcı betik kullanılır. Dosyayı Xcode'un yazdığı biçimde (anahtar sırası ve boş nesneler dahil) birebir geri yazar; yeni anahtarlar sona eklenir, Xcode bir sonraki açılışta sıralar. Görevler onu çağırır:

```bash
cd /Users/dogukany/Documents/motlo && mkdir -p build && cat > build/xcstrings.py <<'EOF'
# Usage:
#   python3 build/xcstrings.py add    <catalog> "English key" "Türkçe" ["Key 2" "Türkçe 2" ...]
#   python3 build/xcstrings.py remove <catalog> "Key" ["Key 2" ...]
import json, re, sys
action, path, args = sys.argv[1], sys.argv[2], sys.argv[3:]
d = json.load(open(path, encoding="utf-8"))
if action == "add":
    for key, tr in zip(args[::2], args[1::2]):
        d["strings"][key] = {"localizations": {"tr": {"stringUnit": {"state": "translated", "value": tr}}}}
else:
    for key in args:
        d["strings"].pop(key, None)
out = json.dumps(d, ensure_ascii=False, indent=2, separators=(",", " : "))
# Xcode writes an empty object across three lines.
out = re.sub(r'^( *)(.* : )\{\}', lambda m: m.group(1) + m.group(2) + "{\n\n" + m.group(1) + "}", out, flags=re.M)
open(path, "w", encoding="utf-8").write(out)
EOF
```

`build/` git'e girmez.

Eski anahtarlar kataloktan silinmez; kullanılmayan anahtar temizliği Aşama 6'da.

---

### Task 1: Gizli yarış oyununu kaldır

**Files:**
- Delete: `motlo/Garage/RaceGame.swift`
- Modify: `motlo/Garage/GarageView.swift`

**Interfaces:**
- Consumes: yok
- Produces: yok (yalnızca silme)

- [ ] **Step 1: Oyun dosyasını sil**

```bash
cd /Users/dogukany/Documents/motlo && git rm -q motlo/Garage/RaceGame.swift
```

- [ ] **Step 2: `GarageView.swift`'ten oyunun üç bağlantısını çıkar**

`VehicleHome` içindeki durum satırını sil:

```swift
    @State private var racing = false
```

`body`'nin sonundaki değiştiriciyi sil:

```swift
        .fullScreenCover(isPresented: $racing) { RaceGame() }
```

`hero` içinde plakadaki uzun basmayı ve yorumunu kaldır. Şunu:

```swift
                Spacer(minLength: 8)
                // Outside the menu, so the long press is ours alone: hold the
                // plate and the car goes for a drive.
                PlateView(text: vehicle.plate, height: 38)
                    .onLongPressGesture(minimumDuration: 1.1) { racing = true }
```

şununla değiştir:

```swift
                Spacer(minLength: 8)
                PlateView(text: vehicle.plate, height: 38)
```

- [ ] **Step 3: Derle ve test et**

Ortak komutlardan "Uygulama derlemesi" ve "Paket testleri". Beklenen: `BUILD SUCCEEDED`, 28 test geçti.

- [ ] **Step 4: Commit**

```bash
cd /Users/dogukany/Documents/motlo && git add -A motlo/Garage && git commit -q -m "chore: Remove the hidden racing game

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 2: Servis geçmişi PDF'ini kaldır, dışa aktarmayı CSV'ye indir

**Files:**
- Modify: `motlo/History/Export.swift`
- Modify: `motlo/History/HistoryView.swift`
- Modify: `motlo/Premium/PaywallView.swift`

**Interfaces:**
- Consumes: yok
- Produces: `Export.csv(of: Vehicle) -> URL?` (değişmedi; tek dışa aktarma)

- [ ] **Step 1: `Export.swift`'i yalnızca CSV'ye indir**

Dosyanın tamamını şununla değiştir (CSV kısmı birebir aynı; miktar sütunu Task 4'te gider):

```swift
//
//  Export.swift
//  motlo
//
//  motlo Pro's export of a vehicle: every record as CSV for a spreadsheet,
//  written to a temporary file.
//

import Foundation
import MotloData
import MotloDomain

enum Export {
    /// Every record, oldest first. Dates are ISO 8601 and amounts use a decimal point, so
    /// any spreadsheet reads them.
    static func csv(of vehicle: Vehicle) -> URL? {
        let header = [
            String(localized: "Date"), String(localized: "Type"), String(localized: "Details"),
            String(localized: "Mileage"), String(localized: "Quantity"), String(localized: "Amount"),
            String(localized: "Currency"), String(localized: "Valid until"), String(localized: "Place"),
            String(localized: "Notes"),
        ]
        let rows = (vehicle.records ?? []).sorted { $0.date < $1.date }.map { record in
            let type = String(localized: record.kind.title)
            return [
                iso(record.date), type, record.title == type ? "" : record.title,
                record.mileage.map { String($0) } ?? "",
                record.quantity.map { NSDecimalNumber(decimal: $0).stringValue } ?? "",
                amount(record), record.currencyCode ?? "",
                record.validUntil.map(iso) ?? "", record.providerName ?? "", record.notes ?? "",
            ]
        }
        let text = ([header] + rows).map { $0.map(csvField).joined(separator: ",") }.joined(separator: "\r\n")
        // The byte order mark tells Excel the file is UTF-8.
        return write(Data(("\u{FEFF}" + text + "\r\n").utf8), name: vehicle.displayName, type: "csv")
    }

    // MARK: - Helpers

    private static func iso(_ date: Date) -> String {
        date.formatted(.iso8601.year().month().day())
    }

    private static func amount(_ record: VehicleRecord) -> String {
        guard let minor = record.amountMinor, let currency = record.currencyCode else { return "" }
        return NSDecimalNumber(decimal: Money.decimal(minor, currency: currency)).stringValue
    }

    private static func csvField(_ field: String) -> String {
        guard field.contains(where: { ",\"\n\r".contains($0) }) else { return field }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    private static func write(_ data: Data, name: String, type: String) -> URL? {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(name.replacingOccurrences(of: "/", with: "-"))
            .appendingPathExtension(type)
        return (try? data.write(to: url)) == nil ? nil : url
    }
}
```

- [ ] **Step 2: `HistoryView.swift`'te dışa aktarma menüsünü tek düğmeye indir**

`exportMenu`'yü şununla değiştir:

```swift
    private var exportMenu: some View {
        Button("Records as CSV", systemImage: "square.and.arrow.up") { export(Export.csv(of:)) }
    }
```

`RecordHistory` içinde artık kullanılmayan birim satırını sil:

```swift
    @Distance private var unit
```

- [ ] **Step 3: Pro ekranından PDF özelliğini kaldır**

`motlo/Premium/PaywallView.swift`'teki `features` içinden şu iki satırı sil:

```swift
            Feature(systemImage: "doc.richtext.fill", title: "Service history PDF",
                    detail: "Show a buyer everything that was done, with dates and mileage.")
```

- [ ] **Step 4: Derle, test et, lint**

Ortak komutlardan derleme, paket testleri ve lint. Beklenen: `BUILD SUCCEEDED`, 28 test geçti, lint temiz.

- [ ] **Step 5: Elle kontrol**

Simülatörde `-motloPro` ile başlat (ortak çalıştırma komutunun sonuna `-motloPro` ekle), bir araç ve bir kayıt ekle, Geçmiş'te sağ üstteki paylaş düğmesine bas. Beklenen: menü açılmadan Quick Look'ta CSV görünür.

- [ ] **Step 6: Commit**

```bash
cd /Users/dogukany/Documents/motlo && git add motlo/History motlo/Premium/PaywallView.swift && git commit -q -m "chore: Drop the service history PDF and export CSV only

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 3: Masraflar sekmesini ve Garaj'daki harcama göstergesini kaldır

**Files:**
- Delete: `motlo/Expenses/SpendingView.swift`
- Modify: `motlo/RootView.swift`
- Modify: `motlo/Garage/GarageView.swift`
- Modify: `motlo/Garage/GarageParts.swift` (yalnızca `Dial` yorumu)
- Modify: `MotloKit/Sources/MotloData/Vehicle.swift`
- Test: `MotloKit/Tests/MotloDataTests/StoreTests.swift`

**Interfaces:**
- Consumes: yok
- Produces: `RootTab` artık `garage, history, documents, settings` (Task 5'te `documents` de gider). `Vehicle.spending(from:to:)` yok; Geçmiş'in ay toplamı kendi `total(of:)` fonksiyonunu kullanmaya devam eder.

- [ ] **Step 1: Harcama testlerini sil**

`StoreTests.swift`'teki `@Suite("Spending") struct SpendingTests { ... }` bloğunun tamamını, üstündeki `@MainActor` satırıyla birlikte sil (`@Suite("Spending")` ile başlayıp `anotherCurrencyDoesNotJoinTheTotal` testinin kapanışından sonraki `}` ile biten blok).

- [ ] **Step 2: `Vehicle.spending(from:to:)`'yu sil**

`MotloKit/Sources/MotloData/Vehicle.swift`'ten şunu sil:

```swift
    /// Total spent in the vehicle's currency between two dates, in minor units.
    public func spending(from start: Date, to end: Date = .distantFuture) -> Int {
        (records ?? []).reduce(0) { total, record in
            guard record.date >= start, record.date < end,
                  record.currencyCode == currencyCode, let amount = record.amountMinor
            else { return total }
            return total + amount
        }
    }
```

Dosya başındaki yorumda "what it has cost, " ifadesini kaldır:

```swift
//  The car itself, and what can be read off it: what to call it, where its
//  odometer stands and what is coming up.
```

- [ ] **Step 3: Paket testlerini çalıştır**

Ortak "Paket testleri". Beklenen: `Test run with 25 tests in 5 suites passed`.

- [ ] **Step 4: Sekmeyi ve ekranı sil**

```bash
cd /Users/dogukany/Documents/motlo && git rm -q motlo/Expenses/SpendingView.swift
```

`motlo/RootView.swift`'te `RootTab`'dan `expenses`'ı çıkar:

```swift
enum RootTab: String {
    case garage, history, documents, settings
}
```

`TabView` içinden şu bloğu sil:

```swift
            ExpensesView()
                .tabItem { Label("Expenses", systemImage: "chart.pie.fill") }
                .tag(RootTab.expenses)
```

- [ ] **Step 5: Garaj'daki harcama göstergesini kaldır**

`motlo/Garage/GarageView.swift`'te:

`GarageRoute`'u şuna indir:

```swift
private enum GarageRoute: Hashable {
    case mileage, reminders
}
```

`navigationDestination(for: GarageRoute.self)` içinden şu satırı sil:

```swift
            case .spending: SpendingView(vehicle: vehicle)
```

`hero` içinde ikinci göstergeyi sil:

```swift
                NavigationLink(value: GarageRoute.spending) {
                    Dial(symbol: "chart.bar", title: "This year",
                         value: spentThisYear, caption: monthlyAverage)
                }
                .buttonStyle(.plain)
```

`hero`'nun üstündeki yorumu güncelle:

```swift
    /// The vehicle itself: what it is on the left, its plate centred against it
    /// on the right, and under them how far it has gone.
```

Artık kullanılmayan üç hesaplanmış özelliği sil: `spentThisYear`, `monthlyAverage`, `yearStart` (üçü `mileageCaption`'ın hemen altında, `// MARK: - Upcoming`'den önce).

Dosya başındaki yorumda "what it has cost this year, " ifadesini kaldır:

```swift
//  Home: the selected vehicle on motlo's blue, what is coming up and what was
//  last logged. The blue runs from the top edge down; as it scrolls away the
//  bar keeps the vehicle's name, so you always know which car you are looking at.
```

- [ ] **Step 6: `Dial` yorumunu düzelt**

`motlo/Garage/GarageParts.swift`'te `struct Dial`'ın üstündeki yorumu şununla değiştir:

```swift
/// The hero's dial: what it measures, where it stands, and the line under it
/// that says since when.
```

- [ ] **Step 7: Derle ve lint**

Ortak derleme ve lint. Beklenen: `BUILD SUCCEEDED`, lint temiz. `Charts` artık hiçbir yerde import edilmiyor: `grep -rn 'import Charts' motlo Shared` boş dönmeli.

- [ ] **Step 8: Elle kontrol (Review Focus 2)**

Ortak çalıştırma komutunun sonuna `-selectedTab expenses` ekleyerek başlat. Beklenen: uygulama Garaj sekmesinde açılır, sekme çubuğunda dört sekme var (Garaj, Geçmiş, Belgeler, Ayarlar), Garaj'da yalnızca kilometre göstergesi var.

- [ ] **Step 9: Commit**

```bash
cd /Users/dogukany/Documents/motlo && git add -A motlo MotloKit && git commit -q -m "chore: Remove the Expenses tab and the Garage spending dial

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 4: Yakıtı kaldır

**Files:**
- Modify: `MotloKit/Sources/MotloDomain/Kinds.swift`
- Modify: `MotloKit/Sources/MotloData/Vehicle.swift`
- Modify: `MotloKit/Sources/MotloData/VehicleRecord.swift`
- Modify: `Shared/Titles.swift`
- Modify: `motlo/Records/RecordEditor.swift`
- Modify: `motlo/Records/RecordDetailView.swift`
- Modify: `motlo/Components/Rows.swift`
- Modify: `motlo/History/HistoryView.swift`
- Modify: `motlo/History/Export.swift`
- Modify: `motlo/Garage/GarageView.swift`
- Modify: `motlo/Garage/GarageParts.swift` (`Chip` silinir)
- Modify: `motlo/Garage/VehicleEditor.swift`
- Modify: `Shared/Localizable.xcstrings`
- Test: `MotloKit/Tests/MotloDataTests/StoreTests.swift`

**Interfaces:**
- Consumes: yok
- Produces: `RecordKind` = `maintenance, repair, inspection, insurance, tax, expense, other`; `RecordKind.needsAmount` = `expense, tax`. `FuelType`, `Vehicle.fuel(Raw)`, `VehicleRecord.quantity(Milli)`, `isFullTank` yok.

- [ ] **Step 1: Testleri yeni duruma göre yaz**

`StoreTests.swift`'te:

`MileageTests.theLatestReadingWinsRegardlessOfEntryOrder` içindeki `.fuel`'ı `.maintenance` yap:

```swift
        store.record(.maintenance, on: older, mileage: 44_000, of: vehicle)
```

`StoredValueTests.rawStringsSurviveAReload`'u şununla değiştir:

```swift
    @Test func rawStringsSurviveAReload() throws {
        let vehicle = store.vehicle()
        let record = store.record(.insurance, of: vehicle)
        record.coverage = .comprehensive
        try store.context.save()

        let reloaded = try #require(try store.context.fetch(FetchDescriptor<VehicleRecord>()).first)
        #expect(reloaded.kind == .insurance)
        #expect(reloaded.coverage == .comprehensive)
    }
```

Aynı suite'e Review Focus 1 için yeni test ekle (`theDefaultsMatchTheDomainEnums`'un altına):

```swift
    @Test func aKindThatNoLongerExistsReadsAsOther() {
        // Fuel records logged before fuel was cut must still open.
        #expect(VehicleRecord(kindRaw: "fuel").kind == .other)
    }
```

- [ ] **Step 2: Yeni testin kırmızı olduğunu gör**

Ortak "Paket testleri". Beklenen: yakıt hâlâ var, `"fuel"` `.fuel`'a çözülür → **FAIL**: `aKindThatNoLongerExistsReadsAsOther` beklenen `.other`, gelen `.fuel`.

- [ ] **Step 3: Domain ve modelden yakıtı çıkar**

`MotloKit/Sources/MotloDomain/Kinds.swift`:

`RecordKind`'dan şu satırı sil:

```swift
    case fuel            // a fill-up or a charge
```

`needsAmount`'u şuna çevir:

```swift
    public var needsAmount: Bool {
        switch self {
        case .expense, .tax: true
        default: false
        }
    }
```

`FuelType` enum'unun tamamını sil (`public enum FuelType` ile başlayan, `isElectric` ile biten blok).

`MotloKit/Sources/MotloData/Vehicle.swift`: `public var fuelRaw: String?` satırını ve `extension Vehicle` içindeki `fuel` hesaplanmış özelliğini sil:

```swift
    public var fuel: FuelType? {
        get { fuelRaw.flatMap(FuelType.init) }
        set { fuelRaw = newValue?.rawValue }
    }
```

`MotloKit/Sources/MotloData/VehicleRecord.swift`:

Şu dört satırı sil:

```swift
    /// Fuel only: litres or kWh in thousandths, so 43.62 L is 43_620.
    public var quantityMilli: Int?
    /// Fuel only: whether the tank was filled, which is what makes consumption comparable.
    public var isFullTank: Bool = false
```

`quantity` hesaplanmış özelliğini sil:

```swift
    /// Litres or kWh, as the owner typed them.
    public var quantity: Decimal? {
        get { quantityMilli.map { Decimal($0) / 1_000 } }
        set { quantityMilli = newValue.map { NSDecimalNumber(decimal: $0 * 1_000).intValue } }
    }
```

Dosya başı yorumunu güncelle:

```swift
//  Something that happened and was paid for: a service, a repair, a policy, a
//  tax payment, an expense. The kind decides which of its fields carry meaning.
```

- [ ] **Step 4: Paket testlerini çalıştır**

Ortak "Paket testleri". Beklenen: `Test run with 26 tests in 5 suites passed`.

- [ ] **Step 5: Adları ve ikonları temizle**

`Shared/Titles.swift`: `RecordKind.title`, `symbol` ve `addTitle` içindeki `.fuel` satırlarını sil:

```swift
        case .fuel: "Fuel"
```
```swift
        case .fuel: "fuelpump"
```
```swift
        case .fuel: "Log Fuel"
```

`extension FuelType { ... }` bloğunun tamamını sil.

- [ ] **Step 6: Kayıt formundan yakıtı çıkar**

`motlo/Records/RecordEditor.swift`:

Durumdan sil:

```swift
    @State private var quantity: Decimal?
    @State private var isFullTank = true
```

`Field`'ı şuna indir:

```swift
    private enum Field { case mileage, amount, provider, notes }
```

`showsMileage`, `providerPrompt` ve `canSave`'i şununla değiştir:

```swift
    /// Mileage belongs to whatever was read off the car, not off a piece of paper.
    private var showsMileage: Bool {
        switch kind {
        case .maintenance, .repair, .inspection, .other: true
        case .insurance, .tax, .expense: false
        }
    }
```
```swift
    /// Who was paid, when there is someone worth naming.
    private var providerPrompt: LocalizedStringResource? {
        switch kind {
        case .insurance: "Insurer"
        case .inspection: "Station"
        case .maintenance, .repair: "Workshop"
        case .expense: "Place"
        case .tax, .other: nil
        }
    }
```
```swift
    /// An obligation needs a period that runs forwards; anything whose only point
    /// is the money needs the money.
    private var canSave: Bool {
        switch kind {
        case .insurance, .inspection, .tax: validUntil > date && (!kind.needsAmount || (amount ?? 0) > 0)
        case .expense: (amount ?? 0) > 0
        case .maintenance, .repair, .other: true
        }
    }
```

`whenSection` içinde son `case`'i şuna çevir:

```swift
            case .maintenance, .repair, .other:
                DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
```

`detailsSection`'ı şununla değiştir:

```swift
    private var detailsSection: some View {
        Section {
            if showsMileage {
                FieldRow(title: "Mileage", suffix: unit.symbol) {
                    TextField("Optional", value: $mileage, format: .number)
                        .keyboardType(.numberPad)
                        .focused($focus, equals: .mileage)
                }
            }
            FieldRow(title: amountLabel, suffix: Money.symbol(currency)) {
                TextField(kind.needsAmount ? "Required" : "Optional", value: $amount,
                          format: .number.precision(.fractionLength(0...2)))
                    .keyboardType(.decimalPad)
                    .focused($focus, equals: .amount)
            }
            if let providerPrompt {
                TextField(String(localized: providerPrompt), text: $provider)
                    .focused($focus, equals: .provider)
            }
        }
    }
```

`quantityUnit` ve `unitPrice` özelliklerini (ve üstlerindeki yorumları) sil.

`load()` içinden sil:

```swift
        quantity = record.quantity
        isFullTank = record.isFullTank
```

`save()` içinden sil:

```swift
        target.quantity = kind == .fuel ? quantity : nil
        target.isFullTank = kind == .fuel && isFullTank
```

Dosyanın sonundaki `documentKind` içinde `.fuel`'ı çıkar:

```swift
        case .maintenance, .repair, .expense: .invoice
```

Dosya başı yorumunu güncelle:

```swift
//  Logging what happened. One form for every kind of record, because they are
//  one kind of thing: a service, an expense and a policy are all VehicleRecords.
//  What differs is only what each one asks for — a workshop, a period — and
//  those differences are gathered under "What each kind asks for" rather than
//  scattered through the form. Obligations offer to move their reminder to the
//  new date, which is how a renewal is normally entered.
```

- [ ] **Step 7: Kayıt detayından, satırlardan ve Geçmiş'ten yakıtı çıkar**

`motlo/Records/RecordDetailView.swift`: şu bloğu sil:

```swift
                if let quantity = record.quantity, record.kind == .fuel {
                    let fuelUnit = String(localized: (record.vehicle?.fuel ?? .petrol).quantityUnit)
                    LabeledContent("Quantity",
                                   value: "\(quantity.formatted(.number.precision(.fractionLength(0...2)))) \(fuelUnit)")
                    LabeledContent("Filled the tank", value: record.isFullTank ? String(localized: "Yes") : String(localized: "No"))
                }
```

`providerLabel`'da `case .inspection, .fuel: "Station"` → `case .inspection: "Station"`.

`motlo/Components/Rows.swift`: `RecordRow.symbol`'u şuna çevir:

```swift
    private var symbol: String {
        record.kind == .expense ? (record.expenseCategory ?? .other).symbol : record.kind.symbol
    }
```

`detail` içinden şu bloğu sil:

```swift
        if let quantity = record.quantity, record.kind == .fuel {
            let fuelUnit = record.vehicle?.fuel ?? .petrol
            parts.append("\(quantity.formatted(.number.precision(.fractionLength(0...2)))) \(String(localized: fuelUnit.quantityUnit))")
        }
```

`motlo/History/HistoryView.swift`: `RecordFilter`'ı şununla değiştir:

```swift
/// What the history is narrowed down to.
enum RecordFilter: String, CaseIterable, Identifiable {
    case all, service, spending, obligations

    var id: String { rawValue }

    var title: LocalizedStringResource {
        switch self {
        case .all: "All"
        case .service: "Service & repairs"
        case .spending: "Expenses"
        case .obligations: "Inspection, insurance & tax"
        }
    }

    var symbol: String {
        switch self {
        case .all: "line.3.horizontal.decrease"
        case .service: "wrench.and.screwdriver"
        case .spending: "creditcard"
        case .obligations: "checkmark.seal"
        }
    }

    func matches(_ kind: RecordKind) -> Bool {
        switch self {
        case .all: true
        case .service: kind == .maintenance || kind == .repair || kind == .other
        case .spending: kind == .expense
        case .obligations: kind.isObligation
        }
    }
}
```

Boş durum metnini değiştir:

```swift
                    Text("Services, repairs, expenses and renewals you log appear here.")
```

Dosya başı yorumu değişmez.

- [ ] **Step 8: CSV'den miktar sütununu çıkar (Review Focus 3)**

`motlo/History/Export.swift`'te `header`'dan `String(localized: "Quantity"), ` ve satırlardan şu satırı sil:

```swift
                record.quantity.map { NSDecimalNumber(decimal: $0).stringValue } ?? "",
```

Sonuç: başlıkta 9, her satırda 9 alan.

- [ ] **Step 9: Garaj'dan ve araç formundan yakıtı çıkar**

`motlo/Garage/GarageView.swift`:

`identity` içinden şu bloğu sil:

```swift
                if let fuel = vehicle.fuel {
                    Chip(symbol: fuel.isElectric ? "bolt.fill" : "fuelpump.fill", title: fuel.title)
                }
```

`identity`'nin yorumunu düzelt:

```swift
    /// What the car is: its name, and under it the make, model and year.
```

`addButton` içindeki listeyi değiştir:

```swift
                ForEach([RecordKind.maintenance, .expense, .repair], id: \.self) { kind in
```

`recentSection`'daki boş durum metnini değiştir:

```swift
                         detail: "Services, repairs and expenses you log appear here, newest first.",
```

`Chip`'in tek kullanımı buydu: `motlo/Garage/GarageParts.swift`'ten `/// A small fact about the car, such as what it runs on.` yorumuyla başlayan `struct Chip: View { ... }` tanımının tamamını sil.

`motlo/Garage/VehicleEditor.swift`:

Sil: `@State private var fuel: FuelType?`, `load()` içindeki `fuel = vehicle.fuel`, `save()` içindeki `target.fuel = fuel` ve formdaki seçici:

```swift
                    Picker("Fuel", selection: $fuel) {
                        Text("Not set").tag(FuelType?.none)
                        ForEach(FuelType.allCases, id: \.self) { Text($0.title).tag(Optional($0)) }
                    }
                    .pickerStyle(.menu)
```

- [ ] **Step 10: Yeni metinlerin Türkçesini ekle (Review Focus 5)**

"Ortak komutlar"daki betik yoksa oluştur, sonra çalıştır:

```bash
cd /Users/dogukany/Documents/motlo && python3 build/xcstrings.py add Shared/Localizable.xcstrings \
  "Services, repairs, expenses and renewals you log appear here." "Eklediğin bakım, tamir, masraf ve yenilemeler burada görünür." \
  "Services, repairs and expenses you log appear here, newest first." "Eklediğin bakım, tamir ve masraflar en yenisi üstte olacak şekilde burada görünür."
```

Doğrula: `grep -c 'Eklediğin bakım, tamir' Shared/Localizable.xcstrings` → `2`.

- [ ] **Step 11: Derle, test et, lint**

Ortak derleme, paket testleri ve lint. Beklenen: `BUILD SUCCEEDED`, 26 test geçti, lint temiz. `grep -rn 'fuel\|Fuel\|quantity\|isFullTank' motlo Shared MotloKit/Sources MotloKit/Tests | grep -v VehicleCatalogue` yalnızca yorum ve test açıklaması (`// Fuel records logged before…`) göstermeli.

- [ ] **Step 12: Elle kontrol**

Simülatörde Türkçe başlat. Araçsız başlangıçta araç ekle; Garaj'daki "Son kayıtlar" boş metni yeni Türkçe metni göstermeli. + menüsünde Yakıt yok. `-motloPro` ile bir masraf ekleyip CSV'yi dışa aktar; Quick Look'ta ilk iki satırın sütun sayısı aynı (9).

- [ ] **Step 13: Commit**

```bash
cd /Users/dogukany/Documents/motlo && git add -A motlo Shared MotloKit && git commit -q -m "chore: Remove fuel records and the vehicle's fuel type

Records of a kind that no longer exists read as Other, so fuel logged on
earlier builds still opens.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 5: Belgeleri kaldır

**Files:**
- Delete: `motlo/Documents/DocumentsView.swift`, `motlo/Documents/DocumentImport.swift`, `MotloKit/Sources/MotloData/VehicleDocument.swift`
- Create: `motlo/Components/NoVehicle.swift`
- Modify: `MotloKit/Sources/MotloDomain/Kinds.swift`
- Modify: `MotloKit/Sources/MotloData/Vehicle.swift`
- Modify: `MotloKit/Sources/MotloData/VehicleRecord.swift`
- Modify: `MotloKit/Sources/MotloData/MotloStore.swift`
- Modify: `Shared/Titles.swift`
- Modify: `motlo/RootView.swift`
- Modify: `motlo/Records/RecordEditor.swift`
- Modify: `motlo/Records/RecordDetailView.swift`
- Modify: `motlo/Premium/PaywallView.swift`, `motlo/Premium/PremiumStore.swift`
- Modify: `motlo/Garage/VehicleEditor.swift`
- Modify: `motlo.xcodeproj/project.pbxproj`, `motlo/InfoPlist.xcstrings`, `Shared/Localizable.xcstrings`
- Test: `MotloKit/Tests/MotloDataTests/StoreTests.swift`

**Interfaces:**
- Consumes: Task 3'teki `RootTab`
- Produces: `RootTab` = `garage, history, settings`. `MotloStore.schema` = `Vehicle, VehicleRecord, VehicleReminder, OdometerReading`. `NoVehicle` görünümü `motlo/Components/NoVehicle.swift`'te (Geçmiş kullanır).

- [ ] **Step 1: Testleri yeni duruma göre yaz**

`StoreTests.swift`:

`DeletionTests.deletingAVehicleTakesEverythingItOwns`'u şununla değiştir:

```swift
    @Test func deletingAVehicleTakesEverythingItOwns() throws {
        let vehicle = store.vehicle(mileage: 40_000)
        store.record(.maintenance, mileage: 48_000, of: vehicle)
        let reminder = VehicleReminder(kindRaw: ReminderKind.inspection.rawValue, vehicle: vehicle)
        store.context.insert(reminder)
        try store.context.save()

        store.context.delete(vehicle)
        try store.context.save()

        #expect(try store.count(Vehicle.self) == 0)
        #expect(try store.count(VehicleRecord.self) == 0)
        #expect(try store.count(VehicleReminder.self) == 0)
        #expect(try store.count(OdometerReading.self) == 0)
    }
```

`deletingARecordKeepsItsDocumentInTheLibrary` testinin tamamını sil.

`StoredValueTests.theDefaultsMatchTheDomainEnums`'tan şu satırı sil:

```swift
        #expect(DocumentKind.other.rawValue == "other")
```

- [ ] **Step 2: Model ve domain'den belgeleri çıkar**

```bash
cd /Users/dogukany/Documents/motlo && git rm -q MotloKit/Sources/MotloData/VehicleDocument.swift
```

`Kinds.swift`: `public enum DocumentKind` bloğunun tamamını sil.

`Vehicle.swift`: şu iki satırı sil:

```swift
    @Relationship(deleteRule: .cascade, inverse: \VehicleDocument.vehicle)
    public var documents: [VehicleDocument]? = []
```

`VehicleRecord.swift`: şu dört satırı sil:

```swift
    /// Invoices and policies. They outlive the record: deleting a service keeps
    /// its invoice in the vehicle's document library.
    @Relationship(deleteRule: .nullify, inverse: \VehicleDocument.record)
    public var documents: [VehicleDocument]? = []
```

`MotloStore.swift`: şemayı şuna çevir:

```swift
        Schema([Vehicle.self, VehicleRecord.self, VehicleReminder.self, OdometerReading.self])
```

Başındaki model listesini şuna çevir:

```swift
//  The app's single store, kept in the App Group, and the four models in it:
//
//    Vehicle           the car, and what can be read off it
//    VehicleRecord     something that happened and was paid for
//    VehicleReminder   something still to come, by date or by mileage
//    OdometerReading   one mileage entry — the only place a mileage is stored
```

- [ ] **Step 3: Paket testlerini çalıştır**

Ortak "Paket testleri". Beklenen: `Test run with 25 tests in 5 suites passed`.

- [ ] **Step 4: `NoVehicle`'ı taşı, belge ekranlarını sil**

`motlo/Components/NoVehicle.swift` oluştur:

```swift
//
//  NoVehicle.swift
//  motlo
//
//  Shown on the tabs that need a vehicle before they can show anything.
//

import SwiftUI

struct NoVehicle: View {
    var body: some View {
        ContentUnavailableView("No vehicle yet", systemImage: "car",
                               description: Text("Add your vehicle in the Garage first."))
    }
}
```

```bash
cd /Users/dogukany/Documents/motlo && git rm -q motlo/Documents/DocumentsView.swift motlo/Documents/DocumentImport.swift && rmdir motlo/Documents motlo/Expenses 2>/dev/null; true
```

`motlo/RootView.swift`:

```swift
enum RootTab: String {
    case garage, history, settings
}
```

`TabView` içinden sil:

```swift
            DocumentsView()
                .tabItem { Label("Documents", systemImage: "doc.text.fill") }
                .tag(RootTab.documents)
```

Başındaki yorumu düzelt ("The four tabs" zaten yanlıştı):

```swift
//  The three tabs, and the one place notifications are kept in step with the
//  reminders that are actually stored.
```

- [ ] **Step 5: Kayıt formundan ve detayından belgeleri çıkar**

`Shared/Titles.swift`: `extension DocumentKind { ... }` bloğunun tamamını sil.

`motlo/Records/RecordEditor.swift`:

`import QuickLook` satırını sil.

Durumdan sil:

```swift
    // Paperwork, and the obligation's reminder.
    @State private var remindMe = true
    @State private var newDocuments: [ImportedDocument] = []

    // The sheet itself, not part of the record.
    @State private var source: DocumentSource?
    @State private var preview: URL?
    @State private var loaded = false
```

ve yerine koy:

```swift
    // The obligation's reminder.
    @State private var remindMe = true

    // The sheet itself, not part of the record.
    @State private var loaded = false
```

`Form` içinden `documentsSection` satırını sil. `body`'den şu iki değiştiriciyi sil:

```swift
            .documentImporter($source) { newDocuments.append($0) }
            .quickLookPreview($preview)
```

`// MARK: - Documents` bölümünün tamamını sil (`documentsSection`, `newDocumentTitle`, `previewFile(for:)`).

`save()` içinden `saveDocuments(to: target)` satırını, ardından `saveDocuments(to:)` fonksiyonunun tamamını sil.

Dosyanın sonundaki `extension RecordKind { var documentKind ... }` bloğunun tamamını sil.

`motlo/Records/RecordDetailView.swift`:

`import QuickLook`, `@State private var preview: URL?` ve `.quickLookPreview($preview)` satırlarını sil. Şu bloğu sil:

```swift
            let documents = (record.documents ?? []).sorted { $0.createdAt < $1.createdAt }
            if !documents.isEmpty {
                Section("Documents") {
                    ForEach(documents) { document in
                        Button { preview = document.previewURL() } label: {
                            DocumentRow(title: document.displayTitle, data: document.data, isPDF: document.isPDF)
                        }
                        .foregroundStyle(.primary)
                    }
                }
            }
```

Başındaki yorumu düzelt:

```swift
//  One record in full: what it was, when, at what mileage and what it cost.
```

- [ ] **Step 6: "Belgeler" geçen metinleri düzelt**

`motlo/Premium/PaywallView.swift`:

```swift
            Text("Reminders and records are always free. Pro is for more cars and more detail.")
```

`motlo/Premium/PremiumStore.swift` başındaki yorum:

```swift
//  motlo Pro with StoreKit 2: yearly and monthly subscriptions in one group and a
//  one-time lifetime unlock; any of them unlocks Pro. Reminders and records never
//  need it. The last known state is kept so gating is right on the first frame,
//  before the App Store answers.
```

`motlo/Garage/VehicleEditor.swift`:

```swift
                Text("Its records and reminders are deleted with it.")
```

Türkçelerini ekle:

```bash
cd /Users/dogukany/Documents/motlo && python3 build/xcstrings.py add Shared/Localizable.xcstrings \
  "Reminders and records are always free. Pro is for more cars and more detail." "Hatırlatmalar ve kayıtlar hep ücretsiz. Pro, daha çok araç ve daha fazla ayrıntı için." \
  "Its records and reminders are deleted with it." "Kayıtları ve hatırlatmaları da silinir."
```

- [ ] **Step 7: Kamera izni metnini kaldır (Review Focus 4)**

```bash
cd /Users/dogukany/Documents/motlo && sed -i '' '/INFOPLIST_KEY_NSCameraUsageDescription/d' motlo.xcodeproj/project.pbxproj && grep -c NSCameraUsageDescription motlo.xcodeproj/project.pbxproj
```
Beklenen: `0`.

```bash
cd /Users/dogukany/Documents/motlo && python3 build/xcstrings.py remove motlo/InfoPlist.xcstrings NSCameraUsageDescription
grep -c NSCameraUsageDescription motlo/InfoPlist.xcstrings
```
Beklenen: `0`.

- [ ] **Step 8: Derle, test et, lint**

Ortak derleme, paket testleri ve lint. Beklenen: `BUILD SUCCEEDED`, 25 test geçti, lint temiz. Ek kontroller:

```bash
cd /Users/dogukany/Documents/motlo && grep -rn 'VehicleDocument\|DocumentKind\|ImportedDocument\|DocumentRow\|VisionKit' motlo Shared MotloKit/Sources MotloKit/Tests
/usr/libexec/PlistBuddy -c 'Print :NSCameraUsageDescription' build/sim/Build/Products/Debug-iphonesimulator/motlo.app/Info.plist
```
Beklenen: ilk komut boş; ikinci `Does Not Exist`.

- [ ] **Step 9: Elle kontrol (Review Focus 2)**

Ortak çalıştırma komutunun sonuna `-selectedTab documents` ekleyerek başlat. Beklenen: Garaj'da açılır; sekme çubuğunda Garaj, Geçmiş, Ayarlar. Bir bakım kaydı aç: formda "Belgeler" bölümü yok; detayında da yok.

- [ ] **Step 10: Commit**

```bash
cd /Users/dogukany/Documents/motlo && git add -A motlo Shared MotloKit motlo.xcodeproj && git commit -q -m "chore: Remove documents and the camera permission

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 6: Aşamayı kapat: spec, tam doğrulama, iPhone

**Files:**
- Modify: `docs/superpowers/specs/2026-09-28-motlo-mvp-design.md` (§14 ve §15'teki "diğer" türü)

**Interfaces:**
- Consumes: Task 1–5
- Produces: Aşama 2'nin başlangıç noktası

- [ ] **Step 1: Spec'i sapmaya göre güncelle**

§14 tablosundaki satırı şuna çevir:

```markdown
| "Diğer" kayıt türü | `RecordKind.other` (Aşama 2'de, `ReminderKind.other` ile birlikte) |
```

§15 tablosunda Aşama 1'in "İçerik" hücresini şuna çevir:

```markdown
| 1 | Kırp | §14'teki belgeler, masraflar sekmesi, yakıt, PDF, oyun. Hatırlatmalar, "diğer" türü ve sekmeler Aşama 2 ve 4'e kadar kalır. | Build, test ve lint temiz; uygulama kırpılmış haliyle çalışıyor |
```

Aşama 2'nin "İçerik" hücresinin başına `RecordKind.other` ekle:

```markdown
| 2 | Takip modeli | `Obligation`, kategoriler ve şablonlar; `VehicleReminder`, `coverageRaw` ve `RecordKind.other` kalkar; `DueCalculator`, `RenewalSuggestion`, `NotificationPlan` yeni sözleşmelere; önce test | §13'ün kalem, vade, öneri ve plan testleri yeşil; Garaj ve bildirimler yeni modelden okuyor |
```

- [ ] **Step 2: Tam doğrulama**

Ortak derleme, paket testleri ve lint bir kez daha, temiz bir türetilmiş veri klasörüyle:

```bash
cd /Users/dogukany/Documents/motlo && rm -rf build/sim && xcodebuild -project motlo.xcodeproj -scheme motlo -destination 'id=1CF425A8-239C-4001-BF72-D69694FDA3FE' -derivedDataPath build/sim build 2>&1 | grep -E 'error:|warning: .*\.swift|\*\* BUILD' | sort -u
```
Beklenen: `** BUILD SUCCEEDED **`, 25 test geçti, lint temiz.

- [ ] **Step 3: iPhone'a kur, mevcut verinin üstüne (Review Focus 1)**

Uygulamayı telefondan **silmeden**:

```bash
cd /Users/dogukany/Documents/motlo && xcodebuild -project motlo.xcodeproj -scheme motlo -configuration Debug -destination 'id=00008140-00046C100E39801C' -allowProvisioningUpdates build 2>&1 | grep -E 'error:|\*\* BUILD' | tail -3
APP=$(ls -td ~/Library/Developer/Xcode/DerivedData/motlo-*/Build/Products/Debug-iphoneos/motlo.app | head -1)
xcrun devicectl device install app --device 00008140-00046C100E39801C "$APP" && xcrun devicectl device process launch --terminate-existing --device 00008140-00046C100E39801C com.motlo.app
```

Beklenen: uygulama açılır, önceki araçlar ve kayıtlar yerinde. Çökerse (`fatalError("motlo: data store could not be opened…")`) geliştiriciye bildir: depo hafif geçişle açılamadı demektir; o zaman ya uygulama telefondan silinip yeniden kurulur (veri yayında değil) ya da Aşama 2 öncesi karar verilir.

- [ ] **Step 4: Commit**

```bash
cd /Users/dogukany/Documents/motlo && git add docs/superpowers/specs/2026-09-28-motlo-mvp-design.md docs/superpowers/plans/2026-09-28-motlo-mvp-stage1-trim.md && git commit -q -m "docs: Move the Other record kind to stage 2

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```
