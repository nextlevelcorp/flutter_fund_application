import '../data/models/fund.dart';
import '../data/models/transaction.dart';

/// Pay adedi bu değerin altındaysa pozisyon kapanmış sayılır.
const _epsilon = 1e-6;

/// Bir fondaki açık pozisyon (ortalama maliyet yöntemi).
class Position {
  Position({
    required this.code,
    required this.name,
    required this.units,
    required this.costBasis,
    required this.realizedPnl,
    required this.firstBuy,
    this.lastPrice,
    this.prevPrice,
    this.lastPriceDate,
  });

  final String code;
  final String name;
  final double units;

  /// Eldeki payların toplam maliyeti.
  final double costBasis;
  final double realizedPnl;
  final DateTime firstBuy;
  final double? lastPrice;
  final double? prevPrice;
  final DateTime? lastPriceDate;

  bool get isOpen => units > _epsilon;
  double get averageCost => isOpen ? costBasis / units : 0;
  double get marketValue => lastPrice == null ? costBasis : units * lastPrice!;
  double get unrealizedPnl => marketValue - costBasis;
  double get unrealizedPct =>
      costBasis == 0 ? 0 : unrealizedPnl / costBasis * 100;
  double get dailyChange => (lastPrice == null || prevPrice == null)
      ? 0
      : units * (lastPrice! - prevPrice!);
  double get dailyChangePct =>
      (lastPrice == null || prevPrice == null || prevPrice == 0)
      ? 0
      : (lastPrice! / prevPrice! - 1) * 100;
}

/// Gerçekleşmiş (satılmış) bir işlem.
class ClosedTrade {
  const ClosedTrade({
    required this.code,
    required this.name,
    required this.sellDate,
    required this.units,
    required this.proceeds,
    required this.cost,
    required this.firstBuy,
    this.txId = '',
  });

  /// Bu satışı oluşturan işlemin kimliği (silmek için).
  final String txId;
  final String code;
  final String name;
  final DateTime sellDate;
  final double units;
  final double proceeds;
  final double cost;
  final DateTime firstBuy;

  double get pnl => proceeds - cost;
  double get pnlPct => cost == 0 ? 0 : pnl / cost * 100;
  int get holdingDays => sellDate.difference(firstBuy).inDays;
  double get sellPrice => units == 0 ? 0 : proceeds / units;

  /// Satılan paylar elde tutulsaydı [lastPrice] ile bugünkü değeri.
  double valueIfHeld(double lastPrice) => units * lastPrice;

  /// Satıştan bu yana fon fiyatındaki değişim (%).
  double changeSinceSale(double lastPrice) =>
      sellPrice == 0 ? 0 : (lastPrice / sellPrice - 1) * 100;
}

class TimelinePoint {
  const TimelinePoint(
    this.date,
    this.value,
    this.invested, {
    this.flowIn = 0,
    this.flowOut = 0,
  });
  final DateTime date;
  final double value;
  final double invested;

  /// O gün yapılan alımların toplam tutarı.
  final double flowIn;

  /// O gün yapılan satışlardan elde edilen tutar.
  final double flowOut;

  double get pnl => value - invested;
  double get pnlPct => invested == 0 ? 0 : pnl / invested * 100;
}

class PortfolioSnapshot {
  const PortfolioSnapshot({
    required this.positions,
    required this.closedTrades,
    required this.timeline,
  });

  final List<Position> positions;
  final List<ClosedTrade> closedTrades;
  final List<TimelinePoint> timeline;

  List<Position> get open => positions.where((p) => p.isOpen).toList();

  double get totalValue => open.fold(0.0, (a, p) => a + p.marketValue);
  double get totalCost => open.fold(0.0, (a, p) => a + p.costBasis);
  double get unrealizedPnl => totalValue - totalCost;
  double get unrealizedPct =>
      totalCost == 0 ? 0 : unrealizedPnl / totalCost * 100;
  double get realizedPnl => closedTrades.fold(0.0, (a, t) => a + t.pnl);
  double get dailyChange => open.fold(0.0, (a, p) => a + p.dailyChange);
  double get dailyChangePct {
    final prev = totalValue - dailyChange;
    return prev == 0 ? 0 : dailyChange / prev * 100;
  }

  static const empty = PortfolioSnapshot(
    positions: [],
    closedTrades: [],
    timeline: [],
  );
}

/// [series] içinde [date] gününe ya da öncesine ait son fiyat. O tarihten
/// önce veri yoksa ilk fiyat döner. Seri boşsa `null`.
PricePoint? pointOn(List<PricePoint> series, DateTime date) {
  if (series.isEmpty) return null;
  var lo = 0, hi = series.length - 1, best = -1;
  while (lo <= hi) {
    final mid = (lo + hi) >> 1;
    if (!series[mid].date.isAfter(date)) {
      best = mid;
      lo = mid + 1;
    } else {
      hi = mid - 1;
    }
  }
  return series[best < 0 ? 0 : best];
}

double? priceOn(List<PricePoint> series, DateTime date) =>
    pointOn(series, date)?.price;

class _Ledger {
  _Ledger(this.name, this.firstBuy);
  String name;
  DateTime firstBuy;
  double units = 0;
  double cost = 0;
  double realized = 0;

  /// İşlemi uygular; satışsa oluşan [ClosedTrade] döner.
  ClosedTrade? apply(FundTransaction t) {
    if (t.type == TxType.buy) {
      if (units <= _epsilon) firstBuy = t.date;
      units += t.units;
      cost += t.amount;
      return null;
    }
    final sellUnits = t.units.clamp(0.0, units);
    if (sellUnits <= _epsilon) return null;
    final avg = cost / units;
    final soldCost = avg * sellUnits;
    final proceeds = sellUnits * t.unitPrice;
    realized += proceeds - soldCost;
    units -= sellUnits;
    cost -= soldCost;
    if (units <= _epsilon) {
      units = 0;
      cost = 0;
    }
    return ClosedTrade(
      code: t.fundCode,
      name: name,
      sellDate: t.date,
      units: sellUnits,
      proceeds: proceeds,
      cost: soldCost,
      firstBuy: firstBuy,
      txId: t.id,
    );
  }
}

List<FundTransaction> _sorted(Iterable<FundTransaction> txs) =>
    txs.toList()..sort((a, b) {
      final c = a.date.compareTo(b.date);
      if (c != 0) return c;
      // Aynı gün önce alım, sonra satım.
      return a.type.index.compareTo(b.type.index);
    });

/// Belirli bir tarihte bir fonda tutulan pay adedi (satış doğrulaması için).
double unitsHeld(Iterable<FundTransaction> txs, String code, DateTime at) {
  final ledger = _Ledger('', at);
  for (final t in _sorted(txs.where((t) => t.fundCode == code))) {
    if (t.date.isAfter(at)) break;
    ledger.apply(t);
  }
  return ledger.units;
}

/// İşlemler ve fiyat geçmişlerinden portföyün tam resmini çıkarır.
PortfolioSnapshot buildSnapshot(
  List<FundTransaction> transactions,
  Map<String, List<PricePoint>> histories,
) {
  if (transactions.isEmpty) return PortfolioSnapshot.empty;
  final txs = _sorted(transactions);

  // 1) Pozisyonlar ve gerçekleşen işlemler.
  final ledgers = <String, _Ledger>{};
  final closed = <ClosedTrade>[];
  for (final t in txs) {
    final l = ledgers.putIfAbsent(
      t.fundCode,
      () => _Ledger(t.fundName, t.date),
    );
    if (t.fundName.isNotEmpty) l.name = t.fundName;
    final c = l.apply(t);
    if (c != null) closed.add(c);
  }

  final positions = <Position>[];
  ledgers.forEach((code, l) {
    final s = histories[code] ?? const <PricePoint>[];
    positions.add(
      Position(
        code: code,
        name: l.name,
        units: l.units,
        costBasis: l.cost,
        realizedPnl: l.realized,
        firstBuy: l.firstBuy,
        lastPrice: s.isEmpty ? null : s.last.price,
        prevPrice: s.length < 2 ? null : s[s.length - 2].price,
        lastPriceDate: s.isEmpty ? null : s.last.date,
      ),
    );
  });
  positions.sort((a, b) => b.marketValue.compareTo(a.marketValue));
  closed.sort((a, b) => b.sellDate.compareTo(a.sellDate));

  // 2) Zaman serisi: ilk işlemden bugüne her işlem günü için değer ve maliyet.
  final start = txs.first.date;
  final dates = <DateTime>{for (final t in txs) t.date};
  for (final s in histories.values) {
    for (final p in s) {
      if (!p.date.isBefore(start)) dates.add(p.date);
    }
  }
  final sortedDates = dates.toList()..sort();
  final running = <String, _Ledger>{};
  var ti = 0;
  final timeline = <TimelinePoint>[];
  for (final d in sortedDates) {
    var flowIn = 0.0, flowOut = 0.0;
    while (ti < txs.length && !txs[ti].date.isAfter(d)) {
      final t = txs[ti++];
      final c = running
          .putIfAbsent(t.fundCode, () => _Ledger(t.fundName, t.date))
          .apply(t);
      if (t.type == TxType.buy) flowIn += t.amount;
      if (c != null) flowOut += c.proceeds;
    }
    var value = 0.0, invested = 0.0;
    running.forEach((code, l) {
      if (l.units <= _epsilon) return;
      invested += l.cost;
      final p = priceOn(histories[code] ?? const [], d);
      value += p == null ? l.cost : l.units * p;
    });
    timeline.add(
      TimelinePoint(d, value, invested, flowIn: flowIn, flowOut: flowOut),
    );
  }

  return PortfolioSnapshot(
    positions: positions,
    closedTrades: closed,
    timeline: timeline,
  );
}

/// Tek bir fonun ilk alımdan bugüne gelişimi (değer, maliyet, getiri).
List<TimelinePoint> positionTimeline(
  Iterable<FundTransaction> transactions,
  String code,
  List<PricePoint> history,
) => buildSnapshot(transactions.where((t) => t.fundCode == code).toList(), {
  code: history,
}).timeline;

/// Zaman ağırlıklı getiri endeksi (başlangıç = 1). Para giriş/çıkışlarının
/// etkisini ayıklar; böylece portföy, altın ya da dolar gibi bir göstergeyle
/// aynı ölçekte karşılaştırılabilir.
List<(DateTime, double)> twrIndex(List<TimelinePoint> timeline) {
  final out = <(DateTime, double)>[];
  var idx = 1.0;
  for (var i = 0; i < timeline.length; i++) {
    final p = timeline[i];
    if (i > 0) {
      final prev = timeline[i - 1].value;
      if (prev > 0) {
        final r = (p.value + p.flowOut - p.flowIn) / prev;
        if (r.isFinite && r > 0) idx *= r;
      }
    }
    // Portföy tamamen boşaldıysa (değer 0) endeks sabit kalır.
    out.add((p.date, idx));
  }
  return out;
}

/// [from] tarihinden itibaren yüzde değişim serisi (ilk nokta %0).
List<(DateTime, double)> rebasePct(
  List<(DateTime, double)> series,
  DateTime from,
) {
  if (series.isEmpty) return const [];
  // Taban: [from] günü ya da öncesindeki son değer; yoksa ilk değer.
  final atOrBefore = series.where((p) => !p.$1.isAfter(from));
  final base = atOrBefore.isEmpty ? series.first : atOrBefore.last;
  if (base.$2 == 0) return const [];
  return [
    if (base.$1.isBefore(from)) (from, 0.0),
    for (final p in series)
      if (!p.$1.isBefore(from)) (p.$1, (p.$2 / base.$2 - 1) * 100),
  ];
}

/// Fiyat serisini (tarih, fiyat) kayıtlarına çevirir.
List<(DateTime, double)> asSeries(List<PricePoint> pts) => [
  for (final p in pts) (p.date, p.price),
];

/// "Aynı alım-satımları bu göstergeyle yapsaydım" sonucu.
class SameFlowsOutcome {
  const SameFlowsOutcome({
    required this.value,
    required this.totalIn,
    required this.totalOut,
  });

  /// Bugün elde kalacak tutar.
  final double value;
  final double totalIn;
  final double totalOut;

  double get pnl => value + totalOut - totalIn;
  double get pnlPct => totalIn == 0 ? 0 : pnl / totalIn * 100;
}

/// Her alımda aynı tutarla göstergeden alır. Bir fonun payının belli bir
/// oranı satıldığında, o fon için alınmış gösterge payının da aynı oranı
/// satılır (fonun satış tutarı kadar değil: aksi halde fon göstergeden çok
/// kazandıysa gösterge bakiyesi sıfırlanırdı). Veri kapsamıyorsa `null`.
SameFlowsOutcome? simulateSameFlows(
  List<FundTransaction> transactions,
  List<PricePoint> series,
) {
  if (series.isEmpty || transactions.isEmpty) return null;
  final txs = _sorted(transactions);
  if (txs.first.date.isBefore(
    series.first.date.subtract(const Duration(days: 7)),
  )) {
    return null;
  }
  final fundUnits = <String, double>{};
  final benchUnits = <String, double>{};
  var totalIn = 0.0, totalOut = 0.0;
  for (final t in txs) {
    final price = priceOn(series, t.date)!;
    final held = fundUnits[t.fundCode] ?? 0;
    if (t.type == TxType.buy) {
      fundUnits[t.fundCode] = held + t.units;
      benchUnits[t.fundCode] = (benchUnits[t.fundCode] ?? 0) + t.amount / price;
      totalIn += t.amount;
    } else if (held > _epsilon) {
      final ratio = (t.units / held).clamp(0.0, 1.0);
      final b = benchUnits[t.fundCode] ?? 0;
      final take = b * ratio;
      benchUnits[t.fundCode] = b - take;
      fundUnits[t.fundCode] = held - held * ratio;
      totalOut += take * price;
    }
  }
  final units = benchUnits.values.fold(0.0, (a, u) => a + u);
  return SameFlowsOutcome(
    value: units * series.last.price,
    totalIn: totalIn,
    totalOut: totalOut,
  );
}
