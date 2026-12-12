import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../data/models/benchmark.dart';
import '../../data/models/transaction.dart';
import '../../domain/portfolio_calc.dart';
import '../../state/providers.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import 'add_transaction_sheet.dart';
import 'portfolio_sheets.dart';

enum _Range { m1, m3, m6, y1, all }

extension on _Range {
  String get label => switch (this) {
    _Range.m1 => '1A',
    _Range.m3 => '3A',
    _Range.m6 => '6A',
    _Range.y1 => '1Y',
    _Range.all => 'Tümü',
  };
  int? get days => switch (this) {
    _Range.m1 => 31,
    _Range.m3 => 92,
    _Range.m6 => 183,
    _Range.y1 => 365,
    _Range.all => null,
  };
}

enum _ChartMode { compare, value }

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  _Range _range = _Range.all;
  _ChartMode _mode = _ChartMode.compare;
  final Set<Benchmark> _shown = {...Benchmark.values};

  Future<void> _refresh() async {
    final repo = ref.read(repositoryProvider);
    final txs = ref.read(transactionsProvider);
    final first = <String, DateTime>{};
    for (final t in txs) {
      final d = first[t.fundCode];
      if (d == null || t.date.isBefore(d)) first[t.fundCode] = t.date;
    }
    for (final e in first.entries) {
      try {
        await repo.getHistorySince(e.key, e.value, force: true);
      } catch (_) {
        /* hatalar portföy durumunda gösterilir */
      }
    }
    ref.invalidate(portfolioProvider);
    await ref.read(portfolioProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(portfolioProvider);
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fon Takip'),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton.filledTonal(
            tooltip: 'İşlem ekle',
            onPressed: () => showAddTransactionSheet(context),
            icon: const Icon(Icons.add_rounded),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(
          error: e,
          onRetry: () => ref.invalidate(portfolioProvider),
        ),
        data: (state) {
          final s = state.snapshot;
          if (s.positions.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const DemoBanner(),
                const SizedBox(height: 60),
                EmptyState(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'Portföyünüz boş',
                  message:
                      'Fonlarınızı alım tarihi ve tutarıyla ekleyin; '
                      'değerini, kâr/zararını ve altın, borsa, dolar ve '
                      'euroya karşı durumunu burada görün.',
                  action: FilledButton(
                    onPressed: () => showAddTransactionSheet(context),
                    child: const Text('İlk fonu ekle'),
                  ),
                ),
              ],
            );
          }
          final txs = ref.watch(transactionsProvider);
          final bms = ref.watch(benchmarksProvider);
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
              children: [
                const DemoBanner(),
                if (state.errors.isNotEmpty) _ErrorsNote(state.errors),
                _Header(s),
                const SizedBox(height: 22),
                Row(
                  children: [
                    PillSelector<_ChartMode>(
                      values: _ChartMode.values,
                      selected: _mode,
                      label: (m) =>
                          m == _ChartMode.compare ? 'Kıyasla' : 'Değer',
                      onChanged: (m) => setState(() => _mode = m),
                    ),
                    const Spacer(),
                    if (bms.isLoading && _mode == _ChartMode.compare)
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                if (_mode == _ChartMode.value)
                  _ValueChart(s.timeline, _range)
                else
                  _CompareChart(
                    timeline: s.timeline,
                    benchmarks: bms.value ?? const {},
                    shown: _shown,
                    range: _range,
                    onToggle: (b) => setState(
                      () =>
                          _shown.contains(b) ? _shown.remove(b) : _shown.add(b),
                    ),
                  ),
                const SizedBox(height: 12),
                PillSelector<_Range>(
                  expand: true,
                  values: _Range.values,
                  selected: _range,
                  label: (r) => r.label,
                  onChanged: (r) => setState(() => _range = r),
                ),
                if ((bms.value ?? const {}).isNotEmpty) ...[
                  const _SectionTitle(
                    'Aynı parayla',
                    subtitle:
                        'Fonlara yatırdığınız her tutarı aynı gün bunlara '
                        'yatırsaydınız; bir fonu sattığınızda da onun '
                        'karşılığını aynı oranda satsaydınız',
                  ),
                  _SameMoney(s, txs, bms.value!),
                ],
                const _SectionTitle('Dağılım'),
                _Allocation(s),
                const _SectionTitle('Son gün'),
                _Movers(s),
                const SizedBox(height: 8),
                Text(
                  'Karşılaştırmada portföy getirisi para giriş/çıkışlarından '
                  'arındırılmıştır (zaman ağırlıklı). Altın gram TL, dolar ve '
                  'euro TL kurudur.',
                  style: t.textTheme.bodySmall?.copyWith(
                    color: t.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, {this.subtitle});
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 34, bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: t.textTheme.titleMedium),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              style: t.textTheme.bodySmall?.copyWith(
                color: t.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.s);
  final PortfolioSnapshot s;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final muted = t.textTheme.bodySmall?.copyWith(
      color: t.colorScheme.onSurfaceVariant,
    );
    final lastDate = s.open
        .map((p) => p.lastPriceDate)
        .whereType<DateTime>()
        .fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        Text('Toplam değer', style: muted),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            Fmt.tl(s.totalValue),
            style: t.textTheme.displaySmall?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            PnlText.tl(s.unrealizedPnl),
            PnlText.pct(s.unrealizedPct),
            Text('toplam', style: muted),
            const SizedBox(width: 6),
            PnlText.pct(s.dailyChangePct),
            Text('son gün', style: muted),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: Metric('Maliyet', Text(Fmt.tl(s.totalCost)))),
            Expanded(child: Metric('Gerçekleşen', PnlText.tl(s.realizedPnl))),
          ],
        ),
        if (lastDate != null) ...[
          const SizedBox(height: 10),
          Text('Fiyatlar: ${Fmt.date(lastDate)}', style: muted),
        ],
      ],
    );
  }
}

DateTime? _rangeStart(List<TimelinePoint> tl, _Range r) {
  if (tl.isEmpty) return null;
  if (r.days == null) return tl.first.date;
  final from = DateTime.now().subtract(Duration(days: r.days!));
  final d = DateTime(from.year, from.month, from.day);
  return d.isBefore(tl.first.date) ? tl.first.date : d;
}

class _ValueChart extends StatelessWidget {
  const _ValueChart(this.timeline, this.range);
  final List<TimelinePoint> timeline;
  final _Range range;

  @override
  Widget build(BuildContext context) {
    final from = _rangeStart(timeline, range);
    final pts = from == null
        ? const <TimelinePoint>[]
        : timeline.where((p) => !p.date.isBefore(from)).toList();
    final t = Theme.of(context);
    return TimeLineChart(
      height: 230,
      valueFormatter: Fmt.tlCompact,
      showLeftAxis: true,
      series: [
        ChartSeries(
          label: 'Değer',
          color: t.colorScheme.onSurface,
          fill: true,
          points: [for (final p in pts) (p.date, p.value)],
        ),
        ChartSeries(
          label: 'Maliyet',
          color: t.colorScheme.outline,
          dashed: true,
          points: [for (final p in pts) (p.date, p.invested)],
        ),
      ],
    );
  }
}

/// Portföy ile altın, BIST 100, dolar ve euronun seçilen dönemdeki yüzde
/// değişimi, aynı grafikte.
class _CompareChart extends StatelessWidget {
  const _CompareChart({
    required this.timeline,
    required this.benchmarks,
    required this.shown,
    required this.range,
    required this.onToggle,
  });

  final List<TimelinePoint> timeline;
  final BenchmarkSeries benchmarks;
  final Set<Benchmark> shown;
  final _Range range;
  final ValueChanged<Benchmark> onToggle;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final from = _rangeStart(timeline, range);
    if (from == null) return const SizedBox.shrink();

    final mine = rebasePct(twrIndex(timeline), from);
    final lines = <(String, Color, List<(DateTime, double)>, Benchmark?)>[
      ('Portföyüm', t.colorScheme.onSurface, mine, null),
      for (final b in Benchmark.values)
        if (benchmarks[b] case final s?)
          (b.label, benchmarkColor(b), rebasePct(asSeries(s), from), b),
    ];
    final end = timeline.last.date;
    final visible = [
      for (final l in lines)
        if (l.$4 == null || shown.contains(l.$4))
          ChartSeries(
            label: l.$1,
            color: l.$2,
            fill: l.$4 == null,
            points: [
              for (final p in l.$3)
                if (!p.$1.isAfter(end.add(const Duration(days: 3)))) p,
            ],
          ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TimeLineChart(
          height: 230,
          showLeftAxis: true,
          zeroLine: true,
          valueFormatter: (v) => Fmt.signedPct(v),
          axisFormatter: Fmt.axisPct,
          series: visible,
        ),
        const SizedBox(height: 14),
        // Lejant: her seri için dönem getirisi; göstergeler dokununca gizlenir.
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final l in lines)
              _LegendChip(
                label: l.$1,
                color: l.$2,
                value: l.$3.isEmpty ? null : l.$3.last.$2,
                on: l.$4 == null || shown.contains(l.$4),
                onTap: l.$4 == null ? null : () => onToggle(l.$4!),
              ),
          ],
        ),
        if (benchmarks.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Piyasa verisi alınamadı; yalnızca portföy gösteriliyor.',
              style: t.textTheme.bodySmall?.copyWith(
                color: t.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}

class _LegendChip extends StatelessWidget {
  const _LegendChip({
    required this.label,
    required this.color,
    required this.value,
    required this.on,
    this.onTap,
  });

  final String label;
  final Color color;
  final double? value;
  final bool on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: on ? 1 : 0.4,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 7, 12, 7),
          decoration: BoxDecoration(
            color: t.colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 7),
              Text(
                label,
                style: t.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (value != null) ...[
                const SizedBox(width: 6),
                Text(
                  Fmt.signedPct(value!),
                  style: t.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SameMoney extends StatelessWidget {
  const _SameMoney(this.s, this.txs, this.benchmarks);
  final PortfolioSnapshot s;
  final List<FundTransaction> txs;
  final BenchmarkSeries benchmarks;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final rows = [
      for (final b in Benchmark.values)
        if (benchmarks[b] case final ser?)
          if (simulateSameFlows(txs, ser) case final o?) (b, o),
    ];
    if (rows.isEmpty) {
      return Text(
        'İlk işleminiz piyasa verisinin kapsadığı dönemden eski.',
        style: t.textTheme.bodySmall,
      );
    }
    final o0 = rows.first.$2;
    final mine = SameFlowsOutcome(
      value: s.totalValue,
      totalIn: o0.totalIn,
      totalOut: s.closedTrades.fold(0.0, (a, c) => a + c.proceeds),
    );
    final muted = t.textTheme.bodySmall?.copyWith(
      color: t.colorScheme.onSurfaceVariant,
    );
    final all = [
      ('Portföyüm', t.colorScheme.onSurface, mine),
      for (final (b, o) in rows) (b.label, benchmarkColor(b), o),
    ]..sort((a, b) => b.$3.pnlPct.compareTo(a.$3.pnlPct));
    final maxAbs = all.fold(0.0, (a, r) => max(a, r.$3.pnlPct.abs()));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(
            'Yatırılan ${Fmt.tl(o0.totalIn)}'
            '${mine.totalOut > 0 ? ' · satışlarla çekilen ${Fmt.tl(mine.totalOut)}' : ''}',
            style: muted,
          ),
        ),
        for (final r in all)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: r.$2,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 84,
                  child: Text(
                    r.$1,
                    style: t.textTheme.bodyMedium?.copyWith(
                      fontWeight: r.$1 == 'Portföyüm'
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, c) => Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        height: 6,
                        width: maxAbs == 0
                            ? 0
                            : c.maxWidth * (r.$3.pnlPct.abs() / maxAbs),
                        decoration: BoxDecoration(
                          color: r.$2.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      Fmt.tl(r.$3.value),
                      style: t.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 170),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PnlText.tl(r.$3.pnl, style: t.textTheme.bodySmall),
                            Text(' · ', style: muted),
                            PnlText.pct(
                              r.$3.pnlPct,
                              style: t.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Allocation extends StatelessWidget {
  const _Allocation(this.s);
  final PortfolioSnapshot s;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final colors = chartPalette(context);
    final open = s.open;
    final total = s.totalValue;
    if (total <= 0) return const SizedBox.shrink();
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 10,
            child: Row(
              children: [
                for (final (i, p) in open.indexed)
                  Expanded(
                    flex: max(1, (p.marketValue / total * 1000).round()),
                    child: Container(
                      margin: EdgeInsets.only(
                        right: i == open.length - 1 ? 0 : 2,
                      ),
                      color: colors[i % colors.length],
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        for (final (i, p) in open.indexed)
          InkWell(
            onTap: () => showPositionSheet(context, p.code),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: colors[i % colors.length],
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 44,
                    child: Text(
                      p.code,
                      style: t.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.textTheme.bodySmall?.copyWith(
                        color: t.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    Fmt.pct(p.marketValue / total * 100),
                    style: t.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Movers extends StatelessWidget {
  const _Movers(this.s);
  final PortfolioSnapshot s;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final movers = s.open.where((p) => p.prevPrice != null).toList()
      ..sort((a, b) => b.dailyChangePct.compareTo(a.dailyChangePct));
    if (movers.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        for (final p in movers.take(6))
          InkWell(
            onTap: () => showPositionSheet(context, p.code),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 54,
                    child: Text(
                      p.code,
                      style: t.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.textTheme.bodySmall?.copyWith(
                        color: t.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  PnlText.tl(p.dailyChange, style: t.textTheme.bodySmall),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 64,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: PnlText.pct(p.dailyChangePct),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _ErrorsNote extends StatelessWidget {
  const _ErrorsNote(this.errors);
  final Map<String, String> errors;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.colorScheme.errorContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        'Fiyatı alınamayan fonlar maliyetiyle gösteriliyor: '
        '${errors.keys.join(', ')}',
        style: t.textTheme.bodySmall?.copyWith(
          color: t.colorScheme.onErrorContainer,
        ),
      ),
    );
  }
}
