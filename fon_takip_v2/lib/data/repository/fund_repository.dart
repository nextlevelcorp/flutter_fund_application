import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/fund.dart';
import '../sources/fund_data_source.dart';

/// Veri kaynağının önünde bellek + cihaz önbelleği.
///
/// TEFAS fiyatları günde bir kez açıklanır; aynı veriyi tekrar tekrar istemek
/// hem yavaş hem de hız sınırına takılmaya yol açar. Bu yüzden:
/// * fon listesi 12 saat,
/// * fiyat geçmişi 6 saat taze kabul edilir,
/// * kaynak hata verirse eski (bayat) önbellek gösterilir.
class FundRepository {
  FundRepository(this.source, this._prefs, {DateTime Function()? clock})
      : _now = clock ?? DateTime.now;

  final FundDataSource source;
  final SharedPreferences _prefs;
  final DateTime Function() _now;

  static const listTtl = Duration(hours: 12);
  static const historyTtl = Duration(hours: 6);

  List<FundSummary>? _list;
  final _history = <String, _CachedHistory>{};
  final _details = <String, FundDetail?>{};
  final _inflight = <String, Future<dynamic>>{};

  String get _prefix => 'cache:${source.id}';

  /// Önbelleğe yazar. Web'de localStorage ~5 MB ile sınırlı; dolarsa eski fiyat
  /// önbelleği silinip bir kez daha denenir, olmazsa yalnızca bellekte kalır.
  Future<void> _persist(String key, String value) async {
    try {
      await _prefs.setString(key, value);
    } catch (_) {
      try {
        for (final k in _prefs.getKeys().toList()) {
          if (k.startsWith('$_prefix:hist:') && k != key) await _prefs.remove(k);
        }
        await _prefs.setString(key, value);
      } catch (_) {/* önbelleksiz devam */}
    }
  }

  Future<T> _once<T>(String key, Future<T> Function() run) {
    final existing = _inflight[key];
    if (existing != null) return existing as Future<T>;
    // Not: geri çağrı bir değer döndürmemeli; `remove` bu Future'ın kendisini
    // döndürürdü ve whenComplete onu bekleyip kilitlenirdi.
    final f = run().whenComplete(() {
      _inflight.remove(key);
    });
    _inflight[key] = f;
    return f;
  }

  Future<List<FundSummary>> getFundList({bool force = false}) =>
      _once('list', () async {
        final key = '$_prefix:list';
        if (!force && _list != null) return _list!;
        final stored = _prefs.getString(key);
        Map<String, dynamic>? cached;
        if (stored != null) cached = jsonDecode(stored) as Map<String, dynamic>;
        if (!force && cached != null) {
          final at = DateTime.parse(cached['at'] as String);
          if (_now().difference(at) < listTtl) {
            return _list = _decodeList(cached);
          }
        }
        try {
          final fresh = await source.fetchFundList();
          fresh.sort((a, b) => a.code.compareTo(b.code));
          await _persist(
              key,
              jsonEncode({
                'at': _now().toIso8601String(),
                'funds': [for (final f in fresh) f.toJson()],
              }));
          return _list = fresh;
        } on DataSourceException {
          if (cached != null) return _list = _decodeList(cached);
          rethrow;
        }
      });

  static List<FundSummary> _decodeList(Map<String, dynamic> m) => [
        for (final f in (m['funds'] as List).cast<Map<String, dynamic>>())
          FundSummary.fromJson(f),
      ];

  Future<FundSummary?> findFund(String code) async {
    final list = await getFundList();
    for (final f in list) {
      if (f.code == code.toUpperCase()) return f;
    }
    return null;
  }

  /// [since] tarihinden bugüne kadar olan fiyatlar.
  Future<List<PricePoint>> getHistorySince(String code, DateTime since,
      {bool force = false}) {
    return getHistory(code, FundPeriod.covering(since, now: _now()),
            force: force)
        .then((all) {
      final from = DateTime(since.year, since.month, since.day)
          .subtract(const Duration(days: 7));
      return all.where((p) => !p.date.isBefore(from)).toList();
    });
  }

  Future<List<PricePoint>> getHistory(String code, FundPeriod period,
      {bool force = false}) {
    code = code.toUpperCase();
    return _once('h:$code:${period.name}', () async {
      final key = '$_prefix:hist:$code';
      var cached = _history[code];
      if (cached == null) {
        final stored = _prefs.getString(key);
        if (stored != null) {
          cached = _CachedHistory.fromJson(
              jsonDecode(stored) as Map<String, dynamic>);
          _history[code] = cached;
        }
      }
      final covers =
          cached != null && cached.coversDays >= period.coversDays;
      final fresh =
          cached != null && _now().difference(cached.at) < historyTtl;
      if (!force && covers && fresh) return _slice(cached.points, period);

      // Önbellekte daha uzun bir dönem varsa onu tazele, kısaltma.
      final fetchPeriod = cached != null && cached.coversDays > period.coversDays
          ? FundPeriod.values.firstWhere((p) => p.coversDays == cached!.coversDays,
              orElse: () => period)
          : period;
      try {
        final points = await source.fetchHistory(code, fetchPeriod);
        final c = _CachedHistory(_now(), fetchPeriod.coversDays, points);
        _history[code] = c;
        await _persist(key, jsonEncode(c.toJson()));
        return _slice(points, period);
      } on DataSourceException {
        if (cached != null && cached.points.isNotEmpty) {
          return _slice(cached.points, period);
        }
        rethrow;
      }
    });
  }

  List<PricePoint> _slice(List<PricePoint> all, FundPeriod period) {
    final from = period.startFrom(_now());
    return all.where((p) => !p.date.isBefore(from)).toList();
  }

  Future<FundDetail?> getDetail(FundSummary f) async {
    if (_details.containsKey(f.code)) return _details[f.code];
    return _details[f.code] = await source.fetchDetail(f);
  }

  /// Bu kaynağa ait tüm önbelleği siler.
  Future<void> clearCache() async {
    _list = null;
    _history.clear();
    _details.clear();
    for (final k in _prefs.getKeys().toList()) {
      if (k.startsWith('cache:')) await _prefs.remove(k);
    }
  }
}

class _CachedHistory {
  _CachedHistory(this.at, this.coversDays, this.points);
  final DateTime at;
  final int coversDays;
  final List<PricePoint> points;

  Map<String, dynamic> toJson() => {
        'at': at.toIso8601String(),
        'covers': coversDays,
        'points': [for (final p in points) p.toJson()],
      };

  factory _CachedHistory.fromJson(Map<String, dynamic> j) => _CachedHistory(
        DateTime.parse(j['at'] as String),
        j['covers'] as int,
        [
          for (final p in (j['points'] as List))
            PricePoint.fromJson(p as List<dynamic>)
        ],
      );
}
