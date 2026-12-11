import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/fund.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import 'compare_screen.dart';
import 'fund_detail_screen.dart';

enum _Filter { all, watch, yat, emk, byf }

extension on _Filter {
  String get label => switch (this) {
        _Filter.all => 'Tümü',
        _Filter.watch => 'İzlenenler',
        _Filter.yat => 'Yatırım',
        _Filter.emk => 'Emeklilik',
        _Filter.byf => 'BYF',
      };
}

class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  String _q = '';
  _Filter _filter = _Filter.all;
  FundPeriod _sortBy = FundPeriod.y1;
  bool _desc = true;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(fundListProvider);
    final watch = ref.watch(watchlistProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fonlar'),
        actions: [
          IconButton(
            tooltip: 'Fon karşılaştır',
            icon: const Icon(Icons.compare_arrows_rounded),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => CompareScreen(initial: watch.take(3).toList()))),
          ),
          IconButton(
            tooltip: 'Listeyi yenile',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () async {
              await ref.read(repositoryProvider).getFundList(force: true);
              ref.invalidate(fundListProvider);
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
              decoration: const InputDecoration(
                hintText: 'Kod ya da ad ile ara (ör. altın, teknoloji)',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final f in _Filter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      avatar: f == _Filter.watch
                          ? const Icon(Icons.star_rounded, size: 18)
                          : null,
                      label: Text(f.label),
                      selected: f == _filter,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 8, 0),
            child: Row(
              children: [
                Text('Sırala:', style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(width: 8),
                DropdownButton<FundPeriod>(
                  value: _sortBy,
                  underline: const SizedBox(),
                  items: [
                    for (final p in FundPeriod.values.where((p) => p != FundPeriod.w1))
                      DropdownMenuItem(value: p, child: Text('${p.label} getiri')),
                  ],
                  onChanged: (p) => setState(() => _sortBy = p!),
                ),
                IconButton(
                  tooltip: _desc ? 'Azalan' : 'Artan',
                  icon: Icon(_desc
                      ? Icons.arrow_downward_rounded
                      : Icons.arrow_upward_rounded),
                  onPressed: () => setState(() => _desc = !_desc),
                ),
              ],
            ),
          ),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => ErrorView(
                  error: e, onRetry: () => ref.invalidate(fundListProvider)),
              data: (all) {
                var list = all.where((f) {
                  final okFilter = switch (_filter) {
                    _Filter.all => true,
                    _Filter.watch => watch.contains(f.code),
                    _Filter.yat => f.kind == FundKind.yat,
                    _Filter.emk => f.kind == FundKind.emk,
                    _Filter.byf => f.kind == FundKind.byf,
                  };
                  if (!okFilter) return false;
                  if (_q.isEmpty) return true;
                  return f.code.toLowerCase().contains(_q) ||
                      f.name.toLowerCase().contains(_q) ||
                      (f.category?.toLowerCase().contains(_q) ?? false);
                }).toList();
                list.sort((a, b) {
                  final ra = a.returns[_sortBy], rb = b.returns[_sortBy];
                  if (ra == null && rb == null) return a.code.compareTo(b.code);
                  if (ra == null) return 1;
                  if (rb == null) return -1;
                  return _desc ? rb.compareTo(ra) : ra.compareTo(rb);
                });
                if (list.isEmpty) {
                  return EmptyState(
                    icon: _filter == _Filter.watch
                        ? Icons.star_border_rounded
                        : Icons.search_off_rounded,
                    title: _filter == _Filter.watch
                        ? 'İzleme listeniz boş'
                        : 'Sonuç yok',
                    message: _filter == _Filter.watch
                        ? 'Fon detayındaki ☆ ile izlemeye alın.'
                        : 'Aramanızı değiştirmeyi deneyin.',
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: list.length + 1,
                  itemBuilder: (context, i) {
                    if (i == 0) {
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                        child: Column(children: [
                          const DemoBanner(),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text('${list.length} fon',
                                style: Theme.of(context).textTheme.labelMedium),
                          ),
                        ]),
                      );
                    }
                    final f = list[i - 1];
                    final r = f.returns[_sortBy];
                    return ListTile(
                      leading: FundAvatar(f.code, size: 42),
                      title: Row(children: [
                        Text(f.code,
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        if (watch.contains(f.code))
                          const Padding(
                            padding: EdgeInsets.only(left: 4),
                            child: Icon(Icons.star_rounded, size: 16),
                          ),
                      ]),
                      subtitle: Text(f.name,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: r == null ? const Text('—') : PnlChip(r),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => FundDetailScreen(code: f.code))),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
