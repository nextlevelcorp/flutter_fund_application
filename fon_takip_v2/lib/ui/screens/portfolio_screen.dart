import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../domain/portfolio_calc.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import 'add_transaction_sheet.dart';
import 'fund_detail_screen.dart';

class PortfolioScreen extends ConsumerWidget {
  const PortfolioScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(portfolioProvider);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Portföy'),
          bottom: const TabBar(tabs: [
            Tab(text: 'Eldekiler'),
            Tab(text: 'Gerçekleşen'),
          ]),
        ),
        floatingActionButton: FloatingActionButton(
          heroTag: 'fab-portfolio',
          tooltip: 'İşlem ekle',
          onPressed: () => showAddTransactionSheet(context),
          child: const Icon(Icons.add),
        ),
        body: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ErrorView(
              error: e, onRetry: () => ref.invalidate(portfolioProvider)),
          data: (state) => TabBarView(children: [
            _OpenList(state.snapshot),
            _ClosedList(state.snapshot),
          ]),
        ),
      ),
    );
  }
}

class _OpenList extends StatelessWidget {
  const _OpenList(this.s);
  final PortfolioSnapshot s;

  @override
  Widget build(BuildContext context) {
    final open = s.open;
    if (open.isEmpty) {
      return const EmptyState(
        icon: Icons.pie_chart_outline_rounded,
        title: 'Elinizde fon yok',
        message: 'Sağ alttaki + ile bir alım ekleyin.',
      );
    }
    final t = Theme.of(context);
    final total = s.totalValue;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 100),
      itemCount: open.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final p = open[i];
        final weight = total == 0 ? 0.0 : p.marketValue / total;
        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => FundDetailScreen(code: p.code))),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  Row(
                    children: [
                      FundAvatar(p.code),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(p.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: t.textTheme.titleSmall),
                            const SizedBox(height: 2),
                            Text(
                                '${Fmt.units(p.units)} pay · ort. ${Fmt.price(p.averageCost)}',
                                style: t.textTheme.bodySmall?.copyWith(
                                    color: t.colorScheme.onSurfaceVariant)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(Fmt.tl(p.marketValue),
                              style: t.textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          PnlChip(p.unrealizedPct),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: weight,
                            minHeight: 6,
                            backgroundColor:
                                t.colorScheme.surfaceContainerHighest,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(Fmt.pct(weight * 100), style: t.textTheme.labelSmall),
                      const SizedBox(width: 14),
                      PnlText.tl(p.unrealizedPnl, style: t.textTheme.labelMedium),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ClosedList extends StatelessWidget {
  const _ClosedList(this.s);
  final PortfolioSnapshot s;

  @override
  Widget build(BuildContext context) {
    final closed = s.closedTrades;
    if (closed.isEmpty) {
      return const EmptyState(
        icon: Icons.history_rounded,
        title: 'Henüz satış yok',
        message:
            'Bir fonu (tamamen ya da kısmen) sattığınızda gerçekleşen kâr/zarar burada listelenir.',
      );
    }
    final t = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 100),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: StatTile(
                      label: 'Toplam gerçekleşen',
                      child: PnlText.tl(s.realizedPnl,
                          style: t.textTheme.titleLarge)),
                ),
                StatTile(
                    label: 'İşlem', child: Text('${closed.length}')),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        for (final c in closed)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              leading: FundAvatar(c.code, size: 40),
              title: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                '${Fmt.date(c.sellDate)} · ${Fmt.units(c.units)} pay · ${c.holdingDays} gün',
              ),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  PnlText.tl(c.pnl),
                  PnlText.pct(c.pnlPct, style: t.textTheme.bodySmall),
                ],
              ),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => FundDetailScreen(code: c.code))),
            ),
          ),
      ],
    );
  }
}
