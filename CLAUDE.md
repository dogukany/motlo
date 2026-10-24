# motlo

Araç sahiplerinin araçlarına ne harcadığını tuttuğu iOS uygulaması. **Her ülkede çalışır, hiçbir ülkeyi tanımadan:** ülke seçimi, plaka formatı ya da ülkeye özel kural yoktur. Ülkeye göre değişen üç şey dallanma olmadan çözülür: mesafe birimi cihazın ölçü sisteminden (km/mi; değer olduğu gibi saklanır, dönüştürülmez), para birimi araçta (varsayılanı `Locale.current.currency`), adlandırma String Catalog'da ("Tax" → "Vergi"). Marka adı her yerde küçük harfle yazılır: **motlo**. Marka mavisi `#2E6FE8` (ikon degradesi `#4B9DFD → #1E6DE9`), ikon sağ alttan kadraja giren, göz kırpan beyaz araba (`motlo/AppIcon.icon`: onaylanan görselden izlenmiş katmanlar, renk geçişleri görselden ölçülü: canlı mavi zemin, beyaz gövde (altta çok hafif soğuk gölge), koyu lacivert cam (sol üstte yansıma) ve yüz; göz kırpan göz simetrik, kenara değmez; maskot `Mascot` asset'i. İkon kaynakları ve maketler `design/` klasöründeydi, `0a6d58c`'de git geçmişinde).

## Mimari

```
motlo/            Uygulama: giriş noktası, sekmeler (RootView), ekranlar, ikon ve asset'ler
  Model/          Vehicle, Expense, Policy, Reminder, OdometerReading, Attachment, Trip, VehicleDocument (SwiftData), MotloStore (MotloSchemaV1, göç planı), Upcoming (yaklaşanlar), Due, ExpenseCategory, MinorUnits, ExpenseGroups (aylara göre), metin yardımcıları
  Garage/         Seçili aracın özeti (kilometre, dikkat, sigorta, son kayıtlar) ve ekle düğmesi; boş garaj
  Vehicles/       Araç ekle/düzenle, para birimi seçici, kilometre girişi
  Expenses/       Kayıtlar listesi (masraflar ve kilometre okumaları, ay kartları, çip süzgeci), masraf ayrıntısı, masraf ekle/düzenle
  Trips/          Yolculuklar sekmesi (dünya haritası), yolculuk ayrıntısı (rota haritası), ekle/düzenle/bitir, yer arama
  Documents/      Belgeler listesi (Garaj'daki Belgeler'in "Tümü"sü: evraklar, güncel poliçeler, dosyalar), evrak formu ve ayrıntısı
  Settings/       Ayarlar sekmesi (araçlar, dil ve bildirimler iOS Ayarları'na, hakkında)
  Search/         Arama sekmesi (bütün araçlarda yolculuk, masraf, poliçe, hatırlatıcı)
  Policies/       Poliçe ayrıntısı (dönem geçmişi, yenile) ve ekle/düzenle/yenile
  Reminders/      Hatırlatıcı listesi, ayrıntısı ve ekle/düzenle; yerel bildirimler (`Notifications`)
  Attachments/    Dosya ekleme (tara, Fotoğraflar, Dosyalar), Quick Look, ayrıntı ve form bölümleri
  Components/     Plaka, kart, satır, form alanı
Shared/           Biçimlendirme, renkler, kategori görünümü, String Catalog
Config/           Entitlement'lar (App Group, iCloud/CloudKit, push), Info.plist eki (remote-notification)
```

- **MVP, adım adım büyür.** Şu an dört sekme (Garaj, Kayıtlar, Yolculuklar, Ayarlar) ve en sağda ayrı duran Arama, araç ekle/düzenle, masraf ekle/düzenle, kilometre girişi, belgeler ve hatırlatmaları, iCloud ile eşitlenen depo. Kullanıcı projeyi parça parça büyütüp her adımı anlamak istiyor; yeni bir özelliği istenmeden eklemeyin. Daha önce yazılıp kaldırılanlar git geçmişinde (`0a6d58c` ve öncesi): motlo Pro (StoreKit, paywall), Pro'ya bağlı iCloud eşitleme, fiş fotoğrafı, yıl dökümü, ücretsiz plan sınırı, `MotloKit` paketi ve birim testleri.
- **Ekranlar ayrı kavramlardır, ortak olan tasarım sistemidir** (gri zemin, beyaz kartlar, aynı satır ve kategori ikonları, renk yalnızca eylemde). Bir ekranın yerleşimi ötekine kopyalanmaz.
- **Garaj (özet):** düz mavi başlık (alt kenarı düz, köşe yuvarlatılmaz), kaydırınca çubuğun altına kayıp kapanır: başlık `ScrollView`'un ilk öğesi, mavi çubuk (`toolbarBackground`) sabit; kapanırken içerik solar, kapanınca çubuğun ortasında küçük kilometre belirir (dokununca `OdometerEditor`). Bırakınca yarıda kalmaz, açık ya da kapalıya oturur (`HeaderSnap`, `scrollTargetBehavior`); sayfa en az ekran artı başlık boyu uzundur ki az kartta da tam kapansın. Aşağı çekince mavi uzar, gri görünmez. Kaydırma çubuğu gizli. Üstü gerçek navigasyon çubuğu (mavi zeminli): solda araç adı ve çift ok, altında küçük model yılı (`Vehicle.subtitle`; araç menüsü: araçlar, düzenle, ekle), sağda + (`AddMenu`, öbür sekmelerdekiyle aynı yerde ama mavi balon değil, açık bir daire). Altında solda plaka (`PlateView(outlined: false)`, çerçevesiz beyaz; yoksa "Plaka ekle"), sağda "Kilometre ✎" etiketi, büyük değer (birim soluk) ve altında son okumanın günü ve varsa "bu ay +1.240 km" (`odometerDate`, `distance(inMonthOf:)`); tamamı `OdometerEditor`'ı açar. İnce çizginin altında solda bu ay ve geçen ay yan yana, sağda (kilometrenin hizasında) bu yıl; küçük ad üstte, tutar altta (bu yıl ortada üç sütun beğenilmedi). Ad, plaka, ay toplamları, kartlar ve + aynı 16pt kenarda. Durum çubuğu mavinin üstünde beyaz (`LightStatusBar`: iOS 26+ SwiftUI durum çubuğu stilini uygulamadığı için kök denetleyicinin stilini Garaj görünürken açık yapar). Kartlar etiketleri kartın içinde: yolculuk sürüyorsa "Yolda" (`TripRow` ve "Bitir"); "Yaklaşanlar" (süresi geçmiş ya da 30 gün / 1.000 km içindekiler renkli ve tek eylemli: "Yapıldı", "Yenile"; ardından toplam 3 satıra kadar sıradakiler, sessiz gri; "Tümü" `RemindersList`'e); "Belgeler" aracın evrakları (ruhsat önce, en çok 3, bitiş tarihi yaklaşınca renkli; poliçeler zaten Yaklaşanlar'da; "Tümü" `DocumentsList`: evraklar, poliçeler, dosyalar); "Son kayıtlar" (masraflar ve masrafsız okumalar, son 5; "Tümü" Kayıtlar sekmesine). Boş kartlarda `EmptyRow` (başlık, açıklama, tek mavi eylem). 2026-10-24'teki "senior" yeniden tasarımın (tek mavi kart, kartın dışında bölüm başlıkları, haplar) yerine bu yapı kaldı; kenardan kenara, alt köşeleri yuvarlak, çubuksuz başlık da denendi, beğenilmedi.
- **Kayıtlar (liste, ikinci sekme):** seçili aracın tüm masrafları ve masrafsız kilometre okumaları tek akışta (Drivvo/Fuelio gibi). Büyük başlığın altında çipler (Tümü, okuma varsa Kilometre, aracın masrafı olan kategoriler; seçili olan koyu; kartlarla aynı kenarda), sonra her ay bir kart (`CardSection`, Garaj'daki kartlarla aynı): kartın etiket satırında ay adı (bu yılın aylarında yıl yazmaz) ve ayın toplamı (yalnızca masraflar), altında satırlar; silme bağlam menüsünden. Birden çok araç varsa sol üstte araç düğmesi (`VehicleMenu`). Satır (`ExpenseRow`, Garaj'dakiyle aynı: gri kutuda kategori ikonu, başlık not ya da kategori, altında tarih ve km, sağda tutar; ok yok) ayrıntıya gider (`ExpenseDetail`: tutar, tarih, kilometre, not; Düzenle ve Masrafı sil). Son yayınlanan uygulamadaki Geçmiş ekranının yapısı.
- **Yolculuklar (üçüncü sekme):** MileIQ gibi GPS kaydı yok, yolculuk elle yazılır. Yolda olan en üstte "Yolda" kartında, ötekiler yıl yıl kartlarda (etiket satırında yılın yolculuk masrafı). Satır (`TripRow`): ad ya da "Ankara → İzmir", tarih ("24 Eki tarihinden beri" ya da aralık) ve mesafe, sağda masraf toplamı. Ayrıntı (`TripDetail`): iki ucu da haritadaysa en üstte harita (`TripMap`: başlangıç ve bitiş işaretleri, Apple Haritalar'ın araç rotası mavi; rota bulunamazsa kesikli büyük daire çizgisi), toplam, başlangıç/bitiş saati, kilometreler ve mesafe, "Yolculuğu bitir", masrafları ve "Masraf ekle", Düzenle, Sil (masraflar kalır). Form (`TripEditor`): Nereden, Nereye (her biri `PlacePicker` açar: yazdıkça Apple Haritalar önerileri (`MKLocalSearchCompleter`), seçilen yerin adı ve koordinatı saklanır; ya da "“…” olarak kullan" ile yazıldığı gibi, haritasız; konum izni yok), başlangıç (tarih ve saat), "Bitti" anahtarı ve bitiş, başlangıç ve bitiş kilometresi (yeni yolculukta başlangıç aracın kilometresi), ad, not. Listenin üstünde haritada bulunmuş yolculukların dünya haritası (`TripsMap`: her yolculuk başlangıçtan bitişe büyük daire çizgisi, başlangıçta nokta, bitişte bayrak; yoldaki kesikli); küçük kart durağan, dokununca tam ekran (`TripsMapScreen`), bayrak yolculuğu açar.
- **Belgeler (`DocumentsList`, Garaj'dan):** aracın evrakları (`VehicleDocument`, ruhsat önce; `DocumentRow`, ayrıntı `DocumentDetail`),  güncel poliçeleri (`PolicyRow`, ayrıntıya gider) ve poliçelere ya da masraflara eklenmiş bütün dosyalar, en yeni önce, her biri neye ait olduğu ve tarihiyle; dokununca Quick Look. Dosya kendi kaydından eklenir (dosya yalnızca bir masrafa ya da poliçeye aittir).
- **Ayarlar (dördüncü sekme):** araçlar (dokununca düzenle, Araç ekle); Dil ve Bildirimler iOS Ayarları'ndaki motlo sayfasını açar (uygulama içi dil seçici yok); Hakkında: motlo.app/privacy, /terms, /support, sürüm.
- **Sekme simgeleri** tek aileden, çubukta dolu: araba, belge (`doc.text`), konum oku (`location`, yolculukların her yerinde aynı), dişli. Ağır bloklar (dolu liste, harita) ve ince çizgi seti beğenilmedi.
- **Arama (sekme, en sağda ayrı):** `Tab(role: .search)` içinde `.searchable` (TabView'a konursa alan bütün sekmelerin navigasyon çubuğuna sızar), iOS 27 için TabView'da `.tabViewSearchActivation(.searchTabSelection)` (yoksa iOS 27 aramayı çubuğun içine alır). Bütün araçlarda yolculuk (ad, yerler, not), poliçe, hatırlatıcı ve masraf (kategori, not, poliçe, yolculuk) bulur.
- **Ekleme ekranları** (+ menüsünden açılan her sheet) iOS'un yerleşik form düzeni (`Form`): Vazgeç ve Kaydet üstte, en önemli değer en üstte büyük (masrafta tutar, kilometrede okuma), ayrıntılar bölümlerde (kategori ve tarih sistem seçicileriyle, kilometre ve not), dosyalar kendi bölümünde. Sayılar `NumberField` ile yazıldığı gibi tutulur ve yazarken okunur; Kaydet değer girilince açılır. + menüsü (`AddMenu`; Garaj ve Kayıtlar'da navigasyon çubuğunun sağında aynı düğme, iOS'taki "yeni" yeri; Yolculuklar'da aynı yerde doğrudan yeni yolculuk) kullanıcının diliyle: Masraf, Kilometre, Yolculuk (yolda olan varsa "Yolculuğu bitir"), sonra "Hatırlat" altında Sigorta poliçesi, Muayene, Vergi, Bakım, Diğer (MTV gibi bir vergi Vergi türünde hatırlatıcıdır; ödemesi Vergi kategorisinde masraf).
- **Veri modeli** (rakiplerin yapısına göre; kavramlar jenerik, yerel adlar String Catalog'da):
  - `Vehicle`: araç ve para birimi. Masrafları, poliçeleri, hatırlatıcıları ve okumaları onunla silinir.
  - `Expense`: ödenen her şey; isteğe bağlı kilometre, not, dosyalar. Poliçe primi de bir masraftır (`.insurance`, `Expense.policy` ile bağlı), toplamlar onu bir kez sayar; poliçe silinince prim masraflarda kalır.
  - `Policy`: bir dönemlik sigorta (`PolicyCoverage`: `liability` "Trafik sigortası", `comprehensive` "Kasko", `other`); ad, sigortacı, poliçe no, başlangıç/bitiş (gün öğlende), prim, hatırlatma, not, dosyalar. Yenilemek eskisini değiştirmez, bitişinden başlayan yeni bir `Policy` ekler; aynı türde daha geç başlayan varsa eskisi "yenilendi" sayılır ve ayrıntıda "Önceki dönemler"de görünür.
  - `Reminder`: yapılacak iş, belge değil (`ReminderKind`: `inspection`, `tax`, `service`, `other`); son tarih ve/veya kilometre, hangisi önce gelirse; tekrar ay ve/veya km. Dosyası yok. "Yapıldı" masraf ekranını açar (`ExpenseEditor(completing:)`: kategori türden gelir, `Reminder.expenseCategory`; fiş ya da rapor o masrafa eklenir); masraf kaydedilince tekrarlıysa o günden ve o kilometreden bir sonrakine geçer (aralığı olmayan sınır düşer), değilse `completedAt` ile kapanır.
  - `OdometerReading`: masrafsız okuma. Aracın kilometresi hesaplanır: okumaların, masraf okumalarının ve yolculuk okumalarının en büyüğü (`Vehicle.odometer`); yalnızca eklenir, iki cihaz birbirinin üstüne yazmaz. Araç formunda düşük değer, görünen ayrı okumayı düzeltir.
  - `Trip`: yolculuk: ad, nereden/nereye (metin, haritalar için isteğe bağlı koordinatlar), başlangıç/bitiş zamanı (bitişsiz = yolda), başlangıç/bitiş kilometresi, not. Masraf isteğe bağlı olarak yolculuğa bağlıdır (`Expense.trip`); yolculuğun toplamı masraflarından hesaplanır, yolculuk silinince masraflar kalır. Yoldayken eklenen masraf o yolculukla açılır (formda "Yolculuk" seçicisi, "Yok" seçilebilir). Yolculuğun kilometreleri de aracın kilometresine sayılır.
  - `VehicleDocument`: poliçe olmayan evrak (`DocumentKind`: `registration` "Ruhsat", `other` adını sahibi yazar); numara, isteğe bağlı geçerlilik bitişi (gün öğlende), not, dosyalar. Form `DocumentEditor` (+ menüsünde "Belge"; ruhsat yoksa ruhsatla açılır).
  - `Attachment`: tek bir masrafa, poliçeye ya da evraka ait dosya (veri `.externalStorage`, tür UTI); sahibiyle silinir. Masraf ekranındaki "Fiş" çipinden ya da ayrıntılardan eklenir.
  - Bildirimler yerel (`Notifications`, `Due`): hatırlatması açık güncel poliçelerin bitişi ve tarihli açık hatırlatıcılar için 30, 7, 1 gün önce ve günü 09:00'da, aynı araçta aynı gün olanlar tek bildirimde; depo değişince yeniden kurulur, izin ilk hatırlatma kurulurken istenir. Yalnızca kilometreli hatırlatıcı bildirim kurmaz, Garaj'da görünür.
- **Kavramlar İngilizce, arayüz Türkçe/İngilizce.** Veritabanında yerel ad yok: `ExpenseCategory.tax`, `.insurance`; "Vergi", "Sigorta" String Catalog çevirisi.
- **Tutarlar** para biriminin en küçük biriminde `Int` (`MinorUnits`; sınır 10^15, toplamlar taşmaz); para birimi araçta, araçta masraf varken değişmez. Sayı alanları gruplamasız (`NumberField`, `.grouping(.never)`): noktayla gruplayan dillerde "48.500" geri okunurken bozulur.
- **Depo** (`MotloStore`) App Group'ta (`group.com.motlo.app`), sahibinin iCloud özel veritabanıyla eşitlenir (`iCloud.com.motlo.app`). iCloud kurulamazsa aynı dosya eşitlemesiz açılır; veri bölünmez. Modeller CloudKit kurallarına uyar (her alanın varsayılanı var ya da opsiyonel; ilişkiler opsiyonel ve `inverse` tanımlı; `unique` yok; enum'lar ham `String`).
- **Şema sürümlü** (`MotloSchemaV1`, `MotloMigrationPlan`). İlk yayına kadar uygulama sıfırdan yazılıyor: eski veri taşınmaz, V1 doğrudan düzenlenir (önceki depo ancak uygulama silinip kurulunca açılır; simülatörde `xcrun simctl uninstall`). Yayından sonra modelde her değişiklik yeni bir `VersionedSchema` ve göç adımıdır, önceki sürümün modelleri onun içine iç içe kopyalanıp dondurulur. Debug da whole-module derlenir (`SWIFT_COMPILATION_MODE = wholemodule`): dosya gruplarıyla derlemede Swift, @Model sınıflarının `Hashable` uyumunu ara sıra görmüyor ("requires that 'Reminder' conform to 'Hashable'"); hata yine çıkarsa DerivedData temizlenir.
- **Üçüncü taraf SDK yok.** App Store gizlilik etiketi "Data Not Collected" kalmalı.

## Kurallar

- Swift 6 dil modu, tam eşzamanlılık denetimi. Uygulama hedefi varsayılan olarak `MainActor`; `motlo/Model/` içindeki saf kural tipleri (`ExpenseCategory`, `PolicyCoverage`, `ReminderKind`, `UpcomingItem`, `MinorUnits`, `Due`, `String.trimmed/nonEmpty`) `nonisolated`.
- Yalnızca iPhone, iOS 17.0+, dikey. Standart bileşenler iOS 26'da Liquid Glass görünümünü kendiliğinden alır; iOS 18+/26+ API'si ancak gerçekten gerekiyorsa `if #available` ile tek yerde sarılır ve eski sürüm için sade bir karşılığı olur.
- Kod yorumları ve tanımlayıcılar İngilizce.
- Metinler String Catalog'da (`Shared/Localizable.xcstrings`; Info.plist için `motlo/InfoPlist.xcstrings`). Kaynak dil İngilizce, çeviriler katalogda. Arayüzde metin doğal dille yazılır (`Text("Garage")`), anahtar listesi ya da uygulama içi dil değiştirici yok: dil seçimi iOS'un Ayarlar › motlo › Dil ekranından.
- **Renk yalnızca eylemde ve uyarıda; listeler gri tonlarda.** Marka mavisi başlıkta ve eylemlerde; yaklaşan işler turuncu (`Color.attention`), geçmişler kırmızı (`Color.overdue`). Soğuk nötrler (`Color.canvas`, `surface`, `tile`, `ink`, `inkMuted`). Kartın etiketi kartın içinde küçük ve soluk, "Tümü" aynı satırda sağda mavi (`CardSection`). Satır ikonu gri kutuda koyu sembol (`RowIcon`); kategori renkleri yok. Dönemler ince mavi çubukla (`PeriodBar`). Kardeş uygulama walti'nin ölçülü havası örnek alınır ama renkli kategorileri ve sıcak paleti kopyalanmaz. Maskot yalnızca boş durumlarda.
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
