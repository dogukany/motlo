# motlo

Araç sahiplerinin muayene, sigorta, vergi ve bakım tarihlerini takip eden iOS uygulaması. **Her ülkede çalışır, hiçbir ülkeyi tanımadan:** uygulamada ülke seçimi, ülke takvimi, plaka formatı ya da yükümlülük süresi tablosu yoktur. Ülkeye göre değişen üç şey vardır ve üçü de dallanma olmadan çözülür — mesafe birimi Ayarlar'da (varsayılanı cihazın ölçü sistemi), para birimi araçta (varsayılanı `Locale.current.currency`), adlandırma ise String Catalog'da ("Vehicle tax" → "Vergi", "Liability insurance" → "Trafik sigortası"). Süreler kullanıcıdan gelir: bir yükümlülüğü ikinci kez girerken form, o araçta bir öncekinin ne kadar sürdüğünü tekrar eder, ilkinde bir yıl önerir. Marka adı her yerde küçük harfle yazılır: **motlo**. Marka rengi mavi (`#4B9DFD → #1E6DE9`), ikon gülen beyaz araba (`motlo/AppIcon.icon`, kaynakları `design/app-icon/araba/`).

## Mimari

```
motlo/            Uygulama hedefi: giriş noktası, ekranlar, Pro (StoreKit 2), ikon ve asset'ler
Shared/           Biçimlendirme, renkler, String Catalog
Config/           Entitlement'lar, StoreKit test dosyası
MotloKit/         Yerel Swift paketi — iş kuralları ve veri, Mac'te test edilir
  MotloDomain     Saf Swift: kavramlar, vade ve hatırlatma hesabı (UI/kalıcılık bilmez)
  MotloData       SwiftData modelleri ve depo kurulumu (MotloStore)
```

- **Kavramlar İngilizce, arayüz Türkçe/İngilizce.** Veritabanında "MTV", "Kasko" gibi yerel adlar yok: `RecordKind.tax`, `InsuranceCoverage.comprehensive`; yerel adlar String Catalog'daki çeviriler. Ülke takvimi ya da tahmini tarih yok, yükümlülük tarihlerini kullanıcı girer. Servis, tamir ve masraf kayıtları (`RecordKind.maintenance/.repair/.expense`) tarih, kilometre, tutar, işyeri ve not alan düz kayıtlardır; arkalarında katalog ya da tahmini "sıradaki bakım" hesabı yok.
- **Hatırlatmalar hesaplanır, saklanmaz.** `DueCalculator` kayıtlardan sıradaki yükümlülükleri (muayene, sigorta, vergi) üretir; ekranlar ve bildirimler aynı sonucu kullanır. Bildirim günleri `DueItem.reminders` (30, 7 ve 1 gün önce, sabah 9); saat Ayarlar'dan değişir. Uygulama aynı araç ve güne düşenleri tek bildirimde birleştirir, en yakın 64'ü planlar ve araç verisi değiştikçe `RootView`'dan yeniden planlar.
- **App Group `group.com.motlo.app`.** Veritabanı (`MotloStore`) orada. `MotloStore` eski `group.com.app.motlo`'dan (bundle ID değişiminden önceki App Group) veriyi bir kereliğine taşır; entitlement'lardaki eski grup girdisi bu yüzden geçici olarak duruyor, herkes geçince kaldırılacak.
- **motlo Pro** (`PremiumStore`): `com.motlo.app.pro.yearly` (1 hafta deneme), `.monthly`, `.lifetime`; hangisi alınmışsa Pro. Ücretsiz planda 1 araç; Pro'da sınırsız araç, servis geçmişi PDF'i ve CSV. Hatırlatmalar, kayıtlar ve belgeler hiçbir zaman Pro'ya bağlanmaz. Debug build `-motloPro` argümanıyla açılırsa Pro açık olur; gerçek satın alma denemesi Xcode'da ⌘R ile (paylaşılan scheme `Config/motlo.storekit`'i kullanır).
- **Tutarlar** para biriminin en küçük biriminde `Int` + `currencyCode`.
- **SwiftData modelleri CloudKit'e uygun:** her alanın varsayılanı var ya da opsiyonel; ilişkiler opsiyonel ve `inverse` tanımlı; `unique` kısıtı yok; enum'lar ham `String` olarak saklanır, tipli erişim extension'da. iCloud senkronizasyonu açılınca yalnızca `MotloStore`'daki `cloudKitDatabase` değişir.
- **Şema henüz sürümlenmiyor.** İlk App Store sürümüne kadar modeller (`MotloKit/Sources/MotloData/Models.swift`) serbestçe değişir, migration kodu yazılmaz. Yayından sonra `VersionedSchema`/`MotloSchemaV1` olarak sabitlenir; sonraki değişiklikler `MotloSchemaV2` ve bir `SchemaMigrationPlan` aşamasıyla gelir.
- **Yükümlülüğün sıradaki tarihi kayıtta:** `VehicleRecord.nextDueDate` poliçe bitişi, muayene geçerliliği ya da sıradaki vergi taksiti. Form varsayılan olarak 12 ay sonrasını önerir (muayenede 24); kullanıcı düzeltir.
- **Üçüncü taraf SDK yok** (analitik, reklam, RevenueCat…). Satın almalar StoreKit 2 ile; App Store gizlilik etiketi "Data Not Collected" kalmalı.

## Kurallar

- Swift 6 dil modu, tam eşzamanlılık denetimi. Uygulama hedefi ve `MotloData` varsayılan olarak `MainActor`; `MotloDomain` nonisolated ve `Sendable`.
- Yalnızca iPhone, iOS 17.0+, dikey. Standart bileşenler iOS 26'da Liquid Glass görünümünü kendiliğinden alır; iOS 18+/26+ API'si ancak gerçekten gerekiyorsa `if #available` ile tek yerde sarılır ve eski sürüm için sade bir karşılığı olur.
- Kod yorumları ve tanımlayıcılar İngilizce.
- Metinler String Catalog'da (`Shared/Localizable.xcstrings`; Info.plist için `motlo/InfoPlist.xcstrings`); paket metin içermez. Kaynak dil İngilizce, çeviriler katalogda. Arayüzde metin doğal dille yazılır (`Text("Garage")`), anahtar listesi ya da uygulama içi dil değiştirici yok: dil seçimi iOS'un Ayarlar › motlo › Dil ekranından.
- `MotloKit` dışına açılan her şey `public`; testler yalnızca public API'yi kullanır.
- Kural değişikliği = test. `DueCalculator` ve `DueItem.reminders` için `MotloKit/Tests` altında Swift Testing.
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

- Bundle ID `com.motlo.app`, App Group `group.com.motlo.app`, takım `NKULW643BF`. Önceki kimlik `com.app.motlo`'ydu (TestFlight build 3'e kadar); proje yayında olmadığı için App Store Connect'te bu yeni kimlikle sıfırdan bir uygulama kaydı açılır, eski TestFlight geçmişi taşınmaz.
- `MARKETING_VERSION` ve `CURRENT_PROJECT_VERSION` proje seviyesinde tanımlı. `CURRENT_PROJECT_VERSION` TestFlight'a her yüklemede artırılır (yeni bundle ID ile 1'den başlar).
- Uygulama içi satın alma ürünleri App Store Connect'te yukarıdaki kimliklerle açılır: bir abonelik grubunda yıllık (1 haftalık ücretsiz deneme) ve aylık, ayrıca tek seferlik ömür boyu. `Config/motlo.storekit`'teki fiyatlar yalnızca yerel test için.
- Web sitesi ayrı repoda: `~/Documents/motlo-web` (Vercel, motlo.app). Gizlilik, koşullar ve destek sayfaları orada; uygulamadaki veri pratiği değişirse `/privacy` da güncellenir.
