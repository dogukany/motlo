# motlo: masraf odaklı yeniden yazım

2026-10-03 · Onaylı maket: `design/expenses/screens.html`

## 1. Amaç ve kapsam

motlo, araç sahibinin aracına ne harcadığını tuttuğu sade bir iPhone uygulaması olur. Önceki sürümün yükümlülük takibi (muayene, sigorta, vergi tarihleri) ve hatırlatmaları kaldırılır; uygulama **araç + masraf + motlo Pro** olarak sıfırdan yazılır.

**Kullanıcının kararları**

- Mevcut kod (commit'li uygulama ve bugün yazılmış commit'lenmemiş taslak) tamamen silinir. Kalanlar: ikon (`motlo/AppIcon.icon`), asset'ler, `Config/` (entitlement, Info.plist, StoreKit), proje dosyası, String Catalog dosyaları (içerikleri yeniden üretilir).
- İki sekme: **Garaj** ve **Masraflar**. Masraflar ayrı sekme; tüm araçların masrafları, araca ve kategoriye göre süzülür.
- Ürünler: `com.motlo.app.pro.yearly` (1 hafta ücretsiz deneme) ve `com.motlo.app.pro.lifetime`. Aylık yok.
- **iCloud eşitleme yalnızca Pro'da.** Ücretsiz planda veri cihazda kalır.
- Hatırlatma yok; şimdilik eklenmeyecek.
- Araç: temel bilgiler + kilometre (fotoğraf yok). Masraf: tutar, kategori, tarih, not, kilometre, fiş fotoğrafı.
- Görünüş: son yayınlanan uygulamanın (a4aa0b7) dili. Mavi başlık, solda ad ve menü, sağda gerçek plaka, altında beyaz yarı saydam göstergeler; altında gri zemin üstünde beyaz yaprak ve ince çizgili satırlar.

**Kapsam dışı (YAGNI):** hatırlatma ve bildirim, araç fotoğrafı, CSV/PDF dışa aktarma, belge arşivi, işyeri alanı (not içinde yazılır), arama, widget, koyu mod dışı tema seçenekleri.

## 2. Mimari

```
motlo/            Uygulama: giriş noktası, ekranlar, Pro (StoreKit 2), ikon, asset'ler
Shared/           Biçimlendirme, renkler, kategori görünümü, String Catalog
Config/           Entitlement, Info.plist, StoreKit test dosyası
MotloKit/
  MotloDomain     Saf Swift, Sendable: kategori, tutar aritmetiği, harcama özetleri, ücretsiz plan, eşitleme kuralı
  MotloData       SwiftData modelleri ve depo (MotloStore)
```

Proje `PBXFileSystemSynchronizedRootGroup` kullanır; klasöre eklenen dosya hedefe kendiliğinden girer. Swift 6, tam eşzamanlılık denetimi; uygulama ve `MotloData` varsayılan `MainActor`, `MotloDomain` nonisolated.

## 3. MotloDomain

- **`ExpenseCategory`**: `fuel, maintenance, repair, insurance, tax, parking, other`. Ham değerler veritabanında saklanır ve eşitlenir; değişmez (testle sabitlenir).
- **`MinorUnits`**: `from(_ amount: Decimal, fractionDigits:) -> Int` (yarım yukarı yuvarlama), `decimal(_ minor:, fractionDigits:) -> Decimal`.
- **`FreePlan`**: `vehicleLimit = 1`. `canAddVehicle(toExisting:isPro:)`. `isLocked(position:isPro:)`: Pro bitince en eski araç dışındakiler salt okunur kalır; silme her zaman serbest.
- **`SpendingEntry`**: `date, amountMinor, currencyCode, category`. Ekranlar modellerden bu değer tipini üretir; hesap tipi model bilmez.
- **`Spending`**
  - `months(_ entries:, calendar:) -> [SpendingMonth]`: yeniden eskiye aylar. Her ay `start`, girişler ve para birimine göre toplam (`[String: Int]`).
  - `total(_ entries:) -> [String: Int]`: para birimi başına toplam. Ekran `"₺3.110 + €120"` diye birleştirir.
  - `breakdown(_ entries:, top: 3) -> [CategoryShare]`: tek para birimli girişlerde kategori toplamları, büyükten küçüğe. İlk `top` kategori ayrı, kalanı `other` altında birleşik.
  - `period(_ entries:, containing date:, component: .month/.year, calendar:)`: bir ay ya da yıl içindekiler (Garaj'daki "Ekim" ve "2026").
- **`Odometer.raised(current: Int?, by reading: Int?) -> Int?`**: aracın kilometresi masrafla yalnızca ileri gider.
- **`SyncPolicy.isCloudEnabled(isPro:) -> Bool`**: Pro ise CloudKit, değilse yerel.

## 4. MotloData

CloudKit kuralları: her alanın varsayılanı var ya da opsiyonel; ilişkiler opsiyonel ve `inverse` tanımlı; `unique` yok; enum'lar ham `String`. Şema sürümlenmez (ilk yayına kadar serbest).

```swift
@Model final class Vehicle {
    var id = UUID()
    var nickname: String?
    var make = ""            // zorunlu (formda)
    var model: String?
    var modelYear: Int?
    var plate: String?
    var currencyCode = "USD" // yeni araçta Locale.current.currency; masrafı varsa değişmez
    var odometer: Int?       // birimsiz; cihazın ölçü sistemiyle gösterilir
    var createdAt = Date.now
    @Relationship(deleteRule: .cascade, inverse: \Expense.vehicle) var expenses: [Expense]? = []
}

@Model final class Expense {
    var id = UUID()
    var date = Date.now
    var amountMinor = 0
    var categoryRaw = "other"
    var notes: String?
    var odometer: Int?
    @Attribute(.externalStorage) var receipt: Data?  // CloudKit'e asset olarak gider
    var createdAt = Date.now
    var vehicle: Vehicle?
}
```

Yardımcılar: `Vehicle.displayName` (takma ad, yoksa marka + model, yoksa plaka), `subtitle`, `canChangeCurrency`, `sortedExpenses`, `Expense.category` (bilinmeyen ham değer `.other`), `Expense.entry` (`SpendingEntry`). Masraf kaydedilince `vehicle.odometer = Odometer.raised(...)`.

**`MotloStore.container(cloud: Bool, inMemory: Bool = false)`**: depo App Group'ta (`group.com.motlo.app`). `cloud` açıksa `cloudKitDatabase: .private("iCloud.com.motlo.app")`, değilse `.none`. `inMemory` testler ve önizlemeler içindir, hiç eşitlenmez.

## 5. iCloud: tek depo, iki kip

- Açılışta `PremiumStore`'un saklanan son Pro durumu okunur (`UserDefaults`, `-motloPro` debug argümanı da dahil) ve depo `SyncPolicy`'ye göre açılır.
- `RootView` konteyneri `@State` içinde tutar. `isPro` değişince önce görünüm ağacı boşaltılır (kısa bir `ProgressView`), eski konteyner bırakılır, sonra yeni kiple yeniden açılır. Aynı dosyada iki konteyner aynı anda açık kalmaz.
- Pro başlayınca yerel veri iCloud'a yüklenir; SwiftData kalıcı geçmişi her zaman tuttuğu için bu çalışır. Pro bitince eşitleme durur; veri cihazda kalır, silinmez.
- CloudKit kipinde konteyner açılamazsa (ör. bozuk mirror durumu) yerel kiple açılır ve Ayarlar'da "iCloud'a bağlanılamadı" görünür. Yerel kip de açılamazsa uygulama `fatalError` ile durur; gösterecek anlamlı bir şey yoktur.
- Entitlement'lar hazır: CloudKit + `iCloud.com.motlo.app`, `aps-environment`, App Group. `Config/Info.plist`: `UIBackgroundModes = remote-notification`.
- **Bilinen sınır:** aynı araç iki cihazda ücretsizken ayrı ayrı girildiyse Pro'dan sonra iki kopya görünür; kullanıcı birini siler.
- **Gizlilik:** veri yalnızca kullanıcının özel iCloud veritabanına gider; App Store etiketi "Data Not Collected" kalır.

## 6. Pro (StoreKit 2)

`PremiumStore` (`@MainActor @Observable`):

- `Plan`: `yearly`, `lifetime`.
- `isPro`, `activePlan`, `products`, `productsUnavailable`, `trialDays` (yıllık deneme bu Apple hesabı için hâlâ alınabiliyorsa), `isWorking`, `outcome` (`pending`, `failed`, `unavailable`).
- `start()`: `Transaction.updates` dinlenir, `currentEntitlements` okunur. `purchase(_:)`, `restore()`.
- Ömür boyu, ondan önce alınmış aboneliğe üstün gelir. Son durum `UserDefaults`'ta saklanır; ilk karede doğru depo açılır.
- `Config/motlo.storekit` yıllık + ömür boyu ile kalır (yerel test fiyatları).

Pro'nun açtıkları: **sınırsız araç** ve **iCloud eşitleme**. Masraf girmek, fiş eklemek ve ilk araç hiçbir zaman Pro'ya bağlanmaz.

## 7. Ekranlar

Görsel dil a4aa0b7'den alınır:
- `Color.brand` (#2E6FE8, asset'teki accent ile aynı), `canvas` ve `surface`.
- `PlateView`: DIN Alternate Bold, 520×110 oran.
- `Dial`: beyaz %16 zemin.
- Başlıklar `CardSection` ile; satırlar arasında `Rows` ince çizgisi.
- Rakamlar `monospacedDigit` + `numericText` geçişi.
- Renk yalnızca eylemde. Kategori dökümü gri tonlarda.
- Maskot (gülen araba) yalnızca boş durumlarda ve Pro ekranında.

### 7.1 Kök

`TabView`: Garaj (`car.fill`), Masraflar (`list.bullet.rectangle`). Seçili araç `@AppStorage("selectedVehicleID")` ile iki sekmede ortak.

### 7.2 Garaj

- **Mavi başlık.**
  - Üst satırda iki cam düğme: Ayarlar (dişli) ve **+** (masraf ekle).
  - Altında, solda araç adı ve `chevron.up.chevron.down`. Dokununca menü açılır: araçlar (seçili olan işaretli, alt yazıda plaka), ayraç, "Aracı düzenle", "Araç ekle". Adın altında `subtitle` yazar. Sağda `PlateView`; plaka girilmemişse gösterilmez.
  - En altta iki gösterge:
    - **Kilometre**: aracın kilometresi ve en son girildiği masrafın tarihi. Dokununca araç düzenleyicide kilometre alanı açılır. Değer yoksa "Girilmedi".
    - **Bu ay**: ayın adı, toplam ve altında geçen ayın toplamı.
- **Kaydırınca** ad ve plaka mavi çubuğa çıkar (a4aa0b7'deki `NameHiddenKey` davranışı).
- **Yaprak (canvas üstünde kartlar)**:
  - *Bu yıl*: yılın toplamı, tek ince yığılmış çubuk ve iki sütunlu açıklama (`Spending.breakdown`, ilk 3 + Diğer).
  - *Son masraflar*: son 5 satır, ardından "Tümü". "Tümü" Masraflar sekmesine geçer ve süzgeci bu araca ayarlar.
- **Boş garaj**: maskot, "İlk aracını ekle", tek düğme.
- **Masrafsız araç**: dökümün yerinde kısa bir boş satır ve "Masraf ekle".
- **Kilitli araç** (Pro bitmiş, ilk araç değil): başlıkta kilit simgesi. Düzenleme, ekleme ve değiştirme paywall'ı açar; silme serbest.

### 7.3 Masraflar

- Büyük başlık "Masraflar", sağ üstte mavi **+**.
- Başlığın altında iki süzgeç hapı:
  - **Araç**: "Tüm araçlar" ya da tek araç. Yalnızca birden çok araç varsa görünür.
  - **Kategori**: "Tümü" ya da bir kategori.
- Aylara göre bölümler, yeniden eskiye. Bölüm başlığı `EKİM 2026` ve sağda o ayın toplamı. Para birimleri karışıksa `₺3.110 + €120`.
- **Satır**:
  - Solda gün (ay kısaltması + gün).
  - Ortada kategori adı; altında, tüm araçlar gösteriliyorsa araç adı, kilometre ve not.
  - Sağda tutar; fiş varsa ataç simgesi.
- Dokununca düzenleyici açılır; sola kaydırınca silinir.
- **Boş durumlar**: hiç masraf yoksa maskot ve "Masraf ekle". Süzgeç sonuç vermiyorsa `ContentUnavailableView`.

### 7.4 Masraf ekle / düzenle (alt sayfa)

- Üstte Vazgeç ve Kaydet. Kaydet, tutar 0'dan büyük olunca açılır.
- **Tutar** büyük ve ortada; klavye onunla açılır. Para birimi seçili aracınkidir.
- Altında araç seçici (birden çok araç varsa).
- **Kategori**: 4 sütunlu ızgara, tek seçim. Varsayılan bu araçta en son kullanılan, ilk masrafta Yakıt.
- **Tarih**: varsayılan bugün; ileri tarih seçilemez.
- **Kilometre**: boş gelir; yer tutucu aracın kilometresidir.
- **Not**: en çok 4 satır.
- **Fiş**: "Fiş ekle" menüsünde *Fotoğraf çek* (kamera varsa) ve *Fotoğraflardan seç* (`PhotosPicker`) bulunur. Fiş eklenince küçük resmi görünür; dokununca tam ekran açılır; kaldırılabilir. Görsel en uzun kenarı 2048 px olacak şekilde küçültülür ve JPEG 0.7 kalitesinde saklanır.
- Düzenlemede en altta "Masrafı sil" bulunur.

### 7.5 Araç ekle / düzenle (alt sayfa, Form)

- Alanlar:
  - Marka (zorunlu), Model, Yıl
  - Takma ad, Plaka (büyük harf, otomatik düzeltme kapalı)
  - Kilometre (birim cihazdan, km/mi)
  - Para birimi: aranabilir liste; masrafı varsa kilitli, açıklaması altta.
- Düzenlemede en altta "Aracı sil" bulunur. Onay sorulur: masrafları da silinir, Pro'daysa her cihazdan.
- Ücretsiz planda ikinci araç eklenmek istenince form yerine paywall açılır.

### 7.6 Paywall

- Mavi degrade başlık, maskot, "motlo Pro" ve tek cümle. Sağ üstte kapat düğmesi.
- İki fayda satırı: *Sınırsız araç*, *iCloud eşitleme*.
- İki plan kartı yan yana:
  - Yıllık (seçili gelir; deneme varsa "1 hafta ücretsiz" ve aylık karşılığı)
  - Ömür boyu (tek seferlik)
- **Düğme**: deneme varsa "Ücretsiz denemeyi başlat", yoksa "Devam et".
- **Düğmenin altında**: fiyat, dönem ve yenileme metni (App Review gereği), ardından Geri yükle, Kullanım koşulları ve Gizlilik bağlantıları.
- Fiyatlar yüklenemezse "Fiyatlar yüklenemedi" ve "Tekrar dene".
- Satın alma sonucu `outcome` mesajı olarak gösterilir. Pro olunca paywall kendiliğinden kapanır.
- **Açıldığı yerler**: ikinci araç eklenirken, kilitli araç değiştirilirken, Ayarlar'daki Pro ve iCloud satırlarından.

### 7.7 Ayarlar (Garaj'daki dişliden alt sayfa)

- **motlo Pro**:
  - Pro değilse maskotlu satır, dokununca paywall açılır.
  - Pro'ysa plan adı ve "Aboneliği yönet" (`manageSubscriptionsSheet`; ömür boyunda gizli).
- **iCloud**:
  - Pro'ysa "iCloud ile eşitleniyor" ve hesap durumu (`CKContainer.accountStatus`): oturum yoksa "iCloud'a giriş yapılmamış", kısıtlıysa uyarı.
  - Değilse "Yalnızca bu cihazda" ve "Pro ile eşitle", dokununca paywall açılır.
- **Diğer**: Satın alımları geri yükle; Destek, Gizlilik, Koşullar (motlo.app); sürüm.

Dil seçimi uygulamada yok (iOS Ayarlar › motlo › Dil). Mesafe birimi `Locale.current.measurementSystem`'dan gelir; ayarı yok.

## 8. Metinler ve izinler

- Kaynak dil İngilizce, Türkçe çeviriler `Shared/Localizable.xcstrings`'te. Arayüzde doğal dil (`Text("Garage")`). Katalog `xcodebuild -exportLocalizations` ile eşitlenir; Türkçe karşılıklar elle girilir.
- `NSCameraUsageDescription` → "Take a photo of a receipt to keep it with the expense." / "Fişin fotoğrafını çekip masrafla birlikte saklamak için." (`motlo/InfoPlist.xcstrings`). `PhotosPicker` izin istemez.
- Maskot: `design/app-icon/araba` kaynaklı SVG, asset kataloğunda `Mascot` adıyla, vektör korunarak.

## 9. Hata durumları

| Durum | Davranış |
|---|---|
| CloudKit kipinde depo açılmadı | Yerel kiple açılır; Ayarlar'da uyarı satırı |
| Yerel depo açılmadı | `fatalError` (geri dönüşü yok) |
| iCloud oturumu yok (Pro) | Veri yerelde birikir; Ayarlar'da "iCloud'a giriş yapılmamış" |
| Ürünler yüklenemedi | Paywall'da mesaj ve "Tekrar dene" |
| Satın alma beklemede / başarısız / App Store yok | `outcome` mesajı, kırmızı değil ikincil renkte |
| Doğrulanmamış işlem | Bitirilir, Pro açılmaz, "başarısız" mesajı |
| Fiş görseli okunamadı | Sessizce eklenmez; form açık kalır |
| Kaydetme hatası (`context.save`) | Form kapanmaz; alt kısımda "Kaydedilemedi, tekrar dene" |

## 10. Testler

`MotloKit/Tests` altında Swift Testing; yalnızca public API.

- **MotloDomainTests**
  - `MinorUnits` yuvarlama ve gidiş-dönüş.
  - Kategori ham değerleri.
  - `FreePlan`.
  - `Spending.months`: ay sınırı, yeniden eskiye sıra, karışık para birimi toplamı.
  - `Spending.breakdown`: ilk 3 + Diğer, eşit tutarlarda kararlı sıra, boş girdi.
  - `Spending.period` (ay, yıl, yıl dönümü).
  - `Odometer.raised`.
  - `SyncPolicy`.
- **MotloDataTests** (bellek içi depo)
  - `displayName` ve `subtitle`.
  - Masraf sırası ve toplamı.
  - Para biriminin kilitlenmesi.
  - Araç silinince masraflarının silinmesi.
  - Bilinmeyen kategorinin `.other` okunması.
  - Fiş verisinin saklanıp geri okunması.
  - Masrafla kilometrenin ilerlemesi.
- **Elle doğrulama**
  - `swiftlint` temiz.
  - Simülatör build'i (iPhone 18 Pro, iOS 27) Türkçe açılır; dört ekranın ekran görüntüsü maketle karşılaştırılır.
  - `-motloPro` ile ikinci araç eklenir.
  - StoreKit test dosyasıyla yıllık satın alma ⌘R'de denenir.
  - iCloud eşitlemesi gerçek cihazda doğrulanır (simülatörde CloudKit güvenilir değil).

## 11. Belgeler

Uygulama bitince `CLAUDE.md` yeni kapsama göre yeniden yazılır: yükümlülük, hatırlatma ve aylık plan çıkar; Pro'ya bağlı iCloud ve tek depo, iki kip eklenir. Veri pratiği değiştiği için (iCloud eşitleme) `~/Documents/motlo-web` içindeki `/privacy` sayfası gözden geçirilir. Bu ayrı repoda ayrı bir iştir.
