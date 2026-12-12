#!/usr/bin/env python3
"""TEFAS'tan fon verisini çekip uygulamanın okuduğu statik JSON'u üretir.

Uygulamadaki "Kendi JSON sunucum" kaynağı bu dosyaları okur:

    <out>/funds.json            tüm fonlar + dönemsel getiriler
    <out>/history/<KOD>.json    takip edilen fonların günlük fiyatları (<= 5 yıl)
    <out>/benchmarks.json       altın (gram ₺), BIST 100, USD/TRY, EUR/TRY (<= 5 yıl)

Neden? Her telefonun TEFAS'a ayrı ayrı gitmesi yerine günde bir kez, tek bir
yerden, yavaşça çekilir. TEFAS uç noktaları değişirse yalnızca bu betik
güncellenir; uygulamayı yeniden yayınlamak gerekmez.

Kullanım:
    pip install requests
    python sync_tefas.py --out public --codes AAK,TTE,IPB
    python sync_tefas.py --out public --codes-file funds.txt
    python sync_tefas.py --out public --all          # tüm fonlar: çok uzun sürer

İlk çalıştırmada her fon için 5 yıllık geçmiş (periyod=60) çekilir; sonraki
çalıştırmalarda yalnızca son 1 ay çekilip mevcut dosyayla birleştirilir.

UYARI: Bu uç noktalar TEFAS'ın web sitesinin kendi kullandığı, belgelenmemiş
uç noktalardır (Nisan 2026 site yenilemesinden sonraki hâli). Haber verilmeden
değişebilir; TEFAS robots.txt'de /api/ yolunu kapatmıştır ve kullanım
koşullarını siz değerlendirmelisiniz. İstek hızını düşük tutun.
"""

from __future__ import annotations

import argparse
import json
import sys
import time
from datetime import date, datetime, timezone
from pathlib import Path

import requests

BASE = "https://www.tefas.gov.tr/api/funds"
HEADERS = {
    "Content-Type": "application/json",
    "Accept": "application/json, text/plain, */*",
    "Accept-Language": "tr-TR,tr;q=0.9",
    "User-Agent": "fon-takip-sync/1.0 (+kisisel kullanim)",
}
KINDS = ("YAT", "EMK", "BYF")
RETURN_KEYS = {
    "getiri1a": "m1",
    "getiri3a": "m3",
    "getiri6a": "m6",
    "getiriyb": "ytd",
    "getiri1y": "y1",
    "getiri3y": "y3",
    "getiri5y": "y5",
}


class Tefas:
    def __init__(self, delay: float):
        self.s = requests.Session()
        self.s.headers.update(HEADERS)
        self.delay = delay
        self._last = 0.0

    def post(self, endpoint: str, body: dict) -> list[dict]:
        for attempt in range(4):
            wait = self.delay - (time.monotonic() - self._last)
            if wait > 0:
                time.sleep(wait)
            self._last = time.monotonic()
            r = self.s.post(f"{BASE}/{endpoint}", json=body, timeout=30)
            if r.status_code == 429:
                # TEFAS ~45 sn engelliyor ve Retry-After göndermiyor.
                print(f"  429 (hız sınırı), 60 sn bekleniyor…", file=sys.stderr)
                time.sleep(60)
                continue
            if r.status_code >= 500 and attempt < 3:
                print(f"  {r.status_code} (TEFAS geçici hata), {20 * (attempt + 1)} sn bekleniyor…",
                      file=sys.stderr)
                time.sleep(20 * (attempt + 1))
                continue
            r.raise_for_status()
            try:
                data = r.json()
            except ValueError:
                print("  JSON olmayan yanıt (WAF/bakım?), tekrar…", file=sys.stderr)
                time.sleep(10 * (attempt + 1))
                continue
            if isinstance(data, dict):
                if data.get("errorMessage"):
                    raise RuntimeError(f"{endpoint}: {data['errorMessage']}")
                return data.get("resultList") or []
            return data if isinstance(data, list) else []
        raise RuntimeError(f"{endpoint}: tekrar denemeler tükendi")


def to_float(v) -> float | None:
    if v is None:
        return None
    if isinstance(v, (int, float)):
        return float(v)
    s = str(v).strip()
    if not s:
        return None
    if "," in s:
        s = s.replace(".", "").replace(",", ".")
    try:
        return float(s)
    except ValueError:
        return None


def fund_row(r: dict, kind: str) -> dict:
    returns = {}
    for src, dst in RETURN_KEYS.items():
        v = to_float(r.get(src))
        if v is not None:
            returns[dst] = round(v, 4)
    risk = to_float(r.get("riskDegeri"))
    return {
        "code": r["fonKodu"].strip().upper(),
        "name": (r.get("fonUnvan") or "").strip(),
        "kind": kind,
        "category": (r.get("fonTurAciklama") or "").strip() or None,
        "riskLevel": int(risk) if risk is not None else None,
        "returns": returns,
    }


def history_rows(rows: list[dict]) -> list[list]:
    out = {}
    for r in rows:
        t, p = r.get("tarih"), to_float(r.get("fiyat"))
        if not t or p is None or p <= 0:
            continue
        out[str(t)[:10]] = p
    return [[d, out[d]] for d in sorted(out)]


def merge_history(old: list[list], new: list[list], keep_days: int = 365 * 5 + 10) -> list[list]:
    m = {d: p for d, p in old}
    m.update({d: p for d, p in new})
    cutoff = date.fromordinal(date.today().toordinal() - keep_days).isoformat()
    return [[d, m[d]] for d in sorted(m) if d >= cutoff]


def period_for(last_date: str | None) -> int:
    """Son kayıttan bugüne kadar olan boşluğu kapsayan en küçük TEFAS periyodu."""
    if not last_date:
        return 60
    gap = (date.today() - date.fromisoformat(last_date)).days
    for code, days in ((1, 28), (3, 90), (6, 180), (12, 360), (36, 1090)):
        if gap <= days:
            return code
    return 60


YAHOO = "https://query1.finance.yahoo.com/v8/finance/chart/{}"
YAHOO_SYMBOLS = {"usd": "USDTRY=X", "eur": "EURTRY=X", "bist100": "XU100.IS", "goldUsd": "GC=F"}
GRAMS_PER_OUNCE = 31.1034768


def yahoo_series(session: requests.Session, symbol: str) -> list[list]:
    """Yahoo grafik API'sinden 5 yıllık günlük kapanışlar: [["YYYY-MM-DD", fiyat], ...]."""
    r = session.get(YAHOO.format(symbol), params={"range": "5y", "interval": "1d"}, timeout=30)
    r.raise_for_status()
    res = r.json()["chart"]["result"][0]
    offset = int(res.get("meta", {}).get("gmtoffset") or 0)
    closes = res["indicators"]["quote"][0].get("close") or []
    by_day: dict[str, float] = {}
    for ts, c in zip(res.get("timestamp") or [], closes):
        if c is None or c <= 0:
            continue
        d = datetime.fromtimestamp(ts + offset, tz=timezone.utc).date().isoformat()
        by_day[d] = round(float(c), 6)
    return sorted([d, p] for d, p in by_day.items())


def gold_gram_try(ounce_usd: list[list], usdtry: list[list]) -> list[list]:
    """Gram altın (₺) = ons (USD) × USD/TRY ÷ 31,1035; o güne ya da öncesine ait son kur."""
    out, j = [], 0
    for d, p in ounce_usd:
        while j + 1 < len(usdtry) and usdtry[j + 1][0] <= d:
            j += 1
        if not usdtry or usdtry[j][0] > d:
            continue
        out.append([d, round(p * usdtry[j][1] / GRAMS_PER_OUNCE, 4)])
    return out


def sync_benchmarks(out: Path) -> None:
    """benchmarks.json'u günceller. Hata olursa eski dosyadaki seriler korunur."""
    path = out / "benchmarks.json"
    old = {}
    if path.exists():
        try:
            old = json.loads(path.read_text()).get("series", {})
        except (OSError, ValueError):
            old = {}
    session = requests.Session()
    session.headers["User-Agent"] = "Mozilla/5.0 (fon-takip veri senkronu)"
    raw: dict[str, list[list]] = {}
    for key, sym in YAHOO_SYMBOLS.items():
        try:
            raw[key] = yahoo_series(session, sym)
        except Exception as e:  # noqa: BLE001 - piyasa verisi isteğe bağlı
            print(f"  ! {sym}: {e}", file=sys.stderr)
        time.sleep(0.5)
    series = {k: raw[k] for k in ("usd", "eur", "bist100") if len(raw.get(k, [])) > 1}
    if raw.get("goldUsd") and raw.get("usd"):
        gold = gold_gram_try(raw["goldUsd"], raw["usd"])
        if len(gold) > 1:
            series["gold"] = gold
    for k, v in old.items():
        series.setdefault(k, v)
    if not series:
        print("Piyasa verisi alınamadı.", file=sys.stderr)
        return
    path.write_text(json.dumps({
        "updatedAt": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "source": "Yahoo Finance (resmi olmayan uç nokta)",
        "series": series,
    }, separators=(",", ":")))
    print("Piyasa verisi: " + ", ".join(f"{k} {len(v)} gün" for k, v in sorted(series.items())))


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--out", default="public", help="çıktı klasörü")
    ap.add_argument("--codes", default="", help="virgülle fon kodları")
    ap.add_argument("--codes-file", help="her satırda bir fon kodu")
    ap.add_argument("--all", action="store_true", help="tüm fonların geçmişini çek")
    ap.add_argument("--delay", type=float, default=3.0, help="istekler arası saniye")
    ap.add_argument("--max-minutes", type=float, default=0,
                    help="bu süre dolunca yeni istek atma, eldekini yaz (0 = sınırsız)")
    ap.add_argument("--fresh-hours", type=float, default=10,
                    help="bu kadar saat içinde güncellenmiş fonları atla")
    ap.add_argument("--block-after", type=int, default=8,
                    help="art arda bu kadar hatada TEFAS engeli say ve bekle")
    ap.add_argument("--cooldown", type=float, default=300,
                    help="engelde beklenecek saniye")
    ap.add_argument("--max-cooldowns", type=int, default=2,
                    help="başarısız bekleme sayısı; aşılınca çalıştırmayı bitir")
    ap.add_argument("--skip-benchmarks", action="store_true",
                    help="altın/BIST/döviz verisini güncelleme")
    args = ap.parse_args()
    started = time.monotonic()

    out = Path(args.out)
    (out / "history").mkdir(parents=True, exist_ok=True)
    if not args.skip_benchmarks:
        print("Piyasa verisi (altın, BIST 100, dolar, euro) çekiliyor…")
        sync_benchmarks(out)
    api = Tefas(args.delay)

    print("Fon listesi çekiliyor…")
    funds: dict[str, dict] = {}
    try:
        for kind in KINDS:
            rows = api.post("fonGetiriBazliBilgiGetir", {
                "fonTipi": kind, "dil": "TR", "calismaTipi": 2,
                "donemGetiri1a": "1", "donemGetiri3a": "1", "donemGetiri6a": "1",
                "donemGetiriyb": "1", "donemGetiri1y": "1", "donemGetiri3y": "1",
                "donemGetiri5y": "1",
            })
            for r in rows:
                if r.get("fonKodu"):
                    f = fund_row(r, kind)
                    funds.setdefault(f["code"], f)
            print(f"  {kind}: {len(rows)} fon")
    except Exception as e:  # noqa: BLE001
        print(f"Fon listesi alınamadı ({e}).", file=sys.stderr)
        funds = {}
    if not funds and (out / "funds.json").exists():
        # TEFAS bakımda/engelliyse önceki listeyle devam: fiyatlar yine denenir.
        print("Önceki fon listesi kullanılıyor.", file=sys.stderr)
        for f in json.loads((out / "funds.json").read_text())["funds"]:
            for k in ("price", "priceDate", "dailyReturn"):
                f.pop(k, None)
            funds[f["code"]] = f
    if not funds:
        print("Fon listesi boş geldi; çıkılıyor.", file=sys.stderr)
        return 1

    codes = {c.strip().upper() for c in args.codes.split(",") if c.strip()}
    if args.codes_file:
        codes |= {l.strip().upper() for l in Path(args.codes_file).read_text().splitlines()
                  if l.strip() and not l.startswith("#")}
    if args.all:
        codes = set(funds)

    # Sıra: en uzun süredir denenmemiş fon önce (geçmişi hiç olmayan en başta).
    # TEFAS bir çalıştırmayı yarıda keserse sonraki çalıştırma kaldığı yerden
    # devam eder; böylece hiçbir fon sürekli sona kalmaz.
    def checked_at(c: str) -> str:
        path = out / "history" / f"{c}.json"
        if not path.exists():
            return ""
        try:
            return json.loads(path.read_text()).get("checkedAt") or "0"
        except ValueError:
            return ""
    stamps = {c: checked_at(c) for c in codes}
    now = datetime.now(timezone.utc)
    fresh_after = (now.timestamp() - args.fresh_hours * 3600)

    def is_fresh(stamp: str) -> bool:
        if len(stamp) < 10:
            return False
        try:
            return datetime.fromisoformat(stamp).timestamp() > fresh_after
        except ValueError:
            return False
    ordered = sorted((c for c in codes if not is_fresh(stamps[c])),
                     key=lambda c: (stamps[c], c))
    print(f"{len(ordered)} fon güncellenecek "
          f"({len(codes) - len(ordered)} fon son {args.fresh_hours:g} saatte güncellendi).")

    failed, skipped, streak, cooldowns = [], 0, 0, 0
    for i, code in enumerate(ordered, 1):
        if args.max_minutes and time.monotonic() - started > args.max_minutes * 60:
            skipped = len(ordered) - i + 1
            print(f"Süre bütçesi doldu; {skipped} fon sonraki çalıştırmaya kaldı.")
            break
        if streak >= args.block_after:
            # Art arda bağlantı hatası: TEFAS bu IP'yi geçici olarak engelledi.
            if cooldowns >= args.max_cooldowns:
                skipped = len(ordered) - i + 1
                print(f"TEFAS bağlantıyı kesiyor; {skipped} fon sonraki "
                      f"çalıştırmaya kaldı.", file=sys.stderr)
                break
            cooldowns += 1
            print(f"  {streak} hata art arda: TEFAS engelliyor olabilir, "
                  f"{args.cooldown:g} sn bekleniyor ({cooldowns}/{args.max_cooldowns})…",
                  file=sys.stderr)
            time.sleep(args.cooldown)
            streak = 0
        path = out / "history" / f"{code}.json"
        old = json.loads(path.read_text())["prices"] if path.exists() else []
        periyod = period_for(old[-1][0] if old else None)
        try:
            rows = api.post("fonFiyatBilgiGetir",
                            {"fonKodu": code, "dil": "TR", "periyod": periyod})
        except Exception as e:  # noqa: BLE001 - bir fon diğerlerini durdurmasın
            print(f"  [{i}/{len(ordered)}] {code}: HATA {e}", file=sys.stderr)
            failed.append(code)
            streak += 1
            continue
        streak = 0
        cooldowns = 0
        prices = merge_history(old, history_rows(rows))
        path.write_text(json.dumps({
            "code": code,
            "checkedAt": datetime.now(timezone.utc).isoformat(timespec="seconds"),
            "prices": prices,
        }, separators=(",", ":")))
        if i % 100 == 0 or i == len(ordered):
            print(f"  [{i}/{len(ordered)}] {code}: {len(prices)} gün "
                  f"({(time.monotonic() - started) / 60:.1f} dk)", flush=True)

    # Son fiyat ve günlük getiri: elde geçmişi olan her fon için.
    for code, f in funds.items():
        path = out / "history" / f"{code}.json"
        if not path.exists():
            continue
        prices = json.loads(path.read_text())["prices"]
        if prices:
            f["price"] = prices[-1][1]
            f["priceDate"] = prices[-1][0]
        if len(prices) >= 2 and prices[-2][1]:
            f["dailyReturn"] = round((prices[-1][1] / prices[-2][1] - 1) * 100, 4)

    (out / "funds.json").write_text(json.dumps({
        "updatedAt": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "source": "tefas.gov.tr (resmi olmayan uç noktalar)",
        "funds": sorted(funds.values(), key=lambda f: f["code"]),
    }, ensure_ascii=False, separators=(",", ":")))
    done = len(ordered) - len(failed) - skipped
    print(f"Tamam: {len(funds)} fon, {done} geçmiş güncellendi, {len(failed)} hata, "
          f"{skipped} ertelendi ({(time.monotonic() - started) / 60:.1f} dk).")
    missing = sum(1 for c in funds if not (out / "history" / f"{c}.json").exists())
    if missing:
        print(f"Henüz fiyat geçmişi olmayan fon: {missing}")
    return 1 if ordered and done == 0 and not skipped else 0


if __name__ == "__main__":
    sys.exit(main())
