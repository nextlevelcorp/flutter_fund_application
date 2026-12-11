/// TEFAS'taki fon türleri.
enum FundKind {
  yat('YAT', 'Yatırım Fonu'),
  emk('EMK', 'Emeklilik Fonu'),
  byf('BYF', 'Borsa Yatırım Fonu');

  const FundKind(this.code, this.label);
  final String code;
  final String label;

  static FundKind fromCode(String? code) => FundKind.values.firstWhere(
        (k) => k.code == code?.toUpperCase(),
        orElse: () => FundKind.yat,
      );
}

/// Getiri dönemleri. [tefasPeriyod], TEFAS `fonFiyatBilgiGetir` uç noktasının
/// kabul ettiği sabit `periyod` kodudur (gün sayısı ya da tarih aralığı kabul
/// etmez; en fazla 5 yıl geriye gider).
enum FundPeriod {
  w1('1H', 13, 7),
  m1('1A', 1, 31),
  m3('3A', 3, 95),
  m6('6A', 6, 190),
  ytd('YB', 0, 366),
  y1('1Y', 12, 380),
  y3('3Y', 36, 365 * 3 + 5),
  y5('5Y', 60, 365 * 5 + 5);

  const FundPeriod(this.label, this.tefasPeriyod, this.coversDays);
  final String label;
  final int tefasPeriyod;
  final int coversDays;

  /// [since] tarihinden bugüne kadar olan aralığı kapsayan en küçük dönem.
  static FundPeriod covering(DateTime since, {DateTime? now}) {
    final days = (now ?? DateTime.now()).difference(since).inDays;
    for (final p in const [w1, m1, m3, m6, y1, y3, y5]) {
      if (days <= p.coversDays) return p;
    }
    return y5;
  }

  DateTime startFrom(DateTime now) {
    if (this == ytd) return DateTime(now.year, 1, 1);
    return now.subtract(Duration(days: coversDays));
  }
}

/// Fon listesinde/arama ekranında gösterilen özet bilgi.
class FundSummary {
  const FundSummary({
    required this.code,
    required this.name,
    required this.kind,
    this.category,
    this.price,
    this.returns = const {},
    this.riskLevel,
  });

  final String code;
  final String name;
  final FundKind kind;
  final String? category;
  final double? price;

  /// Dönem → yüzde getiri (ör. 12.5 = %12,5).
  final Map<FundPeriod, double> returns;
  final int? riskLevel;

  Map<String, dynamic> toJson() => {
        'code': code,
        'name': name,
        'kind': kind.code,
        'category': category,
        'price': price,
        'riskLevel': riskLevel,
        'returns': {for (final e in returns.entries) e.key.name: e.value},
      };

  factory FundSummary.fromJson(Map<String, dynamic> j) => FundSummary(
        code: j['code'] as String,
        name: j['name'] as String? ?? '',
        kind: FundKind.fromCode(j['kind'] as String?),
        category: j['category'] as String?,
        price: (j['price'] as num?)?.toDouble(),
        riskLevel: (j['riskLevel'] as num?)?.toInt(),
        returns: {
          for (final e in ((j['returns'] as Map?) ?? const {}).entries)
            if (e.value is num)
              FundPeriod.values.byName(e.key as String):
                  (e.value as num).toDouble(),
        },
      );
}

/// Fon detay ekranındaki ek bilgiler.
class FundDetail {
  const FundDetail({
    required this.summary,
    this.lastPrice,
    this.dailyReturn,
    this.fundSize,
    this.investorCount,
    this.categoryRank,
    this.categoryCount,
    this.marketShare,
    this.isin,
  });

  final FundSummary summary;
  final double? lastPrice;
  final double? dailyReturn;
  final double? fundSize;
  final int? investorCount;
  final int? categoryRank;
  final int? categoryCount;
  final double? marketShare;
  final String? isin;
}

/// Tek bir günlük birim pay fiyatı.
class PricePoint {
  const PricePoint(this.date, this.price);
  final DateTime date;
  final double price;

  List<Object> toJson() => [date.toIso8601String().substring(0, 10), price];

  factory PricePoint.fromJson(List<dynamic> j) =>
      PricePoint(DateTime.parse(j[0] as String), (j[1] as num).toDouble());
}
