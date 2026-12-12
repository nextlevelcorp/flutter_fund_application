# Fon Takip v2

Eski `flutter_fund_application`'ın (depo kökü) yeniden yazılmış, modern hâli. Eski kod
**hiç değiştirilmedi**; bu klasör kendi başına ayrı bir Flutter projesidir.

TEFAS API'sinin durumu ve veri kaynağı seçenekleri için: **[ARASTIRMA.md](ARASTIRMA.md)**

## Eski uygulamaya göre neler yeni?

| Eski uygulama | v2 |
|---|---|
| Null-safety öncesi Dart, `charts_flutter` (terk edilmiş) | Dart 3, Flutter 3.35, Material 3, açık/koyu tema |
| Tek veri kaynağı: kapatılan SPK API'si | Değiştirilebilir kaynak: **TEFAS doğrudan**, **kendi JSON sunucunuz**, **demo** |
| Her kayıt "tutar + tarih", fona tek alım | Pay adedi + birim fiyatlı **alım/satım işlemleri**: aynı fona çoklu alım, kısmi satış |
| Portföyde fona basınca alımdan bu yana grafik | Aynısı, aşağıdan açılan panelde: **getiri % / değer** grafiği, alış-satış işaretleri, maliyet, aynı parayla altın/BIST/döviz kıyası |
| "Geçmiş birikimler" sekmesi | **Satılanlar** sekmesi: toplam gerçekleşen, kârlı satış sayısı, ortalama getiri ve süre, en iyi/kötü satış, her satış için **satıştan sonra fonun ne yaptığı** ("satmasaydınız bugün") |
| Her açılışta tüm veriler yeniden çekilir | Cihazda önbellek (liste 12 sa, fiyat 6 sa), çevrimdışıyken son veri gösterilir |
| — | Ana sayfada portföyü **altın (gram ₺), BIST 100, dolar ve euro** ile aynı grafikte kıyaslama (1A…Tümü) ve "aynı parayla bunlara yatırsaydınız" tablosu |
| — | Portföy değeri ve maliyet grafiği, dağılım, son gün değişimi |
| — | Sade, tek renkli tasarım (Inter yazı tipi), açık/koyu tema |
| — | Fon keşfi: tüm fonlar, arama, tür filtresi, dönemsel getiriye göre sıralama, izleme listesi |
| — | Fon detayı: fiyat grafiği (1H…5Y), dönemsel getiriler, fon büyüklüğü, yatırımcı sayısı, kategori sırası |
| — | En fazla 4 fonu aynı grafikte karşılaştırma |
| — | JSON yedek alma/geri yükleme, geniş ekranda yan menü |
| AdMob reklamları | Reklam yok (bkz. ARASTIRMA.md §4) |

## Çalıştırma

```bash
cd fon_takip_v2
flutter pub get
flutter run            # Android/iOS: varsayılan kaynak TEFAS (doğrudan)
flutter run -d chrome  # Web: varsayılan kaynak Demo (TEFAS tarayıcıdan CORS ile engelli)
flutter test
```

## Mimari

```
lib/
  data/models/        Fon, fiyat noktası, işlem
  data/sources/       FundDataSource arayüzü + TEFAS / statik JSON / demo kaynakları,
                      BenchmarkSource (altın, BIST 100, dolar, euro)
  data/repository/    Önbellekli FundRepository, cihazda saklama (PortfolioStore)
  domain/             Portföy hesapları (ortalama maliyet, gerçekleşen K/Z, zaman serisi,
                      zaman ağırlıklı getiri, "aynı parayla" kıyas)
  state/              Riverpod sağlayıcıları
  ui/                 Ekranlar ve bileşenler
tools/
  sync_tefas.py               TEFAS (+ altın/BIST/döviz) → statik JSON betiği
  github-actions-sync.yml     Günlük senkron + GitHub Pages için iş akışı şablonu
```

Ekranlar veriyi yalnızca `FundDataSource` arayüzü üzerinden ister. Yeni bir kaynak eklemek
için (ör. lisanslı bir veri sağlayıcı) bu arayüzü uygulayan bir sınıf yazıp
`state/providers.dart`'taki `dataSourceProvider`'a eklemek yeterli.

## Web sürümü (iPhone dahil) — GitHub Actions + Pages

Depodaki `.github/workflows/fon-takip-web.yml` iş akışı şunları yapar:
1. TEFAS'tan tüm fonların listesini ve fiyat geçmişini çeker. İlk çalıştırma 5 yıllık
   geçmişi alır; sonrakiler yalnızca eksik günleri çeker. Veri Actions önbelleğinde tutulur.
2. Flutter web uygulamasını derler ve veriyi yanına `data/` olarak koyar.
3. GitHub Pages'e yayınlar. Web uygulaması bu veriyi kendiliğinden kullanır.

Açmak için Settings → Pages → Source: **GitHub Actions** seçin. Gizli depoda Pages için
GitHub Pro gerekir. Adres: `https://<kullanıcı>.github.io/flutter_fund_application/`.
iPhone'da Safari → Paylaş → **Ana Ekrana Ekle** ile uygulama gibi açılır.

Zamanlanmış güncelleme hafta içi 21:20 TSİ'de, ertesi sabah 06:20 TSİ'de bir kez
daha çalışır; GitHub kuralı gereği yalnızca varsayılan dalda (`main`).

TEFAS her fon için ayrı istek istiyor (~2.570 istek) ve aynı IP'den çok istek gelince
bağlantıyı bir süre kesiyor. Betik bu yüzden:
- en uzun süredir güncellenmemiş fonu önce çeker (`checkedAt`), son 10 saatte
  güncellenenleri atlar; yarıda kalan iş bir sonraki çalıştırmada kaldığı yerden sürer;
- art arda 8 bağlantı hatasında 5 dk bekler, iki beklemede de düzelmezse çalıştırmayı
  bitirip kalan fonları sonraki çalıştırmaya bırakır;
- TEFAS 5xx (bakım) dönerse birkaç kez tekrar dener; fon listesi hiç alınamazsa önceki
  listeyle devam eder.

## Kendi JSON sunucunuzu kurma (önerilen kaynak)

1. Yeni bir GitHub deposu açın. `tools/sync_tefas.py` dosyasını depo köküne,
   `tools/github-actions-sync.yml` dosyasını `.github/workflows/sync.yml` olarak koyun.
2. Takip ettiğiniz fon kodlarını `funds.txt` dosyasına yazın, her satıra bir kod.
3. Settings → Pages → Source: **GitHub Actions** seçin. Actions sekmesinden iş akışını bir
   kez elle çalıştırın.
4. Uygulamada Ayarlar → **Kendi JSON sunucum** → `https://<kullanıcı>.github.io/<depo>`

Dosya biçimi `lib/data/sources/static_json_source.dart` başındaki açıklamada yazıyor.

## Piyasa karşılaştırması nasıl hesaplanıyor?

- **Grafik (Kıyasla):** Portföyün getirisi *zaman ağırlıklı* hesaplanır; yani sonradan
  eklediğiniz para getiriyi şişirmez. Böylece portföy, altın ya da dolar gibi bir göstergeyle
  aynı ölçekte (seçilen dönemin başına göre %) karşılaştırılır. Bu yüzden üstteki toplam
  kâr/zarar yüzdesinden farklı olabilir.
- **Aynı parayla:** Her fon alımınızda aynı gün aynı tutarda o göstergeden alınmış, her
  satışınızda aynı tutar çekilmiş gibi hesaplanır; bugünkü değer gösterilir.
- Veri: Yahoo Finance (USDTRY=X, EURTRY=X, XU100.IS, GC=F). Gram altın = ons (USD) × USD/TRY
  ÷ 31,1035. Web sürümünde `benchmarks.json` her gün iş akışıyla güncellenir; mobil
  uygulama doğrudan çeker. Resmî bir API değildir; kesilirse karşılaştırma gizlenir.

## Bilinen sınırlar

- TEFAS uç noktaları belgelenmemiş; haber verilmeden değişebilir.
- TEFAS en fazla 5 yıllık fiyat veriyor. Daha eski alımlarda birim fiyatı elle girin.
- Varlık dağılımı (`dagilimSiraliGetirT`) ve KAP raporları henüz eklenmedi.
- Android/iOS derlemesi bu ortamda denenmedi (SDK yok). `flutter test` ve web derlemesi yapıldı.
- Eski uygulamanın Hive verisi otomatik taşınmaz (farklı uygulama kimliği). İşlemleri
  yeniden girin ya da yedek JSON biçiminde içe aktarın.
