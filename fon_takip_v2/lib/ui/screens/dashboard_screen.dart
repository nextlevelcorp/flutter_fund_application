import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../domain/portfolio_calc.dart';
import '../../state/providers.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import 'add_transaction_sheet.dart';
import 'fund_detail_screen.dart';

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

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  _Range _range = _Range.all;
  bool _byCategory = false;

  Future<void> _refresh() async {
    final repo = ref.read(repositoryProvider);
    final codes = ref.read(transactionsProvider).map((t) => t.fundCode).toSet();
    for (final c in codes) {
      final first = ref
          .read(transactionsProvider)
          .where((t) => t.fundCode == c)
          .map((t) => t.date)
          .reduce((a, b) => a.isBefore(b) ? a : b);
      try {
        await repo.getHistorySince(c, first, force: true);
      } catch (_) {/* hatalar portföy durumunda gösterilir */}
    }
    ref.invalidate(portfolioProvider);
    await ref.read(portfolioProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(portfolioProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Özet'),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab-dashboard',
        onPressed: () => showAddTransactionSheet(context),
        icon: const Icon(Icons.add),
        label: const Text('İşlem ekle'),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(
            error: e, onRetry: () => ref.invalidate(portfolioProvider)),
        data: (state) {
          final s = state.snapshot;
          if (s.positions.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const DemoBanner(),
                const SizedBox(height: 40),
                EmptyState(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'Portföyünüz boş',
                  message:
                      'Sahip olduğunuz fonları alım tarihi ve tutarıyla ekleyin; '
                      'güncel değeri, kâr/zararı ve gelişimi burada görün.',
                  action: FilledButton.icon(
                    onPressed: () => showAddTransactionSheet(context),
                    icon: const Icon(Icons.add),
                    label: const Text('İlk fonu ekle'),
                  ),
                ),
              ],
            );
          }
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
              children: [
                const DemoBanner(),
                if (state.errors.isNotEmpty) _ErrorsCard(state.errors),
                _SummaryCard(s),
                const SectionHeader('Portföy gelişimi'),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 16, 16, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _ValueChart(s.timeline, _range),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          children: [
                            for (final r in _Range.values)
                              ChoiceChip(
                                label: Text(r.label),
                                selected: r == _range,
                                showCheckmark: false,
                                visualDensity: VisualDensity.compact,
                                onSelected: (_) => setState(() => _range = r),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                SectionHeader(
                  'Dağılım',
                  trailing: SegmentedButton<bool>(
                    showSelectedIcon: false,
                    style: const ButtonStyle(
                        visualDensity: VisualDensity.compact),
                    segments: const [
                      ButtonSegment(value: false, label: Text('Fon')),
                      ButtonSegment(value: true, label: Text('Kategori')),
                    ],
                    selected: {_byCategory},
                    onSelectionChanged: (v) =>
                        setState(() => _byCategory = v.first),
                  ),
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: _Allocation(s, byCategory: _byCategory),
                  ),
                ),
                const SectionHeader('Bugün'),
                _MoversCard(s),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard(this.s);
  final PortfolioSnapshot s;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final lastDate = s.open
        .map((p) => p.lastPriceDate)
        .whereType<DateTime>()
        .fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [t.colorScheme.primaryContainer, t.colorScheme.secondaryContainer],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Toplam değer',
              style: t.textTheme.labelLarge
                  ?.copyWith(color: t.colorScheme.onPrimaryContainer)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              Fmt.tl(s.totalValue),
              style: t.textTheme.displaySmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: t.colorScheme.onPrimaryContainer,
                letterSpacing: -1,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              PnlText.tl(s.dailyChange),
              const SizedBox(width: 8),
              PnlChip(s.dailyChangePct),
              const SizedBox(width: 8),
              Text('son gün',
                  style: t.textTheme.bodySmall
                      ?.copyWith(color: t.colorScheme.onPrimaryContainer)),
            ],
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 28,
            runSpacing: 14,
            children: [
              StatTile(label: 'Maliyet', child: Text(Fmt.tl(s.totalCost))),
              StatTile(
                label: 'Kâr / zarar',
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  PnlText.tl(s.unrealizedPnl,
                      style: t.textTheme.titleMedium),
                  const SizedBox(width: 6),
                  PnlChip(s.unrealizedPct),
                ]),
              ),
              if (s.closedTrades.isNotEmpty)
                StatTile(
                  label: 'Gerçekleşen',
                  child: PnlText.tl(s.realizedPnl,
                      style: t.textTheme.titleMedium),
                ),
            ],
          ),
          if (lastDate != null) ...[
            const SizedBox(height: 14),
            Text('Son fiyat tarihi: ${Fmt.date(lastDate)}',
                style: t.textTheme.bodySmall?.copyWith(
                    color: t.colorScheme.onPrimaryContainer
                        .withValues(alpha: 0.75))),
          ],
        ],
      ),
    );
  }
}

class _ValueChart extends StatelessWidget {
  const _ValueChart(this.timeline, this.range);
  final List<TimelinePoint> timeline;
  final _Range range;

  @override
  Widget build(BuildContext context) {
    var pts = timeline;
    if (range.days != null && pts.isNotEmpty) {
      final from = pts.last.date.subtract(Duration(days: range.days!));
      pts = pts.where((p) => !p.date.isBefore(from)).toList();
    }
    final colors = chartPalette(context);
    return TimeLineChart(
      valueFormatter: Fmt.tlCompact,
      showLeftAxis: true,
      series: [
        ChartSeries(
          label: 'Değer',
          color: colors[0],
          fill: true,
          points: [for (final p in pts) (p.date, p.value)],
        ),
        ChartSeries(
          label: 'Maliyet',
          color: Theme.of(context).colorScheme.outline,
          dashed: true,
          points: [for (final p in pts) (p.date, p.invested)],
        ),
      ],
    );
  }
}

class _Allocation extends ConsumerWidget {
  const _Allocation(this.s, {required this.byCategory});
  final PortfolioSnapshot s;
  final bool byCategory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = chartPalette(context);
    final groups = <String, double>{};
    if (byCategory) {
      final funds = ref.watch(fundListProvider).value ?? const [];
      final cat = {for (final f in funds) f.code: f.category ?? f.kind.label};
      for (final p in s.open) {
        final k = cat[p.code] ?? 'Bilinmiyor';
        groups[k] = (groups[k] ?? 0) + p.marketValue;
      }
    } else {
      for (final p in s.open) {
        groups[p.code] = p.marketValue;
      }
    }
    final sorted = groups.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final top = sorted.take(6).toList();
    final rest = sorted.skip(6).fold(0.0, (a, e) => a + e.value);
    return AllocationDonut(slices: [
      for (final (i, e) in top.indexed) (e.key, e.value, colors[i % colors.length]),
      if (rest > 0) ('Diğer', rest, Theme.of(context).colorScheme.outline),
    ]);
  }
}

class _MoversCard extends StatelessWidget {
  const _MoversCard(this.s);
  final PortfolioSnapshot s;

  @override
  Widget build(BuildContext context) {
    final movers = s.open.where((p) => p.prevPrice != null).toList()
      ..sort((a, b) => b.dailyChangePct.abs().compareTo(a.dailyChangePct.abs()));
    if (movers.isEmpty) return const SizedBox.shrink();
    return Card(
      child: Column(
        children: [
          for (final p in movers.take(5))
            ListTile(
              leading: FundAvatar(p.code, size: 38),
              title: Text(p.code, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  PnlText.tl(p.dailyChange),
                  PnlText.pct(p.dailyChangePct,
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => FundDetailScreen(code: p.code))),
            ),
        ],
      ),
    );
  }
}

class _ErrorsCard extends StatelessWidget {
  const _ErrorsCard(this.errors);
  final Map<String, String> errors;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Card(
      color: t.colorScheme.errorContainer,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Bazı fonların fiyatı alınamadı; maliyetleriyle gösteriliyor.',
                style: TextStyle(
                    color: t.colorScheme.onErrorContainer,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            for (final e in errors.entries)
              Text('${e.key}: ${e.value}',
                  style: TextStyle(color: t.colorScheme.onErrorContainer)),
          ],
        ),
      ),
    );
  }
}
