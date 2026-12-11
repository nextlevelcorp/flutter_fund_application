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
  double get unrealizedPct => costBasis == 0 ? 0 : unrealizedPnl / costBasis * 100;
  double get dailyChange =>
      (lastPrice == null || prevPrice == null) ? 0 : units * (lastPrice! - prevPrice!);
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
  });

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
}

class TimelinePoint {
  const TimelinePoint(this.date, this.value, this.invested);
  final DateTime date;
  final double value;
  final double invested;
  double get pnl => value - invested;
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
  double get unrealizedPct => totalCost == 0 ? 0 : unrealizedPnl / totalCost * 100;
  double get realizedPnl => closedTrades.fold(0.0, (a, t) => a + t.pnl);
  double get dailyChange => open.fold(0.0, (a, p) => a + p.dailyChange);
  double get dailyChangePct {
    final prev = totalValue - dailyChange;
    return prev == 0 ? 0 : dailyChange / prev * 100;
  }

  static const empty =
      PortfolioSnapshot(positions: [], closedTrades: [], timeline: []);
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
    );
  }
}

List<FundTransaction> _sorted(Iterable<FundTransaction> txs) => txs.toList()
  ..sort((a, b) {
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
    final l = ledgers.putIfAbsent(t.fundCode, () => _Ledger(t.fundName, t.date));
    if (t.fundName.isNotEmpty) l.name = t.fundName;
    final c = l.apply(t);
    if (c != null) closed.add(c);
  }

  final positions = <Position>[];
  ledgers.forEach((code, l) {
    final s = histories[code] ?? const <PricePoint>[];
    positions.add(Position(
      code: code,
      name: l.name,
      units: l.units,
      costBasis: l.cost,
      realizedPnl: l.realized,
      firstBuy: l.firstBuy,
      lastPrice: s.isEmpty ? null : s.last.price,
      prevPrice: s.length < 2 ? null : s[s.length - 2].price,
      lastPriceDate: s.isEmpty ? null : s.last.date,
    ));
  });
  positions.sort((a, b) => b.marketValue.compareTo(a.marketValue));
  closed.sort((a, b) => b.sellDate.compareTo(a.sellDate));

  // 2) Zaman serisi: ilk işlemden bugüne her işlem günü için değer ve maliyet.
  final start = txs.first.date;
  final dates = <DateTime>{start};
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
    while (ti < txs.length && !txs[ti].date.isAfter(d)) {
      final t = txs[ti++];
      running.putIfAbsent(t.fundCode, () => _Ledger(t.fundName, t.date)).apply(t);
    }
    var value = 0.0, invested = 0.0;
    running.forEach((code, l) {
      if (l.units <= _epsilon) return;
      invested += l.cost;
      final p = priceOn(histories[code] ?? const [], d);
      value += p == null ? l.cost : l.units * p;
    });
    timeline.add(TimelinePoint(d, value, invested));
  }

  return PortfolioSnapshot(
    positions: positions,
    closedTrades: closed,
    timeline: timeline,
  );
}
