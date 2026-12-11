import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/fund.dart';
import 'fund_data_source.dart';

/// TEFAS web sitesinin kendi arayüzünün kullandığı JSON uç noktaları.
///
/// Nisan 2026'daki site yenilemesinden sonra eski `/api/DB/BindHistoryInfo`
/// kaldırıldı; yerine `https://www.tefas.gov.tr/api/funds/*` geldi. Bunlar
/// **belgelenmemiş** uç noktalardır: haber verilmeden değişebilir, hız
/// sınırına (HTTP 429, ~45 sn) takılabilir. Tarayıcıdan (Flutter Web) CORS
/// nedeniyle çağrılamaz; yalnızca mobil/masaüstünde çalışır.
///
/// İstek gövdeleri açık kaynak `tefas-crawler` 0.6.0 ve `borsapy` 0.11.0
/// kütüphanelerindeki çağrılarla aynıdır.
class TefasDataSource implements FundDataSource {
  TefasDataSource({http.Client? client, this.minInterval = const Duration(milliseconds: 1500)})
      : _client = client ?? http.Client();

  static const baseUrl = 'https://www.tefas.gov.tr/api/funds';

  final http.Client _client;

  /// İki istek arasındaki asgari süre. TEFAS'ı yormamak ve 429 almamak için
  /// istekler sıraya alınır.
  final Duration minInterval;

  Future<void> _queue = Future.value();
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  String get id => 'tefas';
  @override
  String get displayName => 'TEFAS (doğrudan)';

  Future<List<Map<String, dynamic>>> _post(
      String endpoint, Map<String, dynamic> body) {
    final completer = Completer<List<Map<String, dynamic>>>();
    _queue = _queue.then((_) async {
      try {
        completer.complete(await _postNow(endpoint, body));
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  Future<List<Map<String, dynamic>>> _postNow(
      String endpoint, Map<String, dynamic> body) async {
    for (var attempt = 0; attempt < 3; attempt++) {
      final wait = minInterval - DateTime.now().difference(_last);
      if (!wait.isNegative) await Future<void>.delayed(wait);
      _last = DateTime.now();

      final http.Response res;
      try {
        res = await _client
            .post(
              Uri.parse('$baseUrl/$endpoint'),
              headers: const {
                'Content-Type': 'application/json',
                'Accept': 'application/json, text/plain, */*',
                'Accept-Language': 'tr-TR,tr;q=0.9',
              },
              body: jsonEncode(body),
            )
            .timeout(const Duration(seconds: 30));
      } on TimeoutException {
        if (attempt == 2) {
          throw DataSourceException('TEFAS yanıt vermedi.', retryable: true);
        }
        continue;
      }

      if (res.statusCode == 429) {
        if (attempt == 2) {
          throw DataSourceException(
              'TEFAS istek sınırına ulaşıldı. Yaklaşık 1 dakika sonra tekrar deneyin.',
              retryable: true);
        }
        await Future<void>.delayed(const Duration(seconds: 20));
        continue;
      }
      if (res.statusCode != 200) {
        throw DataSourceException('TEFAS hata döndürdü (HTTP ${res.statusCode}).');
      }
      return parseEnvelope(utf8.decode(res.bodyBytes));
    }
    throw DataSourceException('TEFAS isteği başarısız.');
  }

  /// `{"errorCode":..,"errorMessage":..,"resultList":[...]}` zarfını açar.
  static List<Map<String, dynamic>> parseEnvelope(String body) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      // WAF / bakım sayfası HTML döndürebilir.
      throw DataSourceException(
          'TEFAS beklenmeyen bir yanıt döndürdü (bakım ya da bot koruması).',
          retryable: true);
    }
    if (decoded is List) return decoded.cast<Map<String, dynamic>>();
    if (decoded is Map<String, dynamic>) {
      final err = decoded['errorMessage'];
      if (err is String && err.isNotEmpty) {
        throw DataSourceException('TEFAS: $err');
      }
      final list = decoded['resultList'];
      if (list is List) return list.cast<Map<String, dynamic>>();
      return const [];
    }
    return const [];
  }

  static double? _num(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    final s = v.toString().trim();
    if (s.isEmpty) return null;
    // Türkçe ondalık ("2,25") ya da noktalı ("2.25").
    final normalized = s.contains(',') ? s.replaceAll('.', '').replaceAll(',', '.') : s;
    return double.tryParse(normalized);
  }

  static FundSummary parseListRow(Map<String, dynamic> r, FundKind kind) {
    final returns = <FundPeriod, double>{};
    void put(FundPeriod p, String key) {
      final v = _num(r[key]);
      if (v != null) returns[p] = v;
    }

    put(FundPeriod.m1, 'getiri1a');
    put(FundPeriod.m3, 'getiri3a');
    put(FundPeriod.m6, 'getiri6a');
    put(FundPeriod.ytd, 'getiriyb');
    put(FundPeriod.y1, 'getiri1y');
    put(FundPeriod.y3, 'getiri3y');
    put(FundPeriod.y5, 'getiri5y');
    return FundSummary(
      code: (r['fonKodu'] as String).trim().toUpperCase(),
      name: (r['fonUnvan'] as String? ?? '').trim(),
      kind: kind,
      category: (r['fonTurAciklama'] as String?)?.trim(),
      riskLevel: _num(r['riskDegeri'])?.toInt(),
      returns: returns,
    );
  }

  static List<PricePoint> parseHistory(List<Map<String, dynamic>> rows) {
    final points = <PricePoint>[];
    for (final r in rows) {
      final t = r['tarih']?.toString();
      final p = _num(r['fiyat']);
      if (t == null || t.length < 10 || p == null || p <= 0) continue;
      final d = DateTime.tryParse(t.substring(0, 10));
      if (d != null) points.add(PricePoint(d, p));
    }
    points.sort((a, b) => a.date.compareTo(b.date));
    // Aynı gün iki kez gelirse sonuncuyu tut.
    final dedup = <PricePoint>[];
    for (final p in points) {
      if (dedup.isNotEmpty && dedup.last.date == p.date) {
        dedup[dedup.length - 1] = p;
      } else {
        dedup.add(p);
      }
    }
    return dedup;
  }

  @override
  Future<List<FundSummary>> fetchFundList() async {
    final all = <FundSummary>[];
    for (final kind in FundKind.values) {
      final rows = await _post('fonGetiriBazliBilgiGetir', {
        'fonTipi': kind.code,
        'dil': 'TR',
        'calismaTipi': 2,
        'donemGetiri1a': '1',
        'donemGetiri3a': '1',
        'donemGetiri6a': '1',
        'donemGetiriyb': '1',
        'donemGetiri1y': '1',
        'donemGetiri3y': '1',
        'donemGetiri5y': '1',
      });
      for (final r in rows) {
        if (r['fonKodu'] is String) all.add(parseListRow(r, kind));
      }
    }
    if (all.isEmpty) {
      throw DataSourceException('TEFAS fon listesi boş döndü.', retryable: true);
    }
    return all;
  }

  @override
  Future<List<PricePoint>> fetchHistory(String code, FundPeriod period) async {
    final rows = await _post('fonFiyatBilgiGetir', {
      'fonKodu': code.toUpperCase(),
      'dil': 'TR',
      'periyod': period.tefasPeriyod,
    });
    return parseHistory(rows);
  }

  @override
  Future<FundDetail?> fetchDetail(FundSummary summary) async {
    final info = await _post('fonBilgiGetir', {'fonKodu': summary.code});
    if (info.isEmpty) return null;
    final i = info.first;
    String? isin;
    try {
      final profile = await _post(
          'fonProfilBilgiGetir', {'fonKodu': summary.code, 'dil': 'TR'});
      if (profile.isNotEmpty) isin = profile.first['isinKodu'] as String?;
    } on DataSourceException {
      // Profil bilgisi ek bilgidir; yoksa detay yine gösterilir.
    }
    return FundDetail(
      summary: summary,
      lastPrice: _num(i['sonFiyat']),
      dailyReturn: _num(i['gunlukGetiri']),
      fundSize: _num(i['portBuyukluk']),
      investorCount: _num(i['yatirimciSayi'])?.toInt(),
      categoryRank: _num(i['kategoriDerece'])?.toInt(),
      categoryCount: _num(i['kategoriFonSay'])?.toInt(),
      marketShare: _num(i['pazarPayi']),
      isin: isin,
    );
  }
}
