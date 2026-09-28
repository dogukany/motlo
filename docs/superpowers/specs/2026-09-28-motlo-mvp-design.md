# motlo MVP — tasarım

- **Tarih:** 2026-09-28
- **Dal:** `mvp`
- **Durum:** Tasarım görüşmesinde onaylandı; uygulama planı bekleniyor
- **Yerini aldığı:** `2026-09-26-motlo-mvp-design.md` (tam özellikli yeniden yazım). Bu spec kapsamı daraltır; görsel dil ve kuralların çoğu oradan gelir.
- **Görsel referans:** `design/mvp/screens.html` (Gösterge maketleri; bu kapsama indirgenmiş olarak uygulanır, bkz. §5)

## 1. Amaç

motlo sıfırdan, dar bir kapsamla yazılır ve App Store'a **Pro ile birlikte** çıkar. İlk sürümün işi tek: araç sahibinin muayene, sigorta ve vergi tarihlerini kaçırmamasını sağlamak ve bunun için para ödemeye değer bir ürün olduğunu göstermek. Belgeler, masraf analizi ve yakıt sonraki sürümlere kalır.

Kod baştan sağlam yazılır: iş kuralları saf ve testli, dosyalar küçük ve tek işli, katman sınırları lint ile korunur.

### Başarı ölçütleri

- §3'teki özelliklerin hepsi Gösterge diliyle (§6) çalışıyor; Türkçe ve İngilizce, açık ve koyu mod.
- §9'daki hesapların hepsi `motloTests`'te Swift Testing ile kapsanmış ve yeşil.
- `swiftlint` temiz; Swift 6 tam eşzamanlılık denetimi uyarısız.
- StoreKit test dosyasıyla satın alma, deneme, geri yükleme ve Pro kapıları çalışıyor.
- Geliştiricinin iPhone'unda çalışıyor; App Store incelemesine gönderilebilir (`com.motlo.app`, build 1).

## 2. Değişmeyen ilkeler

- **Global, hiçbir ülkeyi tanımadan.** Ülke seçimi, ülke takvimi, plaka formatı ya da süre tablosu yok. Mesafe birimi Ayarlar'da (varsayılanı cihazın ölçü sistemi), para birimi araçta (varsayılanı `Locale.current.currency`), adlandırma String Catalog'da.
- Kavramlar İngilizce (`RecordKind.tax`, `InsuranceCoverage.comprehensive`); yerel adlar ("Vergi", "Kasko") yalnızca çeviride.
- Marka adı her yerde küçük harfle: **motlo**. Marka mavisi `#4B9DFD → #1E6DE9`; ikon gülen beyaz araba.
- Üçüncü taraf SDK yok; App Store gizlilik etiketi "Data Not Collected".
- Yalnızca iPhone, iOS 17.0+, dikey. Swift 6 dil modu; uygulama hedefi varsayılan olarak `MainActor`.
- Metinler String Catalog'da, kaynak dil İngilizce; arayüzde doğal dille (`Text("Garage")`). Dil seçimi iOS Ayarlar › motlo › Dil'den.
- SwiftData modelleri CloudKit'e uygun; senkronizasyon kapalı, açılınca yalnızca `MotloStore`'daki `cloudKitDatabase` değişir.
- Şema ilk App Store sürümüne kadar serbestçe değişir; yayından sonra `MotloSchemaV1` olarak sabitlenir.

## 3. Kapsam

### İlk sürümde

1. **Araçlar.** Plaka (zorunlu, yazıldığı gibi saklanır), marka (zorunlu; aranabilir katalog ya da elle), model (katalog ya da elle), model yılı, ad (isteğe bağlı), kilometre (isteğe bağlı). Ücretsiz planda 1 araç.
2. **Yükümlülükler.** Muayene, sigorta (trafik, kasko, diğer; her biri ayrı yükümlülük), vergi. Tarihleri kullanıcı girer; sıradaki tarihler kayıtlardan hesaplanır.
3. **Hatırlatmalar.** Yerel bildirim; kurallar §4.
4. **Servis defteri.** Bakım, tamir ve masraf (7 kategori) kayıtları: tarih, kilometre, tutar, yer, not.
5. **Kilometre.** Garaj'da son bilinen kilometre; elle güncellenir, kayıtlardaki kilometreler de hesaba katılır. Ayrı bir kilometre geçmişi ekranı yok.
6. **Geçmiş.** Aracın bütün kayıtları, aylara göre gruplu, aranabilir; ay toplamları.
7. **motlo Pro.** Sınırsız araç ve CSV dışa aktarma.
8. **Ayarlar.** Hatırlatma saati, mesafe birimi, dil, Pro, satın alımları geri yükleme, destek/gizlilik/koşullar.
9. **Demo veri (yalnızca DEBUG).** `-motloDemo` argümanı bellek içi depoyu örnek araçlarla doldurur.

### Sonraki sürümlere kalan

Belgeler (tarama, fotoğraf, dosya), Masraflar ekranı (dönem, grafik, kategori kırılımı), yakıt kayıtları, kilometre geçmişi ekranı, servis geçmişi PDF'i, iCloud senkronizasyonu, widget, iPad/Mac/Watch, aracın para birimini değiştirme, arayüz (XCUITest) testleri.

## 4. Kurallar

| Konu | Kural |
|---|---|
| Yükümlülüğün tarihi | Kaydın `validUntil` alanı: poliçe bitişi, muayene geçerliliği ya da sıradaki vergi ödemesi. Aynı yükümlülüğün birden çok kaydı varsa **en geç bitiş** geçerlidir; sonradan girilen eski bir kayıt tarihi geri çekmez. Sigortada her tür (trafik, kasko, diğer) ayrı yükümlülüktür. |
| Bitiş önerisi | Yeni yükümlülük kaydında bitiş, o araçta aynı yükümlülüğün bir önceki kaydının süresi kadar sonrası önerilir. Süre takvim bileşenleri (yıl, ay, gün) olarak tekrarlanır; artık yılda kayma olmaz. İlk seferde her tür için **1 yıl**. |
| Yenileme taslağı | Sigortada başlangıç eski bitiştir; muayene ve vergide bugündür. Bitiş = başlangıç + önerilen süre. |
| Durum | Gecikmiş: kalan gün < 0. Yakında: 0–30 gün. İleride: 30 günden fazla. Gün sayımı yerel takvimde gece yarısından gece yarısına. |
| Kalan süre metni | Gecikmiş: "N gün geçti". 0: "Bugün". 1: "Yarın". 2–30: "N gün". 31 ve üstü: "N ay" (bugün ile tarih arasındaki tam takvim ayı, en az 1). |
| Geçen süre çubuğu | (bugün − kayıt tarihi) / (bitiş − kayıt tarihi), 0…1 arasında kırpılır. Yakında amber, gecikmiş kırmızı ve dolu, ileride mürekkep rengi. |
| Kaydın adı | Sigortada türün adı (Trafik sigortası, Kasko, Sigorta), masrafta kategorinin adı (Otopark, Lastik…), diğerlerinde türün adı (Bakım, Tamir, Muayene, Vergi). Her listede, bildirimde ve CSV'de aynı. |
| Hatırlatmalar | Bitişten **30, 7 ve 1 gün önce ve bitiş günü**, Ayarlar'daki saatte (varsayılan 09:00). Aynı araç ve aynı güne düşenler tek bildirimde birleşir. Anı geçmiş olanlar atlanır. En yakın **64** bildirim planlanır (iOS sınırı). Hatırlatmalar hiçbir zaman Pro'ya bağlanmaz. |
| Bildirim izni | İlk yükümlülük kaydı kaydedildiğinde istenir, uygulama açılışında değil. |
| Kilometre | Her zaman kilometre saklanır. Gösterim ve giriş Ayarlar'daki birime göre (Otomatik = cihazın ölçü sistemi metrikse km, değilse mil). Son bilinen kilometre: aracın elle girilen değeri ile kilometresi olan kayıtlar arasında **tarihi en yeni** olan; aynı günde büyük olan. |
| Tutarlar | Para biriminin en küçük biriminde `Int` + `currencyCode`. Kesir hane sayısı para biriminden gelir (TRY/USD 2, JPY 0). Kayıt, aracın para birimini alır. Toplamlar yalnızca aracın para birimindeki kayıtları toplar. |
| Pro | `com.motlo.app.pro.yearly` ($14.99, 1 hafta ücretsiz deneme), `.monthly` ($2.99), `.lifetime` ($39.99). Hangisi alınmışsa Pro. Açtıkları: ikinci ve sonraki araçlar, CSV dışa aktarma. Pro sona ererse mevcut araçların hepsi tam kullanılabilir kalır; yalnızca yeni araç ekleme ve dışa aktarma kapanır. |
| Fiyatlar | ABD mağazasının taban fiyatları; diğer mağazalar App Store'un otomatik eşdeğerleri. `Config/motlo.storekit` yalnızca yerel test için ve aynı dolar fiyatlarını taşır. |
| Seçili araç | Uygulama genelinde tek değer. Kayıtlı değer yoksa ya da araç silindiyse ilk eklenen araç. Bildirime dokunmak o aracı seçer ve Garaj'a döner. |
| Silme | Araç silinince kayıtları da silinir (onay ister, kaç kaydın gideceğini söyler). |

## 5. Gezinme ve ekranlar

Sekme çubuğu yok. Tek bir `NavigationStack`; kökte seçili aracın Garaj sayfası. Maketlerdeki Garaj, ekleme, kayıt formu, araç formu, Geçmiş, Ayarlar ve Pro ekranları uygulanır; Masraflar, Belgeler ve kilometre geçmişi maketleri bu sürümde uygulanmaz.

| Ekran | Nasıl açılır | Oradan |
|---|---|---|
| Garaj | Kök | Kayıt detayı, Geçmiş, Ayarlar (push); tür seçimi, kayıt formu, kilometre girişi, araç formu, Pro (sheet) |
| Geçmiş | Garaj › "Tüm geçmiş" | Kayıt detayı; paylaş menüsü (CSV, Pro) |
| Kayıt detayı | Satıra dokunma | Düzenle (sheet), Yenile (yükümlülükte) |
| Ayarlar | Garaj sağ üst dişli | Pro, abonelik yönetimi |

Tarihler mono yazılır; kısa gün `03.09`, tam tarih `03.09.2026` (yerel biçim).

### Garaj

1. **Başlık:** Aracın adı (ad varsa ad, yoksa marka ve model; ikisi de yoksa plaka) + chevron → araç menüsü. Altında mono satır: `plaka · yıl`. Sağ üstte dişli (Ayarlar) ve mavi **+** (tür seçimi).
2. **Araç menüsü:** Birden çok araç varsa araçlar listelenir, seçili olan işaretli. Her durumda "Araç ekle" ve "Aracı düzenle". Ücretsiz planda ve en az bir araç varken "Araç ekle" Pro ekranını açar.
3. **Kilometre sayacı:** Son bilinen kilometre, en az 6 haneli mekanik sayaç hücrelerinde; yanında birim. Altında "3 Eylül'de girildi"; hiç yoksa "Kilometre gir". Dokununca kilometre girişi.
4. **Sıradaki:** Her yükümlülük bir satır: ad, sağda kalan süre, altında geçen süre çubuğu. En yakın üstte. Dokununca kaynak kaydın detayı. Kaydı hiç olmayan muayene ve vergi için, araçta hiç sigorta yoksa sigorta için soluk "Ekle" satırı; dokununca ilgili form. Bildirim izni reddedilmişse bölümün altında tek satır uyarı ("Bildirimler kapalı · Aç").
5. **Son kayıtlar:** En yeni 3 kayıt; solda mono gün, başlık, sağda tutar. Altında "Tüm geçmiş".

### Tür seçimi (alt sayfa, orta ve büyük yükseklik)

- **Yenile:** Aracın her yükümlülüğü (sigortada her tür ayrı satır), kalan süresiyle; dokununca yenileme taslağıyla kayıt formu. Kaydı olmayan muayene ve vergi "Ekle" ile. En altta her zaman "Sigorta ekle".
- **Kaydet:** Bakım, Tamir, Masraf, Kilometre (sağda son değer).
- Tek renkli SF Symbol'ler; renk yalnızca yaklaşan süre ve gecikmede.

### Kayıt formu (sheet)

Üst çubuk: Vazgeç · tür adı · Kaydet. Düz, ince çizgili satırlar (gri gruplu `Form` değil).

- **Tutar:** Büyük, ortada, para birimi sembolüyle; altında mono "Tutar" / "Prim" / "Ücret". Masrafta zorunlu ve klavye onunla açılır; diğerlerinde isteğe bağlı.
- **Tarih:** `QuickDate` (Bugün · Dün · Tarih seç), bugünden ileri olamaz. Sigortada "Başlangıç" ileride olabilir.
- **Bitiş** (yalnızca yükümlülükler): "Bitiş" / "Geçerlilik" / "Sonraki ödeme". Önerilen değerle gelir; altında mono "1 yıl · öncekiyle aynı" ya da "1 yıl". Bitiş başlangıçtan sonra olmalı, yoksa Kaydet pasif.
- **Türe özel:** Sigortada tür (Trafik · Kasko · Diğer, segmentli); masrafta kategori (Otopark, Köprü/otoyol, Ceza, Yıkama, Lastik, Aksesuar, Diğer).
- **Kilometre** (bakım, tamir, muayene): isteğe bağlı, mono.
- **Yer:** Sigorta şirketi / Servis / Yer; vergide yok.
- **Not.**
- Yükümlülüklerde alt not: "Bitişten 30, 7 ve 1 gün önce ve bitiş günü 09:00'da hatırlatır" (saat Ayarlar'dan).
- Düzenlerken en altta "Kaydı sil" (onay ister).

### Kayıt detayı

Formun salt okunur hali: tür, tutar, tarih(ler), yükümlülükte süre çubuğu ve kalan süre, kilometre, yer, not. Sağ üstte "Düzenle". Yükümlülükte belirgin "Yenile" düğmesi.

### Kilometre girişi (sheet)

Sayacın kendisi giriş alanıdır (sayı klavyesi, hücreler yazıldıkça dolar); altında mono "Son: 48.213 km · 3 Eylül"; `QuickDate`. Boşken Kaydet pasif. Girilen değer aracın elle girilen kilometresinin yerine geçer.

### Araç formu ve katalog

- Üst çubuk: Vazgeç · Yeni araç / Araç · Kaydet (plaka ve marka dolu değilse pasif).
- **Plaka:** Mono, kalın, ince çerçeveli kutu; büyük harf, ASCII klavye, biçim denetimi yok.
- **Araç:** Marka ›, Model › (marka yokken pasif), Yıl (1970…gelecek yıl), Ad (isteğe bağlı; "Marka ve model yerine gösterilir").
- **Kilometre** (yalnızca eklerken): isteğe bağlı; aracın elle girilen kilometresi olur.
- **Katalog:** Aranabilir liste; listede yoksa "“yazılan” kullan" satırı. Veri `archive/pre-mvp-rewrite` etiketindeki `VehicleCatalogue` listesidir (veri olarak taşınır).
- Düzenlerken en altta "Aracı sil".

### Geçmiş

Başlık "Geçmiş" + mono araç satırı; sağ üstte paylaş ("Tüm kayıtlar (CSV)"; ücretsizde Pro ekranı). Arama (başlık, yer, not). Ay başlıkları mono, sağda ay toplamı. Satırlar: solda mono gün, başlık, altında ikincil satır, sağda tutar. İkincil satır: yükümlülükte "dd.MM.yyyy'ye kadar"; diğerlerinde yer · kilometre (hangileri varsa). Kaydırınca sil; dokununca detay.

### Ayarlar

Düz satırlar, mono bölüm başlıkları.

- **Pro satırı:** Maskot + "motlo Pro" + durum ya da "Tüm araçların tek yerde" → Pro ekranı; aboneyse "Aboneliği yönet".
- **Hatırlatmalar:** Saat. Alt not "30, 7, 1 gün önce ve günü." İzin reddedilmişse uyarı ve "Bildirimleri aç".
- **Birimler ve dil:** Mesafe (Otomatik · Kilometre · Mil); Dil (iOS Ayarlar › motlo'yu açar).
- **Diğer:** Satın alımları geri yükle; Destek, Gizlilik, Koşullar (`motlo.app/support`, `/privacy`, `/terms`); altta mono sürüm.

### motlo Pro (sheet)

Kapat (X); maskot, "motlo Pro", "Hatırlatmalar ve kayıtlar her zaman ücretsiz." Özellikler: Sınırsız araç, CSV dışa aktarma. Planlar (StoreKit `displayPrice`): Yıllık (deneme hakkı varsa "1 hafta ücretsiz"; varsayılan seçili), Aylık, Ömür boyu. Düğme: deneme hakkı varsa "Ücretsiz denemeyi başlat", yoksa "Devam et". Düğmenin altında fiyat ve yenileme açıklaması; "Geri yükle", Koşullar, Gizlilik bağlantıları (App Store incelemesi için zorunlu).

### Boş durumlar

- **Araç yok:** Maskot, "İlk aracını ekle", "Muayene, sigorta ve vergi tarihlerini tutar, zamanı gelince hatırlatır.", mavi "Araç ekle".
- **Geçmiş boş:** "Henüz kayıt yok"; "Kayıt ekle" tür seçimini açar.

## 6. Görsel dil: Gösterge

Hassas bir alet gibi: mekanik kilometre sayacı, geçen süreyi gösteren ince çubuklar, eşit genişlikli rakamlar, ince çizgiler. Renk yalnızca eylemde (marka mavisi) ve uyarıda (amber, kırmızı). Maskot yalnızca boş durumlarda, Ayarlar'daki Pro satırında ve Pro ekranında.

### Renk token'ları (asset kataloğunda, açık / koyu)

| Token | Açık | Koyu | Kullanım |
|---|---|---|---|
| `Canvas` | `#FFFFFF` | `#0E1116` | Zemin |
| `Ink` | `#1F2630` | `#E8EAED` | Metin, ikon, çubuk dolgusu |
| `InkSecondary` | `#6B7280` | `#9AA1AC` | İkincil metin, mono etiketler |
| `Hairline` | `#E3E6EA` | `#262B33` | Ayraç çizgileri, çubuk zemini |
| `AccentColor` | `#1E6DE9` | `#4B9DFD` | Eylemler, bağlantılar |
| `StatusSoon` | `#B45309` | `#F59E0B` | Yakında (≤ 30 gün) |
| `StatusOverdue` | `#C62828` | `#F87171` | Gecikmiş |
| `OdometerCell` | `#1F2630` | `#1B2028` | Sayaç hücresi (koyu modda `Hairline` çerçeve) |
| `OdometerDigit` | `#FFFFFF` | `#E8EAED` | Sayaç rakamı |

Dolgular sistem dolgularını (`quaternarySystemFill` vb.) kullanır. Başka renk yok; kayıt türleri tek renkli SF Symbol (`wrench.and.screwdriver`, `hammer`, `creditcard`, `checkmark.seal`, `shield.lefthalf.filled`, `building.columns`).

### Yazı

- SF Pro; kök ekranlarda büyük gezinme başlığı.
- Tüm rakamlar `monospacedDigit`; ekranın tek büyük rakamı (tutar) kalın, 34–40 pt.
- Bölüm etiketleri, tarih sütunu, plaka ve açıklama satırları SF Mono (`.system(.caption/.footnote, design: .monospaced)`).
- Font gömülmez; boyutlar metin stillerinden gelir, Dynamic Type ile büyür.

### Ortak parçalar (`UI/`)

| Parça | Görevi |
|---|---|
| `Odometer` | Kilometre gösterimi (hücreler + birim); giriş varyantı sayı klavyesine bağlı |
| `GaugeBar` | Geçen süre çubuğu (3 pt, yuvarlak uçlu), durum rengini alır |
| `SectionHeader` | Mono etiket, ince çizgi, sağda isteğe bağlı değer |
| `LineRow` | Solda mono tarih ya da ikon, başlık + ikincil satır, sağda değer |
| `FieldRow` | Form satırı: etiket solda, alan sağda, birim sonda |
| `QuickDate` | Bugün · Dün · Tarih seç |
| `PlateField` | Mono, kalın, çerçeveli plaka alanı |
| `RemainingText` | Kalan süre metni, durum rengiyle |
| `Mascot` | İkon çizimi (vektör asset) |

### Kurallar

- Kart, gölge, gradyan ve renkli rozet yok. Ekranlar düz `List`/`ScrollView` + ince çizgiler; formlar da.
- Sheet, alt sayfa ve menüler standart bileşenler; iOS 26'da Liquid Glass'ı kendiliğinden alır. iOS 26 API'si ancak gerçekten gerekirse `if #available` ile tek yerde sarılır.
- Erişilebilirlik: sayaç VoiceOver'da "48.213 kilometre" okunur; çubuklar gizlenir, satır tek öğe olarak okunur ("Trafik sigortası, 12 gün kaldı"). Dokunma alanları en az 44 pt. En büyük Dynamic Type boyutlarında satırlar alt alta kırılır.

## 7. Mimari

Tek uygulama hedefi ve bir test hedefi:

```
motlo/
  App/        MotloApp, RootView (depo, seçili araç, hatırlatma planını uygular),
              AppModel, StorageKey, Links, DemoData (DEBUG)
  Model/      SwiftData modelleri, MotloStore, türler ve saf hesaplar (§9)
  Services/   Notifications, PremiumStore
  UI/         Gösterge token'ları ve ortak parçalar, Formatting, Titles, DistanceUnit
  Features/   Garage, Vehicles, Records, History, Settings, Pro
  Resources/  AppIcon.icon, Assets.xcassets, Localizable.xcstrings,
              InfoPlist.xcstrings, PrivacyInfo.xcprivacy
motloTests/   Swift Testing
```

- **Bağımlılık yönü:** `Model` → yalnızca Foundation ve SwiftData. `UI` ve `Services` → `Model` (`Services` bildirim metni için `UI/Titles`'ı kullanır). `Features` → hepsi. `App` her şeyi birleştirir.
- **`Model/` SwiftUI ve UIKit import etmez**; bir SwiftLint özel kuralı (`model_imports_ui`) bunu hata olarak yakalar.
- **Saf hesaplar model nesnesi değil değer alır.** Hesaplar `DueInput`, `RecordValue` gibi küçük `Sendable` struct'lar üzerinde çalışır; `@Model` sınıflarından bunlara dönüşüm tek bir extension'dadır. Böylece testler SwiftData olmadan çalışır ve hesaplar her bağlamdan çağrılabilir.
- **Eşzamanlılık:** Uygulama ve test hedefi varsayılan olarak `MainActor`. `Model/` içindeki değer tipleri ve hesaplar `nonisolated`.
- **Tarih bağımlılığı:** Tarihe bağlı her hesap `now` ve `calendar` alır (varsayılanı `.now` ve `.current`); testler bunları ve saat dilimini sabitler.
- **Durum:** `@AppStorage` anahtarları `StorageKey`'de: `selectedVehicleID`, `reminderMinutes`, `distanceUnit`, `isPro` (son bilinen Pro durumu).
- **Dosya boyutu:** Bir dosya tek bir türü ya da ekranı taşır; 250 satırı geçen görünüm alt görünümlere bölünür.

## 8. Veri modeli

| Model | Alanlar | İlişkiler |
|---|---|---|
| `Vehicle` | `id: UUID`, `plate`, `nickname?`, `make`, `model?`, `modelYear?`, `currencyCode`, `manualMileage?` (km), `manualMileageDate?`, `createdAt` | `records` (cascade) |
| `VehicleRecord` | `id`, `kindRaw`, `coverageRaw?` (sigorta), `expenseCategoryRaw?` (masraf), `date`, `validUntil?` (yükümlülük), `mileage?` (km), `amountMinor?`, `currencyCode?`, `providerName?`, `notes?`, `createdAt` | `vehicle?` |

- **Enum'lar** ham `String` saklanır, tipli erişim extension'da; bilinmeyen değer en sade karşılığa düşer (`kindRaw` → `.expense`, `coverageRaw` → `.other`, kategori → `.other`):
  - `RecordKind`: maintenance, repair, expense, inspection, insurance, tax
  - `InsuranceCoverage`: liability, comprehensive, other
  - `ExpenseCategory`: parking, tolls, fine, wash, tyres, accessories, other
- **`RecordKind` davranışları:** `isObligation` (inspection, insurance, tax); `needsAmount` (expense); `hasMileage` (maintenance, repair, inspection); `hasProvider` (tax hariç hepsi).
- **`Obligation`:** `.inspection`, `.insurance(InsuranceCoverage)`, `.tax`. Bir kaydın yükümlülüğü türünden (ve sigortada türünden) türetilir.
- **CloudKit kuralları:** Her alanın varsayılanı var ya da alan opsiyonel; ilişki opsiyonel ve `inverse` tanımlı; `unique` yok.
- **Depo:** `MotloStore.container(inMemory:)`: App Group `group.com.motlo.app`, `cloudKitDatabase: .none`. Bellek içi varyant demo veri ve depo testleri için.

## 9. Hesaplar (`Model/`)

Hiçbir sonuç saklanmaz; ekranlar ve bildirimler aynı hesaplardan okur.

| Hesap | Sözleşme |
|---|---|
| `DueCalculator.items(records:now:calendar:) -> [DueItem]` | Her `Obligation` için en geç `validUntil`. `DueItem`: `obligation`, kaynak kayıt `id`, `startDate`, `date`, `daysLeft`, `status`, `elapsed` (0…1), `remaining`. En yakın tarih önce; aynı günde sabit sıra (muayene, trafik, kasko, diğer sigorta, vergi). |
| `Remaining` | `.overdue(days)`, `.today`, `.tomorrow`, `.days(n)`, `.months(n)`; §4'teki eşikler. Metne dönüştürme `UI/`'da. |
| `DueStatus` | `.overdue`, `.soon`, `.upcoming`. |
| `RenewalSuggestion.end(for:start:history:calendar:) -> (end: Date, isRepeated: Bool)` | Önceki kaydın süresi (yıl/ay/gün bileşenleri) ya da 1 yıl. |
| `RenewalSuggestion.draft(for:history:now:calendar:)` | Yenileme için başlangıç ve bitiş (§4). |
| `Mileage.latest(manual:records:) -> MileageReading?` | §4'teki kural; kaynak bilgisiyle (elle / kayıt). |
| `ReminderPlan.make(vehicles: [VehicleDueInput], at:now:calendar:limit:) -> [PlannedReminder]` | Araç başına ad ve kayıt değerleri alır; §4'teki kurallar. `PlannedReminder`: kararlı `id` (araç + tarih + gün farkı), `vehicleID`, `vehicleName`, `obligations`, `daysBefore`, `fireDate`; `Hashable`. Metin içermez. |
| `MoneyMath` | Küçük birim ↔ `Decimal` dönüşümü (para biriminin kesir hanesiyle); ay toplamı (yalnızca aracın para birimi). |
| `DistanceUnit` | km ↔ mil dönüşümü ve yuvarlama; `automatic` çözümü `Locale.measurementSystem`'e göre. |
| `CSVExport.make(rows:) -> String` | RFC 4180, UTF-8 BOM ile yazılır. Sütunlar: tarih (ISO 8601 gün), tür, başlık, bitiş, kilometre (seçili birim), tutar (ondalık, nokta), para birimi, yer, not. Başlık satırı ve adlar çağıran tarafça yerelleştirilmiş gelir; bu fonksiyon yalnızca biçimler ve kaçışları uygular. |

## 10. Servisler

### Bildirimler (`Services/Notifications`)

- `apply(_ plan: [PlannedReminder])`: motlo'nun bekleyen bildirimlerini plana göre yeniler; plan değişmediyse dokunmaz.
- Başlık ve metin `UI/Titles` ile burada yerelleştirilir: başlık yükümlülük adlarının listesi ("Trafik sigortası, Vergi"), metin "7 gün kaldı · Golf" / "Yarın · Golf" / "Bugün · Golf".
- İzin §4'e göre istenir; durumu Garaj'a ve Ayarlar'a okunur.
- `RootView` planı araçlar, kayıtlar ya da saat değiştiğinde `.task(id: plan)` ile yeniden uygular.
- Delegate: uygulama açıkken de gösterir; dokununca aracı seçer ve Garaj köküne döner.

### Pro (`Services/PremiumStore`, `@Observable`)

- Ürünleri yükler; `Transaction.updates` ile yenilemeleri, Ask to Buy'ı ve diğer cihazdaki alımları dinler; `currentEntitlements` ile sahipliği denetler.
- `isPro`'yu `UserDefaults`'ta saklar; ilk karede doğru kapı gösterilir. `activePlan` ve deneme hakkını tutar.
- Satın alma ve geri yükleme sonucu: tamam, beklemede, iptal, başarısız, ürün yok.
- Pro kararı saf bir fonksiyonla verilir: `ProGate.canAddVehicle(isPro:vehicleCount:)`, `ProGate.canExport(isPro:)`; testlidir.
- Debug build `-motloPro` ile Pro açık başlar. Gerçek satın alma denemesi Xcode'da ⌘R ile (scheme `Config/motlo.storekit` kullanır).

### Dışa aktarma (`Features/History`)

CSV dosyası (`motlo-<plaka>-<tarih>.csv`) geçici dizine yazılır ve paylaşım sayfasıyla gönderilir. Pro değilse Pro ekranı açılır.

## 11. Hata durumları

| Durum | Davranış |
|---|---|
| Depo açılamaz | Çökmez; "Veriler açılamadı" ekranı ve Destek bağlantısı. |
| Kaydetme hatası | "Kaydedilemedi" uyarısı; form açık kalır. |
| Bildirim izni reddedildi | Garaj'da tek satır uyarı; Ayarlar'da "Bildirimleri aç". |
| Ürünler yüklenemedi | Pro ekranında "Fiyatlar yüklenemedi" ve "Tekrar dene". |
| Satın alma beklemede / başarısız | "Onay bekleniyor" / "Satın alma tamamlanamadı". İptalde hiçbir şey gösterilmez. |
| Geri yüklenecek alım yok | "Bu Apple hesabı motlo Pro almamış." |
| Dışa aktarma hatası | "Dışa aktarılamadı" uyarısı. |
| Pro düştü, birden çok araç var | Hepsi kullanılabilir; yeni araç ve dışa aktarma Pro ekranını açar. |

## 12. Test stratejisi

`motloTests` (Swift Testing, `@testable import motlo`, sabit `now`/`calendar`/saat dilimi). Saf hesaplar değer tipleriyle, depo testleri bellek içi `ModelContainer` ile. Kural değişikliği = test.

- **Vadeler:** En geç bitiş kazanır; geç girilen eski kayıt tarihi geri çekmez; trafik ve kasko ayrı; yükümlülük olmayan türler ve `validUntil`'ı olmayan kayıtlar dahil edilmez; 30 gün eşiği; gün sayımı yerel gece yarısına göre (İstanbul ve New York, yaz saati geçişi); `Remaining` eşikleri; `elapsed` kırpma; aynı gün sıralaması.
- **Bitiş önerisi:** Önceki süre tekrarlanır (12 ay, 24 ay, 6 ay); 29 Şubat'ta kayma olmaz; ilk seferde 1 yıl; yenileme taslağında sigorta eski bitişten, diğerleri bugünden başlar.
- **Hatırlatma planı:** 30/7/1/0 gün ve saat ayarı; aynı araç + gün birleşir; farklı araçlar ayrı kalır; geçmiş anlar atlanır; 64 sınırı en yakınları alır; `id` kararlı.
- **Kilometre:** Elle ve kayıt kaynaklarından tarihi en yeni kazanır; aynı günde büyük olan; hiç yoksa `nil`.
- **Para:** Kesir haneleri (TRY, JPY); ay toplamında başka para birimi dışarıda.
- **Birimler:** km ↔ mil dönüşümü ve yuvarlama; otomatik çözüm.
- **CSV:** Sütun sırası; virgül, tırnak ve satır sonu kaçışı; BOM.
- **Pro kapıları:** Ücretsizde ikinci araç kapalı; Pro'da açık; Pro düşünce mevcut araçlar etkilenmez.
- **Depo:** Araç silinince kayıtları silinir; bilinmeyen ham değerler sade karşılığa düşer.

Arayüz testi yok. Ekranlar her aşamada simülatörde (iPhone 18 Pro, iOS 27, `1CF425A8-239C-4001-BF72-D69694FDA3FE`) `-motloDemo` ile Türkçe ve İngilizce, açık ve koyu ekran görüntüleriyle maketlerle karşılaştırılır.

```bash
xcodebuild test -project motlo.xcodeproj -scheme motlo -destination 'id=1CF425A8-239C-4001-BF72-D69694FDA3FE' -only-testing:motloTests
```

## 13. Repo hazırlığı

1. **Yapıldı:** Yarım yeniden yapılanma `archive/pre-mvp-rewrite` etiketinde; tam özellikli eski uygulama `08a5f3b`'de. Tüm Swift kodu silindi.
2. **Kalanlar:** `motlo/Resources/` (ikon, asset'ler, String Catalog'lar, gizlilik manifesti), `Config/`, `motlo.xcodeproj`, `design/`, `docs/`.
3. **Proje:** `motloTests` hedefi eklenir; scheme'e test eylemi eklenir. `.swiftlint.yml` `motloTests`'i kapsar ve `model_imports_ui` kuralını taşır.
4. **StoreKit:** `Config/motlo.storekit` $14.99 / $2.99 / $39.99 ve yıllıkta 1 haftalık deneme.
5. **Taşınan veri:** `VehicleCatalogue` (marka/model listesi) arşivden veri olarak alınır.
6. **Asset'ler:** Renk token'ları (§6) eklenir; `AccentColor` güncellenir. Maskot, ikonun `car.svg` ve `face.svg` katmanlarıyla mavi zemin birleştirilerek tek vektör asset (`Mascot`) olur.
7. **String Catalog:** Çeviriler korunur; aynı İngilizce metni kullanan yeni kod Türkçe karşılığını kendiliğinden bulur. Kullanılmayan anahtarlar son aşamada temizlenir.

## 14. Aşamalar

Her aşama derlenen ve çalışan bir uygulama, yeşil testler ve temiz `swiftlint` ile biter; sonunda commit. Uygulama planları aşama aşama yazılır: ilk plan Aşama 1 ve 2'yi kapsar, sonrakiler bir önceki aşama bittiğinde o anki koda göre yazılır.

| # | Aşama | İçerik | Bitti sayılır |
|---|---|---|---|
| 1 | İskelet | Repo hazırlığı (§13), boş Garaj kökü, `motloTests` + örnek test, lint kuralı, renk token'ları | Build, test ve lint temiz; simülatörde boş ekran açılıyor |
| 2 | Model ve hesaplar | Modeller, depo, §9'daki hesaplar; önce test | §12'nin model testleri yeşil |
| 3 | Garaj ve formlar | `UI/` parçaları; ilk açılış; araç formu ve katalog; araç menüsü; Garaj; tür seçimi; kayıt formu ve detayı; kilometre girişi; demo veri | Demo veriyle akışlar maketlerle eşleşiyor (tr/en, açık/koyu) |
| 4 | Hatırlatmalar | Bildirim servisi, plan uygulama, Ayarlar'da saat, izin uyarısı, bildirimden araca geçiş | Simülatörde yakın tarihli kayıtla bildirim düşüyor ve doğru aracı açıyor |
| 5 | Geçmiş ve CSV | Geçmiş ekranı, arama, silme, CSV | Demo veriyle maketle eşleşiyor; CSV Numbers'da doğru açılıyor |
| 6 | Pro | `PremiumStore`, Pro ekranı, araç sınırı, dışa aktarma kapısı, Ayarlar'daki Pro satırı | StoreKit testiyle satın alma, deneme, geri yükleme ve kapılar çalışıyor |
| 7 | Son rötuşlar | Ayarlar'ın kalanı, Türkçe çeviri turu ve eski anahtar temizliği, Dynamic Type, VoiceOver, gizlilik manifesti, CLAUDE.md, cihazda deneme | §1'in başarı ölçütleri |

## 15. CLAUDE.md'de değişecekler (Aşama 7)

- **Mimari:** `MotloKit` yerine tek hedef + `motloTests`; klasörler ve bağımlılık yönü (§7); `Shared/` kalkar.
- **Kapsam:** Belgeler, masraf analizi ve yakıt sonraki sürümde; Pro = sınırsız araç + CSV.
- **Hatırlatmalar:** "30, 7 ve 1 gün önce ve bitiş günü, varsayılan 09:00".
- **Süre önerisi:** "İlkinde her tür için 1 yıl"; "muayenede 24" notu kalkar.
- **Pro:** Fiyatlar ve Pro düşünce davranış.
- **Tasarım dili:** Gösterge; token'lar ve kurallar (§6); maketlerin yeri.
- **Kurallar:** "`MotloKit` dışına açılan her şey `public`" kalkar; "`Model/` SwiftUI/UIKit import etmez" eklenir.
- **Komutlar:** `swift test` yerine `xcodebuild test … -only-testing:motloTests`.
