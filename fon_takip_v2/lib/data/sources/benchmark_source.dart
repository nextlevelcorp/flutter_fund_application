import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../models/benchmark.dart';
import '../models/fund.dart';
import 'fund_data_source.dart';

/// Altın, BIST 100, dolar ve euro için günlük TL fiyatları.
abstract class BenchmarkSource {
  String get id;

  /// Her gösterge için son ~5 yılın günlük kapanışları (eskiden yeniye).
  /// Alınamayan gösterge sonuçta yer almaz.
  Future<BenchmarkSeries> fetch();
}

/// 1 ons = 31,1034768 gram.
const gramsPerOunce = 31.1034768;

/// Yahoo Finance grafik API'si (resmî değil; yalnızca mobil uygulamada
/// doğrudan kullanılır, web'de tarayıcı CORS nedeniyle engeller).
class YahooBenchmarkSource implements BenchmarkSource {
  YahooBenchmarkSource({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;

  static const symbols = {
    'usd': 'USDTRY=X',
    'eur': 'EURTRY=X',
    'bist100': 'XU100.IS',
    'goldUsd': 'GC=F',
  };

  @override
  String get id => 'yahoo';

  Future<List<PricePoint>> _chart(String symbol) async {
    final uri = Uri.https(
      'query1.finance.yahoo.com',
      '/v8/finance/chart/$symbol',
      {'range': '5y', 'interval': '1d'},
    );
    final res = await _client
        .get(
          uri,
          headers: {
            'User-Agent': 'Mozilla/5.0 (Linux; Android 14) FonTakip/1.0',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) {
      throw DataSourceException(
        'Piyasa verisi alınamadı (HTTP ${res.statusCode}).',
        retryable: true,
      );
    }
    return parseYahooChart(jsonDecode(utf8.decode(res.bodyBytes)));
  }

  @override
  Future<BenchmarkSeries> fetch() async {
    final raw = <String, List<PricePoint>>{};
    await Future.wait(
      symbols.entries.map((e) async {
        try {
          raw[e.key] = await _chart(e.value);
        } catch (_) {
          /* eksik gösterge atlanır */
        }
      }),
    );
    return combineYahoo(raw);
  }
}

/// Yahoo `v8/finance/chart` yanıtını günlük kapanışlara çevirir. Tarih,
/// borsanın yerel saatine göre alınır; boş kapanışlar atlanır.
List<PricePoint> parseYahooChart(dynamic json) {
  final result = ((json as Map)['chart']?['result'] as List?)?.firstOrNull;
  if (result is! Map) return const [];
  final ts = (result['timestamp'] as List?) ?? const [];
  final quote = (result['indicators']?['quote'] as List?)?.firstOrNull;
  final closes = (quote is Map ? quote['close'] as List? : null) ?? const [];
  final offset = (result['meta']?['gmtoffset'] as num?)?.toInt() ?? 0;
  final byDay = <DateTime, double>{};
  for (var i = 0; i < ts.length && i < closes.length; i++) {
    final c = closes[i];
    if (c is! num || c <= 0) continue;
    final t = DateTime.fromMillisecondsSinceEpoch(
      ((ts[i] as num).toInt() + offset) * 1000,
      isUtc: true,
    );
    byDay[DateTime(t.year, t.month, t.day)] = c.toDouble();
  }
  final days = byDay.keys.toList()..sort();
  return [for (final d in days) PricePoint(d, byDay[d]!)];
}

/// Ham Yahoo serilerinden TL cinsinden göstergeleri üretir. Gram altın,
/// ons fiyatı (USD) × USD/TRY ÷ 31,1035 ile hesaplanır.
BenchmarkSeries combineYahoo(Map<String, List<PricePoint>> raw) {
  final out = <Benchmark, List<PricePoint>>{};
  for (final b in [Benchmark.usd, Benchmark.eur, Benchmark.bist]) {
    final s = raw[b.key];
    if (s != null && s.length > 1) out[b] = s;
  }
  final ounce = raw['goldUsd'], usd = raw['usd'];
  if (ounce != null && usd != null && usd.isNotEmpty) {
    final gold = <PricePoint>[];
    var j = 0;
    for (final p in ounce) {
      while (j + 1 < usd.length && !usd[j + 1].date.isAfter(p.date)) {
        j++;
      }
      if (usd[j].date.isAfter(p.date)) continue;
      gold.add(PricePoint(p.date, p.price * usd[j].price / gramsPerOunce));
    }
    if (gold.length > 1) out[Benchmark.gold] = gold;
  }
  return out;
}

/// `tools/sync_tefas.py` betiğinin ürettiği `benchmarks.json` dosyasını okur:
/// `{"updatedAt": "...", "series": {"gold": [["2021-12-13", 950.1], ...], ...}}`
class StaticBenchmarkSource implements BenchmarkSource {
  StaticBenchmarkSource(String baseUrl, {http.Client? client})
    : baseUrl = baseUrl.endsWith('/')
          ? baseUrl.substring(0, baseUrl.length - 1)
          : baseUrl,
      _client = client ?? http.Client();

  final String baseUrl;
  final http.Client _client;

  @override
  String get id => 'static';

  @override
  Future<BenchmarkSeries> fetch() async {
    final http.Response res;
    try {
      res = await _client
          .get(Uri.parse('$baseUrl/benchmarks.json'))
          .timeout(const Duration(seconds: 30));
    } catch (_) {
      throw DataSourceException(
        'Piyasa verisine ulaşılamadı.',
        retryable: true,
      );
    }
    if (res.statusCode == 404) return const {};
    if (res.statusCode != 200) {
      throw DataSourceException(
        'Piyasa verisi alınamadı (HTTP ${res.statusCode}).',
      );
    }
    return parseBenchmarksJson(jsonDecode(utf8.decode(res.bodyBytes)));
  }
}

BenchmarkSeries parseBenchmarksJson(dynamic json) {
  final series = (json is Map ? json['series'] : null);
  if (series is! Map) return const {};
  final out = <Benchmark, List<PricePoint>>{};
  series.forEach((k, v) {
    final b = Benchmark.fromKey('$k');
    if (b == null || v is! List) return;
    final pts = [
      for (final p in v)
        if (p is List && p.length >= 2) PricePoint.fromJson(p),
    ]..sort((a, b) => a.date.compareTo(b.date));
    if (pts.length > 1) out[b] = pts;
  });
  return out;
}

String encodeBenchmarks(BenchmarkSeries s) => jsonEncode({
  'series': {
    for (final e in s.entries) e.key.key: [for (final p in e.value) p.toJson()],
  },
});

/// Demo kaynağı için uydurma, tekrarlanabilir seriler.
class DemoBenchmarkSource implements BenchmarkSource {
  DemoBenchmarkSource({DateTime? today}) : today = today ?? DateTime.now();
  final DateTime today;

  @override
  String get id => 'demo';

  @override
  Future<BenchmarkSeries> fetch() async {
    const params = {
      // (başlangıç, yıllık getiri, yıllık oynaklık)
      Benchmark.gold: (780.0, 0.38, 0.20),
      Benchmark.bist: (1900.0, 0.42, 0.30),
      Benchmark.usd: (13.5, 0.30, 0.12),
      Benchmark.eur: (15.3, 0.31, 0.13),
    };
    final end = DateTime(today.year, today.month, today.day);
    final start = end.subtract(const Duration(days: 365 * 5));
    final out = <Benchmark, List<PricePoint>>{};
    params.forEach((b, p) {
      final rnd = Random(b.index * 7919 + 17);
      var price = p.$1;
      final mu = p.$2 / 252, sd = p.$3 / sqrt(252);
      final pts = <PricePoint>[];
      for (var d = start; !d.isAfter(end); d = d.add(const Duration(days: 1))) {
        if (d.weekday >= DateTime.saturday) continue;
        final u1 = rnd.nextDouble().clamp(1e-9, 1.0), u2 = rnd.nextDouble();
        final z = sqrt(-2 * log(u1)) * cos(2 * pi * u2);
        price *= exp(mu - sd * sd / 2 + sd * z);
        pts.add(PricePoint(d, price));
      }
      out[b] = pts;
    });
    return out;
  }
}
