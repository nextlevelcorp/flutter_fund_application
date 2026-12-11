import 'dart:math';

import '../models/fund.dart';
import 'fund_data_source.dart';

/// Ağ gerektirmeyen, tamamen **uydurma** veriler üreten kaynak.
///
/// Web sürümünde (TEFAS'a CORS nedeniyle erişilemez), testlerde ve kendi
/// sunucunuzu kurmadan arayüzü denemek için kullanılır. Kodlar gerçek fonlarla
/// karışmasın diye `D` ile başlar.
class DemoDataSource implements FundDataSource {
  DemoDataSource({DateTime? today}) : _today = today;

  final DateTime? _today;
  DateTime get today {
    final n = _today ?? DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  String get id => 'demo';
  @override
  String get displayName => 'Demo (uydurma veri)';

  static const _funds = <(String, String, FundKind, String, double, double, int)>[
    // kod, ad, tür, kategori, yıllık beklenen getiri, oynaklık, risk
    ('DHS', 'Demo Hisse Senedi Fonu', FundKind.yat, 'Hisse Senedi Fonu', 0.45, 0.32, 6),
    ('DTK', 'Demo Teknoloji Sektörü Fonu', FundKind.yat, 'Hisse Senedi Fonu', 0.55, 0.40, 7),
    ('DPP', 'Demo Para Piyasası Fonu', FundKind.yat, 'Para Piyasası Fonu', 0.42, 0.01, 1),
    ('DBB', 'Demo Kısa Vadeli Borçlanma Araçları Fonu', FundKind.yat, 'Borçlanma Araçları Fonu', 0.40, 0.03, 2),
    ('DAL', 'Demo Altın Fonu', FundKind.yat, 'Kıymetli Madenler Fonu', 0.38, 0.18, 5),
    ('DGM', 'Demo Gümüş Fon Sepeti', FundKind.yat, 'Kıymetli Madenler Fonu', 0.30, 0.28, 6),
    ('DDV', 'Demo Eurobond Dolar Fonu', FundKind.yat, 'Borçlanma Araçları Fonu', 0.28, 0.12, 4),
    ('DKT', 'Demo Katılım Fonu', FundKind.yat, 'Katılım Fonu', 0.36, 0.08, 3),
    ('DYB', 'Demo Yabancı Hisse Senedi Fonu', FundKind.yat, 'Yabancı Hisse Senedi Fonu', 0.48, 0.26, 6),
    ('DDF', 'Demo Değişken Fon', FundKind.yat, 'Değişken Fon', 0.40, 0.16, 4),
    ('DSF', 'Demo Serbest Fon', FundKind.yat, 'Serbest Fon', 0.50, 0.22, 5),
    ('DEH', 'Demo Hisse Senedi Emeklilik Fonu', FundKind.emk, 'Hisse Senedi', 0.44, 0.30, 6),
    ('DEK', 'Demo Katkı Emeklilik Fonu', FundKind.emk, 'Katkı', 0.37, 0.10, 3),
    ('DEA', 'Demo Altın Emeklilik Fonu', FundKind.emk, 'Altın', 0.36, 0.17, 5),
    ('DEP', 'Demo Para Piyasası Emeklilik Fonu', FundKind.emk, 'Para Piyasası', 0.40, 0.01, 1),
    ('DBX', 'Demo BIST 30 Borsa Yatırım Fonu', FundKind.byf, 'Hisse Senedi', 0.42, 0.33, 6),
  ];

  /// 5 yıllık deterministik fiyat serisi (iş günleri).
  List<PricePoint> _series(String code) {
    final f = _funds.firstWhere((f) => f.$1 == code,
        orElse: () => throw DataSourceException('Demo fonu bulunamadı: $code'));
    final rnd = Random(code.codeUnits.fold<int>(7, (a, b) => a * 31 + b));
    final start = today.subtract(const Duration(days: 365 * 5));
    final dailyDrift = f.$5 / 252;
    final dailyVol = f.$6 / sqrt(252);
    var price = 0.5 + rnd.nextDouble() * 2;
    final out = <PricePoint>[];
    for (var d = start; !d.isAfter(today); d = d.add(const Duration(days: 1))) {
      if (d.weekday >= DateTime.saturday) continue;
      // Box-Muller ile normal dağılım.
      final u1 = rnd.nextDouble().clamp(1e-9, 1.0);
      final u2 = rnd.nextDouble();
      final z = sqrt(-2 * log(u1)) * cos(2 * pi * u2);
      price *= exp(dailyDrift - dailyVol * dailyVol / 2 + dailyVol * z);
      out.add(PricePoint(d, double.parse(price.toStringAsFixed(6))));
    }
    return out;
  }

  double? _returnFor(List<PricePoint> s, FundPeriod p) {
    final from = p.startFrom(today);
    final first = s.firstWhere((x) => !x.date.isBefore(from), orElse: () => s.first);
    if (first.date.isAfter(from.add(const Duration(days: 10)))) return null;
    return (s.last.price / first.price - 1) * 100;
  }

  @override
  Future<List<FundSummary>> fetchFundList() async {
    return [
      for (final f in _funds)
        () {
          final s = _series(f.$1);
          return FundSummary(
            code: f.$1,
            name: f.$2,
            kind: f.$3,
            category: f.$4,
            price: s.last.price,
            riskLevel: f.$7,
            returns: {
              for (final p in FundPeriod.values)
                if (_returnFor(s, p) case final r?) p: r,
            },
          );
        }(),
    ];
  }

  @override
  Future<List<PricePoint>> fetchHistory(String code, FundPeriod period) async {
    final from = period.startFrom(today);
    return _series(code).where((p) => !p.date.isBefore(from)).toList();
  }

  @override
  Future<FundDetail?> fetchDetail(FundSummary summary) async {
    final s = _series(summary.code);
    final rnd = Random(summary.code.hashCode);
    return FundDetail(
      summary: summary,
      lastPrice: s.last.price,
      dailyReturn: (s.last.price / s[s.length - 2].price - 1) * 100,
      fundSize: 1e8 + rnd.nextDouble() * 5e10,
      investorCount: 500 + rnd.nextInt(400000),
      categoryRank: 1 + rnd.nextInt(40),
      categoryCount: 40 + rnd.nextInt(60),
      marketShare: rnd.nextDouble() * 3,
    );
  }
}
