import 'fund.dart';

/// Portföyün karşılaştırılabileceği piyasa göstergeleri (hepsi TL cinsinden).
enum Benchmark {
  gold('gold', 'Altın', 'Gram altın (₺)'),
  bist('bist100', 'BIST 100', 'Borsa İstanbul 100 endeksi'),
  usd('usd', 'Dolar', 'USD/TRY'),
  eur('eur', 'Euro', 'EUR/TRY');

  const Benchmark(this.key, this.label, this.description);

  /// JSON'daki anahtar.
  final String key;
  final String label;
  final String description;

  static Benchmark? fromKey(String k) {
    for (final b in values) {
      if (b.key == k) return b;
    }
    return null;
  }
}

typedef BenchmarkSeries = Map<Benchmark, List<PricePoint>>;
