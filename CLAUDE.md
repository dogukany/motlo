# motlo

Araç sahiplerinin araçlarına ne harcadığını tuttuğu iOS uygulaması. **Her ülkede çalışır, hiçbir ülkeyi tanımadan:** ülke seçimi, plaka formatı ya da ülkeye özel kural yoktur. Ülkeye göre değişen üç şey dallanma olmadan çözülür: mesafe birimi cihazın ölçü sisteminden (km/mi; değer olduğu gibi saklanır, dönüştürülmez), para birimi araçta (varsayılanı `Locale.current.currency`), adlandırma String Catalog'da ("Tax" → "Vergi"). Marka adı her yerde küçük harfle yazılır: **motlo**. Marka mavisi `#2E6FE8` (ikon degradesi `#4B9DFD → #1E6DE9`), ikon gülen beyaz araba (`motlo/AppIcon.icon`, kaynakları `design/app-icon/araba/`; maskot `Mascot` asset'i, `design/expenses/car.svg`'den).

## Mimari

```
motlo/            Uygulama: giriş noktası, ekranlar, Pro (StoreKit 2), ikon ve asset'ler
  Model/          Kurallar ve veri: kategori, tutar aritmetiği, harcama özetleri (Spending),
                  ücretsiz plan, eşitleme kuralı, SwiftData modelleri, depo (MotloStore), fiş görseli
  Garage/ Expenses/ Vehicles/ Pro/ Settings/ Components/
Shared/           Biçimlendirme, renkler, kategori görünümü, bağlantılar, String Catalog
Config/           Entitlement'lar, Info.plist, StoreKit test dosyası
```

- **Şimdilik tek hedef.** Kurallar ve veri bir süre ayrı paketteydi (`MotloKit`); şu an uygulama hedefinde, `motlo/Model/` altında. Paket yapısı ve birim testleri sonra geri gelecek (eski testler git geçmişinde, `c993eb1..d2078b7`). Saf kural tipleri (`Spending`, `MinorUnits`, `FreePlan`, `SyncPolicy`, `Odometer`, `ExpenseCategory`, `String.trimmed/nonEmpty`) `nonisolated`; UI'a ve kalıcılığa dokunmazlar.
- **İki sekme:** Garaj (seçili araç: ad, plaka, kilometre ve bu ay; altında yılın dökümü ve son masraflar) ve Masraflar (tüm masraflar aylara göre, araca ve kategoriye göre süzülür). Ayarlar, Garaj'daki dişliden açılan küçük bir sayfadır. Görsel dil: `design/expenses/screens.html`.
- **Kavramlar İngilizce, arayüz Türkçe/İngilizce.** Veritabanında yerel ad yok: `ExpenseCategory.tax`, `.insurance`; "Vergi", "Sigorta" String Catalog çevirisi. Hatırlatma, yükümlülük takvimi ya da tahmini tarih yok.
- **Harcama hesapları `Spending`'de** (aylar, para birimi başına toplam, kategori dökümü). Farklı para birimleri hiçbir zaman toplanmaz: `₺3.110 + €120`.
- **Depo tek dosya, iki kip.** `MotloStore.container(cloud:)` App Group'taki (`group.com.motlo.app`) aynı dosyayı Pro'da `cloudKitDatabase: .private("iCloud.com.motlo.app")`, değilse `.none` ile açar (`SyncPolicy`). `StoreHost` Pro değişince ekranları bırakıp depoyu yeni kiple yeniden açar; CloudKit kipi açılamazsa yerel kiple açar ve Ayarlar bunu söyler.
- **motlo Pro** (`PremiumStore`): `com.motlo.app.pro.yearly` (1 hafta deneme) ve `com.motlo.app.pro.lifetime`; hangisi alınmışsa Pro. Ücretsiz planda 1 araç ve yalnızca bu cihaz; Pro'da sınırsız araç ve iCloud eşitleme. Pro bitince en eski araç dışındakiler salt okunur kalır (`FreePlan`), hiçbir veri silinmez. Masraf girmek ve fiş eklemek hiçbir zaman Pro'ya bağlanmaz. Debug build `-motloPro` argümanıyla açılırsa Pro açık olur; gerçek satın alma denemesi Xcode'da ⌘R ile (paylaşılan scheme `Config/motlo.storekit`'i kullanır).
- **Tutarlar** para biriminin en küçük biriminde `Int`; para birimi araçta, araçta masraf varken değişmez. Sayı alanları gruplamasız (`.grouping(.never)`): noktayla gruplayan dillerde "48.500" geri okunurken bozulur.
- **Fiş** `Expense.receipt`'te, `@Attribute(.externalStorage)`; `ReceiptImage.prepare` en uzun kenarı 2048 px'e indirir ve JPEG 0.7 olarak saklar. Kamera ya da Fotoğraflar.
- **Kilometre** araçta (`Vehicle.odometer`); masrafa girilen okuma aracı yalnızca ileri götürür (`Odometer.raised`).
- **SwiftData modelleri CloudKit'e uygun:** her alanın varsayılanı var ya da opsiyonel; ilişkiler opsiyonel ve `inverse` tanımlı; `unique` kısıtı yok; enum'lar ham `String` olarak saklanır, tipli erişim extension'da.
- **Şema henüz sürümlenmiyor.** İlk App Store sürümüne kadar modeller serbestçe değişir, migration kodu yazılmaz. Yayından sonra `VersionedSchema`/`MotloSchemaV1` olarak sabitlenir; sonraki değişiklikler `MotloSchemaV2` ve bir `SchemaMigrationPlan` aşamasıyla gelir. CloudKit şeması Production'a gönderildikten sonra alan silinmez ve yeniden adlandırılmaz.
- **Üçüncü taraf SDK yok** (analitik, reklam, RevenueCat…). Satın almalar StoreKit 2 ile; veri yalnızca kullanıcının özel iCloud veritabanına gider; App Store gizlilik etiketi "Data Not Collected" kalmalı.

## Kurallar

- Swift 6 dil modu, tam eşzamanlılık denetimi. Uygulama hedefi varsayılan olarak `MainActor`; `motlo/Model/` içindeki saf kural tipleri `nonisolated`.
- Yalnızca iPhone, iOS 17.0+, dikey. Standart bileşenler iOS 26'da Liquid Glass görünümünü kendiliğinden alır; iOS 18+/26+ API'si ancak gerçekten gerekiyorsa `if #available` ile tek yerde sarılır ve eski sürüm için sade bir karşılığı olur.
- Kod yorumları ve tanımlayıcılar İngilizce.
- Metinler String Catalog'da (`Shared/Localizable.xcstrings`; Info.plist için `motlo/InfoPlist.xcstrings`). Kaynak dil İngilizce, çeviriler katalogda. Arayüzde metin doğal dille yazılır (`Text("Garage")`), anahtar listesi ya da uygulama içi dil değiştirici yok: dil seçimi iOS'un Ayarlar › motlo › Dil ekranından.
- Renk yalnızca eylemde ve uyarıda; döküm ve listeler gri tonlarda. Maskot yalnızca boş durumlarda, Ayarlar'daki Pro satırında ve Pro ekranında.
- Yeni kod eklemeden önce `swiftlint` temiz kalmalı.

## Komutlar

```bash
swiftlint                                      # lint, repo kökünden
xcodebuild -project motlo.xcodeproj -scheme motlo -destination 'generic/platform=iOS' -allowProvisioningUpdates build
# String Catalog'ları koddan eşitler. Xcode'da build bunu kendisi yapar; komut satırı build'i yapmaz.
xcodebuild -exportLocalizations -project motlo.xcodeproj -localizationPath build/l10n -exportLanguage tr
```

Simülatör: günlük çalışma iPhone 18 Pro, iOS 27 (`1CF425A8-239C-4001-BF72-D69694FDA3FE`). Başka cihaz ve sürümlere mağaza gönderiminden önce bakılır; aynı anda başka simülatörler de açık olabilir, komutlarda cihaz her zaman açıkça verilir. iCloud eşitlemesi simülatörde güvenilir değildir; gerçek cihazda denenir.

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

- Bundle ID `com.motlo.app`, App Group `group.com.motlo.app`, iCloud container `iCloud.com.motlo.app`, takım `NKULW643BF`. Önceki kimlik `com.app.motlo`'ydu (TestFlight build 3'e kadar); proje yayında olmadığı için App Store Connect'te bu yeni kimlikle sıfırdan bir uygulama kaydı açılır, eski TestFlight geçmişi taşınmaz.
- iCloud container ve CloudKit yeteneği Developer hesabında `com.motlo.app` kimliğine eklenir; yayından önce CloudKit Console'da şema Development'tan Production'a gönderilir.
- `MARKETING_VERSION` ve `CURRENT_PROJECT_VERSION` proje seviyesinde tanımlı. `CURRENT_PROJECT_VERSION` TestFlight'a her yüklemede artırılır (yeni bundle ID ile 1'den başlar).
- Uygulama içi satın alma ürünleri App Store Connect'te yukarıdaki kimliklerle açılır: bir abonelik grubunda yıllık (1 haftalık ücretsiz deneme), ayrıca tek seferlik ömür boyu. `Config/motlo.storekit`'teki fiyatlar yalnızca yerel test için.
- Web sitesi ayrı repoda: `~/Documents/motlo-web` (Vercel, motlo.app). Gizlilik, koşullar ve destek sayfaları orada; uygulamadaki veri pratiği değişirse `/privacy` da güncellenir (Pro'da iCloud eşitleme eklendiği için gözden geçirilmeli).
