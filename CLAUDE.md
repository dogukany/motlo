# motlo

Araç sahiplerinin araçlarına ne harcadığını tuttuğu iOS uygulaması. **Her ülkede çalışır, hiçbir ülkeyi tanımadan:** ülke seçimi, plaka formatı ya da ülkeye özel kural yoktur. Ülkeye göre değişen üç şey dallanma olmadan çözülür: mesafe birimi cihazın ölçü sisteminden (km/mi; değer olduğu gibi saklanır, dönüştürülmez), para birimi araçta (varsayılanı `Locale.current.currency`), adlandırma String Catalog'da ("Tax" → "Vergi"). Marka adı her yerde küçük harfle yazılır: **motlo**. Marka mavisi `#2E6FE8` (ikon degradesi `#4B9DFD → #1E6DE9`), ikon sağ alttan kadraja giren, göz kırpan beyaz araba (`motlo/AppIcon.icon`: onaylanan görselden izlenmiş katmanlar, renk geçişleri görselden ölçülü: canlı mavi zemin, beyaz gövde (altta çok hafif soğuk gölge), koyu lacivert cam (sol üstte yansıma) ve yüz; göz kırpan göz simetrik, kenara değmez; maskot `Mascot` asset'i. İkon kaynakları ve maketler `design/` klasöründeydi, `0a6d58c`'de git geçmişinde).

## Mimari

```
motlo/            Uygulama: giriş noktası, sekmeler (RootView), ekranlar, ikon ve asset'ler
  Model/          Vehicle, Expense, Policy, Reminder, OdometerReading, Attachment (SwiftData), MotloStore (MotloSchemaV1, göç planı), Upcoming (yaklaşanlar), Due, ExpenseCategory, MinorUnits, ExpenseGroups (aylara göre), metin yardımcıları
  Garage/         Seçili aracın özeti (kilometre, dikkat, sigorta, son kayıtlar) ve ekle düğmesi; boş garaj
  Vehicles/       Araç ekle/düzenle, para birimi seçici, kilometre girişi
  Expenses/       Kayıtlar listesi (masraflar ve kilometre okumaları, ay kartları, çip süzgeci), masraf ayrıntısı, masraf ekle/düzenle
  Documents/      Belgeler sekmesi (güncel poliçeler, kayıtlara eklenmiş dosyalar)
  Settings/       Ayarlar sekmesi (araçlar, dil ve bildirimler iOS Ayarları'na, hakkında)
  Policies/       Poliçe ayrıntısı (dönem geçmişi, yenile) ve ekle/düzenle/yenile
  Reminders/      Hatırlatıcı listesi, ayrıntısı ve ekle/düzenle; yerel bildirimler (`Notifications`)
  Attachments/    Dosya ekleme (tara, Fotoğraflar, Dosyalar), Quick Look, ayrıntı ve form bölümleri
  Components/     Plaka, kart, satır, form alanı
Shared/           Biçimlendirme, renkler, kategori görünümü, String Catalog
Config/           Entitlement'lar (App Group, iCloud/CloudKit, push), Info.plist eki (remote-notification)
```

- **MVP, adım adım büyür.** Şu an dört sekme (Garaj, Kayıtlar, Belgeler, Ayarlar), araç ekle/düzenle, masraf ekle/düzenle, kilometre girişi, belgeler ve hatırlatmaları, iCloud ile eşitlenen depo. Kullanıcı projeyi parça parça büyütüp her adımı anlamak istiyor; yeni bir özelliği istenmeden eklemeyin. Daha önce yazılıp kaldırılanlar git geçmişinde (`0a6d58c` ve öncesi): motlo Pro (StoreKit, paywall), Pro'ya bağlı iCloud eşitleme, fiş fotoğrafı, yıl dökümü, ücretsiz plan sınırı, `MotloKit` paketi ve birim testleri.
- **Ekranlar ayrı kavramlardır, ortak olan tasarım sistemidir** (gri zemin, beyaz kartlar, aynı satır ve kategori ikonları, renk yalnızca eylemde). Bir ekranın yerleşimi ötekine kopyalanmaz.
- **Garaj (özet):** sektördeki bakım uygulamaları gibi kilometre ve "dikkat isteyenler" merkezde. Üstte sabit, düz mavi şerit (kaydırınca yerinden oynamaz, animasyon yok). Şeridin üstü gerçek navigasyon çubuğu (mavi zeminli): solda araç adı (dokununca araç menüsü: araçlar, düzenle, ekle), sağda + (`AddMenu`, öbür sekmelerdeki + ile aynı düğme ve yer). Altında solda plaka (yoksa "Plaka ekle"), sağda büyük kilometre ve altında "Güncelle" (`OdometerEditor`), alt kenarları hizalı; ince çizginin altında "Ekim ₺47.390  Eylül ₺0". (Dev kilometreli ve plaka-üstte denemeler beğenilmedi; bu düzen kalıyor.) Ad, plaka, ay toplamları, kartlar ve + aynı 16pt kenarda. Durum çubuğu mavinin üstünde beyaz (`LightStatusBar`: iOS 26+ SwiftUI'nin `toolbarColorScheme`'ini durum çubuğuna uygulamadığı için kök denetleyicinin stilini Garaj görünürken açık yapar). Kartlar şeridin altından kayar. Kartlar: "Yaklaşanlar" (süresi geçmiş ya da 30 gün / 1.000 km içindeki hatırlatıcılar ve poliçe bitişleri renkli ve tek eylemli: hatırlatıcıda "Yapıldı", poliçede "Yenile"; ardından toplam 3 satıra kadar sıradakiler, sessiz gri; "Tümü" `RemindersList`'e gider), "Son kayıtlar" (masraflar ve masrafsız kilometre okumaları birlikte, son 5; "Tümü" Kayıtlar sekmesine geçer). Görsel dil, son yayınlanan uygulamanınki (a4aa0b7): düz mavi başlık, gerçek plaka, gri zemin üstünde kartlar.
- **Kayıtlar (liste, ikinci sekme):** seçili aracın tüm masrafları ve masrafsız kilometre okumaları tek akışta (Drivvo/Fuelio gibi). Büyük başlığın altında çipler (Tümü, okuma varsa Kilometre, aracın masrafı olan kategoriler; seçili olan koyu; kartlarla aynı kenarda), sonra her ay bir kart (`CardSection`, Garaj'daki kartlarla aynı): kartın etiket satırında ay adı (bu yılın aylarında yıl yazmaz) ve ayın toplamı (yalnızca masraflar), altında satırlar; silme bağlam menüsünden. Birden çok araç varsa sol üstte araç düğmesi (`VehicleMenu`). Satır (`ExpenseRow`, Garaj'dakiyle aynı: gri kutuda kategori ikonu, başlık not ya da kategori, altında tarih ve km, sağda tutar; ok yok) ayrıntıya gider (`ExpenseDetail`: tutar, tarih, kilometre, not; Düzenle ve Masrafı sil). Son yayınlanan uygulamadaki Geçmiş ekranının yapısı.
- **Belgeler (üçüncü sekme):** seçili aracın güncel poliçeleri (`PolicyRow`, ayrıntıya gider) ve poliçelere ya da masraflara eklenmiş bütün dosyalar, en yeni önce, her biri neye ait olduğu ve tarihiyle; dokununca Quick Look. Dosya kendi kaydından eklenir (dosya yalnızca bir masrafa ya da poliçeye aittir).
- **Ayarlar (dördüncü sekme):** araçlar (dokununca düzenle, Araç ekle); Dil ve Bildirimler iOS Ayarları'ndaki motlo sayfasını açar (uygulama içi dil seçici yok); Hakkında: motlo.app/privacy, /terms, /support, sürüm.
- **Ekleme ekranları** (+ menüsünden açılan her sheet) iOS'un yerleşik form düzeni (`Form`): Vazgeç ve Kaydet üstte, en önemli değer en üstte büyük (masrafta tutar, kilometrede okuma), ayrıntılar bölümlerde (kategori ve tarih sistem seçicileriyle, kilometre ve not), dosyalar kendi bölümünde. Sayılar `NumberField` ile yazıldığı gibi tutulur ve yazarken okunur; Kaydet değer girilince açılır. + menüsü (`AddMenu`; Garaj, Kayıtlar ve Belgeler'de navigasyon çubuğunun sağında aynı düğme, iOS'taki "yeni" yeri) kullanıcının diliyle: Masraf, Kilometre, sonra "Hatırlat" altında Sigorta poliçesi, Muayene, Vergi, Bakım, Diğer (MTV gibi bir vergi Vergi türünde hatırlatıcıdır; ödemesi Vergi kategorisinde masraf).
- **Veri modeli** (rakiplerin yapısına göre; kavramlar jenerik, yerel adlar String Catalog'da):
  - `Vehicle`: araç ve para birimi. Masrafları, poliçeleri, hatırlatıcıları ve okumaları onunla silinir.
  - `Expense`: ödenen her şey; isteğe bağlı kilometre, not, dosyalar. Poliçe primi de bir masraftır (`.insurance`, `Expense.policy` ile bağlı), toplamlar onu bir kez sayar; poliçe silinince prim masraflarda kalır.
  - `Policy`: bir dönemlik sigorta (`PolicyCoverage`: `liability` "Trafik sigortası", `comprehensive` "Kasko", `other`); ad, sigortacı, poliçe no, başlangıç/bitiş (gün öğlende), prim, hatırlatma, not, dosyalar. Yenilemek eskisini değiştirmez, bitişinden başlayan yeni bir `Policy` ekler; aynı türde daha geç başlayan varsa eskisi "yenilendi" sayılır ve ayrıntıda "Önceki dönemler"de görünür.
  - `Reminder`: yapılacak iş, belge değil (`ReminderKind`: `inspection`, `tax`, `service`, `other`); son tarih ve/veya kilometre, hangisi önce gelirse; tekrar ay ve/veya km. Dosyası yok. "Yapıldı" masraf ekranını açar (`ExpenseEditor(completing:)`: kategori türden gelir, `Reminder.expenseCategory`; fiş ya da rapor o masrafa eklenir); masraf kaydedilince tekrarlıysa o günden ve o kilometreden bir sonrakine geçer (aralığı olmayan sınır düşer), değilse `completedAt` ile kapanır.
  - `OdometerReading`: masrafsız okuma. Aracın kilometresi hesaplanır: okumaların ve masraf okumalarının en büyüğü (`Vehicle.odometer`); yalnızca eklenir, iki cihaz birbirinin üstüne yazmaz. Araç formunda düşük değer, görünen ayrı okumayı düzeltir.
  - `Attachment`: tek bir masrafa ya da poliçeye ait dosya (veri `.externalStorage`, tür UTI); sahibiyle silinir. Masraf ekranındaki "Fiş" çipinden ya da ayrıntılardan eklenir.
  - Bildirimler yerel (`Notifications`, `Due`): hatırlatması açık güncel poliçelerin bitişi ve tarihli açık hatırlatıcılar için 30, 7, 1 gün önce ve günü 09:00'da, aynı araçta aynı gün olanlar tek bildirimde; depo değişince yeniden kurulur, izin ilk hatırlatma kurulurken istenir. Yalnızca kilometreli hatırlatıcı bildirim kurmaz, Garaj'da görünür.
- **Kavramlar İngilizce, arayüz Türkçe/İngilizce.** Veritabanında yerel ad yok: `ExpenseCategory.tax`, `.insurance`; "Vergi", "Sigorta" String Catalog çevirisi.
- **Tutarlar** para biriminin en küçük biriminde `Int` (`MinorUnits`; sınır 10^15, toplamlar taşmaz); para birimi araçta, araçta masraf varken değişmez. Sayı alanları gruplamasız (`NumberField`, `.grouping(.never)`): noktayla gruplayan dillerde "48.500" geri okunurken bozulur.
- **Depo** (`MotloStore`) App Group'ta (`group.com.motlo.app`), sahibinin iCloud özel veritabanıyla eşitlenir (`iCloud.com.motlo.app`). iCloud kurulamazsa aynı dosya eşitlemesiz açılır; veri bölünmez. Modeller CloudKit kurallarına uyar (her alanın varsayılanı var ya da opsiyonel; ilişkiler opsiyonel ve `inverse` tanımlı; `unique` yok; enum'lar ham `String`).
- **Şema sürümlü** (`MotloSchemaV1`, `MotloMigrationPlan`). Saklanmaya değer veri olduktan sonra modelde her değişiklik yeni bir `VersionedSchema` ve göç adımıdır, V1 düzenlenmez. Yayından önce CloudKit geliştirme şeması production'a gönderilir.
- **Üçüncü taraf SDK yok.** App Store gizlilik etiketi "Data Not Collected" kalmalı.

## Kurallar

- Swift 6 dil modu, tam eşzamanlılık denetimi. Uygulama hedefi varsayılan olarak `MainActor`; `motlo/Model/` içindeki saf kural tipleri (`ExpenseCategory`, `PolicyCoverage`, `ReminderKind`, `UpcomingItem`, `MinorUnits`, `Due`, `String.trimmed/nonEmpty`) `nonisolated`.
- Yalnızca iPhone, iOS 17.0+, dikey. Standart bileşenler iOS 26'da Liquid Glass görünümünü kendiliğinden alır; iOS 18+/26+ API'si ancak gerçekten gerekiyorsa `if #available` ile tek yerde sarılır ve eski sürüm için sade bir karşılığı olur.
- Kod yorumları ve tanımlayıcılar İngilizce.
- Metinler String Catalog'da (`Shared/Localizable.xcstrings`; Info.plist için `motlo/InfoPlist.xcstrings`). Kaynak dil İngilizce, çeviriler katalogda. Arayüzde metin doğal dille yazılır (`Text("Garage")`), anahtar listesi ya da uygulama içi dil değiştirici yok: dil seçimi iOS'un Ayarlar › motlo › Dil ekranından.
- **Renk yalnızca eylemde ve uyarıda; listeler gri tonlarda.** Marka mavisi başlıkta ve eylemlerde; yaklaşan işler turuncu (`Color.attention`), geçmişler kırmızı (`Color.overdue`). Soğuk nötrler (`Color.canvas`, `surface`, `tile`, `ink`, `inkMuted`). Kartın etiketi kartın içinde küçük ve soluk, "Tümü" aynı satırda sağda (`CardSection`). Satır ikonu gri kutuda koyu sembol (`RowIcon`); kategori renkleri yok. Dönemler ince mavi çubukla (`PeriodBar`). Kardeş uygulama walti'nin ölçülü havası örnek alınır ama renkli kategorileri ve sıcak paleti kopyalanmaz. Maskot yalnızca boş durumlarda.
- Yeni kod eklemeden önce `swiftlint` temiz kalmalı.

## Komutlar

```bash
swiftlint                                      # lint, repo kökünden
xcodebuild -project motlo.xcodeproj -scheme motlo -destination 'generic/platform=iOS' -allowProvisioningUpdates build
# String Catalog'ları koddan eşitler. Xcode'da build bunu kendisi yapar; komut satırı build'i yapmaz.
xcodebuild -exportLocalizations -project motlo.xcodeproj -localizationPath build/l10n -exportLanguage tr
```

Simülatör: günlük çalışma iPhone 18 Pro, iOS 27 (`1CF425A8-239C-4001-BF72-D69694FDA3FE`). Başka cihaz ve sürümlere mağaza gönderiminden önce bakılır; aynı anda başka simülatörler de açık olabilir, komutlarda cihaz her zaman açıkça verilir.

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

- Bundle ID `com.motlo.app`, App Group `group.com.motlo.app`, takım `NKULW643BF`. Önceki kimlik `com.app.motlo`'ydu (TestFlight build 3'e kadar); proje yayında olmadığı için App Store Connect'te bu yeni kimlikle sıfırdan bir uygulama kaydı açılır.
- `MARKETING_VERSION` ve `CURRENT_PROJECT_VERSION` proje seviyesinde tanımlı. `CURRENT_PROJECT_VERSION` TestFlight'a her yüklemede artırılır.
- Web sitesi ayrı repoda: `~/Documents/motlo-web` (Vercel, motlo.app). Gizlilik, koşullar ve destek sayfaları orada; uygulamadaki veri pratiği değişirse `/privacy` da güncellenir.
