import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/providers.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pc = PageController();
  int _page = 0;

  static const _pages = [
    (
      Icons.account_balance_wallet_rounded,
      'Fonlarınız tek yerde',
      'Aldığınız yatırım, emeklilik ve borsa yatırım fonlarını tarih ve tutarıyla '
          'ekleyin. Birden çok alım, kısmi satış ve gerçekleşen kâr/zarar desteklenir.'
    ),
    (
      Icons.insights_rounded,
      'Güncel değer ve gelişim',
      'Portföyünüzün toplam değerini, günlük değişimini ve maliyetinize göre '
          'gelişimini grafiklerle izleyin.'
    ),
    (
      Icons.travel_explore_rounded,
      'Fonları keşfedin',
      'Tüm fonları getiriye göre sıralayın, izleme listesine alın ve '
          'en fazla dört fonu aynı grafikte karşılaştırın.'
    ),
  ];

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final last = _page == _pages.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () =>
                    ref.read(settingsProvider.notifier).completeOnboarding(),
                child: const Text('Atla'),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pc,
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  for (final p in _pages)
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 140,
                            height: 140,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(colors: [
                                t.colorScheme.primaryContainer,
                                t.colorScheme.tertiaryContainer,
                              ]),
                            ),
                            child: Icon(p.$1,
                                size: 64, color: t.colorScheme.onPrimaryContainer),
                          ),
                          const SizedBox(height: 40),
                          Text(p.$2,
                              textAlign: TextAlign.center,
                              style: t.textTheme.headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 14),
                          Text(p.$3,
                              textAlign: TextAlign.center,
                              style: t.textTheme.bodyLarge?.copyWith(
                                  color: t.colorScheme.onSurfaceVariant)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _pages.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.all(4),
                    width: i == _page ? 22 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _page
                          ? t.colorScheme.primary
                          : t.colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: FilledButton(
                style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52)),
                onPressed: () {
                  if (last) {
                    ref.read(settingsProvider.notifier).completeOnboarding();
                  } else {
                    _pc.nextPage(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOut);
                  }
                },
                child: Text(last ? 'Başla' : 'Devam'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
