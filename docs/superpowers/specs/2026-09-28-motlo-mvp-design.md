# motlo MVP — tasarım

- **Tarih:** 2026-09-28
- **Dal:** `mvp`
- **Durum:** Tasarım görüşmesinde onaylandı; uygulama planı bekleniyor
- **Yerini aldığı:** `2026-09-26-motlo-mvp-design.md` (sıfırdan tam yeniden yazım). Görsel dil ve kuralların çoğu oradan gelir.
- **Görsel referans:** `design/mvp/tracking.html` (takip edilenler, ekleme, yenileme; bu spec'in yeni ekranları) ve `design/mvp/screens.html` (Gösterge dili; bu kapsama indirgenmiş olarak)

## 1. Amaç ve yaklaşım

motlo App Store'a **Pro ile birlikte**, dar bir kapsamla çıkar. İlk sürümün işi: araç sahibinin muayene, sigorta, vergi ve kendi eklediği süreli yükümlülükleri kaçırmamasını sağlamak ve bunun için para ödemeye değer bir ürün olduğunu göstermek.

**Sıfırdan yazılmaz.** Başlangıç noktası `08a5f3b`'deki çalışan tam özellikli uygulamadır (build ve 28 test yeşil). Yol:

1. **Kırp:** MVP dışındaki özellikler silinir.
2. **Düzelt:** Yükümlülükler "takip edilenler" modeline (§4) geçer; kurallar bu spec'e (§5) uydurulur. Her kural değişikliği önce testle.
3. **Gösterge'ye geçir:** Ekranlar tek tek yeni görsel dile ve tek yığınlı gezinmeye (§6, §7) geçer.

Her adım çalışan bir uygulama, yeşil testler, temiz `swiftlint` ve bir commit ile biter.

### Başarı ölçütleri

- §3'teki özelliklerin hepsi Gösterge diliyle çalışıyor; Türkçe ve İngilizce, açık ve koyu mod.
- §10'daki hesapların hepsi `MotloKit/Tests` altında Swift Testing ile kapsanmış ve yeşil.
- `swiftlint` temiz; Swift 6 tam eşzamanlılık denetimi uyarısız.
- StoreKit test dosyasıyla satın alma, deneme, geri yükleme ve Pro kapıları çalışıyor.
- Geliştiricinin iPhone'unda çalışıyor; App Store incelemesine gönderilebilir (`com.motlo.app`, build 1).

## 2. Değişmeyen ilkeler

- **Global, hiçbir ülkeyi tanımadan.** Ülke seçimi, ülke takvimi, plaka formatı ya da süre tablosu yok. Mesafe birimi Ayarlar'da (varsayılanı cihazın ölçü sistemi), para birimi araçta (varsayılanı `Locale.current.currency`), adlandırma String Catalog'da. Ülkeye özgü yükümlülükler (vinyet, park izni…) kullanıcının adlandırdığı kalemlerle girilir.
- Kavramlar İngilizce (`ObligationCategory.tax`, `ObligationTemplate.comprehensiveInsurance`); yerel adlar ("Vergi", "Kasko") yalnızca çeviride.
- Marka adı her yerde küçük harfle: **motlo**. Marka mavisi `#4B9DFD → #1E6DE9`; ikon gülen beyaz araba.
- Üçüncü taraf SDK yok; App Store gizlilik etiketi "Data Not Collected".
- Yalnızca iPhone, iOS 17.0+, dikey. Swift 6 dil modu.
- Metinler String Catalog'da, kaynak dil İngilizce; arayüzde doğal dille (`Text("Garage")`). Dil seçimi iOS Ayarlar › motlo › Dil'den.
- SwiftData modelleri CloudKit'e uygun; senkronizasyon kapalı, açılınca yalnızca `MotloStore`'daki `cloudKitDatabase` değişir.
- Şema ilk App Store sürümüne kadar serbestçe değişir, migration yazılmaz; yayından sonra `MotloSchemaV1` olarak sabitlenir.

## 3. Kapsam

### İlk sürümde

1. **Araçlar.** Plaka (zorunlu, yazıldığı gibi saklanır), marka (zorunlu; aranabilir katalog ya da elle), model (katalog ya da elle), model yılı, ad (isteğe bağlı), kilometre (yalnızca eklerken, isteğe bağlı). Ücretsiz planda 1 araç.
2. **Takip edilenler.** Aracın adlandırılmış süreli yükümlülükleri (§4): hazır şablonlar (Muayene, Trafik sigortası, Kasko, Vergi) ve kullanıcının "Diğer…" ile eklediği kalemler. Araç eklenince kurulum adımı.
3. **Yenileme.** Bir kalemin her dönemi bir kayıttır; form bir önceki dönemden öneriyle gelir.
4. **Hatırlatmalar.** Takip edilen her kalem için yerel bildirim (§5).
5. **Servis defteri.** Bakım, tamir ve masraf (kategorili) kayıtları: tarih, kilometre, tutar, yer, not.
6. **Kilometre.** Garaj'da son kilometre; elle girilir, kayıtlardaki kilometreler de okuma sayılır. Mevcut kilometre giriş sayfası ve geçmişi kalır.
7. **Geçmiş.** Aracın bütün kayıtları, aylara göre gruplu, aranabilir; ay toplamları.
8. **motlo Pro.** Sınırsız araç ve CSV dışa aktarma.
9. **Ayarlar.** Hatırlatma saati, mesafe birimi, dil, Pro, satın alımları geri yükleme, destek/gizlilik/koşullar.
10. **Demo veri (yalnızca DEBUG).** `-motloDemo` argümanı bellek içi depoyu örnek araçlarla doldurur.

### Sonraki sürümlere kalan

Belgeler, Masraflar ekranı (dönem, grafik, kategori kırılımı), yakıt kayıtları ve yakıt türü, servis geçmişi PDF'i, kilometreye bağlı hatırlatmalar ("her 10.000 km'de bakım"), iCloud senkronizasyonu, widget, iPad/Mac/Watch, aracın para birimini değiştirme, arayüz (XCUITest) testleri.

## 4. Takip edilenler

Yükümlülük sabit bir tür değil, **aracın kendi kalemidir**. "Vergi"nin hangi vergi olduğunu ya da ikinci bir sigortanın adını kullanıcı söyler.

- **Kalem (`Obligation`):** bir kategori, bir ad ve o kalemin yenileme kayıtları.
- **Kategori (`ObligationCategory`):** `inspection`, `insurance`, `tax`, `other`. Yalnızca ikonu, alan etiketlerini ve yenileme taslağının başlangıcını belirler.
- **Şablon (`ObligationTemplate`):** `inspection` (Muayene), `liabilityInsurance` (Trafik sigortası), `comprehensiveInsurance` (Kasko), `vehicleTax` (Vergi). Her şablonun bir kategorisi var. Adları çeviriden gelir; hiçbiri ülkeye özel değil.
- **Ad:** `customName ?? şablonun adı`. Şablonlu bir kalem yeniden adlandırılırsa (ör. "Vergi" → "MTV") `customName` yazılır; boşaltılırsa şablonun adına döner. "Diğer…" kalemlerinde ad zorunlu.
- **Bitiş:** Kalemin kayıtlarındaki en geç `validUntil` ile kurulumda girilen `setupDueDate`'in geç olanı; geçmişi için sonradan girilen eski bir dönem kurulum tarihini ezmez. Kurulum tarihine ulaşan ilk yenileme o tarihi siler. İkisi de yoksa kalem "tarih bekliyor" durumundadır (Garaj'da soluk "Tarih ekle" satırı, hatırlatma yok).
- **Takibi bırakma:** `isTracked = false`. Kalem Garaj'dan, + sayfasından ve hatırlatmalardan çıkar; kayıtları Geçmiş'te kalır. Aynı şablon yeniden eklenirse bırakılmış kalem geçmişiyle geri gelir. Kalem silinmez (yalnızca araçla birlikte).

### Akışlar

| Akış | Davranış |
|---|---|
| Kurulum | Araç formunun "Kaydet"inden sonra aynı sheet'te "Neleri takip edelim?". Dört şablon anahtarla; Muayene ve Trafik sigortası açık, Kasko ve Vergi kapalı gelir. Açılan kalem yalnızca bitiş tarihini sorar ("Geçerlilik", "Poliçe bitişi", "Sonraki ödeme"). "Başka ekle" → "Diğer…" formu. "Bitti": tarihi seçilmiş açık kalemler `setupDueDate` ile eklenir; tarihsiz açık kalemler eklenmez. "Şimdilik geç": hiçbiri eklenmez. |
| Yeni takip | + sayfası › "Yeni takip ekle". Şablonlar (takipte olanlar soluk ve seçilemez) ve "Diğer…": ad, kategori (Muayene · Sigorta · Vergi · Diğer, segmentli, varsayılanı Diğer) ve bitiş. |
| Yenile | + sayfasındaki kalem satırı ya da kalem detayındaki "Yenile" → yenileme formu, taslakla (§5). Kaydedilince yeni bir `renewal` kaydı oluşur. |
| Düzenle | Kalem detayı › "Düzenle": ad, kategori (yalnızca "Diğer…" kalemlerinde), kaydı yoksa bitiş, "Takibi bırak" (onay ister). |

## 5. Kurallar

| Konu | Kural |
|---|---|
| Kalemin tarihi | §4 "Bitiş". Sonradan girilen eski bir kayıt tarihi geri çekmez. |
| Dönemin başlangıcı | Bitişi veren kaydın `date`'i; bitiş `setupDueDate`'ten geliyorsa bitiş − 1 yıl (yalnızca çubuk için). |
| Bitiş önerisi | Yeni yenilemede bitiş, kalemin bir önceki kaydının süresi kadar sonrası önerilir. Süre takvim bileşenleri (yıl, ay, gün) olarak tekrarlanır; artık yılda kayma olmaz. Önceki kayıt yoksa **1 yıl**. |
| Yenileme taslağı | Sigorta kategorisinde başlangıç eski bitiştir; diğerlerinde bugündür. Bitiş = başlangıç + önerilen süre. Yer (şirket, istasyon) bir önceki kayıttan kopyalanır; tutar boş gelir. |
| Durum | Gecikmiş: kalan gün < 0. Yakında: 0–30 gün. İleride: 30 günden fazla. Gün sayımı yerel takvimde gece yarısından gece yarısına. Gün olarak girilen tarihler (başlangıç, bitiş, kurulum tarihi) günün öğlesi olarak saklanır; telefon başka saat dilimine geçince aynı gün okunur. |
| Kalan süre metni | Gecikmiş: "N gün geçti". 0: "Bugün". 1: "Yarın". 2–30: "N gün". 31 ve üstü: "N ay" (tam takvim ayı, en az 1). |
| Geçen süre çubuğu | (bugün − dönem başlangıcı) / (bitiş − dönem başlangıcı), 0…1 arasında kırpılır. Yakında amber, gecikmiş kırmızı ve dolu, ileride mürekkep rengi. |
| Kaydın adı | Yenilemede kalemin adı; masrafta kategorinin adı (Otopark, Lastik…); bakım ve tamirde türün adı. Her listede, bildirimde ve CSV'de aynı. |
| Alan etiketleri | Kategoriye göre. Muayene: "Ücret", "Muayene tarihi", "Geçerlilik", "İstasyon". Sigorta: "Prim", "Başlangıç", "Poliçe bitişi", "Sigorta şirketi". Vergi: "Tutar", "Ödeme tarihi", "Sonraki ödeme", yer yok. Diğer: "Tutar", "Tarih", "Bitiş", "Yer". Muayenede kilometre de sorulur (isteğe bağlı). |
| Tarih sınırları | Yenilemenin tarihi bugünden ileri olamaz; sigortada başlangıç ileride olabilir. Bitiş başlangıçtan sonra olmalı, yoksa Kaydet pasif. Servis kayıtlarının tarihi bugünden ileri olamaz. |
| Hatırlatmalar | Takip edilen ve tarihi olan her kalem için bitişten **30, 7 ve 1 gün önce ve bitiş günü**, Ayarlar'daki saatte (varsayılan 09:00). Aynı araç ve aynı güne düşenler tek bildirimde birleşir. Anı geçmiş olanlar atlanır. En yakın **64** bildirim planlanır. Hatırlatmalar hiçbir zaman Pro'ya bağlanmaz. |
| Bildirim izni | İlk kalem eklendiğinde (kurulum ya da yeni takip) istenir, uygulama açılışında değil. |
| Kilometre | Her zaman kilometre saklanır; kayıttaki kilometre de bir okumadır (`OdometerReading`). Son kilometre en yeni okuma. Gösterim ve giriş Ayarlar'daki birime göre (Otomatik = cihazın ölçü sistemi). |
| Tutarlar | Para biriminin en küçük biriminde `Int` + `currencyCode`. Kayıt, aracın para birimini alır. Toplamlar yalnızca aracın para birimindeki kayıtları toplar. |
| Pro | `com.motlo.app.pro.yearly` ($14.99, 1 hafta ücretsiz deneme), `.monthly` ($2.99), `.lifetime` ($39.99). Hangisi alınmışsa Pro. Açtıkları: ikinci ve sonraki araçlar, CSV dışa aktarma. Pro sona ererse mevcut araçlar tam kullanılabilir kalır; yalnızca yeni araç ekleme ve dışa aktarma kapanır. Fiyatlar ABD mağazasının taban fiyatı; `Config/motlo.storekit` aynı dolar fiyatlarını taşır. |
| Seçili araç | Uygulama genelinde tek değer. Kayıtlı değer yoksa ya da araç silindiyse ilk eklenen araç. Bildirime dokunmak o aracı seçer ve Garaj'a döner. |
| Silme | Araç silinince kalemleri, kayıtları ve okumaları silinir (onay ister, neyin gideceğini söyler). Kayıt silinince bağlı okuması da silinir; kalem kalır. |

## 6. Gezinme ve ekranlar

Sekme çubuğu yok. Tek bir `NavigationStack`; kökte seçili aracın Garaj sayfası. Yeni ekranların maketi `design/mvp/tracking.html`; diğerlerinin görsel dili `design/mvp/screens.html`.

| Ekran | Nasıl açılır | Oradan |
|---|---|---|
| Garaj | Kök | Kalem detayı, kayıt detayı, kilometre geçmişi, Geçmiş, Ayarlar (push); + sayfası, formlar, araç formu, Pro (sheet) |
| Kalem detayı | Garaj'da kalem satırı | Yenile, Düzenle (sheet); geçmiş dönem → kayıt detayı |
| Geçmiş | Garaj › "Tüm geçmiş" | Kayıt detayı; paylaş (CSV, Pro) |
| Ayarlar | Garaj sağ üst dişli | Pro, abonelik yönetimi |

Tarihler mono yazılır; kısa gün `03.09`, tam tarih `03.09.2026` (yerel biçim).

### Garaj

1. **Başlık:** Aracın adı (ad varsa ad, yoksa marka ve model; ikisi de yoksa plaka) + chevron → araç menüsü. Altında mono `plaka · yıl`. Sağ üstte dişli ve mavi **+**.
2. **Araç menüsü:** Birden çok araç varsa listelenir, seçili olan işaretli. Her durumda "Araç ekle" ve "Aracı düzenle". Ücretsiz planda ve bir araç varken "Araç ekle" Pro ekranını açar.
3. **Kilometre sayacı:** Son kilometre, en az 6 haneli mekanik sayaç hücrelerinde; altında "3 Eylül'de girildi" ya da "Kilometre gir". Dokununca kilometre geçmişi.
4. **Sıradaki:** Takip edilen her kalem bir satır: ad, sağda kalan süre, altında geçen süre çubuğu; en yakın üstte. Tarihi olmayan kalem soluk "Tarih ekle". Hiç kalem yoksa tek satır "Neleri takip edelim?" → kurulum. Bildirim izni reddedilmişse bölümün altında "Bildirimler kapalı · Aç".
5. **Son kayıtlar:** En yeni 3 kayıt; solda mono gün, başlık, sağda tutar. Altında "Tüm geçmiş".

### + sayfası (alt sayfa, orta ve büyük yükseklik)

- **Yenile:** Takip edilen kalemler adıyla, kalan süresiyle (yakında olan amber), en yakın üstte. Dokununca yenileme formu.
- **Kaydet:** Bakım, Tamir, Masraf, Kilometre (sağda son değer).
- **Yeni takip ekle** (en altta, mavi).
- Tek renkli ikonlar; renk yalnızca yaklaşan sürede.

### Kurulum, yeni takip, kalem detayı, yenileme formu

`design/mvp/tracking.html` ekran 1, 4, 5 ve 6; davranışları §4 ve §5.

### Servis kaydı formu (sheet)

Üst çubuk: Vazgeç · tür adı · Kaydet. Düz, ince çizgili satırlar.

- **Tutar:** Büyük, ortada, para birimi sembolüyle. Masrafta zorunlu ve klavye onunla açılır; bakım ve tamirde isteğe bağlı.
- **Tarih:** `QuickDate` (Bugün · Dün · Tarih seç).
- **Masrafta kategori:** Otopark, Köprü/otoyol, Ceza, Yıkama, Lastik, Aksesuar, Temizlik, Diğer.
- **Kilometre** (bakım, tamir): isteğe bağlı, mono.
- **Yer:** Servis / Yer. **Not.**
- Düzenlerken en altta "Kaydı sil" (onay ister).

### Kayıt detayı

Formun salt okunur hali; yenilemede kalemin adı, dönem, çubuk ve kalan süre. Sağ üstte "Düzenle".

### Kilometre girişi ve geçmişi

Mevcut kompakt giriş sayfası ve geçmiş ekranı kalır; Gösterge adımında sayaç hücreleriyle yeniden çizilir.

### Araç formu ve katalog

- Üst çubuk: Vazgeç · Yeni araç / Araç · Kaydet (plaka ve marka dolu değilse pasif). Yeni araçta "Kaydet" kurulum adımına geçer.
- **Plaka:** Mono, kalın, ince çerçeveli; büyük harf, ASCII klavye, biçim denetimi yok.
- **Araç:** Marka ›, Model › (marka yokken pasif), Yıl, Ad (isteğe bağlı).
- **Kilometre** (yalnızca eklerken): ilk okuma olur.
- **Katalog:** Aranabilir liste; listede yoksa "“yazılan” kullan".
- Düzenlerken en altta "Aracı sil".

### Geçmiş

Başlık + mono araç satırı; sağ üstte paylaş ("Tüm kayıtlar (CSV)"; ücretsizde Pro ekranı). Arama (başlık, yer, not). Ay başlıkları mono, sağda ay toplamı. Satır: solda mono gün, başlık, ikincil satır (yenilemede "dd.MM.yyyy'ye kadar", diğerlerinde yer · kilometre), sağda tutar. Kaydırınca sil; dokununca detay.

### Ayarlar

Düz satırlar, mono bölüm başlıkları. Pro satırı (maskot, durum; aboneyse "Aboneliği yönet"); Hatırlatmalar (saat, "30, 7, 1 gün önce ve günü.", izin reddedildiyse "Bildirimleri aç"); Birimler ve dil (Mesafe: Otomatik · Kilometre · Mil; Dil → iOS Ayarlar); Diğer (Satın alımları geri yükle; Destek, Gizlilik, Koşullar; mono sürüm).

### motlo Pro (sheet)

Kapat; maskot, "motlo Pro", "Hatırlatmalar ve kayıtlar her zaman ücretsiz." Özellikler: Sınırsız araç, CSV dışa aktarma. Planlar (StoreKit `displayPrice`): Yıllık (deneme hakkı varsa "1 hafta ücretsiz"; varsayılan), Aylık, Ömür boyu. Düğme: "Ücretsiz denemeyi başlat" ya da "Devam et". Altında fiyat ve yenileme açıklaması, "Geri yükle", Koşullar, Gizlilik.

### Boş durumlar

- **Araç yok:** Maskot, "İlk aracını ekle", "Muayene, sigorta ve vergi tarihlerini tutar, zamanı gelince hatırlatır.", mavi "Araç ekle".
- **Geçmiş boş:** "Henüz kayıt yok"; "Kayıt ekle" + sayfasını açar.

## 7. Görsel dil: Gösterge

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

Dolgular sistem dolgularını kullanır. Başka renk yok. İkonlar tek renkli SF Symbol: muayene `checkmark.seal`, sigorta `shield.lefthalf.filled`, vergi `building.columns`, diğer `ellipsis.circle`, bakım `wrench.and.screwdriver`, tamir `hammer`, masraf `creditcard`, kilometre `gauge.with.dots.needle.33percent`.

### Yazı

- SF Pro; kök ekranlarda büyük gezinme başlığı.
- Tüm rakamlar `monospacedDigit`; ekranın tek büyük rakamı (tutar, kalan süre) kalın, 34–40 pt.
- Bölüm etiketleri, tarih sütunu, plaka ve açıklama satırları SF Mono.
- Font gömülmez; boyutlar metin stillerinden gelir, Dynamic Type ile büyür.

### Ortak parçalar

`Odometer` (hücreler + birim; giriş varyantı), `GaugeBar` (3 pt çubuk, durum rengi), `SectionHeader` (mono etiket + ince çizgi + sağda değer), `LineRow` (mono tarih ya da ikon, başlık + ikincil satır, sağda değer), `FieldRow` (form satırı), `QuickDate`, `PlateField`, `RemainingText`, `Mascot`.

### Kurallar

- Kart, gölge, gradyan ve renkli rozet yok. Ekranlar düz `List`/`ScrollView` + ince çizgiler; formlar da.
- Sheet, alt sayfa ve menüler standart bileşenler; iOS 26'da Liquid Glass'ı kendiliğinden alır. iOS 26 API'si ancak gerçekten gerekirse `if #available` ile tek yerde sarılır.
- Erişilebilirlik: sayaç VoiceOver'da "48.213 kilometre" okunur; çubuklar gizlenir, satır tek öğe olarak okunur ("Kasko, 12 gün kaldı"). Dokunma alanları en az 44 pt. En büyük Dynamic Type boyutlarında satırlar alt alta kırılır.

## 8. Mimari

Mevcut yapı korunur:

```
motlo/            Uygulama hedefi: giriş noktası, ekranlar, Notifications, PremiumStore
Shared/           Biçimlendirme, adlar (Titles), renkler, String Catalog
Config/           Entitlement'lar, StoreKit test dosyası
MotloKit/         Yerel Swift paketi, Mac'te `swift test`
  MotloDomain     Saf Swift: kavramlar, vade, yenileme önerisi, hatırlatma planı, CSV biçimi, Pro kapıları
  MotloData       SwiftData modelleri, MotloStore, modelden snapshot'a dönüşüm
```

- **Saf hesaplar değer alır.** `MotloDomain` SwiftData'yı bilmez; `ObligationSnapshot`, `RecordSnapshot` gibi `Sendable` struct'larla çalışır. Dönüşüm `MotloData`'da, her model için tek yerde.
- **Tarih bağımlılığı:** Tarihe bağlı her hesap `now` ve `calendar` alır; testler bunları ve saat dilimini sabitler.
- **Eşzamanlılık:** `MotloDomain` nonisolated ve `Sendable`; `MotloData` ve uygulama hedefi varsayılan olarak `MainActor`.
- **Dosya boyutu:** Bir dosya tek bir türü ya da ekranı taşır; 250 satırı geçen görünüm alt görünümlere bölünür (bugün `GarageView` 390, `RecordEditor` 378 satır).
- İki modüllü yapı ve snapshot eşlemesi, MVP bittikten sonra ayrıca sadeleştirilebilir; bu spec'in işi değil.

## 9. Veri modeli

| Model | Alanlar | İlişkiler |
|---|---|---|
| `Vehicle` | `id`, `plate`, `nickname?`, `make`, `model?`, `modelYear?`, `currencyCode`, `createdAt` | `obligations`, `records`, `odometerReadings` (hepsi cascade) |
| `Obligation` (yeni; `VehicleReminder`'ın yerine) | `id`, `categoryRaw`, `templateRaw?`, `customName?`, `setupDueDate?`, `isTracked` (varsayılan `true`), `createdAt` | `vehicle?`, `records` (nullify) |
| `VehicleRecord` | `id`, `kindRaw`, `expenseCategoryRaw?`, `date`, `validUntil?` (yenilemede), `amountMinor?`, `currencyCode?`, `providerName?`, `notes?` | `vehicle?`, `obligation?` (yenilemede), `odometerReading?` |
| `OdometerReading` | `id`, `date`, `value` (km) | `vehicle?`, `record?` |

- **Kalkanlar:** `VehicleReminder`, `VehicleDocument`, `Vehicle.fuelRaw`, `VehicleRecord.coverageRaw`, `quantityMilli`, `isFullTank`, `documents`.
- **Enum'lar** ham `String` saklanır, tipli erişim extension'da; bilinmeyen değer en sade karşılığa düşer:
  - `RecordKind`: maintenance, repair, expense, renewal (bilinmeyen → expense)
  - `ObligationCategory`: inspection, insurance, tax, other (bilinmeyen → other)
  - `ObligationTemplate`: inspection, liabilityInsurance, comprehensiveInsurance, vehicleTax (bilinmeyen → nil, yani şablonsuz)
  - `ExpenseCategory`: parking, tolls, fine, wash, tyres, accessories, cleaning, other
- **Tutarlılık:** `renewal` kaydının `obligation`'ı ve `validUntil`'ı vardır; diğer türlerde ikisi de `nil`. Kaydetme bu kuralı zorlar.
- **CloudKit kuralları:** Her alanın varsayılanı var ya da alan opsiyonel; ilişkiler opsiyonel ve `inverse` tanımlı; `unique` yok.
- **Depo:** `MotloStore.container(inMemory:)`: App Group `group.com.motlo.app`, `cloudKitDatabase: .none`.

## 10. Hesaplar (`MotloDomain`)

Hiçbir sonuç saklanmaz; ekranlar ve bildirimler aynı hesaplardan okur.

| Hesap | Sözleşme |
|---|---|
| `DueCalculator.items(for: [ObligationSnapshot], now:calendar:) -> [DueItem]` | Takip edilen ve tarihi olan her kalem için bir `DueItem`: `obligationID`, `date`, `periodStart`, `daysLeft`, `status`, `elapsed` (0…1), `remaining`. En yakın tarih önce; aynı günde oluşturulma sırası. |
| `Remaining` | `.overdue(days)`, `.today`, `.tomorrow`, `.days(n)`, `.months(n)`; §5'teki eşikler. Metne dönüştürme `Shared/`'da. |
| `DueStatus` | `.overdue`, `.soon`, `.upcoming`. |
| `RenewalSuggestion.draft(for: ObligationSnapshot, now:calendar:) -> RenewalDraft` | `start`, `end`, `provider?`, `isRepeatedPeriod` (öncekiyle aynı mı); §5'teki kurallar. |
| `RenewalSuggestion.end(from start:, for:calendar:)` | Başlangıç değişince bitişi aynı süreyle yeniden hesaplar. |
| `OdometerHistory` | Mevcut: okumalar, son değer. |
| `NotificationPlan.plan(for: [VehicleDueSnapshot], at:now:calendar:limit:) -> [PlannedNotification]` | §5'teki kurallar. Kararlı `id` (araç + tarih + gün farkı), `vehicleID`, `obligationIDs`, `daysBefore`, `date`; `Hashable`. Metin içermez. |
| `CSVFormat.make(header:rows:) -> String` | RFC 4180, CRLF, UTF-8 BOM. Metinler çağıran tarafça yerelleştirilmiş gelir; bu fonksiyon yalnızca kaçışları uygular. Sütunlar: tarih (ISO 8601 gün), tür, başlık, bitiş, kilometre (seçili birim), tutar (ondalık, nokta), para birimi, yer, not. |
| `ProGate` | `canAddVehicle(isPro:vehicleCount:)`, `canExport(isPro:)`. |
| `DistanceUnit` | Mevcut: km ↔ mil. |

## 11. Servisler

### Bildirimler (`motlo/Support/Notifications`)

- Planı uygular: motlo'nun bekleyen bildirimlerini yeniler; plan değişmediyse dokunmaz.
- Başlık kalem adlarının listesi ("Kasko, MTV"), metin "7 gün kaldı · Golf" / "Yarın · Golf" / "Bugün · Golf".
- İzin §5'e göre istenir; durumu Garaj'a ve Ayarlar'a okunur.
- Plan araçlar, kalemler, kayıtlar ya da saat değiştiğinde yeniden uygulanır.
- Delegate: uygulama açıkken de gösterir; dokununca aracı seçer ve Garaj köküne döner.

### Pro (`motlo/Premium/PremiumStore`)

- Mevcut davranış korunur: ürünleri yükler, `Transaction.updates`'i dinler, `currentEntitlements` ile sahipliği denetler, `isPro`'yu `UserDefaults`'ta saklar.
- Kapılar `ProGate`'ten okunur.
- Sonuçlar: tamam, beklemede, iptal, başarısız, ürün yok.
- Debug build `-motloPro` ile Pro açık başlar.

### Dışa aktarma (`motlo/History/Export`)

Yalnızca CSV (`motlo-<plaka>-<tarih>.csv`), geçici dizine yazılır ve paylaşım sayfasıyla gönderilir. PDF kaldırılır.

## 12. Hata durumları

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

## 13. Test stratejisi

`MotloKit/Tests` (Swift Testing, sabit `now`/`calendar`/saat dilimi). Saf hesaplar snapshot'larla, depo testleri bellek içi `ModelContainer` ile. Kural değişikliği = test. Mevcut 28 test, kaldırılan özelliklerle birlikte ayıklanır ve yeni kurallara göre güncellenir.

- **Kalemler:** Ad çözümü (şablon, yeniden adlandırma, boşaltınca şablona dönüş, "Diğer…"); bitiş = en geç `validUntil`, yoksa `setupDueDate`, yoksa tarih yok; geç girilen eski kayıt geri çekmez; takibi bırakılan kalem vadelerde ve planda yok; bırakılan şablonun yeniden eklenmesi geçmişi geri getirir.
- **Vadeler:** 30 gün eşiği; gün sayımı yerel gece yarısına göre (İstanbul ve New York, yaz saati geçişi); `Remaining` eşikleri; `elapsed` kırpma ve `setupDueDate` için 1 yıl varsayımı; sıralama.
- **Yenileme önerisi:** Önceki süre tekrarlanır (12 ay, 24 ay, 6 ay); 29 Şubat'ta kayma olmaz; önceki kayıt yoksa 1 yıl; sigorta eski bitişten, diğerleri bugünden başlar; yer kopyalanır.
- **Hatırlatma planı:** 30/7/1/0 gün ve saat ayarı; aynı araç + gün birleşir; farklı araçlar ayrı; geçmiş anlar atlanır; 64 sınırı en yakınları alır; `id` kararlı.
- **CSV:** Sütun sırası; virgül, tırnak ve satır sonu kaçışı; BOM; CRLF.
- **Pro kapıları:** Ücretsizde ikinci araç kapalı; Pro'da açık; Pro düşünce mevcut araçlar etkilenmez.
- **Depo:** Araç silinince kalem, kayıt ve okumalar silinir; kayıt silinince okuması silinir, kalemi kalır; bilinmeyen ham değerler sade karşılığa düşer; `renewal` tutarlılık kuralı.
- **Birimler ve kilometre:** Mevcut testler kalır.

Arayüz testi yok. Ekranlar her adımda simülatörde (iPhone 18 Pro, iOS 27, `1CF425A8-239C-4001-BF72-D69694FDA3FE`) `-motloDemo` ile Türkçe ve İngilizce, açık ve koyu ekran görüntüleriyle maketlerle karşılaştırılır; her aşamanın sonunda geliştiricinin iPhone'una kurulur.

## 14. Kırpma listesi

| Kalkan | Dosyalar / parçalar |
|---|---|
| Belgeler | `motlo/Documents/`, `VehicleDocument`, `DocumentKind`, kayıt formundaki belge bölümü, ilgili izin metinleri |
| Masraflar sekmesi | `motlo/Expenses/SpendingView.swift`, `Vehicle.spending(from:to:)` (Geçmiş'in ay toplamı kalır) |
| Yakıt | `RecordKind.fuel`, `FuelType`, `Vehicle.fuelRaw`, `quantityMilli`, `isFullTank`, formdaki yakıt alanları |
| PDF | `Export.serviceHistory`, `A4Renderer` |
| Oyun | `motlo/Garage/RaceGame.swift` ve plakadaki uzun basma |
| Ayrı hatırlatmalar | `VehicleReminder`, `ReminderKind`, `ReminderSnapshot`, `motlo/Reminders/`, kilometre hedefli hatırlatmalar, "Tamamlandı" (Aşama 2'de `Obligation` ile değiştirilir) |
| "Diğer" kayıt türü | `RecordKind.other` (Aşama 2'de, `ReminderKind.other` ile birlikte) |
| Sekmeler | `RootView`'daki 5 sekmeli `TabView` (Aşama 4'te tek yığın) |

String Catalog'daki kullanılmayan anahtarlar son aşamada temizlenir; çeviriler korunur.

## 15. Aşamalar

Her aşama derlenen ve çalışan bir uygulama, yeşil testler ve temiz `swiftlint` ile biter; sonunda commit ve iPhone'a kurulum. Uygulama planları aşama aşama yazılır: ilk plan Aşama 1'i kapsar, sonrakiler bir önceki aşama bittiğinde o anki koda göre yazılır.

| # | Aşama | İçerik | Bitti sayılır |
|---|---|---|---|
| 1 | Kırp | §14'teki belgeler, masraflar sekmesi, yakıt, PDF, oyun. Hatırlatmalar, "diğer" türü ve sekmeler Aşama 2 ve 4'e kadar kalır. | Build, test ve lint temiz; uygulama kırpılmış haliyle çalışıyor |
| 2 | Takip modeli | `Obligation`, kategoriler ve şablonlar; `VehicleReminder`, `coverageRaw` ve `RecordKind.other` kalkar; `DueCalculator`, `RenewalSuggestion`, `NotificationPlan` yeni sözleşmelere; önce test | §13'ün kalem, vade, öneri ve plan testleri yeşil; Garaj ve bildirimler yeni modelden okuyor |
| 3 | Takip akışları | Kurulum, + sayfası, yeni takip ("Diğer…" dahil), kalem detayı, yenileme formu, düzenle ve takibi bırak; Gösterge diliyle | Maketin 1, 3–6. ekranları simülatörde eşleşiyor; kurulumdan bildirime kadar akış telefonda çalışıyor |
| 4 | Gösterge ve gezinme | Renk token'ları, ortak parçalar, tek yığın (sekmeler kalkar), Garaj, servis formu, kayıt detayı, kilometre, araç formu, Geçmiş, Ayarlar | `screens.html` ve maketin 2. ekranıyla eşleşiyor (tr/en, açık/koyu) |
| 5 | Pro | Fiyatlar ve StoreKit dosyası, Pro ekranı, `ProGate`, CSV'nin `MotloDomain`'e taşınması | StoreKit testiyle satın alma, deneme, geri yükleme ve kapılar çalışıyor |
| 6 | Son rötuşlar | Türkçe çeviri turu ve anahtar temizliği, Dynamic Type, VoiceOver, gizlilik manifesti, demo veri, CLAUDE.md, cihazda son deneme | §1'in başarı ölçütleri |

Aşama 2 ve 3 tek planla yapıldı (`docs/superpowers/plans/2026-09-29-motlo-mvp-stage2-3-tracking.md`): model tek başına kullanılamıyordu; ayrı yapılsa arada atılacak bir köprü arayüz gerekirdi.

## 16. CLAUDE.md'de değişecekler (Aşama 6)

- **Kapsam:** Takip edilenler (kalem, kategori, şablon, "Diğer…"); belgeler, masraf analizi ve yakıt sonraki sürümde; Pro = sınırsız araç + CSV.
- **Hatırlatmalar:** Kalem bazlı; "30, 7 ve 1 gün önce ve bitiş günü, varsayılan 09:00".
- **Süre önerisi:** "Kalemin önceki süresi, yoksa 1 yıl"; "muayenede 24" notu kalkar.
- **Pro:** Fiyatlar ve Pro düşünce davranış.
- **Tasarım dili:** Gösterge; token'lar ve kurallar (§7); maketlerin yeri; sekme çubuğu yok.
