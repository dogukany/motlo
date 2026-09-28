# motlo MVP — yeniden yazım tasarımı

- **Tarih:** 2026-09-26
- **Dal:** `mvp`
- **Durum:** Yerini `2026-09-28-motlo-mvp-design.md` aldı (kapsamı daraltılmış MVP). Görsel dil ve kurallar için başvuru olarak duruyor.
- **Görsel referans:** `design/mvp/screens.html` (onaylanan ekranların maketleri)

## 1. Amaç

motlo'nun kodu sıfırdan yazılır: özellikler bugünküyle aynı kalır, yapı daha düz, görsel dil yeni, temel testli olur. Yeniden yazımın dört gerekçesi:

- **Kod fazla karmaşık.** İki modüllü `MotloKit`, snapshot eşlemeleri ve `public` töreni basit bir değişikliği birçok dosyaya yayıyor.
- **Tasarım "basic" duruyor.** Mavi üst alan, gri zemin üzerinde beyaz kartlar ve yedi renkli tür rozetleri kullanılıyor.
- **Ekranların içi şişmiş.** Her sekmede araç seçici var, hesaplar görünümlerin içine dağılmış.
- **Güven vermeyen davranışlar var.** Bildirimlerde, veride ve formlarda. Kural taşıyan her şey teste bağlanır.

Buradaki "MVP", özellik kesmek demek değil. Önce sağlam bir iskelet kurulur, sonra bugünkü özellikler aşama aşama geri getirilir. Her aşamanın sonunda çalışan bir uygulama olur.

### Başarı ölçütleri

- §3'teki özelliklerin hepsi Gösterge diliyle (§7) çalışıyor.
- İş kuralları `motloTests`'te Swift Testing ile kapsanmış ve yeşil.
- `swiftlint` temiz; Swift 6 tam eşzamanlılık denetimi uyarısız.
- Geliştiricinin iPhone'unda çalışıyor; TestFlight'a yüklenebilir (`com.motlo.app`, build 1).

## 2. Değişmeyen ilkeler

- **Global, hiçbir ülkeyi tanımadan.** Ülke seçimi, ülke takvimi, plaka formatı ya da süre tablosu yok. Ülkeye göre değişen üç şey dallanmadan çözülür: mesafe birimi Ayarlar'da (varsayılanı cihazın ölçü sistemi), para birimi araçta (varsayılanı `Locale.current.currency`), adlandırma String Catalog'da.
- Kavramlar İngilizce (`RecordKind.tax`, `InsuranceCoverage.comprehensive`); yerel adlar ("Vergi", "Kasko") yalnızca çeviride.
- Marka adı her yerde küçük harfle: **motlo**. Marka mavisi `#4B9DFD → #1E6DE9`; ikon gülen beyaz araba.
- Üçüncü taraf SDK yok; App Store gizlilik etiketi "Data Not Collected".
- Yalnızca iPhone, iOS 17.0+, dikey. Swift 6 dil modu; uygulama hedefi varsayılan olarak `MainActor`.
- Metinler String Catalog'da, kaynak dil İngilizce; arayüzde doğal dille (`Text("Garage")`). Dil seçimi iOS Ayarlar › motlo › Dil'den.
- SwiftData modelleri CloudKit'e uygun; iCloud senkronizasyonu kapalı, açılınca yalnızca `MotloStore`'daki `cloudKitDatabase` değişir.
- Şema ilk App Store sürümüne kadar serbestçe değişir; yayından sonra `MotloSchemaV1` olarak sabitlenir.

## 3. Kapsam

### MVP'de

1. **Araçlar.** Plaka (zorunlu, yazıldığı gibi saklanır), marka (zorunlu; aranabilir katalog ya da elle), model (katalog ya da elle), model yılı, ad (isteğe bağlı), ilk kilometre (yalnızca eklerken). Ücretsiz planda 1 araç.
2. **Yükümlülükler ve hatırlatmalar.** Muayene, sigorta (trafik, kasko, diğer; her biri ayrı), vergi. Sıradaki tarihler kayıtlardan hesaplanır, yerel bildirimle hatırlatılır.
3. **Kayıtlar.** Bakım, tamir, yakıt, masraf (7 kategori), muayene, sigorta, vergi. Tek kayıt tipi; türü, hangi alanların anlamlı olduğunu belirler.
4. **Kilometre.** Ayrı kilometre girişleri ile kayıtlardaki kilometreler birlikte; kilometre geçmişi.
5. **Geçmiş.** Aylara göre, aranabilir; ay toplamları.
6. **Masraflar.** Dönem, toplam, aylık ortalama, önceki döneme göre değişim, aylık grafik, kategori kırılımı.
7. **Belgeler.** Tarama, fotoğraf ya da dosya; türe göre gruplu; bir kayda bağlanabilir; önizleme.
8. **motlo Pro.** Sınırsız araç, servis geçmişi PDF'i, CSV dışa aktarma.
9. **Ayarlar.** Hatırlatma saati, mesafe birimi, dil, Pro, satın alımları geri yükleme, destek/gizlilik/koşullar.
10. **Demo veri (yalnızca DEBUG).** `-motloDemo` argümanı bellek içi bir depoyu örnek araçla doldurur.

### Kapsam dışı

- iCloud senkronizasyonu (kod uyumlu, kapalı), widget, iPad, Mac, Apple Watch.
- Ülkeye özel kurallar, tahmini tarihler, "sıradaki bakım" hesabı.
- Arayüz (XCUITest) testleri.
- Bugünkü uygulamada olmayan yeni özellikler.
- Aracın para birimini değiştirme (oluşturulurken cihazın bölgesinden gelir).

## 4. Kurallar

| Konu | Kural |
|---|---|
| Yükümlülüğün tarihi | Kaydın `validUntil` alanı: poliçe bitişi, muayene geçerliliği ya da sıradaki vergi ödemesi. Aynı yükümlülüğün birden çok kaydı varsa **en geç bitiş** geçerlidir; sonradan girilen eski bir kayıt tarihi geri çekmez. Sigortada her tür (trafik, kasko, diğer) ayrı yükümlülüktür. |
| Bitiş önerisi | Yeni yükümlülük kaydında bitiş, o araçta aynı yükümlülüğün bir önceki kaydının süresi kadar sonrası önerilir. Süre takvim bileşenleri (yıl, ay, gün) olarak tekrarlanır, artık yıl kayması olmaz. İlk seferde **her tür için 1 yıl**. |
| Yenileme taslağı | Sigorta yenilemesinde başlangıç eski bitiştir; muayene ve vergide bugündür. Bitiş = başlangıç + önerilen süre. |
| Durum | Gecikmiş: kalan gün < 0. Yakında: 0–30 gün. İleride: 30 günden fazla. Gün sayımı yerel takvimde gece yarısından gece yarısına. |
| Kalan süre metni | Gecikmiş: "N gün geçti". 0: "Bugün". 1: "Yarın". 2–30: "N gün". 31 ve üstü: "N ay" (bugün ile tarih arasındaki tam takvim ayı, en az 1). Böylece "yakında" (amber) olanlar her zaman gün olarak okunur. |
| Kaydın adı | Sigortada türün adı (Trafik sigortası, Kasko, Sigorta), masrafta kategorinin adı (Otopark, Lastik…), diğerlerinde türün adı (Bakım, Yakıt, Muayene, Vergi…). Her listede, bildirimde ve dışa aktarmada aynı. |
| Geçen süre çubuğu | (bugün − kayıt tarihi) / (bitiş − kayıt tarihi), 0…1 arasında kırpılır. Yakında amber, gecikmiş kırmızı ve dolu, ileride mürekkep rengi. |
| Hatırlatmalar | Bitişten **30, 7 ve 1 gün önce ve bitiş günü**, Ayarlar'daki saatte (varsayılan 09:00). Aynı araç ve aynı güne düşenler tek bildirimde birleşir. Anı geçmiş olanlar atlanır. En yakın **64** bildirim planlanır (iOS sınırı). Hatırlatmalar hiçbir zaman Pro'ya bağlanmaz. |
| Pro | `com.motlo.app.pro.yearly` ($14.99, 1 hafta ücretsiz deneme), `.monthly` ($2.99), `.lifetime` ($39.99). Hangisi alınmışsa Pro. Pro'nun açtıkları: ikinci ve sonraki araçlar, PDF ve CSV dışa aktarma. Pro sona ererse mevcut araçların hepsi tam kullanılabilir kalır; yalnızca yeni araç ekleme ve dışa aktarma kapanır. |
| Fiyatlar | Yukarıdakiler ABD mağazasının taban fiyatı; diğer mağazalar App Store'un otomatik eşdeğerleri. `Config/motlo.storekit` yalnızca yerel test için ve aynı dolar fiyatlarını taşır. |
| Tutarlar | Para biriminin en küçük biriminde `Int` + `currencyCode`. Kayıt, aracın para birimini alır. Toplamlar yalnızca aracın para birimindeki kayıtları toplar. |
| Mesafe | Her zaman kilometre saklanır; gösterim ve giriş Ayarlar'daki birime göre (Otomatik = cihazın ölçü sistemi metrikse km, değilse mil). |
| Seçili araç | Uygulama genelinde tek değer. Kayıtlı değer yoksa ya da araç silindiyse ilk eklenen araç. Bildirime dokunmak o aracı seçer ve Garaj'ı açar. |
| Silme | Araç silinince kayıtları, kilometreleri ve belgeleri de silinir (onay ister). Kayıt silinince ona bağlı belgeler araçta kalır. |

## 5. Bilgi mimarisi

Beş sekme; Garaj, Geçmiş, Masraflar ve Belgeler seçili aracı gösterir:

| Sekme | Kök ekran | İtilen / açılan |
|---|---|---|
| Garaj | Seçili aracın sayfası | Kayıt detayı, kilometre geçmişi; alt sayfa: tür seçimi; sheet: kayıt formu, kilometre girişi, araç formu, Pro |
| Geçmiş | Aylara göre kayıtlar | Kayıt detayı; paylaş menüsü (Pro) |
| Masraflar | Dönem özeti | Kategori kayıtları, kayıt detayı |
| Belgeler | Türe göre belgeler | QuickLook önizleme; sheet: belge formu |
| Ayarlar | Ayarlar listesi | Pro, abonelik yönetimi |

- **Araç menüsü.** Garaj başlığındaki araç adı (chevron ile) standart bir menü açar. Pro'da araçlar listelenir, seçili olan işaretli. Her durumda menüde "Araç ekle" ve "Aracı düzenle" vardır; ücretsiz planda ve bir araç varken "Araç ekle" Pro ekranını açar. Tek araçlı kullanıcı uygulamayı doğrudan o aracın sayfasında açar, liste ya da seçici görmez. Geçmiş, Masraflar ve Belgeler'de başlığın altındaki mono araç satırı aynı menüyü açar.
- **Ekleme.** Garaj'daki mavi **+** düğmesi tür seçim alt sayfasını açar. Belgeler'deki **+** belge kaynağı menüsünü açar.

## 6. Ekranlar

Maketler: `design/mvp/screens.html`. Tarihler mono yazılır; kısa gün `03`, tam tarih `03.09.2026` (yerel biçim).

### Garaj (seçili aracın sayfası)

1. **Başlık:** Aracın adı (ad varsa ad, yoksa marka ve model; ikisi de yoksa plaka) + chevron → araç menüsü. Altında mono satır: `plaka · yıl`. Sağ üstte mavi **+**.
2. **Kilometre sayacı:** Son kilometre, en az 6 haneli mekanik sayaç hücrelerinde; yanında birim. Altında "3 Eylül'de girildi" ya da hiç yoksa "Kilometre gir". Dokununca kilometre geçmişi.
3. **Sıradaki:** Her yükümlülük bir satır: ad (sigortada türün adı), sağda kalan süre, altında geçen süre çubuğu. En yakın üstte. Dokununca o kaydın detayı ("Yenile" düğmesiyle). Kaydı hiç olmayan muayene ve vergi için, araçta hiç sigorta yoksa sigorta için de soluk "Ekle" satırı; dokununca ilgili form. Bildirim izni reddedilmişse bölümün altında tek satır uyarı; dokununca iOS bildirim ayarları.
4. **Harcama şeridi:** "Bu yıl" ve "Bu ay" toplamları, ince çizgiyle ayrık iki hücre. Dokununca Masraflar sekmesi.
5. **Son kayıtlar:** En yeni 3 kayıt; solda mono gün (`03.09`), başlık, sağda tutar. Dokununca kayıt detayı.

### Tür seçimi (alt sayfa, orta ve büyük yükseklik)

- **Yenile:** Aracın her yükümlülüğü (sigortada her tür ayrı satır), kalan süresiyle (yakında olan amber); dokununca yenileme taslağıyla (§4) kayıt formu. Kaydı olmayan muayene ve vergi "Ekle" ile. En altta her zaman "Sigorta ekle" (ilk sigorta ya da başka bir tür; formda tür seçilir).
- **Kaydet:** Bakım, Tamir, Yakıt, Masraf, Kilometre (sağda son değer). Dokununca ilgili form.
- Tek renkli SF Symbol'ler; renk yalnızca yaklaşan süre ve gecikmede.

### Kayıt formu (sheet)

Üst çubuk: Vazgeç · tür adı · Kaydet. Düz, ince çizgili satırlar (gri gruplu `Form` değil).

- **Tutar:** Büyük, ortada, para birimi sembolüyle; altında mono "Tutar/Prim/Ücret". Yakıt ve masrafta zorunlu ve klavye onunla açılır; diğerlerinde isteğe bağlı.
- **Tarih:** Günlük türlerde `QuickDate` (Bugün · Dün · Tarih seç), bugünden ileri olamaz. Muayene ("Muayene tarihi") ve vergi ("Ödeme tarihi") bugünden ileri olamaz; sigorta başlangıcı ileride olabilir.
- **Bitiş** (yalnızca yükümlülükler): "Bitiş" / "Geçerlilik" / "Sonraki ödeme". Önerilen değerle gelir; altında süre çubuğu ve mono "1 yıl · öncekiyle aynı" ya da "1 yıl". Bitiş başlangıçtan sonra olmalı, yoksa Kaydet pasif.
- **Türe özel:** Sigortada tür seçimi (Trafik · Kasko · Diğer, segmentli); masrafta kategori (Otopark, Köprü/otoyol, Ceza, Yıkama, Lastik, Aksesuar, Diğer).
- **Kilometre** (bakım, tamir, yakıt, muayene): isteğe bağlı, mono.
- **Sağlayıcı:** Sigorta şirketi / İstasyon / Servis / Yer; vergide yok.
- **Not**, **Belgeler** ("Fiş ya da fatura ekle", "Poliçeyi ekle"…; tarama, fotoğraf ya da dosya).
- Düzenlerken en altta "Kaydı sil" (onay ister).
- Yükümlülüklerde alt not: "Bitişten 30, 7 ve 1 gün önce ve bitiş günü 09:00'da hatırlatır" (saat Ayarlar'dan).

### Kayıt detayı

Formun salt okunur hali: tür, tutar, tarih(ler), yükümlülükte süre çubuğu ve kalan süre, kilometre, sağlayıcı, not, belgeler (dokununca önizleme). Sağ üstte "Düzenle". Yükümlülükte belirgin "Yenile" düğmesi.

### Kilometre girişi (sheet) ve geçmişi

- **Giriş:** Sayacın kendisi giriş alanıdır (sayı klavyesi, hücreler yazıldıkça dolar); altında mono "Son: 48.213 km · 3 Eylül"; `QuickDate`. Kaydet boşken pasif.
- **Geçmiş:** En yeni üstte; mono tarih, sağda kilometre, altında kaynağı ("Elle girildi" ya da kaydın adı). Elle girilenler dokununca düzenlenir, kaydırınca silinir; kayıttan gelenler kayıt detayını açar. Sağ üstte **+** giriş sayfası.

### Araç formu ve katalog

- Üst çubuk: Vazgeç · Yeni araç / Araç · Kaydet (plaka ve marka dolu değilse pasif).
- **Plaka:** Mono, kalın, ince çerçeveli kutu; büyük harf, ASCII klavye (Türkçe klavyedeki `İ` sorunu yok), biçim denetimi yok.
- **Araç:** Marka ›, Model › (marka yokken pasif), Yıl (yerinde açılan tekerlek, 1970…gelecek yıl), Ad (isteğe bağlı; "Marka ve model yerine gösterilir").
- **Kilometre** (yalnızca eklerken): isteğe bağlı, ilk kilometre girişi olur.
- **Katalog:** Aranabilir liste; listede yoksa "“yazılan” kullan" satırı. Marka/model verisi arşivdeki `VehicleCatalogue` listesidir (veri olarak taşınır).
- Düzenlerken en altta "Aracı sil" (onay; neyin silineceğini söyler).

### Geçmiş

Başlık "Geçmiş" + mono araç satırı; sağ üstte paylaş (Pro: "Servis geçmişi (PDF)", "Tüm kayıtlar (CSV)"; ücretsizde Pro ekranı). Arama alanı (başlık, sağlayıcı, not). Ay başlıkları mono, sağda ay toplamı (aracın para birimi). Satırlar: solda mono gün, başlık, altında ikincil satır, sağda tutar.

- **Başlık:** Kaydın adı (§4).
- **İkincil satır:** Yükümlülükte "dd.MM.yyyy'ye kadar"; masrafta "Masraf" (+ yer); diğerlerinde sağlayıcı · kilometre (hangileri varsa).
- Kaydırınca sil; dokununca detay.

### Masraflar

Başlık + mono araç satırı; segmentli dönem (Bu yıl · 12 ay · Tümü). Büyük toplam; "Aylık ortalama X"; mono değişim satırı ("↘ %16 · geçen yıl bu zamana göre" / "önceki 12 aya göre"; Tümü'nde yok). Tek renkli çubuk grafik (içinde bulunulan dönem mürekkep, diğerleri açık gri, kesik çizgili ortalama). "Nereye gitti": kategori, tutar ve ince pay çubuğu; dokununca o kategorinin o dönemdeki kayıtları.

### Belgeler

Başlık + mono araç satırı; sağ üstte mavi **+** (Tara · Fotoğraflar · Dosyalar). Arama. Türe göre bölümler (Ruhsat, Poliçeler, Muayene raporları, Faturalar, Satış sözleşmesi, Garanti, Diğer; yalnızca dolu olanlar). Satır: ilk sayfanın küçük resmi, ad (yoksa türün adı), mono ikincil satır: biçim · sayfa sayısı · (yükümlülüğe bağlıysa "…'ye kadar", yaklaşıyorsa amber / başka kayda bağlıysa kaydın tarihi / bağlı değilse eklenme tarihi). Dokununca QuickLook; kaydırınca sil; bağlam menüsü: düzenle, paylaş.

**Belge formu (sheet):** Tür, ad (boşsa türün adı), "Ait olduğu": araç ya da aracın son 20 kaydından biri.

### Ayarlar

Düz satırlar, mono bölüm başlıkları.

- **Pro satırı:** Maskot + "motlo Pro" + durum ya da "Tüm araçların tek yerde" → Pro ekranı; aboneyse "Aboneliği yönet".
- **Hatırlatmalar:** Saat (saat:dakika). Alt not "30, 7, 1 gün önce ve günü." İzin reddedilmişse uyarı ve "Bildirimleri aç" (iOS bildirim ayarları).
- **Birimler ve dil:** Mesafe (Otomatik · Kilometre · Mil); Dil (iOS Ayarlar › motlo'yu açar).
- **Diğer:** Satın alımları geri yükle; Destek, Gizlilik, Koşullar (`motlo.app/support`, `/privacy`, `/terms`); altta mono sürüm.

### motlo Pro (sheet)

Kapat (X); maskot, "motlo Pro", "Hatırlatmalar, kayıtlar ve belgeler her zaman ücretsiz." Özellikler: Sınırsız araç, Servis geçmişi PDF'i, CSV dışa aktarma. Planlar (StoreKit `displayPrice`): Yıllık (deneme hakkı varsa "1 hafta ücretsiz"; varsayılan seçili), Aylık, Ömür boyu. Düğme: deneme hakkı varsa "Ücretsiz denemeyi başlat", yoksa "Devam et". Düğmenin altında fiyat ve yenileme koşulu ("1 hafta sonra $14.99/yıl, iptal edilene kadar yenilenir"), "Geri yükle · Koşullar · Gizlilik". Açıldığı yerler: araç ekleme (ücretsiz planda ikinci araç), dışa aktarma, Ayarlar.

### Boş durumlar

- **Araç yokken Garaj:** Maskot, "İlk aracını ekle", "Muayene, sigorta ve vergi tarihlerini tutar, zamanı gelince hatırlatır.", mavi "Araç ekle".
- **Araç yokken diğer sekmeler:** Küçük maskot, "Önce bir araç ekle", "Araç ekle".
- **Geçmiş boş:** "Henüz kayıt yok"; "Kayıt ekle" tür seçimini açar.
- **Masraflar boş:** "Henüz harcama yok"; "Tutarı olan her kayıt burada toplanır."
- **Belgeler boş:** "Belgeleri araçla birlikte tut"; "Belge ekle".

## 7. Görsel dil: Gösterge

Hassas bir alet gibi: mekanik kilometre sayacı, geçen süreyi gösteren ince çubuklar, eşit genişlikli rakamlar, ince çizgiler. Renk yalnızca eylemde (marka mavisi) ve uyarıda (amber, kırmızı). Maskot yalnızca boş durumlarda, Ayarlar'daki Pro satırında ve Pro ekranında.

### Renk token'ları (asset kataloğunda, açık / koyu)

| Token | Açık | Koyu | Kullanım |
|---|---|---|---|
| `Canvas` | `#FFFFFF` | `#0E1116` | Zemin |
| `Ink` | `#1F2630` | `#E8EAED` | Metin, ikon, çubuk dolgusu |
| `InkSecondary` | `#6B7280` | `#9AA1AC` | İkincil metin, mono etiketler |
| `Hairline` | `#E3E6EA` | `#262B33` | Ayraç çizgileri, çubuk zemini |
| `AccentColor` (marka) | `#1E6DE9` | `#4B9DFD` | Eylemler, seçili sekme, bağlantılar |
| `StatusSoon` | `#B45309` | `#F59E0B` | Yakında (≤ 30 gün) |
| `StatusOverdue` | `#C62828` | `#F87171` | Gecikmiş |
| `OdometerCell` | `#1F2630` | `#1B2028` | Sayaç hücresi (koyu modda `Hairline` çerçeve) |
| `OdometerDigit` | `#FFFFFF` | `#E8EAED` | Sayaç rakamı |

Arama alanı ve segment zemini gibi dolgular sistem dolgularını (`quaternarySystemFill` vb.) kullanır. Başka renk yok; kayıt türleri tek renkli SF Symbol'dür (`wrench.and.screwdriver`, `hammer`, `fuelpump`, `creditcard`, `checkmark.seal`, `shield.lefthalf.filled`, `building.columns`).

### Yazı

- SF Pro; sekme kökleri büyük gezinme başlığı.
- Tüm rakamlar `monospacedDigit`; ekranın tek büyük rakamı (tutar, toplam) kalın, 34–40 pt.
- Bölüm etiketleri, tarih sütunu, plaka ve açıklama satırları SF Mono (`.system(.caption/.footnote, design: .monospaced)`).
- Font gömülmez; tüm boyutlar metin stillerinden gelir, Dynamic Type ile büyür.

### Ortak parçalar (`UI/`)

| Parça | Görevi |
|---|---|
| `Odometer` | Kilometre gösterimi (hücreler + birim); giriş varyantı sayı klavyesine bağlı |
| `GaugeBar` | Geçen süre / pay çubuğu (3 pt, yuvarlak uçlu), durum rengini alır |
| `SectionHeader` | Mono etiket, ince çizgi, sağda isteğe bağlı değer (ay toplamı) |
| `LineRow` | Solda mono tarih sütunu ya da ikon, başlık + ikincil satır, sağda değer |
| `FieldRow` | Form satırı: etiket solda, alan sağda, birim/para birimi sonunda |
| `QuickDate` | Bugün · Dün · Tarih seç çipleri |
| `PlateField` | Mono, kalın, çerçeveli plaka alanı |
| `RemainingText` | Kalan süre metni, durum rengiyle |
| `Mascot` | İkon çizimi (vektör asset) |

### Kurallar

- Kart, gölge, gradyan ve renkli rozet yok. Ekranlar düz `List` (ya da `ScrollView`) + ince çizgiler; formlar da.
- TabView, sheet, alt sayfa ve menüler standart bileşenler: iOS 26'da Liquid Glass görünümünü kendiliğinden alır, iOS 17–25'te sistem görünümündedir. iOS 26 API'si ancak gerçekten gerekirse `if #available` ile tek yerde sarılır.
- Koyu mod aynı yapıyı korur: kömür zemin, açık mürekkep, aynı çizgiler.
- Erişilebilirlik: Sayaç VoiceOver'da "48.213 kilometre" okunur; çubuklar gizlenir, satır tek öğe olarak okunur ("Trafik sigortası, 12 gün kaldı"). Dokunma alanları en az 44 pt. En büyük Dynamic Type boyutlarında satırlar alt alta kırılır.

## 8. Mimari

Tek uygulama hedefi ve bir test hedefi:

```
motlo/
  App/        MotloApp, RootView (5 sekme, hatırlatma planını uygular), seçili araç,
              StorageKey, Links, DemoData (DEBUG)
  Model/      SwiftData modelleri, MotloStore ve saf hesaplar (§10)
  Services/   Notifications, PremiumStore, DocumentFiles
  UI/         Gösterge token'ları ve ortak parçalar, Formatting, Titles, DistanceSetting
  Features/   Garage, Records, Vehicles, History (dışa aktarma dahil), Expenses,
              Documents, Settings, Premium
  Resources/  AppIcon.icon, Assets.xcassets, Localizable.xcstrings,
              InfoPlist.xcstrings, PrivacyInfo.xcprivacy
motloTests/   Swift Testing
```

- **Bağımlılık yönü:** `Model` yalnızca Foundation ve SwiftData'ya bağlıdır. `UI` ve `Services`, `Model`'e bağlıdır; `Services` adlandırma için `UI/Titles`'ı kullanabilir. `Features` hepsine bağlıdır. `App` her şeyi birleştirir.
- **`Model/` SwiftUI ve UIKit import etmez**; bir SwiftLint özel kuralı bunu hata olarak yakalar.
- **Eşzamanlılık:** Uygulama ve test hedefi varsayılan olarak `MainActor`. `@Model` sınıfları ve `Model/` içindeki değer tipleri `nonisolated`; hesaplar hangi bağlamda çağrılırsa orada çalışır.
- **Tarih bağımlılığı:** Tarihe bağlı her hesap `now` ve `calendar` parametresi alır (varsayılanı `.now` ve `.current`); testler bunları sabitler.
- **Durum:** `@AppStorage` anahtarları `StorageKey`'de: `selectedVehicleID`, `selectedTab`, `reminderMinutes`, `distanceUnit`, `isPro` (son bilinen Pro durumu).

## 9. Veri modeli

Bugünkü dört model aynen korunur.

| Model | Alanlar | İlişkiler |
|---|---|---|
| `Vehicle` | `id: UUID`, `plate`, `nickname?`, `make`, `model?`, `modelYear?`, `currencyCode`, `createdAt` | `records`, `odometerReadings`, `documents` (hepsi cascade) |
| `VehicleRecord` | `id`, `kindRaw`, `coverageRaw?` (sigorta), `expenseCategoryRaw?` (masraf), `date`, `validUntil?` (yükümlülük), `mileage?` (km), `amountMinor?`, `currencyCode?`, `providerName?`, `notes?` | `vehicle?`, `documents` (nullify) |
| `OdometerReading` | `id`, `date`, `value` (km) | `vehicle?` |
| `VehicleDocument` | `id`, `kindRaw`, `title?`, `formatRaw`, `createdAt`, `data?` (external storage) | `vehicle?`, `record?` |

- **Enum'lar** ham `String` saklanır, tipli erişim extension'da; bilinmeyen değer en sade karşılığa düşer:
  - `RecordKind`: maintenance, repair, fuel, expense, inspection, insurance, tax
  - `InsuranceCoverage`: liability, comprehensive, other
  - `ExpenseCategory`: parking, tolls, fine, wash, tyres, accessories, other
  - `DocumentKind`: registration, insurancePolicy, inspectionReport, invoice, salesContract, warranty, other
  - `DocumentFormat`: pdf, jpeg
- **`RecordKind` davranışları:**
  - `isObligation`: inspection, insurance, tax
  - `needsAmount`: fuel, expense
  - `hasMileage`: maintenance, repair, fuel, inspection
- **CloudKit kuralları:** Her alanın varsayılanı var ya da alan opsiyonel; ilişkiler opsiyonel ve `inverse` tanımlı; `unique` yok.
- **Depo:** `MotloStore.container(inMemory:)` App Group `group.com.motlo.app` içinde, `cloudKitDatabase: .none`. Bellek içi varyant demo veri ve testler için.

## 10. Hesaplar (`Model/`)

Hiçbir sonuç saklanmaz; ekranlar ve bildirimler aynı hesaplardan okur.

| Hesap | Sözleşme |
|---|---|
| `Vehicle.dueItems(now:calendar:) -> [DueItem]` | Her `Obligation` (tür + sigortada tür) için en geç `validUntil`. `DueItem`: `obligation`, kaynak `record`, `date`, `daysLeft`, `status`, `elapsed` (0…1), `remaining`. En yakın tarih önce; aynı günde sabit sıra. |
| `Remaining` | `.overdue(days)`, `.today`, `.tomorrow`, `.days(n)`, `.months(n)`; §4'teki eşiklerle. Metne dönüştürme `UI/`'da. |
| `Vehicle.suggestedEnd(for:from:calendar:) -> Date` | Önceki süre (yıl/ay/gün bileşenleri) ya da 1 yıl. |
| `Vehicle.renewalDraft(for:now:calendar:)` | Yenileme için başlangıç ve bitiş (§4). |
| `Vehicle.mileageEntries` / `latestMileage` | Ayrı girişler + kayıt kilometreleri, en yeni üstte; kaynak bilgisiyle. |
| `SpendingReport(vehicle:period:now:calendar:)` | `period`: `.thisYear`, `.twelveMonths`, `.allTime`. `total`, `monthlyAverage` (toplam / kapsanan ay), `change` (Bu yıl: geçen yılın aynı tarihine kadar; 12 ay: önceki 12 ay; Tümü: yok; önceki dönem 0 ise yok), `buckets` (aylık; Tümü 24 aydan uzunsa yıllık; boşlar dahil; Bu yıl Aralık'a kadar), `categories` (tutara göre azalan, payıyla). Yalnızca aracın para birimi. |
| `Vehicle.spending(since:)` | Garaj şeridi için (bu yıl, bu ay). |
| `ReminderPlan.make(for:at:now:calendar:) -> [PlannedReminder]` | §4'teki kurallar. `PlannedReminder`: kararlı `id` (araç + gün farkı + an), `vehicleID`, `vehicleName`, `obligations`, `daysBefore`, `fireDate`; `Hashable` (plan değişmediyse yeniden planlanmaz). Metin içermez. |

## 11. Servisler

### Bildirimler (`Services/Notifications`)

- `apply(_ plan:)`: bekleyen bildirimleri plana göre yeniler.
- Başlık ve metin burada `UI/Titles` ile yerelleştirilir: başlık yükümlülük adlarının listesi ("Trafik sigortası, Vergi"), metin "7 gün kaldı · Golf" / "Yarın · Golf" / "Bugün · Golf".
- İzin, ilk kez hatırlatılacak bir şey olduğunda istenir.
- `RootView` planı araçlar, kayıtlar ya da saat değiştiğinde `.task(id: plan)` ile yeniden uygular.
- Delegate: uygulama açıkken de gösterir; dokununca aracı seçer ve Garaj'a geçer.
- İzin durumu Ayarlar'a ve Garaj'a okunur.

### Pro (`Services/PremiumStore`, `@Observable`)

- Ürünleri yükler; `Transaction.updates` ile yenilemeleri, Ask to Buy'ı ve diğer cihazdaki alımları dinler; `currentEntitlements` ile sahipliği denetler.
- `isPro` durumunu `UserDefaults`'ta saklar, böylece ilk karede doğru kapı gösterilir. `activePlan` ve deneme hakkını tutar.
- Satın alma ve geri yükleme sonucu şunlardan biridir: tamam, beklemede, başarısız, ürün yok.
- Debug build `-motloPro` ile Pro açık başlar.
- Gerçek satın alma denemesi Xcode'da ⌘R ile yapılır (scheme `Config/motlo.storekit` kullanır).

### Belgeler (`Services/DocumentFiles`)

- **Tarama (VisionKit):** Sayfalar tek bir PDF olur (sıkıştırma 0,6).
- **Fotoğraf:** Uzun kenar en fazla 2000 pt, JPEG 0,8.
- **Dosyalar:** PDF olduğu gibi kalır, diğer dosyalar fotoğraf gibi işlenir; okunamayan dosya hata döner.
- **Küçük resim:** İlk sayfa, sayfa sayısıyla.
- **Önizleme ve paylaşım:** QuickLook için geçici dosya yazılır.

### Dışa aktarma (`Features/History/Export`, Pro)

- **CSV:** RFC 4180, UTF-8 BOM'lu. Sütunlar: tarih (ISO), tür, başlık, bitiş, kilometre (seçili birim), tutar (ondalık), para birimi, sağlayıcı, not. Başlıklar ve tür adları yerelleştirilir. Kaçış kuralları testlidir.
- **Servis geçmişi PDF'i:** Araç bilgisi ve kayıtlar, Gösterge dilinde, A4 sayfalara bölünür. SwiftUI görünümü PDF'e çizilir.
- İkisi de paylaşım sayfasıyla gönderilir.

## 12. Hata durumları

| Durum | Davranış |
|---|---|
| Depo açılamaz | Çökmez; "Veriler açılamadı" ekranı ve Destek bağlantısı. |
| Kaydetme hatası | "Kaydedilemedi" uyarısı; form açık kalır. |
| Bildirim izni reddedildi | Garaj'da tek satır uyarı ve Ayarlar'da "Bildirimleri aç". |
| Belge okunamadı | "Bu dosya açılamadı. PDF ya da fotoğraf seç." |
| Tarama iptal | Hiçbir şey olmaz. |
| Ürünler yüklenemedi | Pro ekranında "Fiyatlar yüklenemedi" ve "Tekrar dene". |
| Satın alma beklemede / başarısız | "Onay bekleniyor" / "Satın alma tamamlanamadı". |
| Geri yüklenecek alım yok | "Bu Apple hesabı motlo Pro almamış." |
| Dışa aktarma hatası | "Dışa aktarılamadı" uyarısı. |
| Pro düştü, birden çok araç var | Hepsi kullanılabilir; yeni araç ve dışa aktarma Pro ekranını açar. |

## 13. Test stratejisi

`motloTests` (Swift Testing, `@testable import motlo`, bellek içi `ModelContainer`, sabit `now`/`calendar`/saat dilimi). Kural değişikliği = test.

- **Vadeler:** En geç bitiş kazanır; geç girilen eski kayıt tarihi geri çekmez; trafik ve kasko ayrı; yükümlülük olmayan türler ve `validUntil`'ı olmayan kayıtlar dahil edilmez; 30 gün eşiği; gün sayımı yerel gece yarısına göre (İstanbul ve New York, yaz saati geçişi); `Remaining` eşikleri; `elapsed` kırpma.
- **Bitiş önerisi:** Önceki süre tekrarlanır (12 ay, 24 ay, 6 ay); artık yılda kayma olmaz; ilk seferde 1 yıl; yenileme taslağında sigorta eski bitişten, diğerleri bugünden başlar.
- **Hatırlatma planı:** 30/7/1/0 günler ve saat ayarı; aynı araç + gün birleşir; farklı araçlar ayrı kalır; geçmiş anlar atlanır; 64 sınırı en yakınları alır; kararlı `id`.
- **Kilometre:** İki kaynağın birleşimi, sıralama, son değer.
- **Harcama:** Para birimi filtresi; üç dönem; aylık ortalama; değişim (ve yokken `nil`); aylık/yıllık kovalar, boş kovalar; kategori sıralaması ve payları.
- **CSV:** Sütun sırası; virgül, tırnak ve satır sonu kaçışı; birim dönüşümü.
- **Depo:** Araç silinince kayıt/kilometre/belge silinir; kayıt silinince belge araçta kalır; bilinmeyen `kindRaw` sade türe düşer.
- **Birimler:** km ↔ mil dönüşümü ve yuvarlama.

Arayüz testi yok. Her aşama simülatörde (iPhone 18 Pro, iOS 27, `1CF425A8-239C-4001-BF72-D69694FDA3FE`), `-motloDemo` ile Türkçe ve İngilizce, açık ve koyu ekran görüntüleriyle maketlerle karşılaştırılır.

```bash
xcodebuild test -project motlo.xcodeproj -scheme motlo -destination 'id=1CF425A8-239C-4001-BF72-D69694FDA3FE' -only-testing:motloTests
```

## 14. Repo hazırlığı

1. Commit edilmemiş yarım yeniden yapılanma (tek hedefli klasör düzeni, yaklaşık 4.600 satır) `mvp`'de bir "wip" commit'i olarak kaydedilir ve `archive/pre-mvp-rewrite` etiketiyle işaretlenir. Tam özellikli eski yapı 08a5f3b'de durur. Hiçbir şey kaybolmaz.
2. **Tüm Swift kodu silinir.** Kalanlar:
   - `motlo/Resources/`: ikon, asset'ler, String Catalog'lar, gizlilik manifesti
   - `Config/`: entitlement'lar; StoreKit dosyası $14.99 / $2.99 / $39.99'a güncellenir
   - `motlo.xcodeproj`: `motloTests` hedefi ve scheme'e test eylemi eklenir
   - `.swiftlint.yml`: `motloTests` dahil edilir, `Model/` kuralı eklenir
   - `design/`
3. **Taşınan veri:** `VehicleCatalogue` (marka/model listesi) arşivden aynen alınır; kod değil veri.
4. **Asset'ler:**
   - Renk token'ları (§7) eklenir; `AccentColor` marka mavisine güncellenir.
   - Maskot, ikonun `car.svg` ve `face.svg` katmanlarıyla mavi zemin birleştirilerek tek bir vektör asset (`Mascot`) olur.
5. **String Catalog:** Çeviriler korunur; aynı İngilizce metni kullanan yeni kod Türkçe karşılığını kendiliğinden bulur. Yeni metinler Türkçeye çevrilir; kullanılmayan anahtarlar son aşamada temizlenir.

## 15. Aşamalar

Her aşama, derlenen ve çalışan bir uygulama, yeşil testler ve temiz `swiftlint` ile biter; sonunda commit. Uygulama planları aşama aşama yazılır: ilk plan Aşama 1 ve 2'yi kapsar, sonrakiler bir önceki aşama bittiğinde o anki koda göre yazılır.

| # | Aşama | İçerik | Bitti sayılır |
|---|---|---|---|
| 1 | İskelet | Repo hazırlığı (§14), boş 5 sekme, `motloTests` + örnek test, lint kuralı, renk token'ları, CLAUDE.md | Build, test ve lint temiz; simülatörde 5 sekme |
| 2 | Model ve hesaplar | Modeller, depo, §10'daki hesaplar; önce test | §13'ün model testleri yeşil |
| 3 | Tasarım sistemi ve Garaj | `UI/` parçaları; ilk açılış; araç formu ve katalog; araç menüsü; Garaj; tür seçimi; kayıt formu ve detayı; kilometre girişi ve geçmişi; demo veri | Demo veriyle Garaj ve akışlar maketlerle eşleşiyor (tr/en, açık/koyu) |
| 4 | Hatırlatmalar | Bildirim servisi, plan uygulama, Ayarlar'da saat, izin uyarısı, bildirimden araca geçiş | Simülatörde yakın tarihli kayıtla bildirim düşüyor ve doğru aracı açıyor |
| 5 | Geçmiş ve Masraflar | İki sekme, arama, kategori kayıtları | Demo veriyle maketlerle eşleşiyor |
| 6 | Belgeler | İçe alma (tarama, fotoğraf, dosya), belge formu, önizleme, kayda bağlama | Üç kaynaktan belge eklenip önizleniyor |
| 7 | Pro | `PremiumStore`, Pro ekranı, araç sınırı, PDF ve CSV dışa aktarma | StoreKit testiyle satın alma, geri yükleme ve kapılar çalışıyor |
| 8 | Son rötuşlar | Ayarlar'ın kalanı, Türkçe çeviri turu ve eski anahtar temizliği, koyu mod, Dynamic Type, VoiceOver, gizlilik manifesti, cihazda deneme | §1'in başarı ölçütleri |

## 16. CLAUDE.md'de değişecekler

- **Mimari:** `MotloKit` yerine tek hedef + `motloTests`; klasörler ve bağımlılık yönü (§8).
- **Hatırlatmalar:** "30, 7 ve 1 gün önce ve bitiş günü, varsayılan 09:00".
- **Süre önerisi:** "İlkinde her tür için 1 yıl"; "muayenede 24" notu kalkar.
- **Pro:** Fiyatlar ($14.99 yıllık + 1 hafta deneme, $2.99 aylık, $39.99 ömür boyu); Pro düşünce davranış.
- **Tasarım dili:** Gösterge; token'lar ve kurallar (§7); maketlerin yeri.
- **Kurallar:** "`MotloKit` dışına açılan her şey `public`" kalkar; "`Model/` SwiftUI/UIKit import etmez" eklenir; testler `motloTests`'te.
- **Komutlar:** `swift test` yerine `xcodebuild test … -only-testing:motloTests`.
