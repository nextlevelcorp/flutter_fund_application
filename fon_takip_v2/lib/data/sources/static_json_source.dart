import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/fund.dart';
import 'fund_data_source.dart';

/// Kendi barındırdığınız statik JSON dosyalarından okur (önerilen mimari).
///
/// `tools/sync_tefas.py` betiği günde bir kez (ör. GitHub Actions ile) TEFAS'tan
/// veriyi çekip şu dosyaları üretir; uygulama yalnızca bunları okur:
///
/// ```
/// {baseUrl}/funds.json
///   {"updatedAt": "2026-12-11T18:30:00Z",
///    "funds": [{"code": "AAK", "name": "...", "kind": "YAT",
///               "category": "...", "price": 1.23, "riskLevel": 4,
///               "fundSize": 1.2e9, "investors": 1234,
///               "returns": {"m1": 1.2, "m3": 4.5, "m6": 9.1, "ytd": 20.0,
///                           "y1": 30.1, "y3": 150.0, "y5": 400.0}}]}
///
/// {baseUrl}/history/{CODE}.json
///   {"code": "AAK", "prices": [["2021-12-13", 0.512], ...]}
/// ```
///
/// Getiriler yüzde cinsindendir (12.5 = %12,5). Böylece binlerce kullanıcı
/// TEFAS'a ayrı ayrı istek atmaz; TEFAS değişirse yalnızca betik düzeltilir.
class StaticJsonDataSource implements FundDataSource {
  StaticJsonDataSource(String baseUrl, {http.Client? client})
      : baseUrl = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl,
        _client = client ?? http.Client();

  final String baseUrl;
  final http.Client _client;
  final Map<String, Map<String, dynamic>> _extras = {};

  @override
  String get id => 'static';
  @override
  String get displayName => 'Kendi JSON sunucum';

  Future<dynamic> _get(String path) async {
    final http.Response res;
    try {
      res = await _client
          .get(Uri.parse('$baseUrl/$path'))
          .timeout(const Duration(seconds: 30));
    } catch (e) {
      throw DataSourceException('Sunucuya ulaşılamadı: $baseUrl',
          retryable: true);
    }
    if (res.statusCode == 404) return null;
    if (res.statusCode != 200) {
      throw DataSourceException('Sunucu hata döndürdü (HTTP ${res.statusCode}).');
    }
    try {
      return jsonDecode(utf8.decode(res.bodyBytes));
    } on FormatException {
      throw DataSourceException('Sunucudaki JSON okunamadı: $path');
    }
  }

  static const _returnKeys = {
    'w1': FundPeriod.w1,
    'm1': FundPeriod.m1,
    'm3': FundPeriod.m3,
    'm6': FundPeriod.m6,
    'ytd': FundPeriod.ytd,
    'y1': FundPeriod.y1,
    'y3': FundPeriod.y3,
    'y5': FundPeriod.y5,
  };

  static FundSummary parseFund(Map<String, dynamic> f) {
    final r = (f['returns'] as Map?) ?? const {};
    return FundSummary(
      code: (f['code'] as String).toUpperCase(),
      name: f['name'] as String? ?? '',
      kind: FundKind.fromCode(f['kind'] as String?),
      category: f['category'] as String?,
      price: (f['price'] as num?)?.toDouble(),
      riskLevel: (f['riskLevel'] as num?)?.toInt(),
      returns: {
        for (final e in _returnKeys.entries)
          if (r[e.key] is num) e.value: (r[e.key] as num).toDouble(),
      },
    );
  }

  static List<PricePoint> parseHistory(dynamic json) {
    final raw = json is Map ? json['prices'] : json;
    if (raw is! List) return const [];
    final out = <PricePoint>[];
    for (final row in raw) {
      DateTime? d;
      num? p;
      if (row is List && row.length >= 2) {
        d = DateTime.tryParse(row[0].toString());
        p = row[1] as num?;
      } else if (row is Map) {
        d = DateTime.tryParse((row['date'] ?? '').toString());
        p = row['price'] as num?;
      }
      if (d != null && p != null && p > 0) out.add(PricePoint(d, p.toDouble()));
    }
    out.sort((a, b) => a.date.compareTo(b.date));
    return out;
  }

  @override
  Future<List<FundSummary>> fetchFundList() async {
    final json = await _get('funds.json');
    final list = json is Map ? json['funds'] : json;
    if (list is! List || list.isEmpty) {
      throw DataSourceException('funds.json boş ya da hatalı.');
    }
    _extras.clear();
    final funds = <FundSummary>[];
    for (final f in list.cast<Map<String, dynamic>>()) {
      if (f['code'] is! String) continue;
      final s = parseFund(f);
      _extras[s.code] = f;
      funds.add(s);
    }
    return funds;
  }

  @override
  Future<List<PricePoint>> fetchHistory(String code, FundPeriod period) async {
    final json = await _get('history/${code.toUpperCase()}.json');
    final all = parseHistory(json);
    final from = period.startFrom(DateTime.now());
    return all.where((p) => !p.date.isBefore(from)).toList();
  }

  @override
  Future<FundDetail?> fetchDetail(FundSummary summary) async {
    if (_extras.isEmpty) await fetchFundList();
    final raw = _extras[summary.code];
    if (raw == null) return null;
    return FundDetail(
      summary: summary,
      lastPrice: summary.price,
      fundSize: (raw['fundSize'] as num?)?.toDouble(),
      investorCount: (raw['investors'] as num?)?.toInt(),
      dailyReturn: (raw['dailyReturn'] as num?)?.toDouble(),
    );
  }
}
