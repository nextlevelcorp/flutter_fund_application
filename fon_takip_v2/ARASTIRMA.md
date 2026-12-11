# TEFAS API'si olmadan fon takip uygulaması yapılabilir mi?

**Kısa cevap: Evet, teknik olarak mümkün.** Ancak "resmî API yerine ne kullanırım" sorusunun
tek bir sağlam cevabı yok. Aşağıda seçenekleri, risklerini ve bu depoda neyi neden
seçtiğimi anlatıyorum.

> Tarih: Aralık 2026. Bu notlar açık kaynak kütüphanelerin kaynak kodu ve web
> aramalarına dayanıyor. **tefas.gov.tr'ye çalıştığım ortamdan erişemedim**, bu yüzden
> aşağıdaki uç noktaları canlı bir istekle doğrulamadım. İlk iş olarak kendi
> bilgisayarınızda `python tools/sync_tefas.py --out public --codes AAK` çalıştırıp
> sonucu görün.

## 1. Ne değişti?

| Dönem | Kaynak | Durum |
|---|---|---|
| Eski uygulama | `ws.spk.gov.tr/PortfolioValues/api/...` (SPK) | Kapatıldı |
| ~2026 Nisan'a kadar | `tefas.gov.tr/api/DB/BindHistoryInfo`, `BindHistoryAllocation` (form-POST) | **Kaldırıldı** (404 / `ERR-006 Method not found`) |
| Nisan 2026 sonrası | `https://www.tefas.gov.tr/api/funds/*` (JSON-POST) | Sitenin kendi kullandığı, **belgelenmemiş** uç noktalar |

TEFAS Nisan 2026'da sitesini yeniden yazdı. Eski uç noktalar kaldırıldı. Yeni site tarayıcıda
çalışan bir uygulama (SPA) ve verisini aşağıdaki JSON uç noktalarından alıyor.
`tefas-crawler` 0.6.0 ve `borsapy` 0.11.0 bunlara geçmiş durumda:

| Uç nokta (POST, JSON gövde) | Ne verir | Örnek gövde |
|---|---|---|
| `fonFiyatBilgiGetir` | Bir fonun günlük birim fiyatları | `{"fonKodu":"AAK","dil":"TR","periyod":12}` |
| `fonGetiriBazliBilgiGetir` | **Tüm** fonlar + 1A/3A/6A/YB/1Y/3Y/5Y getiriler | `{"fonTipi":"YAT","dil":"TR","calismaTipi":2,"donemGetiri1a":"1",...}` |
| `fonBilgiGetir` | Son fiyat, fon büyüklüğü, yatırımcı sayısı, kategori sırası | `{"fonKodu":"AAK"}` |
| `fonProfilBilgiGetir` | ISIN, işlem saatleri, valör, alım/satım sınırları | `{"fonKodu":"AAK","dil":"TR"}` |
| `dagilimSiraliGetirT` | Varlık dağılımı (eski `BindHistoryAllocation`) | (bu projede kullanılmadı) |

Yanıt zarfı: `{"errorCode":…,"errorMessage":…,"resultList":[…]}`.

**Önemli kısıtlar:**

- `periyod` serbest değildir. Yalnızca `13` (1 hafta), `1`, `3`, `6`, `0` (yılbaşından beri),
  `12`, `36`, `60` (ay) kabul edilir. Başka bir değer `"Sistem Hatası!!"` döndürür.
  Tarih aralığı verilemez.
- **En fazla 5 yıl** geriye gidilebilir. 5 yıldan eski bir alımın o günkü fiyatı artık
  TEFAS'tan alınamaz; kullanıcının elle girmesi gerekir. Yeni uygulama bunu destekliyor.
- Eski API'deki "tek istekte belirli bir günün tüm fon fiyatları" özelliği yok. Fiyat geçmişi
  **fon başına bir istek** ile alınır.
- Hız sınırı: kısa sürede çok istek atınca HTTP 429 dönüyor ve engel yaklaşık 45 sn sürüyor
  (borsapy notları). Bir topluluk projesi dakikada yaklaşık 6 istek sınırından bahsediyor.
- HTML sayfaları Akamai bot korumasının arkasında (borsapy notları). JSON uç noktaları ise
  şimdilik düz HTTP istemcisiyle çalışıyor.
- Tarayıcıdan (Flutter Web) doğrudan çağrılamıyor, çünkü TEFAS CORS izni vermiyor. Mobil ve
  masaüstü uygulamalarda bu engel yok.

## 2. Seçenekler

### A) Uygulama TEFAS'a doğrudan bağlanır ("web scraping"in en hafif hâli)
Uygulama, TEFAS sitesinin kendi çağırdığı JSON uç noktalarını çağırır. HTML ayrıştırmaya
gerek yok.

- ✅ Sunucu yok, maliyet yok, kurulumu en kolay seçenek.
- ❌ Belgelenmemiş uç noktalar: Nisan 2026'da olduğu gibi bir gün daha değişirse uygulama
  bozulur ve **mağazaya yeni sürüm çıkmadan düzelmez**.
- ❌ Her kullanıcı TEFAS'a ayrı istek atar ve hız sınırına takılabilir.
- ❌ Web sürümünde çalışmaz (CORS).
- Bu projede `TefasDataSource` olarak var. İstekler sıraya alınıyor, 429 gelince bekleniyor,
  sonuçlar cihazda önbelleğe alınıyor.

### B) Kendi küçük "veri boru hattınız" + statik JSON (**önerilen**)
Günde bir kez çalışan bir betik veriyi TEFAS'tan çeker ve statik JSON dosyalarına yazar.
Dosyalar GitHub Pages, Cloudflare R2 veya Firebase Hosting gibi bir yerde yayınlanır.
Uygulama yalnızca bu dosyaları okur.

- ✅ TEFAS'a günde bir kez ve yavaşça gidilir; kullanıcı sayısı artsa da TEFAS'a giden yük artmaz.
- ✅ TEFAS değişirse yalnızca betiği düzeltirsiniz, uygulama güncellemesi gerekmez.
- ✅ Web sürümü de çalışır, uygulama hızlı açılır.
- ✅ GitHub Actions + Pages ile ücretsiz kurulabilir.
- ❌ Küçük bir bakım yükü getirir (betik kırılırsa haberiniz olmalı).
- ❌ Veriyi kendi sunucunuzdan **yeniden yayınlamış** olursunuz. Hukuki boyutu için 4. bölüme bakın.
- Bu projede `tools/sync_tefas.py`, `tools/github-actions-sync.yml` ve `StaticJsonDataSource` var.

### C) Topluluk projeleri ve üçüncü taraf API'ler
- **ofzorbaci/tefas-fon-api**: GitHub Actions ile günde iki kez güncellenen statik JSON.
  Yaklaşık 2.500 fonun 5 yıllık fiyatını veriyor; anahtar gerekmiyor, CORS açık. Kodu MIT
  lisanslı, ancak verinin TEFAS'a ait olduğunu ve yeniden yayının TEFAS koşullarına tabi
  olduğunu kendisi belirtiyor. Bir hobi projesine bağımlı olmak risklidir; B seçeneği aynı
  fikrin sizin kontrolünüzdeki hâli.
- **Fonoloji API**: anahtarla erişilen bir REST API. Ayrıntılarını (ücret, sınırlar)
  doğrulayamadım.
- **borsapy / borsa-mcp** (Python): TEFAS, KAP ve BIST verisi için hazır istemciler. Sunucu
  tarafında kullanmak için iyi bir başlangıç.

### D) KAP (kap.org.tr)
Fon bildirimleri ve **aylık portföy dağılım raporları** (PDF) burada yayımlanıyor. Günlük
fiyat için değil, "fon neye yatırım yapıyor" detayı için kullanılabilir. Topluluk projeleri
KAP'ın fon bildirim uç noktasının kimlik doğrulaması istemediğini belirtiyor. Bunu doğrulamadım.

### E) Lisanslı veri (ticari bir ürün için doğru yol)
Uygulamayı mağazada reklamla yayınlamak ticari kullanımdır (eski uygulamada AdMob vardı).
Bu durumda Takasbank'tan (TEFAS'ın işletmecisi) veri kullanım izni almak ya da lisanslı
bir veri sağlayıcıdan (Türkiye'de piyasa verisi satan kurumlar) veri satın almak gerekir.
En güvenli yol budur, ancak ücretlidir.

### F) Tarayıcı otomasyonu (Playwright/Selenium ile HTML kazıma)
- ❌ Bot koruması var, ağır ve kırılgan. JSON uç noktaları çalıştığı sürece gereksiz.
  **Önermiyorum.**

## 3. Karşılaştırma

| | Kurulum | Dayanıklılık | Maliyet | Web | Hukuki risk |
|---|---|---|---|---|---|
| A. Doğrudan TEFAS | Çok kolay | Düşük | 0 | ❌ | Orta |
| **B. Kendi statik JSON'unuz** | Orta | **Orta-Yüksek** | 0 | ✅ | Orta (yeniden yayın) |
| C. Topluluk API'si | Çok kolay | Düşük (başkasına bağlı) | 0 | ✅ | Orta |
| D. KAP | Orta | Orta | 0 | – | Düşük-Orta |
| E. Lisanslı veri | Zor | **Yüksek** | 💰 | ✅ | **Düşük** |
| F. Headless tarayıcı | Zor | Çok düşük | Sunucu | – | Yüksek |

**Önerim:**
- **Kişisel kullanım:** A ile başlayın. Sorun çıkarsa veya web sürümü isterseniz B'ye geçin.
  Uygulamada ikisi de hazır ve Ayarlar'dan seçilebiliyor.
- **Mağazada yayın, özellikle reklamlı:** B ile mimariyi kurun, ama yayından önce Takasbank'tan
  yazılı izin alın veya E'ye geçin.

## 4. Hukuki ve etik notlar (hukuki tavsiye değildir)
- Bir topluluk projesinin commit geçmişinde TEFAS'ın `robots.txt` dosyasında `/api/` yolunu
  tüm botlara kapattığı yazıyor. robots.txt'yi kendim okuyamadım.
- TEFAS'ın kullanım koşullarını okuyamadım. Verinin sahibi TEFAS/Takasbank'tır. Kişisel takip
  için kendi cihazınızdan okumak ile veriyi toplu hâlde yeniden yayınlamak veya ticari
  kullanmak farklı şeylerdir.
- İstek hızını düşük tutun, önbellek kullanın ve tanımlayıcı bir `User-Agent` gönderin
  (betikte var). Bot korumasını atlatmaya çalışmayın.
- Uygulamada "TEFAS/Takasbank/SPK ile bağlantılı değildir, yatırım tavsiyesi değildir"
  uyarısı bulunsun (Ayarlar → Hakkında'da var).

## 5. Kaynaklar
- tefas-crawler 0.6.0 kaynak kodu (PyPI): yeni uç noktalar ve `periyod` kodları
- borsapy 0.11.0 kaynak kodu (PyPI): `fonBilgiGetir`, `fonProfilBilgiGetir`, `dagilimSiraliGetirT`, 429 davranışı, Akamai notu
- [TEFAS'tan veri çekmek neden artık çalışmıyor? (2026) — fonfiyat.com.tr](https://fonfiyat.com.tr/blog/tefas-veri-cekme-neden-calismiyor)
- [kunterapps/sanal-portfoy PR #6 — TEFAS'ın yeni fon API'sine geç](https://github.com/kunterapps/sanal-portfoy/pull/6)
- [develooper1994/tefas_scraper](https://github.com/develooper1994/tefas_scraper)
- [ofzorbaci/tefas-fon-api](https://github.com/ofzorbaci/tefas-fon-api)
- [Fonoloji API dokümanı](https://fonoloji.com/api-docs)
- [saidsurucu/borsa-mcp — TEFAS araçları](https://deepwiki.com/saidsurucu/borsa-mcp/4.3-tefas-fund-tools)
- [oguzhangkckc/finance-tracker PR #4 (robots.txt notu)](https://github.com/oguzhangkckc/finance-tracker/pull/4)
- [ErdemOzbaykus/fonlu (KAP portföy raporları)](https://github.com/ErdemOzbaykus/fonlu)
- [tefasr (R) — eski BindHistoryInfo belgesi](https://rdrr.io/github/can-taslicukur/tefasr/man/historical_information.html)
