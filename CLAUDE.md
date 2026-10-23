# motlo

Araç sahiplerinin araçlarına ne harcadığını tuttuğu iOS uygulaması. **Her ülkede çalışır, hiçbir ülkeyi tanımadan:** ülke seçimi, plaka formatı ya da ülkeye özel kural yoktur. Ülkeye göre değişen üç şey dallanma olmadan çözülür: mesafe birimi cihazın ölçü sisteminden (km/mi; değer olduğu gibi saklanır, dönüştürülmez), para birimi araçta (varsayılanı `Locale.current.currency`), adlandırma String Catalog'da ("Tax" → "Vergi"). Marka adı her yerde küçük harfle yazılır: **motlo**. Marka mavisi `#2E6FE8` (ikon degradesi `#4B9DFD → #1E6DE9`), ikon gülen beyaz araba (`motlo/AppIcon.icon`; maskot `Mascot` asset'i. İkon kaynakları ve maketler `design/` klasöründeydi, `0a6d58c`'de git geçmişinde).

## Mimari

```
motlo/            Uygulama: giriş noktası, sekmeler (RootView), ekranlar, ikon ve asset'ler
  Model/          Vehicle, Expense, Obligation (SwiftData), MotloStore, ExpenseCategory, ObligationKind, MinorUnits, Odometer, Due, ExpenseGroups (aylara göre), metin yardımcıları
  Garage/         Seçili araç, son masrafları ve ekle düğmesi; boş garaj
  Vehicles/       Araç ekle/düzenle, para birimi seçici, kilometre girişi
  Expenses/       Masraflar listesi (arama, süzgeç), masraf ayrıntısı, masraf ekle/düzenle
  Reminders/      Hatırlatıcılar: satır, ayrıntı, ekle/düzenle/yeni dönem, yerel bildirimler
  Components/     Plaka, kart, satır, form alanı
Shared/           Biçimlendirme, renkler, kategori görünümü, String Catalog
Config/           Entitlement'lar
```

- **MVP, adım adım büyür.** Şu an iki sekme (Garaj, Masraflar), araç ekle/düzenle, masraf ekle/düzenle, kilometre girişi, hatırlatıcılar, cihazda yerel depo. Kullanıcı projeyi parça parça büyütüp her adımı anlamak istiyor; yeni bir özelliği istenmeden eklemeyin. Daha önce yazılıp kaldırılanlar git geçmişinde (`0a6d58c` ve öncesi): motlo Pro (StoreKit, paywall), Pro'ya bağlı iCloud eşitleme, Ayarlar, fiş fotoğrafı, yıl dökümü, ücretsiz plan sınırı, `MotloKit` paketi ve birim testleri.
- **Ekranlar ayrı kavramlardır, ortak olan tasarım sistemidir** (gri zemin, beyaz kartlar, aynı satır ve kategori ikonları, renk yalnızca eylemde). Bir ekranın yerleşimi ötekine kopyalanmaz.
- **Garaj (özet):** üstte kısa bir mavi şerit: solda plaka (yoksa "Plaka ekle"), sağda ayın adı ve toplamı; altında araç adı (dokununca araç menüsü: araçlar, düzenle, ekle) ve "48.900 km · Eylül ₺0". Şerit kartlarla kayar; kaybolunca üste plaka, ad ve ayın toplamıyla ince bir çubuk kayarak gelir. Altında "Hatırlatıcılar" (aracın yükümlülükleri, bitişi en yakın olan önce; boşken "Hatırlatıcı ekle"), sonra son 5 masraf ve "Tümünü gör" (Masraflar sekmesine geçer). Sağ alttaki yüzen mavi + düğmesi bir menü: Masraf, Kilometre ya da Hatırlatıcı (`OdometerEditor`: masrafsız yalnızca okuma, masraf ekranının tuş takımıyla; okuma aracı yalnızca ileri götürür). Görsel dil, son yayınlanan uygulamanınki (a4aa0b7): düz mavi başlık, gerçek plaka, gri zemin üstünde kartlar.
- **Masraflar (liste):** seçili aracın tüm masrafları, aylara göre, koyu ay başlığında toplam (bu yılın aylarında yıl yazmaz); üstte arama çubuğu (kategori ve not), altında kategori çipleri (Tümü ve aracın masrafı olan kategoriler; seçili olan koyu); birden çok araç varsa sol üstte araç düğmesi. Satır (`ExpenseRow`, Garaj'dakiyle aynı: gri kutuda kategori ikonu, başlık not ya da kategori, altında tarih ve km, sağda tutar; ok yok, tutarlar ve ay toplamı aynı sağ kenarda) ayrıntıya gider (`ExpenseDetail`: tutar, tarih, kilometre, not; Düzenle ve Masrafı sil). Son yayınlanan uygulamadaki Geçmiş ekranının yapısı.
- **Masraf ekleme** hesap makinesi gibi: ortada büyük tutar, altında uygulamanın kendi tuş takımı (`Keypad`; girdi `KeypadEntry`'de rakam rakam tutulur, metinden geri okunmaz), en altta Kaydet. Kategori tek satır çip; tarih, kilometre ve not tuşların üstünde çip. Kilometre çipi tuş takımını okumaya çevirir. Sistem klavyesi yalnızca not için açılır.
- **Hatırlatıcılar** (`Obligation`): aracın bir bitiş tarihi olan yükümlülükleri. Türler `ObligationKind`: `liabilityInsurance`, `comprehensiveInsurance`, `inspection`, `vehicleTax`, `other` (adı sahibinin); "Trafik sigortası", "Kasko", "Muayene", "MTV" String Catalog çevirisi. Kurum, poliçe no, başlangıç ve bitiş (gün öğlende saklanır), not. Ayrıntıda "Yeni dönem başlat" eski bitişten bir yıllık yeni dönem açar (dönem geçmişi tutulmaz). Bildirimler yerel: bitişten 30, 7, 1 gün önce ve son gün saat 09:00'da, aynı araçta aynı gün bitenler tek bildirimde (`Due`, `Reminders`); depo değişince yeniden kurulur, izin ilk hatırlatıcı kaydedilince istenir.
- **Kavramlar İngilizce, arayüz Türkçe/İngilizce.** Veritabanında yerel ad yok: `ExpenseCategory.tax`, `.insurance`; "Vergi", "Sigorta" String Catalog çevirisi.
- **Tutarlar** para biriminin en küçük biriminde `Int` (`MinorUnits`; sınır 10^15, toplamlar taşmaz); para birimi araçta, araçta masraf varken değişmez. Sayı alanları gruplamasız (`.grouping(.never)`): noktayla gruplayan dillerde "48.500" geri okunurken bozulur.
- **Kilometre** araçta (`Vehicle.odometer`); masrafa girilen okuma aracı yalnızca ileri götürür (`Odometer.raised`).
- **Depo** (`MotloStore`) App Group'ta (`group.com.motlo.app`), yalnızca cihazda. Modeller CloudKit kurallarına uyar (her alanın varsayılanı var ya da opsiyonel; ilişkiler opsiyonel ve `inverse` tanımlı; `unique` yok; enum'lar ham `String`), böylece eşitleme eklenince yalnızca `cloudKitDatabase` değişir.
- **Şema henüz sürümlenmiyor.** İlk App Store sürümüne kadar modeller serbestçe değişir, migration kodu yazılmaz. Yayından sonra `VersionedSchema`/`MotloSchemaV1` olarak sabitlenir.
- **Üçüncü taraf SDK yok.** App Store gizlilik etiketi "Data Not Collected" kalmalı.

## Kurallar

- Swift 6 dil modu, tam eşzamanlılık denetimi. Uygulama hedefi varsayılan olarak `MainActor`; `motlo/Model/` içindeki saf kural tipleri (`ExpenseCategory`, `MinorUnits`, `Odometer`, `String.trimmed/nonEmpty`) `nonisolated`.
- Yalnızca iPhone, iOS 17.0+, dikey. Standart bileşenler iOS 26'da Liquid Glass görünümünü kendiliğinden alır; iOS 18+/26+ API'si ancak gerçekten gerekiyorsa `if #available` ile tek yerde sarılır ve eski sürüm için sade bir karşılığı olur.
- Kod yorumları ve tanımlayıcılar İngilizce.
- Metinler String Catalog'da (`Shared/Localizable.xcstrings`; Info.plist için `motlo/InfoPlist.xcstrings`). Kaynak dil İngilizce, çeviriler katalogda. Arayüzde metin doğal dille yazılır (`Text("Garage")`), anahtar listesi ya da uygulama içi dil değiştirici yok: dil seçimi iOS'un Ayarlar › motlo › Dil ekranından.
- Renk yalnızca eylemde ve uyarıda; listeler gri tonlarda. Maskot yalnızca boş durumlarda.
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
