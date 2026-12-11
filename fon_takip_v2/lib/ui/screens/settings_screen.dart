import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repository/portfolio_store.dart';
import '../../state/providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  void _snack(BuildContext context, String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _editUrl(BuildContext context, WidgetRef ref) async {
    final current = ref.read(settingsProvider).staticUrl;
    final c = TextEditingController(text: current);
    final url = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('JSON sunucu adresi'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            hintText: 'https://kullanici.github.io/fon-verisi',
            helperText: 'funds.json ve history/ klasörünün bulunduğu adres',
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, c.text.trim()),
              child: const Text('Kaydet')),
        ],
      ),
    );
    if (url == null) return;
    if (url.isNotEmpty && !(Uri.tryParse(url)?.hasScheme ?? false)) {
      if (context.mounted) _snack(context, 'Geçerli bir adres girin (https://…)');
      return;
    }
    await ref
        .read(settingsProvider.notifier)
        .setSource(SourceKind.staticJson, staticUrl: url);
  }

  Future<void> _import(BuildContext context, WidgetRef ref) async {
    final c = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yedekten geri yükle'),
        content: TextField(
          controller: c,
          maxLines: 8,
          decoration:
              const InputDecoration(hintText: 'Yedek JSON metnini yapıştırın'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, c.text),
              child: const Text('Geri yükle')),
        ],
      ),
    );
    if (text == null || text.trim().isEmpty) return;
    try {
      final (txs, watch) = PortfolioStore.parseBackup(text);
      await ref.read(transactionsProvider.notifier).replaceAll(txs);
      await ref.read(watchlistProvider.notifier).replaceAll(watch);
      if (context.mounted) _snack(context, '${txs.length} işlem geri yüklendi.');
    } catch (e) {
      if (context.mounted) _snack(context, 'Yedek okunamadı: $e');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Ayarlar')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          _Header('Veri kaynağı'),
          RadioGroup<SourceKind>(
            groupValue: s.source,
            onChanged: (v) async {
              if (v == SourceKind.staticJson && s.staticUrl.isEmpty) {
                await _editUrl(context, ref);
              } else if (v != null) {
                await ref.read(settingsProvider.notifier).setSource(v);
              }
            },
            child: Column(
              children: [
                RadioListTile(
                  value: SourceKind.tefas,
                  title: const Text('TEFAS (doğrudan)'),
                  subtitle: Text(kIsWeb
                      ? 'Web sürümünde tarayıcı engeller (CORS); mobil uygulamada çalışır.'
                      : 'Uygulama TEFAS sitesinin kullandığı uç noktalara bağlanır. '
                          'Resmî bir API değildir; değişebilir.'),
                  isThreeLine: true,
                ),
                RadioListTile(
                  value: SourceKind.staticJson,
                  title: const Text('Kendi JSON sunucum (önerilen)'),
                  subtitle: Text(s.staticUrl.isEmpty
                      ? 'Günde bir kez güncellenen JSON dosyaları (README\'ye bakın).'
                      : s.staticUrl),
                  secondary: s.source == SourceKind.staticJson
                      ? IconButton(
                          tooltip: 'Adresi değiştir',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => _editUrl(context, ref),
                        )
                      : null,
                ),
                const RadioListTile(
                  value: SourceKind.demo,
                  title: Text('Demo'),
                  subtitle: Text('İnternetsiz, uydurma veriler. Denemek içindir.'),
                ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.cleaning_services_outlined),
            title: const Text('Fiyat önbelleğini temizle'),
            subtitle: const Text('Bir sonraki açılışta veriler yeniden indirilir.'),
            onTap: () async {
              await ref.read(repositoryProvider).clearCache();
              ref.invalidate(fundListProvider);
              ref.invalidate(portfolioProvider);
              if (context.mounted) _snack(context, 'Önbellek temizlendi.');
            },
          ),
          _Header('Görünüm'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(
                    value: ThemeMode.system,
                    label: Text('Sistem'),
                    icon: Icon(Icons.brightness_auto_outlined)),
                ButtonSegment(
                    value: ThemeMode.light,
                    label: Text('Açık'),
                    icon: Icon(Icons.light_mode_outlined)),
                ButtonSegment(
                    value: ThemeMode.dark,
                    label: Text('Koyu'),
                    icon: Icon(Icons.dark_mode_outlined)),
              ],
              selected: {s.themeMode},
              onSelectionChanged: (v) =>
                  ref.read(settingsProvider.notifier).setTheme(v.first),
            ),
          ),
          _Header('Verileriniz'),
          ListTile(
            leading: const Icon(Icons.upload_file_outlined),
            title: const Text('Yedeği panoya kopyala'),
            subtitle: const Text('Tüm işlemler ve izleme listesi (JSON)'),
            onTap: () async {
              final store = ref.read(portfolioStoreProvider);
              final text = store.exportBackup(
                  ref.read(transactionsProvider), ref.read(watchlistProvider));
              await Clipboard.setData(ClipboardData(text: text));
              if (context.mounted) _snack(context, 'Yedek panoya kopyalandı.');
            },
          ),
          ListTile(
            leading: const Icon(Icons.download_outlined),
            title: const Text('Yedekten geri yükle'),
            onTap: () => _import(context, ref),
          ),
          ListTile(
            leading: Icon(Icons.delete_forever_outlined, color: t.colorScheme.error),
            title: Text('Tüm işlemleri sil',
                style: TextStyle(color: t.colorScheme.error)),
            onTap: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('Tüm işlemler silinsin mi?'),
                  content: const Text('Bu işlem geri alınamaz. Önce yedek almanız önerilir.'),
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
                await ref.read(transactionsProvider.notifier).replaceAll([]);
              }
            },
          ),
          _Header('Hakkında'),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Fon fiyatları TEFAS\'ın kamuya açık sayfalarından gelir; veriler '
              'gecikmeli ya da hatalı olabilir. Bu uygulama TEFAS, Takasbank veya '
              'SPK ile bağlantılı değildir ve yatırım tavsiyesi vermez. '
              'Verileriniz yalnızca bu cihazda saklanır.',
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 6),
      child: Text(text,
          style: t.textTheme.labelLarge?.copyWith(
              color: t.colorScheme.primary, fontWeight: FontWeight.w700)),
    );
  }
}
