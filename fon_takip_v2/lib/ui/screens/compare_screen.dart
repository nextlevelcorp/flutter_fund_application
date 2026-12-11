import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../data/models/fund.dart';
import '../../state/providers.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';

/// En fazla 4 fonun aynı dönemdeki yüzde getirisini üst üste çizer.
class CompareScreen extends ConsumerStatefulWidget {
  const CompareScreen({super.key, this.initial = const []});
  final List<String> initial;

  @override
  ConsumerState<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends ConsumerState<CompareScreen> {
  static const maxFunds = 4;
  late final List<String> _codes = widget.initial.take(maxFunds).toList();
  FundPeriod _period = FundPeriod.y1;

  Future<void> _add() async {
    final list = await ref.read(fundListProvider.future);
    if (!mounted) return;
    final picked = await showDialog<String>(
      context: context,
      builder: (_) => _PickFundDialog(funds: list, exclude: _codes.toSet()),
    );
    if (picked != null) setState(() => _codes.add(picked));
  }

  @override
  Widget build(BuildContext context) {
    final colors = chartPalette(context);
    final histories = [
      for (final c in _codes) ref.watch(fundHistoryProvider((c, _period))),
    ];
    final loading = histories.any((h) => h.isLoading);
    final series = <ChartSeries>[];
    final rows = <(String, Color, double?)>[];
    for (final (i, h) in histories.indexed) {
      final pts = h.value ?? const <PricePoint>[];
      final color = colors[i % colors.length];
      if (pts.length < 2) {
        rows.add((_codes[i], color, null));
        continue;
      }
      final base = pts.first.price;
      series.add(ChartSeries(
        label: _codes[i],
        color: color,
        points: [for (final p in pts) (p.date, (p.price / base - 1) * 100)],
      ));
      rows.add((_codes[i], color, (pts.last.price / base - 1) * 100));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Karşılaştır')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, c) in _codes.indexed)
                InputChip(
                  avatar: CircleAvatar(backgroundColor: colors[i % colors.length]),
                  label: Text(c),
                  onDeleted: () => setState(() => _codes.removeAt(i)),
                ),
              if (_codes.length < maxFunds)
                ActionChip(
                  avatar: const Icon(Icons.add),
                  label: const Text('Fon ekle'),
                  onPressed: _add,
                ),
            ],
          ),
          const SizedBox(height: 12),
          PeriodSelector(
              value: _period, onChanged: (p) => setState(() => _period = p)),
          const SizedBox(height: 16),
          if (_codes.isEmpty)
            const EmptyState(
              icon: Icons.stacked_line_chart_rounded,
              title: 'Fon seçin',
              message: 'Aynı dönemdeki getirilerini görmek için 2-4 fon ekleyin.',
            )
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 16, 16, 12),
                child: loading
                    ? const SizedBox(
                        height: 260,
                        child: Center(child: CircularProgressIndicator()))
                    : TimeLineChart(
                        height: 260,
                        showLeftAxis: true,
                        valueFormatter: Fmt.signedPct,
                        axisFormatter: Fmt.axisPct,
                        series: series,
                      ),
              ),
            ),
          const SizedBox(height: 12),
          for (final r in rows)
            ListTile(
              leading: CircleAvatar(radius: 6, backgroundColor: r.$2),
              title: Text(r.$1, style: const TextStyle(fontWeight: FontWeight.w700)),
              trailing: r.$3 == null ? const Text('veri yok') : PnlChip(r.$3!),
            ),
        ],
      ),
    );
  }
}

class _PickFundDialog extends StatefulWidget {
  const _PickFundDialog({required this.funds, required this.exclude});
  final List<FundSummary> funds;
  final Set<String> exclude;

  @override
  State<_PickFundDialog> createState() => _PickFundDialogState();
}

class _PickFundDialogState extends State<_PickFundDialog> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final list = widget.funds
        .where((f) =>
            !widget.exclude.contains(f.code) &&
            (_q.isEmpty ||
                f.code.toLowerCase().contains(_q) ||
                f.name.toLowerCase().contains(_q)))
        .take(50)
        .toList();
    return AlertDialog(
      title: const Text('Fon ekle'),
      contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      content: SizedBox(
        width: 420,
        height: 420,
        child: Column(
          children: [
            TextField(
              autofocus: true,
              decoration: const InputDecoration(
                  hintText: 'Ara', prefixIcon: Icon(Icons.search)),
              onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView(
                children: [
                  for (final f in list)
                    ListTile(
                      dense: true,
                      title: Text(f.code,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(f.name,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      onTap: () => Navigator.pop(context, f.code),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('Kapat')),
      ],
    );
  }
}
