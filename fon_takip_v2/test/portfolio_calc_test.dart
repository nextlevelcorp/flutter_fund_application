import 'package:flutter_test/flutter_test.dart';
import 'package:fon_takip/data/models/fund.dart';
import 'package:fon_takip/data/models/transaction.dart';
import 'package:fon_takip/domain/portfolio_calc.dart';

FundTransaction tx(String id, TxType type, String date, double units, double price,
        {String code = 'AAA'}) =>
    FundTransaction(
      id: id,
      fundCode: code,
      fundName: '$code Fonu',
      type: type,
      date: DateTime.parse(date),
      units: units,
      unitPrice: price,
    );

void main() {
  final history = {
    'AAA': [
      PricePoint(DateTime(2026, 1, 2), 1.0),
      PricePoint(DateTime(2026, 2, 2), 2.0),
      PricePoint(DateTime(2026, 3, 2), 3.0),
      PricePoint(DateTime(2026, 3, 3), 3.3),
    ],
  };

  test('ortalama maliyet, kısmi satış ve gerçekleşen kâr', () {
    final s = buildSnapshot([
      tx('1', TxType.buy, '2026-01-02', 100, 1.0), // 100 TL
      tx('2', TxType.buy, '2026-02-02', 100, 2.0), // 200 TL, ort. 1.5
      tx('3', TxType.sell, '2026-03-02', 50, 3.0), // 50 × (3 − 1.5) = 75
    ], history);

    final p = s.positions.single;
    expect(p.units, closeTo(150, 1e-9));
    expect(p.averageCost, closeTo(1.5, 1e-9));
    expect(p.costBasis, closeTo(225, 1e-9));
    expect(p.lastPrice, 3.3);
    expect(p.marketValue, closeTo(495, 1e-9));
    expect(p.unrealizedPnl, closeTo(270, 1e-9));
    expect(p.dailyChange, closeTo(150 * 0.3, 1e-9));

    expect(s.closedTrades, hasLength(1));
    expect(s.closedTrades.single.pnl, closeTo(75, 1e-9));
    expect(s.realizedPnl, closeTo(75, 1e-9));
    expect(s.unrealizedPct, closeTo(120, 1e-9));
  });

  test('tamamen satılan fon açık pozisyonlarda görünmez', () {
    final s = buildSnapshot([
      tx('1', TxType.buy, '2026-01-02', 10, 1.0),
      tx('2', TxType.sell, '2026-02-02', 10, 2.0),
    ], history);
    expect(s.open, isEmpty);
    expect(s.totalValue, 0);
    expect(s.realizedPnl, closeTo(10, 1e-9));
  });

  test('elde olandan fazla satış kırpılır', () {
    final s = buildSnapshot([
      tx('1', TxType.buy, '2026-01-02', 10, 1.0),
      tx('2', TxType.sell, '2026-02-02', 25, 2.0),
    ], history);
    expect(s.closedTrades.single.units, 10);
  });

  test('zaman serisi değer ve maliyeti izler', () {
    final s = buildSnapshot([
      tx('1', TxType.buy, '2026-01-02', 100, 1.0),
      tx('2', TxType.buy, '2026-02-02', 100, 2.0),
    ], history);
    final byDate = {for (final p in s.timeline) p.date: p};
    expect(byDate[DateTime(2026, 1, 2)]!.value, closeTo(100, 1e-9));
    expect(byDate[DateTime(2026, 2, 2)]!.value, closeTo(400, 1e-9));
    expect(byDate[DateTime(2026, 2, 2)]!.invested, closeTo(300, 1e-9));
    expect(s.timeline.last.value, closeTo(660, 1e-9));
  });

  test('priceOn önceki son fiyatı, öncesi yoksa ilkini döner', () {
    final h = history['AAA']!;
    expect(priceOn(h, DateTime(2026, 2, 15)), 2.0);
    expect(priceOn(h, DateTime(2025, 12, 1)), 1.0);
    expect(priceOn(h, DateTime(2027, 1, 1)), 3.3);
    expect(priceOn(const [], DateTime(2026)), isNull);
  });

  test('unitsHeld satış doğrulaması için tarihe göre adet verir', () {
    final txs = [
      tx('1', TxType.buy, '2026-01-02', 10, 1.0),
      tx('2', TxType.sell, '2026-02-02', 4, 2.0),
    ];
    expect(unitsHeld(txs, 'AAA', DateTime(2026, 1, 15)), 10);
    expect(unitsHeld(txs, 'AAA', DateTime(2026, 3, 1)), 6);
    expect(unitsHeld(txs, 'BBB', DateTime(2026, 3, 1)), 0);
  });

  test('FundPeriod.covering en küçük yeterli dönemi seçer', () {
    final now = DateTime(2026, 12, 11);
    expect(FundPeriod.covering(DateTime(2026, 12, 8), now: now), FundPeriod.w1);
    expect(FundPeriod.covering(DateTime(2026, 10, 1), now: now), FundPeriod.m3);
    expect(FundPeriod.covering(DateTime(2025, 1, 1), now: now), FundPeriod.y3);
    expect(FundPeriod.covering(DateTime(2015, 1, 1), now: now), FundPeriod.y5);
  });
}
