import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fon_takip/data/models/benchmark.dart';
import 'package:fon_takip/data/models/fund.dart';
import 'package:fon_takip/data/models/transaction.dart';
import 'package:fon_takip/data/sources/benchmark_source.dart';
import 'package:fon_takip/domain/portfolio_calc.dart';

FundTransaction tx(String id, TxType type, DateTime date, double units,
        double price, {String code = 'AAA'}) =>
    FundTransaction(
      id: id,
      fundCode: code,
      fundName: 'AAA Fonu',
      type: type,
      date: date,
      units: units,
      unitPrice: price,
    );

void main() {
  test('Yahoo grafik yanıtı günlük kapanışlara çevrilir', () {
    // 2026-01-05 00:00 Londra (UTC+0) ve 2026-01-06; ortadaki kapanış boş.
    final json = {
      'chart': {
        'result': [
          {
            'meta': {'gmtoffset': 0},
            'timestamp': [1767571200, 1767657600, 1767744000],
            'indicators': {
              'quote': [
                {
                  'close': [42.5, null, 43.0]
                }
              ]
            }
          }
        ]
      }
    };
    final pts = parseYahooChart(json);
    expect(pts.length, 2);
    expect(pts.first.date, DateTime(2026, 1, 5));
    expect(pts.first.price, 42.5);
    expect(pts.last.date, DateTime(2026, 1, 7));
  });

  test('gram altın = ons × USD/TRY ÷ 31,1035', () {
    final raw = {
      'goldUsd': [
        PricePoint(DateTime(2026, 1, 5), 3110.34768),
        PricePoint(DateTime(2026, 1, 6), 3110.34768),
      ],
      'usd': [
        PricePoint(DateTime(2026, 1, 2), 40),
        PricePoint(DateTime(2026, 1, 6), 50),
      ],
      'eur': [PricePoint(DateTime(2026, 1, 2), 1)],
    };
    final out = combineYahoo(raw);
    expect(out[Benchmark.gold]!.map((p) => p.price.round()), [4000, 5000]);
    expect(out.containsKey(Benchmark.eur), isFalse); // tek nokta: atlanır
  });

  test('benchmarks.json okunur ve yazılır', () {
    final s = {
      Benchmark.usd: [
        PricePoint(DateTime(2026, 1, 2), 40),
        PricePoint(DateTime(2026, 1, 5), 41),
      ],
    };
    final back = parseBenchmarksJson(jsonDecode(encodeBenchmarks(s)));
    expect(back[Benchmark.usd]!.last.price, 41);
  });

  test('zaman ağırlıklı getiri para girişlerinden etkilenmez', () {
    // Gün 1: 100 TL alım (fiyat 1). Gün 2: fiyat 1,1 → %10.
    // Gün 3: 1000 TL ek alım (fiyat 1,1), gün 4: fiyat 1,21 → toplam %21.
    final d = [for (var i = 1; i <= 4; i++) DateTime(2026, 1, i)];
    final history = {
      'AAA': [
        PricePoint(d[0], 1.0),
        PricePoint(d[1], 1.1),
        PricePoint(d[2], 1.1),
        PricePoint(d[3], 1.21),
      ],
    };
    final s = buildSnapshot([
      tx('1', TxType.buy, d[0], 100, 1.0),
      tx('2', TxType.buy, d[2], 1000 / 1.1, 1.1),
    ], history);
    final idx = twrIndex(s.timeline);
    expect(idx.last.$2, closeTo(1.21, 1e-9));
    final pct = rebasePct(idx, d[1]);
    expect(pct.first.$2, 0);
    expect(pct.last.$2, closeTo(10, 1e-9));
  });

  test('aynı parayla gösterge simülasyonu', () {
    final usd = [
      PricePoint(DateTime(2026, 1, 1), 10),
      PricePoint(DateTime(2026, 2, 1), 20),
      PricePoint(DateTime(2026, 3, 1), 25),
    ];
    final o = simulateSameFlows([
      tx('1', TxType.buy, DateTime(2026, 1, 1), 100, 1), // 100 TL → 10 $
      tx('2', TxType.sell, DateTime(2026, 2, 1), 50, 2), // 100 TL ← 5 $
    ], usd)!;
    expect(o.totalIn, 100);
    expect(o.totalOut, 100);
    expect(o.value, closeTo(125, 1e-9)); // kalan 5 $ × 25
    expect(o.pnlPct, closeTo(125, 1e-9));
  });

  test('fon göstergeden çok kazansa da gösterge bakiyesi sıfırlanmaz', () {
    final usd = [
      PricePoint(DateTime(2026, 1, 1), 10),
      PricePoint(DateTime(2026, 6, 1), 10),
    ];
    // A fonu 3 katına çıkıp tamamen satıldı, B fonu hâlâ elde.
    final o = simulateSameFlows([
      tx('1', TxType.buy, DateTime(2026, 1, 1), 100, 1, code: 'AAA'),
      tx('2', TxType.buy, DateTime(2026, 1, 1), 100, 1, code: 'BBB'),
      tx('3', TxType.sell, DateTime(2026, 2, 1), 100, 3, code: 'AAA'),
    ], usd)!;
    expect(o.totalIn, 200);
    expect(o.totalOut, closeTo(100, 1e-9)); // A için alınan 10 $ satıldı
    expect(o.value, closeTo(100, 1e-9)); // B için alınan 10 $ duruyor
  });

  test('satıştan sonra fiyat değişimi', () {
    final c = ClosedTrade(
      code: 'AAA',
      name: 'AAA',
      sellDate: _d,
      units: 100,
      proceeds: 200,
      cost: 100,
      firstBuy: _d,
    );
    expect(c.sellPrice, 2);
    expect(c.changeSinceSale(2.5), closeTo(25, 1e-9));
    expect(c.valueIfHeld(2.5), 250);
  });
}

final _d = DateTime(2026, 1, 1);
