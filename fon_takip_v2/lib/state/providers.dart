import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/models/benchmark.dart';
import '../data/models/fund.dart';
import '../data/models/transaction.dart';
import '../data/repository/fund_repository.dart';
import '../data/repository/portfolio_store.dart';
import '../data/sources/benchmark_source.dart';
import '../data/sources/demo_source.dart';
import '../data/sources/fund_data_source.dart';
import '../data/sources/static_json_source.dart';
import '../data/sources/tefas_source.dart';
import '../domain/portfolio_calc.dart';

/// `main()` içinde gerçek örnekle değiştirilir.
final sharedPrefsProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPrefsProvider override edilmeli'),
);

// ---------------------------------------------------------------- Ayarlar

enum SourceKind { tefas, staticJson, demo }

class AppSettings {
  const AppSettings({
    required this.source,
    this.staticUrl = '',
    this.themeMode = ThemeMode.system,
    this.onboarded = false,
  });

  final SourceKind source;
  final String staticUrl;
  final ThemeMode themeMode;
  final bool onboarded;

  AppSettings copyWith({
    SourceKind? source,
    String? staticUrl,
    ThemeMode? themeMode,
    bool? onboarded,
  }) => AppSettings(
    source: source ?? this.source,
    staticUrl: staticUrl ?? this.staticUrl,
    themeMode: themeMode ?? this.themeMode,
    onboarded: onboarded ?? this.onboarded,
  );
}

/// `flutter build web --dart-define=DATA_URL=data/` ile verilen, sayfaya
/// göre göreli veri adresi.
const _bundledDataUrl = String.fromEnvironment('DATA_URL');

class SettingsNotifier extends Notifier<AppSettings> {
  SharedPreferences get _p => ref.read(sharedPrefsProvider);

  @override
  AppSettings build() {
    final p = ref.watch(sharedPrefsProvider);
    // Web'de TEFAS'a tarayıcıdan erişilemez (CORS), varsayılan demo olsun.
    // Web'de TEFAS'a tarayıcıdan erişilemez (CORS). Derlemede DATA_URL
    // verildiyse (GitHub Pages yayını) uygulamayla birlikte yayınlanan JSON
    // veriyi, verilmediyse demo veriyi kullan.
    final hostedData = kIsWeb && _bundledDataUrl.isNotEmpty
        ? Uri.base.resolve(_bundledDataUrl).toString()
        : '';
    final defaultSource = kIsWeb
        ? (hostedData.isNotEmpty ? SourceKind.staticJson : SourceKind.demo)
        : SourceKind.tefas;
    final savedUrl = p.getString('settings:staticUrl') ?? '';
    return AppSettings(
      source:
          SourceKind.values.asNameMap()[p.getString('settings:source')] ??
          defaultSource,
      staticUrl: savedUrl.isNotEmpty ? savedUrl : hostedData,
      themeMode:
          ThemeMode.values.asNameMap()[p.getString('settings:theme')] ??
          ThemeMode.system,
      onboarded: p.getBool('settings:onboarded') ?? false,
    );
  }

  Future<void> setSource(SourceKind s, {String? staticUrl}) async {
    await _p.setString('settings:source', s.name);
    if (staticUrl != null) await _p.setString('settings:staticUrl', staticUrl);
    state = state.copyWith(source: s, staticUrl: staticUrl);
  }

  Future<void> setTheme(ThemeMode m) async {
    await _p.setString('settings:theme', m.name);
    state = state.copyWith(themeMode: m);
  }

  Future<void> completeOnboarding() async {
    await _p.setBool('settings:onboarded', true);
    state = state.copyWith(onboarded: true);
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);

// ---------------------------------------------------------------- Veri

final dataSourceProvider = Provider<FundDataSource>((ref) {
  final s = ref.watch(settingsProvider.select((s) => (s.source, s.staticUrl)));
  return switch (s.$1) {
    SourceKind.tefas => TefasDataSource(),
    SourceKind.staticJson when s.$2.isNotEmpty => StaticJsonDataSource(s.$2),
    _ => DemoDataSource(),
  };
});

final repositoryProvider = Provider<FundRepository>(
  (ref) => FundRepository(
    ref.watch(dataSourceProvider),
    ref.watch(sharedPrefsProvider),
  ),
);

final fundListProvider = FutureProvider<List<FundSummary>>(
  (ref) => ref.watch(repositoryProvider).getFundList(),
);

final fundHistoryProvider =
    FutureProvider.family<List<PricePoint>, (String, FundPeriod)>(
      (ref, arg) => ref.watch(repositoryProvider).getHistory(arg.$1, arg.$2),
    );

final fundDetailProvider = FutureProvider.family<FundDetail?, String>((
  ref,
  code,
) async {
  final repo = ref.watch(repositoryProvider);
  final f = await repo.findFund(code);
  if (f == null) return null;
  return repo.getDetail(f);
});

// ---------------------------------------------------------------- Piyasalar

final benchmarkSourceProvider = Provider<BenchmarkSource>((ref) {
  final s = ref.watch(settingsProvider.select((s) => (s.source, s.staticUrl)));
  return switch (s.$1) {
    // Web'de Yahoo'ya tarayıcıdan erişilemez; yayınlanan veri varsa onu kullan.
    SourceKind.tefas when kIsWeb && _bundledDataUrl.isNotEmpty =>
      StaticBenchmarkSource(Uri.base.resolve(_bundledDataUrl).toString()),
    SourceKind.tefas => YahooBenchmarkSource(),
    SourceKind.staticJson when s.$2.isNotEmpty => StaticBenchmarkSource(s.$2),
    _ => DemoBenchmarkSource(),
  };
});

/// Altın / BIST 100 / dolar / euro serileri. 12 saat önbellekte tutulur;
/// ağ hatasında eski önbellek kullanılır, o da yoksa boş döner.
final benchmarksProvider = FutureProvider<BenchmarkSeries>((ref) async {
  final src = ref.watch(benchmarkSourceProvider);
  final prefs = ref.watch(sharedPrefsProvider);
  final key = 'cache:${src.id}:bench';
  BenchmarkSeries? cached;
  DateTime? at;
  final raw = prefs.getString(key);
  if (raw != null) {
    try {
      cached = parseBenchmarksJson(jsonDecode(raw));
      at = DateTime.tryParse(prefs.getString('$key:at') ?? '');
    } catch (_) {}
  }
  final fresh =
      at != null &&
      DateTime.now().difference(at) < const Duration(hours: 12) &&
      (cached?.isNotEmpty ?? false);
  if (fresh) return cached!;
  try {
    final data = await src.fetch();
    if (data.isEmpty) return cached ?? const {};
    try {
      await prefs.setString(key, encodeBenchmarks(data));
      await prefs.setString('$key:at', DateTime.now().toIso8601String());
    } catch (_) {
      /* depolama dolu: yalnızca bellekte kalsın */
    }
    return data;
  } catch (_) {
    return cached ?? const {};
  }
});

// ---------------------------------------------------------------- Portföy

final portfolioStoreProvider = Provider(
  (ref) => PortfolioStore(ref.watch(sharedPrefsProvider)),
);

class TransactionsNotifier extends Notifier<List<FundTransaction>> {
  PortfolioStore get _store => ref.read(portfolioStoreProvider);

  @override
  List<FundTransaction> build() =>
      ref.watch(portfolioStoreProvider).loadTransactions();

  Future<void> _set(List<FundTransaction> txs) async {
    state = txs;
    await _store.saveTransactions(txs);
  }

  Future<void> add(FundTransaction t) => _set([...state, t]);

  Future<void> remove(String id) =>
      _set(state.where((t) => t.id != id).toList());

  Future<void> removeFund(String code) =>
      _set(state.where((t) => t.fundCode != code).toList());

  Future<void> replaceAll(List<FundTransaction> txs) => _set(txs);
}

final transactionsProvider =
    NotifierProvider<TransactionsNotifier, List<FundTransaction>>(
      TransactionsNotifier.new,
    );

class WatchlistNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => ref.watch(portfolioStoreProvider).loadWatchlist();

  Future<void> toggle(String code) async {
    final next = {...state};
    if (!next.remove(code)) next.add(code);
    state = next;
    await ref.read(portfolioStoreProvider).saveWatchlist(next);
  }

  Future<void> replaceAll(Set<String> codes) async {
    state = codes;
    await ref.read(portfolioStoreProvider).saveWatchlist(codes);
  }
}

final watchlistProvider = NotifierProvider<WatchlistNotifier, Set<String>>(
  WatchlistNotifier.new,
);

class PortfolioState {
  const PortfolioState(this.snapshot, this.errors, [this.histories = const {}]);
  final PortfolioSnapshot snapshot;

  /// Portföydeki (satılmış olanlar dahil) her fonun ilk işlemden bu yana
  /// fiyat geçmişi.
  final Map<String, List<PricePoint>> histories;

  /// Fiyatı alınamayan fonlar → hata mesajı.
  final Map<String, String> errors;
}

final portfolioProvider = FutureProvider<PortfolioState>((ref) async {
  final txs = ref.watch(transactionsProvider);
  final repo = ref.watch(repositoryProvider);
  if (txs.isEmpty) return const PortfolioState(PortfolioSnapshot.empty, {});

  final firstByCode = <String, DateTime>{};
  for (final t in txs) {
    final d = firstByCode[t.fundCode];
    if (d == null || t.date.isBefore(d)) firstByCode[t.fundCode] = t.date;
  }
  final histories = <String, List<PricePoint>>{};
  final errors = <String, String>{};
  await Future.wait(
    firstByCode.entries.map((e) async {
      try {
        histories[e.key] = await repo.getHistorySince(e.key, e.value);
      } on DataSourceException catch (err) {
        errors[e.key] = err.message;
      }
    }),
  );
  return PortfolioState(buildSnapshot(txs, histories), errors, histories);
});
