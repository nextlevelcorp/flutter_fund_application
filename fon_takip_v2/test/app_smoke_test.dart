import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fon_takip/app.dart';
import 'package:fon_takip/data/models/transaction.dart';
import 'package:fon_takip/state/providers.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    Intl.defaultLocale = 'tr_TR';
    await initializeDateFormatting('tr_TR');
  });

  testWidgets('demo kaynakla özet, portföy ve fonlar ekranları açılır',
      (tester) async {
    final buy = FundTransaction(
      id: '1',
      fundCode: 'DHS',
      fundName: 'Demo Hisse Senedi Fonu',
      type: TxType.buy,
      date: DateTime.now().subtract(const Duration(days: 200)),
      units: 1000,
      unitPrice: 1.0,
    );
    SharedPreferences.setMockInitialValues({
      'settings:source': 'demo',
      'settings:onboarded': true,
    });
    final prefs = await SharedPreferences.getInstance();
    await tester.binding.setSurfaceSize(const Size(420, 900));

    await tester.pumpWidget(ProviderScope(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
      child: const FonTakipApp(),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Portföyünüz boş'), findsOneWidget);

    final container =
        ProviderScope.containerOf(tester.element(find.byType(FonTakipApp)));
    await container.read(transactionsProvider.notifier).add(buy);
    await tester.pumpAndSettle();
    expect(find.text('Toplam değer'), findsOneWidget);
    expect(find.text('Kıyasla'), findsOneWidget);
    // Demo piyasa verisiyle karşılaştırma lejantı ve "aynı parayla" bölümü.
    expect(find.text('Altın'), findsWidgets);
    expect(find.text('BIST 100'), findsWidgets);
    await tester.drag(find.text('Kıyasla'), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('Aynı parayla'), findsOneWidget);
    await tester.drag(find.text('Aynı parayla'), const Offset(0, 500));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Portföy').last);
    await tester.pumpAndSettle();
    expect(find.text('Eldekiler · 1'), findsOneWidget);
    expect(find.text('Demo Hisse Senedi Fonu'), findsOneWidget);

    // Fona dokununca alımdan bu yana gelişim paneli açılır.
    await tester.tap(find.text('Demo Hisse Senedi Fonu'));
    await tester.pumpAndSettle();
    expect(find.text('alımdan beri'), findsOneWidget);
    expect(find.text('Getiri %'), findsOneWidget);
    await tester.tapAt(const Offset(200, 20));
    await tester.pumpAndSettle();

    // Kısmi satıştan sonra Satılanlar sekmesi istatistikleri gösterir.
    await container.read(transactionsProvider.notifier).add(FundTransaction(
          id: '2',
          fundCode: 'DHS',
          fundName: 'Demo Hisse Senedi Fonu',
          type: TxType.sell,
          date: DateTime.now().subtract(const Duration(days: 30)),
          units: 400,
          unitPrice: 1.2,
        ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Satılanlar · 1'));
    await tester.pumpAndSettle();
    expect(find.text('Toplam gerçekleşen'), findsOneWidget);
    expect(find.text('Kârlı'), findsOneWidget);
    await tester.tap(find.text('Demo Hisse Senedi Fonu'));
    await tester.pumpAndSettle();
    expect(find.text('Satıştan sonra'), findsOneWidget);

    // Yanlış girilen satış silinebilir; paylar Eldekiler'e döner.
    await tester.scrollUntilVisible(
      find.text('Bu satışı sil'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Bu satışı sil'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Sil'));
    await tester.pumpAndSettle();
    expect(find.text('Satılanlar · 0'), findsOneWidget);
    expect(container.read(transactionsProvider).length, 1);

    await tester.tap(find.text('Fonlar').last);
    await tester.pumpAndSettle();
    expect(find.text('Demo Teknoloji Sektörü Fonu'), findsOneWidget);

    await tester.tap(find.text('Demo Teknoloji Sektörü Fonu'));
    await tester.pumpAndSettle();
    expect(find.text('Dönemsel getiriler'), findsOneWidget);
  });
}
