import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fon_takip/data/models/fund.dart';
import 'package:fon_takip/data/repository/fund_repository.dart';
import 'package:fon_takip/data/sources/demo_source.dart';
import 'package:fon_takip/data/sources/fund_data_source.dart';
import 'package:fon_takip/data/sources/static_json_source.dart';
import 'package:fon_takip/data/sources/tefas_source.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('TefasDataSource', () {
    test('zarfı açar ve fiyatları sıralar', () async {
      late Map<String, dynamic> sent;
      final client = MockClient((req) async {
        expect(req.url.toString(),
            'https://www.tefas.gov.tr/api/funds/fonFiyatBilgiGetir');
        sent = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'errorCode': null,
            'errorMessage': null,
            'resultList': [
              {'tarih': '2026-12-10', 'fonKodu': 'AAK', 'fiyat': 2.5},
              {'tarih': '2026-12-09T00:00:00', 'fonKodu': 'AAK', 'fiyat': '2,4'},
              {'tarih': '2026-12-08', 'fonKodu': 'AAK', 'fiyat': null},
            ],
          }),
          200,
        );
      });
      final src = TefasDataSource(client: client, minInterval: Duration.zero);
      final h = await src.fetchHistory('aak', FundPeriod.y1);
      expect(sent, {'fonKodu': 'AAK', 'dil': 'TR', 'periyod': 12});
      expect(h.map((p) => p.price), [2.4, 2.5]);
      expect(h.first.date, DateTime(2026, 12, 9));
    });

    test('HTML (WAF/bakım) yanıtında anlaşılır hata verir', () {
      expect(
        () => TefasDataSource.parseEnvelope('<html>blocked</html>'),
        throwsA(isA<DataSourceException>()),
      );
    });

    test('errorMessage hata olarak yükseltilir', () {
      expect(
        () => TefasDataSource.parseEnvelope(
            '{"errorMessage":"Sistem Hatası!!","resultList":null}'),
        throwsA(isA<DataSourceException>()
            .having((e) => e.message, 'message', contains('Sistem Hatası'))),
      );
    });

    test('liste satırındaki getirileri okur', () {
      final f = TefasDataSource.parseListRow({
        'fonKodu': 'tte ',
        'fonUnvan': 'Örnek Fon',
        'fonTurAciklama': 'Hisse Senedi Fonu',
        'getiri1a': 1.5,
        'getiri1y': '45,25',
        'getiri5y': null,
      }, FundKind.yat);
      expect(f.code, 'TTE');
      expect(f.returns[FundPeriod.m1], 1.5);
      expect(f.returns[FundPeriod.y1], 45.25);
      expect(f.returns.containsKey(FundPeriod.y5), isFalse);
    });
  });

  group('StaticJsonDataSource', () {
    test('funds.json ve history dosyalarını okur', () async {
      final now = DateTime.now();
      String d(int daysAgo) => now
          .subtract(Duration(days: daysAgo))
          .toIso8601String()
          .substring(0, 10);
      final client = MockClient((req) async {
        switch (req.url.path) {
          case '/veri/funds.json':
            return http.Response(
                jsonEncode({
                  'funds': [
                    {
                      'code': 'AAK',
                      'name': 'Örnek',
                      'kind': 'EMK',
                      'price': 1.2,
                      'investors': 10,
                      'returns': {'m1': 2.0, 'y1': 30.0},
                    }
                  ]
                }),
                200,
                headers: {'content-type': 'application/json; charset=utf-8'});
          case '/veri/history/AAK.json':
            return http.Response(
                jsonEncode({
                  'prices': [
                    [d(400), 0.8],
                    [d(10), 1.1],
                    [d(1), 1.2],
                  ]
                }),
                200);
        }
        return http.Response('', 404);
      });
      final src = StaticJsonDataSource('https://x.dev/veri/', client: client);
      final list = await src.fetchFundList();
      expect(list.single.kind, FundKind.emk);
      expect(list.single.returns[FundPeriod.y1], 30.0);
      expect((await src.fetchHistory('AAK', FundPeriod.m1)).length, 2);
      expect((await src.fetchHistory('AAK', FundPeriod.y3)).length, 3);
      expect((await src.fetchDetail(list.single))!.investorCount, 10);
    });
  });

  group('FundRepository', () {
    test('önbellekten okur, kaynak hata verirse bayat veriyi döner', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final src = _CountingSource();
      var now = DateTime(2026, 12, 11, 10);
      final repo = FundRepository(src, prefs, clock: () => now);

      await repo.getHistory('X', FundPeriod.m1);
      await repo.getHistory('X', FundPeriod.m1);
      expect(src.calls, 1, reason: 'taze önbellek kullanılmalı');

      now = now.add(const Duration(hours: 7));
      src.fail = true;
      final stale = await repo.getHistory('X', FundPeriod.m1);
      expect(stale, isNotEmpty);
      expect(src.calls, 2);

      // Yeni örnek cihaz önbelleğinden okur.
      final repo2 = FundRepository(src, prefs, clock: () => now);
      expect(await repo2.getHistory('X', FundPeriod.m1), isNotEmpty);
    });
  });

  test('DemoDataSource deterministik ve 5 yıllık veri üretir', () async {
    final a = DemoDataSource(today: DateTime(2026, 12, 11));
    final b = DemoDataSource(today: DateTime(2026, 12, 11));
    final ha = await a.fetchHistory('DHS', FundPeriod.y5);
    final hb = await b.fetchHistory('DHS', FundPeriod.y5);
    expect(ha.length, greaterThan(1200));
    expect(ha.last.price, hb.last.price);
    final list = await a.fetchFundList();
    expect(list.every((f) => f.code.startsWith('D')), isTrue);
  });
}

class _CountingSource implements FundDataSource {
  int calls = 0;
  bool fail = false;

  @override
  String get id => 'count';
  @override
  String get displayName => 'count';

  @override
  Future<FundDetail?> fetchDetail(FundSummary summary) async => null;

  @override
  Future<List<FundSummary>> fetchFundList() async => const [];

  @override
  Future<List<PricePoint>> fetchHistory(String code, FundPeriod period) async {
    calls++;
    if (fail) throw DataSourceException('kapalı');
    return [PricePoint(DateTime(2026, 12, 10), 1.0)];
  }
}
