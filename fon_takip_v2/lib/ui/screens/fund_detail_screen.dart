import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../data/models/fund.dart';
import '../../data/models/transaction.dart';
import '../../domain/portfolio_calc.dart';
import '../../state/providers.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import 'add_transaction_sheet.dart';
import 'compare_screen.dart';

class FundDetailScreen extends ConsumerStatefulWidget {
  const FundDetailScreen({super.key, required this.code});
  final String code;

  @override
  ConsumerState<FundDetailScreen> createState() => _FundDetailScreenState();
}

class _FundDetailScreenState extends ConsumerState<FundDetailScreen> {
  FundPeriod _period = FundPeriod.y1;

  @override
  Widget build(BuildContext context) {
    final code = widget.code;
    final t = Theme.of(context);
    final list = ref.watch(fundListProvider).value;
    FundSummary? summary;
    for (final f in list ?? const <FundSummary>[]) {
      if (f.code == code) summary = f;
    }
    final watched = ref.watch(watchlistProvider).contains(code);
    final history = ref.watch(fundHistoryProvider((code, _period)));
    final detail = ref.watch(fundDetailProvider(code));
    final txs = ref
        .watch(transactionsProvider)
        .where((t) => t.fundCode == code)
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final position = ref
        .watch(portfolioProvider)
        .value
        ?.snapshot
        .positions
        .where((p) => p.code == code)
        .firstOrNull;
    final name = summary?.name ?? (txs.isNotEmpty ? txs.first.fundName : '');

    return Scaffold(
      appBar: AppBar(
        title: Text(code),
        actions: [
          IconButton(
            tooltip: 'Karşılaştır',
            icon: const Icon(Icons.compare_arrows_rounded),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => CompareScreen(initial: [code]))),
          ),
          IconButton(
            tooltip: watched ? 'İzlemeden çıkar' : 'İzlemeye al',
            icon: Icon(watched ? Icons.star_rounded : Icons.star_border_rounded),
            onPressed: () => ref.read(watchlistProvider.notifier).toggle(code),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => showAddTransactionSheet(context,
                      fundCode: code, type: TxType.buy),
                  icon: const Icon(Icons.add_shopping_cart_rounded),
                  label: const Text('Alım ekle'),
                ),
              ),
              if (position?.isOpen ?? false) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () => showAddTransactionSheet(context,
                        fundCode: code, type: TxType.sell),
                    icon: const Icon(Icons.sell_outlined),
                    label: const Text('Satış ekle'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Text(name, style: t.textTheme.titleMedium),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            if (summary != null) _Tag(summary.kind.label),
            if (summary?.category != null) _Tag(summary!.category!),
            if (summary?.riskLevel != null) _Tag('Risk ${summary!.riskLevel}/7'),
          ]),
          const SizedBox(height: 16),
          history.when(
            loading: () => const SizedBox(
                height: 300, child: Center(child: CircularProgressIndicator())),
            error: (e, _) => SizedBox(
              height: 300,
              child: ErrorView(
                  error: e,
                  onRetry: () =>
                      ref.invalidate(fundHistoryProvider((code, _period)))),
            ),
            data: (pts) => _PriceHeader(points: pts, period: _period),
          ),
          const SizedBox(height: 8),
          PeriodSelector(
            value: _period,
            onChanged: (p) => setState(() => _period = p),
          ),
          if (position != null && (position.isOpen || position.realizedPnl != 0))
            ..._positionSection(context, position),
          if (summary != null && summary.returns.isNotEmpty) ...[
            const SectionHeader('Dönemsel getiriler'),
            _ReturnsGrid(summary.returns),
          ],
          ...detail.maybeWhen(
            data: (d) => d == null ? const <Widget>[] : _detailSection(context, d),
            orElse: () => const <Widget>[],
          ),
          if (txs.isNotEmpty) ...[
            const SectionHeader('İşlemleriniz'),
            Card(
              child: Column(
                children: [
                  for (final tx in txs) _TxTile(tx),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _positionSection(BuildContext context, Position p) {
    final t = Theme.of(context);
    return [
      const SectionHeader('Pozisyonunuz'),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Wrap(
            spacing: 28,
            runSpacing: 16,
            children: [
              StatTile(label: 'Değer', child: Text(Fmt.tl(p.marketValue))),
              StatTile(label: 'Maliyet', child: Text(Fmt.tl(p.costBasis))),
              StatTile(
                label: 'Kâr / zarar',
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  PnlText.tl(p.unrealizedPnl, style: t.textTheme.titleMedium),
                  const SizedBox(width: 6),
                  PnlChip(p.unrealizedPct),
                ]),
              ),
              StatTile(label: 'Pay adedi', child: Text(Fmt.units(p.units))),
              StatTile(
                  label: 'Ortalama maliyet', child: Text(Fmt.price(p.averageCost))),
              if (p.realizedPnl != 0)
                StatTile(
                    label: 'Gerçekleşen',
                    child: PnlText.tl(p.realizedPnl, style: t.textTheme.titleMedium)),
            ],
          ),
        ),
      ),
    ];
  }

  List<Widget> _detailSection(BuildContext context, FundDetail d) {
    final rows = <(String, String)>[
      if (d.fundSize != null) ('Fon büyüklüğü', Fmt.tlCompact(d.fundSize!)),
      if (d.investorCount != null) ('Yatırımcı sayısı', Fmt.integer(d.investorCount!)),
      if (d.categoryRank != null && d.categoryCount != null)
        ('Kategori sırası', '${d.categoryRank} / ${d.categoryCount}'),
      if (d.marketShare != null) ('Pazar payı', Fmt.pct(d.marketShare!)),
      if (d.dailyReturn != null) ('Günlük getiri', Fmt.signedPct(d.dailyReturn!)),
      if (d.isin != null) ('ISIN', d.isin!),
    ];
    if (rows.isEmpty) return const [];
    return [
      const SectionHeader('Fon bilgileri'),
      Card(
        child: Column(
          children: [
            for (final r in rows)
              ListTile(
                dense: true,
                title: Text(r.$1),
                trailing: Text(r.$2,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
          ],
        ),
      ),
    ];
  }
}

class _PriceHeader extends StatelessWidget {
  const _PriceHeader({required this.points, required this.period});
  final List<PricePoint> points;
  final FundPeriod period;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    if (points.isEmpty) {
      return const SizedBox(
          height: 300, child: Center(child: Text('Bu dönem için fiyat yok')));
    }
    final last = points.last;
    final change = points.length < 2 ? 0.0 : (last.price / points.first.price - 1) * 100;
    final color = context.pnlColor(change);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(Fmt.price(last.price),
            style: t.textTheme.headlineMedium
                ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5)),
        Row(children: [
          PnlChip(change),
          const SizedBox(width: 8),
          Text('${period.label} · ${Fmt.date(last.date)}',
              style: t.textTheme.bodySmall
                  ?.copyWith(color: t.colorScheme.onSurfaceVariant)),
        ]),
        const SizedBox(height: 12),
        TimeLineChart(
          height: 230,
          valueFormatter: Fmt.price,
          series: [
            ChartSeries(
              label: 'Fiyat',
              color: color,
              fill: true,
              points: [for (final p in points) (p.date, p.price)],
            ),
          ],
        ),
      ],
    );
  }
}

class _ReturnsGrid extends StatelessWidget {
  const _ReturnsGrid(this.returns);
  final Map<FundPeriod, double> returns;

  @override
  Widget build(BuildContext context) {
    final entries = [
      for (final p in FundPeriod.values)
        if (returns[p] != null) (p, returns[p]!),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(
          children: [
            for (final e in entries)
              SizedBox(
                width: 84,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    children: [
                      Text(e.$1.label,
                          style: Theme.of(context).textTheme.labelMedium),
                      const SizedBox(height: 4),
                      PnlText.pct(e.$2),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: s.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text, style: Theme.of(context).textTheme.labelMedium),
    );
  }
}

class _TxTile extends ConsumerWidget {
  const _TxTile(this.tx);
  final FundTransaction tx;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final buy = tx.type == TxType.buy;
    final s = Theme.of(context).colorScheme;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: buy ? s.primaryContainer : s.tertiaryContainer,
        child: Icon(buy ? Icons.south_west_rounded : Icons.north_east_rounded,
            color: buy ? s.onPrimaryContainer : s.onTertiaryContainer, size: 20),
      ),
      title: Text('${buy ? 'Alım' : 'Satım'} · ${Fmt.tl(tx.amount)}'),
      subtitle: Text(
          '${Fmt.date(tx.date)} · ${Fmt.units(tx.units)} pay × ${Fmt.price(tx.unitPrice)}'
          '${tx.note != null ? '\n${tx.note}' : ''}'),
      isThreeLine: tx.note != null,
      trailing: IconButton(
        tooltip: 'Sil',
        icon: const Icon(Icons.delete_outline),
        onPressed: () async {
          final ok = await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
              title: const Text('İşlem silinsin mi?'),
              content: Text(
                  '${Fmt.date(tx.date)} tarihli ${buy ? 'alım' : 'satım'} işlemi silinecek.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(c, false),
                    child: const Text('Vazgeç')),
                FilledButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: const Text('Sil')),
              ],
            ),
          );
          if (ok == true) {
            await ref.read(transactionsProvider.notifier).remove(tx.id);
          }
        },
      ),
    );
  }
}
