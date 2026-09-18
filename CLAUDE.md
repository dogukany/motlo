# motlo

Araç sahiplerinin muayene, sigorta, vergi ve bakım tarihlerini takip eden iOS uygulaması. Marka adı her yerde küçük harfle yazılır: **motlo**. Marka rengi mavi (`#0D94FF → #0081F6`), ikon gülen beyaz araba (`motlo/AppIcon.icon`, kaynakları `design/app-icon/araba/`).

## Mimari

```
motlo/            Uygulama hedefi: yalnızca giriş noktası, ekranlar, ikon ve asset'ler
MotloKit/         Yerel Swift paketi — iş kuralları ve veri, Mac'te test edilir
  MotloDomain     Saf Swift: kavramlar, ülke kuralları, vade hesabı (UI/kalıcılık bilmez)
  MotloData       SwiftData modelleri ve depo kurulumu (MotloStore)
```

- **Global veri modeli.** Veritabanında "MTV", "Kasko" gibi yerel kavram yok: `RecordKind.tax`, `InsuranceCoverage.comprehensive`. Ülkeye özgü adlar, takvimler ve varsayılan aralıklar `CountryRules`'ta (`TurkeyRules`, `GenericRules`). Yeni ülke = yeni `CountryRules`, kayıt yapısı değişmez.
- **Hatırlatmalar hesaplanır, saklanmaz.** `DueCalculator` kayıtlardan sıradaki yükümlülük ve bakımları üretir; ekranlar, widget'lar ve bildirim planlama aynı sonucu kullanır.
- **Tutarlar** para biriminin en küçük biriminde `Int` + `currencyCode`.
- **SwiftData modelleri CloudKit'e uygun:** her alanın varsayılanı var ya da opsiyonel; ilişkiler opsiyonel ve `inverse` tanımlı; `unique` kısıtı yok; enum'lar ham `String` olarak saklanır, tipli erişim extension'da. iCloud senkronizasyonu açılınca yalnızca `MotloStore`'daki `cloudKitDatabase` değişir.
- **Migration yok.** Mağazada sürüm yokken şema serbestçe değişir; ilk sürümden sonra değişiklik gerekirse o anki modeller `VersionedSchema` V1 olarak sabitlenir.
- **Üçüncü taraf SDK yok** (analitik, reklam, RevenueCat…). Satın almalar StoreKit 2 ile; App Store gizlilik etiketi "Data Not Collected" kalmalı.

## Kurallar

- Swift 6 dil modu, tam eşzamanlılık denetimi. Uygulama hedefi ve `MotloData` varsayılan olarak `MainActor`; `MotloDomain` nonisolated ve `Sendable`.
- Yalnızca iPhone, iOS 17.0+, dikey. Standart bileşenler iOS 26'da Liquid Glass görünümünü kendiliğinden alır; iOS 18+/26+ API'si ancak gerçekten gerekiyorsa `if #available` ile tek yerde sarılır ve eski sürüm için sade bir karşılığı olur.
- Kod yorumları Türkçe, tanımlayıcılar İngilizce.
- Metinler String Catalog'da (`motlo/Localizable.xcstrings`, paket için `MotloKit/Sources/MotloDomain/Localizable.xcstrings`). Kaynak dil İngilizce, çeviriler katalogda. Arayüzde metin doğal dille yazılır (`Text("Garage")`), anahtar listesi ya da uygulama içi dil değiştirici yok: dil seçimi iOS'un Ayarlar › motlo › Dil ekranından.
- `MotloKit` dışına açılan her şey `public`; testler yalnızca public API'yi kullanır.
- Kural değişikliği = test. `DueCalculator` ve `CountryRules` için `MotloKit/Tests` altında Swift Testing.
- Yeni kod eklemeden önce `swiftlint` temiz kalmalı.

## Komutlar

```bash
cd MotloKit && swift test                      # iş kuralı ve veri testleri (Mac)
swiftlint                                      # lint, repo kökünden
xcodebuild -project motlo.xcodeproj -scheme motlo -destination 'generic/platform=iOS' build
# String Catalog'ları koddan eşitler. Xcode'da build bunu kendisi yapar; komut satırı build'i yapmaz.
xcodebuild -exportLocalizations -project motlo.xcodeproj -localizationPath build/l10n -exportLanguage tr
```

Cihaza kurma (geliştiricinin iPhone'u):

```bash
xcodebuild -project motlo.xcodeproj -scheme motlo -configuration Debug -destination 'id=00008140-00046C100E39801C' -allowProvisioningUpdates build
xcrun devicectl device install app --device 00008140-00046C100E39801C ~/Library/Developer/Xcode/DerivedData/motlo-*/Build/Products/Debug-iphoneos/motlo.app
xcrun devicectl device process launch --terminate-existing --device 00008140-00046C100E39801C com.app.motlo
```

## Yayın

- Bundle ID `com.app.motlo`, takım `NKULW643BF`.
- `CURRENT_PROJECT_VERSION` TestFlight'a her yüklemede artırılır (son yüklenen: 3).
- Web sitesi ayrı repoda: `~/Documents/motlo-web` (Vercel, motlo.app). Gizlilik, koşullar ve destek sayfaları orada; uygulamadaki veri pratiği değişirse `/privacy` da güncellenir.
