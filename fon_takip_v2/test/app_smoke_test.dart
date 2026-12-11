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
    expect(find.text('Portföy gelişimi'), findsOneWidget);

    await tester.tap(find.text('Portföy').last);
    await tester.pumpAndSettle();
    expect(find.text('Eldekiler'), findsOneWidget);
    expect(find.text('Demo Hisse Senedi Fonu'), findsOneWidget);

    await tester.tap(find.text('Fonlar').last);
    await tester.pumpAndSettle();
    expect(find.text('Demo Teknoloji Sektörü Fonu'), findsOneWidget);

    await tester.tap(find.text('Demo Teknoloji Sektörü Fonu'));
    await tester.pumpAndSettle();
    expect(find.text('Dönemsel getiriler'), findsOneWidget);
  });
}
