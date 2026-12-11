import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../domain/portfolio_calc.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import 'add_transaction_sheet.dart';
import 'portfolio_sheets.dart';

enum _Tab { open, closed }

class PortfolioScreen extends ConsumerStatefulWidget {
  const PortfolioScreen({super.key});

  @override
  ConsumerState<PortfolioScreen> createState() => _PortfolioScreenState();
}

class _PortfolioScreenState extends ConsumerState<PortfolioScreen> {
  _Tab _tab = _Tab.open;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(portfolioProvider);
    final s = async.value?.snapshot;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Portföy'),
        actions: [
          IconButton.filledTonal(
            tooltip: 'İşlem ekle',
            onPressed: () => showAddTransactionSheet(context),
            icon: const Icon(Icons.add_rounded),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: PillSelector<_Tab>(
              expand: true,
              values: _Tab.values,
              selected: _tab,
              label: (t) => switch (t) {
                _Tab.open =>
                  'Eldekiler${s == null ? '' : ' · ${s.open.length}'}',
                _Tab.closed =>
                  'Satılanlar${s == null ? '' : ' · ${s.closedTrades.length}'}',
              },
              onChanged: (t) => setState(() => _tab = t),
            ),
          ),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => ErrorView(
                error: e,
                onRetry: () => ref.invalidate(portfolioProvider),
              ),
              data: (state) => _tab == _Tab.open
                  ? _OpenList(state.snapshot)
                  : _ClosedList(state),
            ),
          ),
        ],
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
      return EmptyState(
        icon: Icons.pie_chart_outline_rounded,
        title: 'Elinizde fon yok',
        message: 'Aldığınız fonları tarih ve tutarıyla ekleyin.',
        action: FilledButton(
          onPressed: () => showAddTransactionSheet(context),
          child: const Text('Fon ekle'),
        ),
      );
    }
    final t = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Metric('Toplam değer', Text(Fmt.tl(s.totalValue)))),
            Metric(
              'Kâr / zarar',
              PnlText.tl(s.unrealizedPnl),
              sub: PnlText.pct(s.unrealizedPct, style: t.textTheme.bodySmall),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Divider(),
        for (final p in open) ...[
          _PositionRow(
            p,
            weight: s.totalValue == 0 ? 0 : p.marketValue / s.totalValue,
          ),
          const Divider(),
        ],
        const SizedBox(height: 12),
        Text(
          'Ayrıntı ve alımdan bu yana grafik için bir fona dokunun.',
          textAlign: TextAlign.center,
          style: t.textTheme.bodySmall?.copyWith(
            color: t.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _PositionRow extends StatelessWidget {
  const _PositionRow(this.p, {required this.weight});
  final Position p;
  final double weight;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final muted = t.textTheme.bodySmall?.copyWith(
      color: t.colorScheme.onSurfaceVariant,
    );
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => showPositionSheet(context, p.code),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            FundAvatar(p.code, size: 42),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${Fmt.pct(weight * 100)} · ${Fmt.date(p.firstBuy)}',
                    style: muted,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  Fmt.tl(p.marketValue),
                  style: t.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 3),
                PnlText.pct(p.unrealizedPct, style: t.textTheme.bodySmall),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ClosedList extends StatelessWidget {
  const _ClosedList(this.state);
  final PortfolioState state;

  @override
  Widget build(BuildContext context) {
    final s = state.snapshot;
    final closed = s.closedTrades;
    if (closed.isEmpty) {
      return const EmptyState(
        icon: Icons.history_rounded,
        title: 'Henüz satış yok',
        message:
            'Bir fonu sattığınızda sonucu ve satıştan sonra fonun '
            'ne yaptığı burada görünür.',
      );
    }
    final t = Theme.of(context);
    final lastPrice = <String, double>{
      for (final e in state.histories.entries)
        if (e.value.isNotEmpty) e.key: e.value.last.price,
    };

    final cost = closed.fold(0.0, (a, c) => a + c.cost);
    final wins = closed.where((c) => c.pnl > 0).length;
    final avgDays = closed.fold(0, (a, c) => a + c.holdingDays) / closed.length;
    final avgPct = closed.fold(0.0, (a, c) => a + c.pnlPct) / closed.length;
    var heldDiff = 0.0;
    var heldKnown = false;
    for (final c in closed) {
      final lp = lastPrice[c.code];
      if (lp == null) continue;
      heldKnown = true;
      heldDiff += c.valueIfHeld(lp) - c.proceeds;
    }
    final best = closed.reduce((a, b) => a.pnlPct >= b.pnlPct ? a : b);
    final worst = closed.reduce((a, b) => a.pnlPct <= b.pnlPct ? a : b);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
      children: [
        Text(
          'Toplam gerçekleşen',
          style: t.textTheme.labelMedium?.copyWith(
            color: t.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Wrap(
          spacing: 10,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            PnlText.tl(s.realizedPnl, style: t.textTheme.headlineMedium),
            PnlText.pct(
              cost == 0 ? 0 : s.realizedPnl / cost * 100,
              style: t.textTheme.titleMedium,
            ),
          ],
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(
            color: t.colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: Metric('Satış', Text('${closed.length}'))),
                  Expanded(
                    child: Metric(
                      'Kârlı',
                      Text('$wins / ${closed.length}'),
                    ),
                  ),
                  Expanded(
                    child: Metric('Ort. süre', Text('${avgDays.round()} gün')),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: Metric('Ort. getiri', PnlText.pct(avgPct))),
                  Expanded(
                    child: Metric(
                      'En iyi',
                      PnlText.pct(best.pnlPct),
                      sub: Text(best.code, style: t.textTheme.labelSmall),
                    ),
                  ),
                  Expanded(
                    child: Metric(
                      'En kötü',
                      PnlText.pct(worst.pnlPct),
                      sub: Text(worst.code, style: t.textTheme.labelSmall),
                    ),
                  ),
                ],
              ),
              if (heldKnown) ...[
                const SizedBox(height: 14),
                const Divider(),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        heldDiff > 0
                            ? 'Satmasaydınız bugün daha fazla olurdu'
                            : 'Satarak kayıptan kurtardığınız',
                        style: t.textTheme.bodySmall?.copyWith(
                          color: t.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    Text(
                      Fmt.tl(heldDiff.abs()),
                      style: t.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        for (final c in closed) ...[
          _ClosedRow(c, lastPrice: lastPrice[c.code]),
          const Divider(),
        ],
      ],
    );
  }
}

class _ClosedRow extends StatelessWidget {
  const _ClosedRow(this.c, {this.lastPrice});
  final ClosedTrade c;
  final double? lastPrice;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final muted = t.textTheme.bodySmall?.copyWith(
      color: t.colorScheme.onSurfaceVariant,
    );
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => showClosedTradeSheet(context, c),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            FundAvatar(c.code, size: 42),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${Fmt.date(c.sellDate)} · ${c.holdingDays} gün',
                    style: muted,
                  ),
                  if (lastPrice != null) ...[
                    const SizedBox(height: 2),
                    Text.rich(
                      TextSpan(children: [
                        const TextSpan(text: 'Satıştan beri '),
                        TextSpan(
                          text: Fmt.signedPct(c.changeSinceSale(lastPrice!)),
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: context.pnlColor(
                              c.changeSinceSale(lastPrice!),
                            ),
                          ),
                        ),
                      ]),
                      maxLines: 1,
                      style: muted,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                PnlText.tl(c.pnl, style: t.textTheme.bodyMedium),
                const SizedBox(height: 3),
                PnlText.pct(c.pnlPct, style: t.textTheme.bodySmall),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
