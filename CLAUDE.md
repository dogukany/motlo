# motlo

Araç sahiplerinin muayene, sigorta, vergi ve bakım tarihlerini takip eden iOS uygulaması. Marka adı her yerde küçük harfle yazılır: **motlo**. Marka rengi mavi (`#0D94FF → #0081F6`), ikon gülen beyaz araba (`motlo/AppIcon.icon`, kaynakları `design/app-icon/araba/`).

## Mimari

```
motlo/            Uygulama hedefi: giriş noktası, ekranlar, Pro (StoreKit 2), ikon ve asset'ler
motloWidget/      Widget uzantısı: Sıradaki (küçük ve kilit ekranı), Yaklaşanlar (büyük, Pro)
Shared/           Uygulamayla widget'ın ortak kodu: biçimlendirme, renkler, String Catalog
Config/           Entitlement'lar, widget Info.plist'i, StoreKit test dosyası
MotloKit/         Yerel Swift paketi — iş kuralları ve veri, Mac'te test edilir
  MotloDomain     Saf Swift: kavramlar, ülke, vade ve hatırlatma hesabı (UI/kalıcılık bilmez)
  MotloData       SwiftData modelleri ve depo kurulumu (MotloStore)
```

- **Global veri modeli, ülke başına kod yok.** Veritabanında "MTV", "Kasko" gibi yerel kavram yok: `RecordKind.tax`, `InsuranceCoverage.comprehensive`; yerel adlar katalogdaki Türkçe çeviriler. `Country(code:)` para birimini ve mesafe birimini bölgeden türetir; ülke takvimi ya da tahmini tarih yok, yükümlülük tarihlerini kullanıcı girer. Bakım aralıkları ülkeye değil kaleme bağlı (`MaintenanceItem.defaultInterval`), hangisi önce gelirse.
- **Hatırlatmalar hesaplanır, saklanmaz.** `DueCalculator` kayıtlardan sıradaki yükümlülük ve bakımları üretir; ekranlar, widget'lar ve bildirimler aynı sonucu kullanır. Bildirim günleri `DueItem.reminders` (30, 7 ve 1 gün önce, sabah 9); saat Ayarlar'dan değişir. Uygulama aynı araç ve güne düşenleri tek bildirimde birleştirir, en yakın 64'ü planlar ve araç verisi değiştikçe `RootView`'dan yeniden planlar.
- **App Group `group.com.motlo.app`.** Veritabanı (`MotloStore`) ve widget'ın okuduğu ayarlar (`UserDefaults.shared`, ör. `isPro`) orada. Widget'lar gece yarısından sonra ve uygulama arka plana geçince yenilenir; bağlantıları (`AppLink`: `motlo://pro`, `motlo://vehicle/<id>`) `RootView` karşılar. `MotloStore` eski `group.com.app.motlo`'dan (bundle ID değişiminden önceki App Group) veriyi bir kereliğine taşır; entitlement'lardaki eski grup girdisi bu yüzden geçici olarak duruyor, herkes geçince kaldırılacak.
- **motlo Pro** (`PremiumStore`): `com.motlo.app.pro.yearly` (1 hafta deneme), `.monthly`, `.lifetime`; hangisi alınmışsa Pro. Ücretsiz planda 1 araç; Pro'da sınırsız araç, servis geçmişi PDF'i, büyük widget ve CSV. Hatırlatmalar, kayıtlar ve belgeler hiçbir zaman Pro'ya bağlanmaz. Debug build `-motloPro` argümanıyla açılırsa Pro açık olur; gerçek satın alma denemesi Xcode'da ⌘R ile (paylaşılan scheme `Config/motlo.storekit`'i kullanır).
- **Tutarlar** para biriminin en küçük biriminde `Int` + `currencyCode`.
- **SwiftData modelleri CloudKit'e uygun:** her alanın varsayılanı var ya da opsiyonel; ilişkiler opsiyonel ve `inverse` tanımlı; `unique` kısıtı yok; enum'lar ham `String` olarak saklanır, tipli erişim extension'da. iCloud senkronizasyonu açılınca yalnızca `MotloStore`'daki `cloudKitDatabase` değişir.
- **Şema `MotloSchemaV1` (`VersionedSchema`).** İlk App Store sürümüne kadar V1 serbestçe değişir, migration kodu yazılmaz. Yayından sonra V1 dondurulur; değişiklik `MotloSchemaV2` ve bir `SchemaMigrationPlan` aşamasıyla gelir.
- **Yükümlülüğün sıradaki tarihi kayıtta:** `VehicleRecord.nextDueDate` poliçe bitişi, muayene geçerliliği ya da sıradaki vergi taksiti. Form, aynı türdeki önceki kaydın süresini önerir (yoksa 12 ay, muayenede 24); kullanıcı düzeltebilir.
- **Üçüncü taraf SDK yok** (analitik, reklam, RevenueCat…). Satın almalar StoreKit 2 ile; App Store gizlilik etiketi "Data Not Collected" kalmalı.

## Kurallar

- Swift 6 dil modu, tam eşzamanlılık denetimi. Uygulama ve widget hedefleri ile `MotloData` varsayılan olarak `MainActor`; `MotloDomain` nonisolated ve `Sendable`.
- Yalnızca iPhone, iOS 17.0+, dikey. Standart bileşenler iOS 26'da Liquid Glass görünümünü kendiliğinden alır; iOS 18+/26+ API'si ancak gerçekten gerekiyorsa `if #available` ile tek yerde sarılır ve eski sürüm için sade bir karşılığı olur.
- Kod yorumları ve tanımlayıcılar İngilizce.
- Metinler String Catalog'da (`Shared/Localizable.xcstrings`, uygulama ve widget için tek katalog; Info.plist için `motlo/InfoPlist.xcstrings`); paket metin içermez. Kaynak dil İngilizce, çeviriler katalogda. Arayüzde metin doğal dille yazılır (`Text("Garage")`), anahtar listesi ya da uygulama içi dil değiştirici yok: dil seçimi iOS'un Ayarlar › motlo › Dil ekranından.
- `MotloKit` dışına açılan her şey `public`; testler yalnızca public API'yi kullanır.
- Kural değişikliği = test. `DueCalculator`, `DueItem.reminders` ve `Country` için `MotloKit/Tests` altında Swift Testing.
- Yeni kod eklemeden önce `swiftlint` temiz kalmalı.

## Komutlar

```bash
cd MotloKit && swift test                      # iş kuralı ve veri testleri (Mac)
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

- Bundle ID `com.motlo.app`, widget `com.motlo.app.widget`, App Group `group.com.motlo.app`, takım `NKULW643BF`. Önceki kimlik `com.app.motlo`'ydu (TestFlight build 3'e kadar); proje yayında olmadığı için App Store Connect'te bu yeni kimlikle sıfırdan bir uygulama kaydı açılır, eski TestFlight geçmişi taşınmaz.
- `MARKETING_VERSION` ve `CURRENT_PROJECT_VERSION` proje seviyesinde, uygulama ve widget aynısını kullanır. `CURRENT_PROJECT_VERSION` TestFlight'a her yüklemede artırılır (yeni bundle ID ile 1'den başlar).
- Uygulama içi satın alma ürünleri App Store Connect'te yukarıdaki kimliklerle açılır: bir abonelik grubunda yıllık (1 haftalık ücretsiz deneme) ve aylık, ayrıca tek seferlik ömür boyu. `Config/motlo.storekit`'teki fiyatlar yalnızca yerel test için.
- Web sitesi ayrı repoda: `~/Documents/motlo-web` (Vercel, motlo.app). Gizlilik, koşullar ve destek sayfaları orada; uygulamadaki veri pratiği değişirse `/privacy` da güncellenir.
