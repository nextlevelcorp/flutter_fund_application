import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../data/models/fund.dart';
import '../../data/models/transaction.dart';
import '../../domain/portfolio_calc.dart';
import '../../state/providers.dart';

Future<void> showAddTransactionSheet(BuildContext context,
    {String? fundCode, TxType type = TxType.buy}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => AddTransactionSheet(initialCode: fundCode, initialType: type),
  );
}

enum _InputMode { amount, units }

class AddTransactionSheet extends ConsumerStatefulWidget {
  const AddTransactionSheet({super.key, this.initialCode, required this.initialType});
  final String? initialCode;
  final TxType initialType;

  @override
  ConsumerState<AddTransactionSheet> createState() => _AddTransactionSheetState();
}

class _AddTransactionSheetState extends ConsumerState<AddTransactionSheet> {
  late TxType _type = widget.initialType;
  FundSummary? _fund;
  DateTime _date = DateTime.now();
  _InputMode _mode = _InputMode.amount;
  final _value = TextEditingController();
  final _price = TextEditingController();
  final _note = TextEditingController();
  PricePoint? _autoPrice;
  bool _loadingPrice = false;
  String? _priceError;
  String? _error;

  @override
  void initState() {
    super.initState();
    final d = DateTime.now();
    _date = DateTime(d.year, d.month, d.day);
    if (widget.initialCode != null) {
      ref.read(repositoryProvider).findFund(widget.initialCode!).then((f) {
        if (!mounted) return;
        setState(() => _fund = f ??
            FundSummary(code: widget.initialCode!, name: '', kind: FundKind.yat));
        _loadPrice();
      }).catchError((_) {
        if (!mounted) return;
        setState(() => _fund =
            FundSummary(code: widget.initialCode!, name: '', kind: FundKind.yat));
        _loadPrice();
      });
    }
  }

  @override
  void dispose() {
    _value.dispose();
    _price.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _loadPrice() async {
    final f = _fund;
    if (f == null) return;
    setState(() {
      _loadingPrice = true;
      _priceError = null;
    });
    try {
      final hist = await ref.read(repositoryProvider).getHistorySince(f.code, _date);
      final p = pointOn(hist, _date);
      if (!mounted) return;
      setState(() {
        _autoPrice = p;
        if (p != null) _price.text = Fmt.price(p.price);
        if (p == null) _priceError = 'Bu tarih için fiyat bulunamadı, elle girin.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _priceError = 'Fiyat alınamadı ($e). Elle girebilirsiniz.');
    } finally {
      if (mounted) setState(() => _loadingPrice = false);
    }
  }

  double get _held {
    final f = _fund;
    if (f == null) return 0;
    return unitsHeld(ref.read(transactionsProvider), f.code, _date);
  }

  Future<void> _save() async {
    final f = _fund;
    final price = Fmt.parse(_price.text);
    final v = Fmt.parse(_value.text);
    setState(() => _error = null);
    if (f == null) return setState(() => _error = 'Bir fon seçin.');
    if (price == null || price <= 0) {
      return setState(() => _error = 'Geçerli bir birim fiyat girin.');
    }
    if (v == null || v <= 0) {
      return setState(() => _error = _mode == _InputMode.amount
          ? 'Geçerli bir tutar girin.'
          : 'Geçerli bir pay adedi girin.');
    }
    var units = _mode == _InputMode.amount ? v / price : v;
    if (_type == TxType.sell) {
      final held = _held;
      if (held <= 0) {
        return setState(() => _error = 'Bu tarihte bu fondan payınız yok.');
      }
      if (units > held * 1.000001) {
        return setState(() => _error =
            'Satılabilecek en fazla ${Fmt.units(held)} pay var.');
      }
      units = min(units, held);
    }
    await ref.read(transactionsProvider.notifier).add(FundTransaction(
          id: '${DateTime.now().microsecondsSinceEpoch}${Random().nextInt(1 << 20)}',
          fundCode: f.code,
          fundName: f.name,
          type: _type,
          date: _date,
          units: units,
          unitPrice: price,
          note: _note.text.trim().isEmpty ? null : _note.text.trim(),
        ));
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final price = Fmt.parse(_price.text);
    final v = Fmt.parse(_value.text);
    String? preview;
    if (price != null && price > 0 && v != null && v > 0) {
      preview = _mode == _InputMode.amount
          ? '≈ ${Fmt.units(v / price)} pay'
          : '≈ ${Fmt.tl(v * price)}';
    }

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_type == TxType.buy ? 'Alım ekle' : 'Satış ekle',
                style: t.textTheme.titleLarge),
            const SizedBox(height: 16),
            SegmentedButton<TxType>(
              segments: const [
                ButtonSegment(
                    value: TxType.buy,
                    label: Text('Alım'),
                    icon: Icon(Icons.south_west_rounded)),
                ButtonSegment(
                    value: TxType.sell,
                    label: Text('Satım'),
                    icon: Icon(Icons.north_east_rounded)),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() => _type = s.first),
            ),
            const SizedBox(height: 16),
            _FundPicker(
              selected: _fund,
              onSelected: (f) {
                setState(() => _fund = f);
                _loadPrice();
              },
            ),
            const SizedBox(height: 12),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () async {
                final now = DateTime.now();
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _date,
                  firstDate: DateTime(now.year - 5, now.month, now.day),
                  lastDate: now,
                  helpText: 'İşlem tarihi',
                );
                if (picked != null) {
                  setState(() => _date = picked);
                  _loadPrice();
                }
              },
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'İşlem tarihi',
                  prefixIcon: Icon(Icons.event_rounded),
                ),
                child: Text(Fmt.date(_date)),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _value,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: _mode == _InputMode.amount ? 'Tutar (₺)' : 'Pay adedi',
                      helperText: preview,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SegmentedButton<_InputMode>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(visualDensity: VisualDensity.compact),
                  segments: const [
                    ButtonSegment(value: _InputMode.amount, label: Text('₺')),
                    ButtonSegment(value: _InputMode.units, label: Text('Pay')),
                  ],
                  selected: {_mode},
                  onSelectionChanged: (s) => setState(() => _mode = s.first),
                ),
              ],
            ),
            if (_type == TxType.sell && _fund != null)
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 4),
                child: Row(
                  children: [
                    Text('Elinizdeki: ${Fmt.units(_held)} pay',
                        style: t.textTheme.bodySmall),
                    const Spacer(),
                    TextButton(
                      onPressed: () => setState(() {
                        _mode = _InputMode.units;
                        _value.text = Fmt.units(_held);
                      }),
                      child: const Text('Tümünü sat'),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            TextField(
              controller: _price,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Birim pay fiyatı',
                helperText: _loadingPrice
                    ? 'Fiyat getiriliyor…'
                    : _priceError ??
                        (_autoPrice == null
                            ? null
                            : '${Fmt.date(_autoPrice!.date)} fiyatı otomatik dolduruldu'),
                helperMaxLines: 2,
                suffixIcon: _loadingPrice
                    ? const Padding(
                        padding: EdgeInsets.all(14),
                        child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2)),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              decoration: const InputDecoration(labelText: 'Not (isteğe bağlı)'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: t.colorScheme.error)),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _save,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fon koduna ya da adına göre arama yapan seçici.
class _FundPicker extends ConsumerWidget {
  const _FundPicker({required this.selected, required this.onSelected});
  final FundSummary? selected;
  final ValueChanged<FundSummary> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final funds = ref.watch(fundListProvider);
    return funds.when(
      loading: () => const InputDecorator(
        decoration: InputDecoration(
            labelText: 'Fon', prefixIcon: Icon(Icons.search_rounded)),
        child: Text('Fon listesi yükleniyor…'),
      ),
      error: (e, _) => _ManualCode(onSelected: onSelected, error: '$e'),
      data: (list) => Autocomplete<FundSummary>(
        key: ValueKey(selected?.code),
        initialValue: selected == null
            ? null
            : TextEditingValue(text: _label(selected!)),
        displayStringForOption: _label,
        optionsBuilder: (v) {
          final q = v.text.trim().toLowerCase();
          if (q.isEmpty) return const Iterable.empty();
          final byCode = list.where((f) => f.code.toLowerCase().startsWith(q));
          final byName = list.where((f) =>
              !f.code.toLowerCase().startsWith(q) &&
              f.name.toLowerCase().contains(q));
          return [...byCode, ...byName].take(30);
        },
        onSelected: onSelected,
        fieldViewBuilder: (context, controller, focus, onSubmit) => TextField(
          controller: controller,
          focusNode: focus,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Fon (kod ya da ad)',
            prefixIcon: Icon(Icons.search_rounded),
          ),
        ),
        optionsViewBuilder: (context, onSel, options) => Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 6,
            borderRadius: BorderRadius.circular(14),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280, maxWidth: 560),
              child: ListView(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                children: [
                  for (final f in options)
                    ListTile(
                      dense: true,
                      title: Text(f.code,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(f.name,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      onTap: () => onSel(f),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _label(FundSummary f) =>
      f.name.isEmpty ? f.code : '${f.code} — ${f.name}';
}

/// Fon listesi alınamazsa kodu elle girme.
class _ManualCode extends StatelessWidget {
  const _ManualCode({required this.onSelected, required this.error});
  final ValueChanged<FundSummary> onSelected;
  final String error;

  @override
  Widget build(BuildContext context) {
    return TextField(
      textCapitalization: TextCapitalization.characters,
      decoration: InputDecoration(
        labelText: 'Fon kodu',
        helperText: 'Fon listesi alınamadı; kodu elle girin.',
        prefixIcon: const Icon(Icons.edit_rounded),
      ),
      onSubmitted: (v) {
        final c = v.trim().toUpperCase();
        if (c.isNotEmpty) {
          onSelected(FundSummary(code: c, name: '', kind: FundKind.yat));
        }
      },
    );
  }
}
