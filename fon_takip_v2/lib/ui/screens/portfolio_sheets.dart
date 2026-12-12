import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models/benchmark.dart';
import '../../data/models/transaction.dart';
import '../../domain/portfolio_calc.dart';
import '../../state/providers.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import 'add_transaction_sheet.dart';
import 'fund_detail_screen.dart';

Color benchmarkColor(Benchmark b) => switch (b) {
  Benchmark.gold => SeriesColors.gold,
  Benchmark.bist => SeriesColors.bist,
  Benchmark.usd => SeriesColors.usd,
  Benchmark.eur => SeriesColors.eur,
};

Future<void> _showSheet(
  BuildContext context,
  Widget Function(ScrollController) body,
) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.88,
      minChildSize: 0.5,
      maxChildSize: 1,
      builder: (context, controller) => body(controller),
    ),
  );
}

/// Eldeki bir fona dokununca açılan panel: alımdan bu yana gelişim.
Future<void> showPositionSheet(BuildContext context, String code) =>
    _showSheet(context, (c) => _PositionSheet(code: code, controller: c));

/// Satılmış bir işleme dokununca açılan panel: satış sonucu ve sonrası.
Future<void> showClosedTradeSheet(BuildContext context, ClosedTrade trade) =>
    _showSheet(context, (c) => _ClosedTradeSheet(trade: trade, controller: c));

class _SheetHeader extends StatelessWidget {
  const _SheetHeader({required this.code, required this.name, this.caption});
  final String code;
  final String name;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Row(
      children: [
        FundAvatar(code, size: 46),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: t.textTheme.titleSmall,
              ),
              if (caption != null) ...[
                const SizedBox(height: 2),
                Text(
                  caption!,
                  style: t.textTheme.bodySmall?.copyWith(
                    color: t.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

enum _PosChart { pct, value }

class _PositionSheet extends ConsumerStatefulWidget {
  const _PositionSheet({required this.code, required this.controller});
  final String code;
  final ScrollController controller;

  @override
  ConsumerState<_PositionSheet> createState() => _PositionSheetState();
}

class _PositionSheetState extends ConsumerState<_PositionSheet> {
  _PosChart _mode = _PosChart.pct;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final state = ref.watch(portfolioProvider).value;
    final txs = ref.watch(transactionsProvider);
    final bms = ref.watch(benchmarksProvider).value ?? const {};
    final p = state?.snapshot.positions
        .where((p) => p.code == widget.code)
        .firstOrNull;
    if (state == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (p == null) {
      return Center(
        child: Text(
          'Bu fonda kayıtlı işlem kalmadı.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }
    final history = state.histories[p.code] ?? const [];
    final fundTxs = txs.where((x) => x.fundCode == p.code).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    // Yalnızca son açık dönemin (son tamamen satıştan sonraki) gelişimi.
    final timeline = positionTimeline(
      txs,
      p.code,
      history,
    ).where((x) => !x.date.isBefore(p.firstBuy)).toList();
    final days = DateTime.now().difference(p.firstBuy).inDays;

    final chartColor = context.pnlColor(
      timeline.isEmpty ? 0 : timeline.last.pnl,
    );

    return ListView(
      controller: widget.controller,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
      children: [
        _SheetHeader(
          code: p.code,
          name: p.name,
          caption: '${Fmt.date(p.firstBuy)} tarihinden beri · $days gün',
        ),
        const SizedBox(height: 22),
        Text(
          Fmt.tl(p.marketValue),
          style: t.textTheme.headlineMedium?.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            PnlText.tl(p.unrealizedPnl, style: t.textTheme.bodyLarge),
            PnlText.pct(p.unrealizedPct, style: t.textTheme.bodyLarge),
            Text(
              'alımdan beri',
              style: t.textTheme.bodySmall?.copyWith(
                color: t.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Align(
          alignment: Alignment.centerLeft,
          child: PillSelector<_PosChart>(
            values: _PosChart.values,
            selected: _mode,
            label: (m) => m == _PosChart.pct ? 'Getiri %' : 'Değer',
            onChanged: (m) => setState(() => _mode = m),
          ),
        ),
        const SizedBox(height: 14),
        if (timeline.length < 2)
          SizedBox(
            height: 120,
            child: Center(
              child: Text(
                'Fon yeni alındı; grafik için birkaç günlük fiyat gerekiyor.',
                textAlign: TextAlign.center,
                style: t.textTheme.bodyMedium?.copyWith(
                  color: t.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          )
        else
          TimeLineChart(
            height: 210,
            showLeftAxis: true,
            zeroLine: _mode == _PosChart.pct,
            valueFormatter: _mode == _PosChart.pct
                ? Fmt.signedPct
                : Fmt.tlCompact,
            axisFormatter: _mode == _PosChart.pct ? Fmt.axisPct : null,
            markers: [
              for (final x in fundTxs)
                if (!x.date.isBefore(p.firstBuy))
                  (
                    x.date,
                    '',
                    x.type == TxType.buy
                        ? t.colorScheme.outline
                        : context.pnlColor(-1),
                  ),
            ],
            series: _mode == _PosChart.pct
                ? [
                    ChartSeries(
                      label: 'Getiri',
                      color: chartColor,
                      fill: true,
                      points: [for (final x in timeline) (x.date, x.pnlPct)],
                    ),
                  ]
                : [
                    ChartSeries(
                      label: 'Değer',
                      color: t.colorScheme.onSurface,
                      fill: true,
                      points: [for (final x in timeline) (x.date, x.value)],
                    ),
                    ChartSeries(
                      label: 'Maliyet',
                      color: t.colorScheme.outline,
                      dashed: true,
                      points: [for (final x in timeline) (x.date, x.invested)],
                    ),
                  ],
          ),
        const SizedBox(height: 18),
        InfoRow('Pay adedi', Text(Fmt.units(p.units))),
        InfoRow('Ortalama maliyet', Text(Fmt.price(p.averageCost))),
        InfoRow(
          'Güncel fiyat',
          Text(p.lastPrice == null ? '—' : Fmt.price(p.lastPrice!)),
        ),
        InfoRow('Toplam maliyet', Text(Fmt.tl(p.costBasis))),
        InfoRow(
          'Son gün',
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PnlText.tl(p.dailyChange),
              const SizedBox(width: 6),
              PnlText.pct(p.dailyChangePct),
            ],
          ),
        ),
        if (p.realizedPnl != 0)
          InfoRow('Bu fondan gerçekleşen', PnlText.tl(p.realizedPnl)),
        if (bms.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(
            'Aynı parayı bunlara yatırsaydınız',
            style: t.textTheme.titleSmall,
          ),
          const SizedBox(height: 6),
          _SameFlowsList(
            txs: fundTxs.where((x) => !x.date.isBefore(p.firstBuy)).toList(),
            mineValue: p.marketValue,
            benchmarks: bms,
          ),
        ],
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () {
                  Navigator.pop(context);
                  showAddTransactionSheet(
                    context,
                    fundCode: p.code,
                    type: TxType.sell,
                  );
                },
                child: const Text('Sat'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: () {
                  Navigator.pop(context);
                  showAddTransactionSheet(context, fundCode: p.code);
                },
                child: const Text('Alım ekle'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 26),
        Text('İşlemler', style: t.textTheme.titleSmall),
        const SizedBox(height: 2),
        for (final x in fundTxs.reversed) _TxRow(x),
        const SizedBox(height: 10),
        Center(
          child: TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: t.colorScheme.error),
            icon: const Icon(Icons.delete_outline, size: 18),
            label: const Text('Fonu portföyden kaldır'),
            onPressed: () async {
              final ok = await confirmDelete(
                context,
                title: '${p.code} portföyden kaldırılsın mı?',
                message:
                    'Bu fona ait ${fundTxs.length} işlemin tümü (geçmiş '
                    'satışlar dahil) silinecek. Bu işlem geri alınamaz.',
              );
              if (ok && context.mounted) {
                Navigator.pop(context);
                await ref
                    .read(transactionsProvider.notifier)
                    .removeFund(p.code);
              }
            },
          ),
        ),
        Center(
          child: TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => FundDetailScreen(code: p.code),
                ),
              );
            },
            child: Text(
              'Fon detayı ve işlemler',
              style: TextStyle(color: t.colorScheme.onSurfaceVariant),
            ),
          ),
        ),
      ],
    );
  }
}

/// Aynı alım-satımlar altın/BIST/dolar/euro ile yapılsaydı getiriler.
class _SameFlowsList extends StatelessWidget {
  const _SameFlowsList({
    required this.txs,
    required this.mineValue,
    required this.benchmarks,
  });

  final List<FundTransaction> txs;
  final double mineValue;
  final BenchmarkSeries benchmarks;

  @override
  Widget build(BuildContext context) {
    final rows = <(Benchmark, SameFlowsOutcome)>[
      for (final b in Benchmark.values)
        if (benchmarks[b] case final s?)
          if (simulateSameFlows(txs, s) case final o?) (b, o),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    final o0 = rows.first.$2;
    final mine = SameFlowsOutcome(
      value: mineValue,
      totalIn: o0.totalIn,
      totalOut: o0.totalOut,
    );
    return Column(
      children: [
        InfoRow(
          'Bu fon',
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(Fmt.tl(mine.value)),
              const SizedBox(width: 8),
              SizedBox(
                width: 76,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: PnlText.pct(mine.pnlPct),
                ),
              ),
            ],
          ),
        ),
        for (final (b, o) in rows)
          InfoRow(
            b.label,
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(Fmt.tl(o.value)),
                const SizedBox(width: 8),
                SizedBox(
                  width: 76,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: PnlText.pct(o.pnlPct),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ClosedTradeSheet extends ConsumerWidget {
  const _ClosedTradeSheet({required this.trade, required this.controller});
  final ClosedTrade trade;
  final ScrollController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final c = trade;
    final state = ref.watch(portfolioProvider).value;
    final history = state?.histories[c.code] ?? const [];
    final last = history.isEmpty ? null : history.last;
    final from = c.firstBuy.subtract(const Duration(days: 3));
    final pts = [
      for (final p in history)
        if (!p.date.isBefore(from)) (p.date, p.price),
    ];
    final after = last == null ? null : c.changeSinceSale(last.price);
    final heldValue = last == null ? null : c.valueIfHeld(last.price);
    final diff = heldValue == null ? null : heldValue - c.proceeds;

    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
      children: [
        _SheetHeader(
          code: c.code,
          name: c.name,
          caption:
              '${Fmt.date(c.firstBuy)} → ${Fmt.date(c.sellDate)} · '
              '${c.holdingDays} gün',
        ),
        const SizedBox(height: 22),
        Text(
          'Gerçekleşen',
          style: t.textTheme.labelMedium?.copyWith(
            color: t.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Wrap(
          spacing: 10,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            PnlText.tl(c.pnl, style: t.textTheme.headlineMedium),
            PnlText.pct(c.pnlPct, style: t.textTheme.titleMedium),
          ],
        ),
        const SizedBox(height: 18),
        if (pts.length >= 2)
          TimeLineChart(
            height: 200,
            showLeftAxis: true,
            valueFormatter: Fmt.number,
            markers: [
              (c.firstBuy, 'Alış', t.colorScheme.onSurfaceVariant),
              (c.sellDate, 'Satış', context.pnlColor(-1)),
            ],
            series: [
              ChartSeries(
                label: 'Fiyat',
                color: t.colorScheme.onSurface,
                fill: true,
                points: pts,
              ),
            ],
          ),
        const SizedBox(height: 14),
        InfoRow('Satılan pay', Text(Fmt.units(c.units))),
        InfoRow('Alış maliyeti', Text(Fmt.tl(c.cost))),
        InfoRow('Satış tutarı', Text(Fmt.tl(c.proceeds))),
        InfoRow('Satış fiyatı', Text(Fmt.price(c.sellPrice))),
        if (after != null && heldValue != null && diff != null) ...[
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: t.colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Satıştan sonra', style: t.textTheme.titleSmall),
                const SizedBox(height: 10),
                InfoRow(
                  'Fon fiyatı (${Fmt.date(last!.date)})',
                  PnlText.pct(after),
                ),
                InfoRow('Satmasaydınız bugün', Text(Fmt.tl(heldValue))),
                InfoRow('Fark', Text(Fmt.signedTl(diff))),
                const SizedBox(height: 6),
                Text(
                  diff > 0
                      ? 'Fon satıştan sonra yükseldi; elde tutsaydınız '
                            '${Fmt.tl(diff)} daha fazla olacaktı.'
                      : diff < 0
                      ? 'İyi zamanlama: fon satıştan sonra düştü, '
                            '${Fmt.tl(-diff)} kayıptan kurtuldunuz.'
                      : 'Fon fiyatı satıştan bu yana değişmedi.',
                  style: t.textTheme.bodySmall?.copyWith(
                    color: t.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        if (c.txId.isNotEmpty)
          Center(
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: t.colorScheme.error,
              ),
              icon: const Icon(Icons.delete_outline, size: 18),
              label: const Text('Bu satışı sil'),
              onPressed: () async {
                final ok = await confirmDelete(
                  context,
                  title: 'Satış silinsin mi?',
                  message:
                      '${Fmt.date(c.sellDate)} tarihli ${c.code} satışı '
                      'silinecek; satılan ${Fmt.units(c.units)} pay '
                      'yeniden "Eldekiler"e döner.',
                );
                if (ok && context.mounted) {
                  Navigator.pop(context);
                  await ref.read(transactionsProvider.notifier).remove(c.txId);
                }
              },
            ),
          ),
        Center(
          child: TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => FundDetailScreen(code: c.code),
                ),
              );
            },
            child: Text(
              'Fon detayı ve işlemler',
              style: TextStyle(color: t.colorScheme.onSurfaceVariant),
            ),
          ),
        ),
      ],
    );
  }
}

/// Silme onayı. Onaylanırsa `true`.
Future<bool> confirmDelete(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(c).colorScheme.error,
            foregroundColor: Theme.of(c).colorScheme.onError,
          ),
          onPressed: () => Navigator.pop(c, true),
          child: const Text('Sil'),
        ),
      ],
    ),
  );
  return ok == true;
}

/// Tek bir alım/satım satırı; sağdaki çöp kutusuyla silinir.
class _TxRow extends ConsumerWidget {
  const _TxRow(this.tx);
  final FundTransaction tx;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final buy = tx.type == TxType.buy;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: buy ? 'Alım' : 'Satış',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: buy ? null : t.colorScheme.error,
                        ),
                      ),
                      TextSpan(text: '  ${Fmt.date(tx.date)}'),
                    ],
                  ),
                  style: t.textTheme.bodyMedium,
                ),
                Text(
                  '${Fmt.units(tx.units)} pay × ${Fmt.price(tx.unitPrice)}',
                  style: t.textTheme.bodySmall?.copyWith(
                    color: t.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Text(
            Fmt.tl(tx.amount),
            style: t.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          IconButton(
            tooltip: 'İşlemi sil',
            visualDensity: VisualDensity.compact,
            icon: Icon(
              Icons.delete_outline,
              size: 20,
              color: t.colorScheme.onSurfaceVariant,
            ),
            onPressed: () async {
              final ok = await confirmDelete(
                context,
                title: 'İşlem silinsin mi?',
                message:
                    '${Fmt.date(tx.date)} tarihli ${tx.fundCode} '
                    '${buy ? 'alımı' : 'satışı'} '
                    '(${Fmt.tl(tx.amount)}) silinecek.',
              );
              if (ok) {
                await ref.read(transactionsProvider.notifier).remove(tx.id);
              }
            },
          ),
        ],
      ),
    );
  }
}
