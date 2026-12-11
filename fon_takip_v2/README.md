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
| "Geçmiş birikimler" ayrı bir kutu | **Gerçekleşen kâr/zarar** ortalama maliyet yöntemiyle otomatik hesaplanır |
| Her açılışta tüm veriler yeniden çekilir | Cihazda önbellek (liste 12 sa, fiyat 6 sa), çevrimdışıyken son veri gösterilir |
| — | Portföy değeri ve maliyet grafiği (1A…Tümü), fon/kategori dağılımı, günlük değişim |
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
  data/sources/       FundDataSource arayüzü + TEFAS / statik JSON / demo kaynakları
  data/repository/    Önbellekli FundRepository, cihazda saklama (PortfolioStore)
  domain/             Portföy hesapları (ortalama maliyet, gerçekleşen K/Z, zaman serisi)
  state/              Riverpod sağlayıcıları
  ui/                 Ekranlar ve bileşenler
tools/
  sync_tefas.py               TEFAS → statik JSON betiği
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

Zamanlanmış günlük güncelleme (hafta içi 21:20 TSİ) GitHub kuralı gereği yalnızca
varsayılan dalda (`main`) çalışır.

## Kendi JSON sunucunuzu kurma (önerilen kaynak)

1. Yeni bir GitHub deposu açın. `tools/sync_tefas.py` dosyasını depo köküne,
   `tools/github-actions-sync.yml` dosyasını `.github/workflows/sync.yml` olarak koyun.
2. Takip ettiğiniz fon kodlarını `funds.txt` dosyasına yazın, her satıra bir kod.
3. Settings → Pages → Source: **GitHub Actions** seçin. Actions sekmesinden iş akışını bir
   kez elle çalıştırın.
4. Uygulamada Ayarlar → **Kendi JSON sunucum** → `https://<kullanıcı>.github.io/<depo>`

Dosya biçimi `lib/data/sources/static_json_source.dart` başındaki açıklamada yazıyor.

## Bilinen sınırlar

- TEFAS uç noktaları belgelenmemiş. Geliştirme ortamından tefas.gov.tr'ye erişilemediği için
  **canlı doğrulanmadı**; istek biçimleri açık kaynak kütüphanelerden alındı ve testlerde sahte
  yanıtlarla sınandı.
- TEFAS en fazla 5 yıllık fiyat veriyor. Daha eski alımlarda birim fiyatı elle girin.
- Varlık dağılımı (`dagilimSiraliGetirT`) ve KAP raporları henüz eklenmedi.
- Android/iOS derlemesi bu ortamda denenmedi (SDK yok). `flutter test` ve web derlemesi yapıldı.
- Eski uygulamanın Hive verisi otomatik taşınmaz (farklı uygulama kimliği). İşlemleri
  yeniden girin ya da yedek JSON biçiminde içe aktarın.
