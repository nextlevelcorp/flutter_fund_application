import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../state/providers.dart';

/// Yeşil/kırmızı, işaretli yüzde ya da tutar.
class PnlText extends StatelessWidget {
  const PnlText.pct(this.value, {super.key, this.style}) : isPct = true;
  const PnlText.tl(this.value, {super.key, this.style}) : isPct = false;

  final double value;
  final bool isPct;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final base = style ?? Theme.of(context).textTheme.bodyMedium!;
    return Text(
      isPct ? Fmt.signedPct(value) : Fmt.signedTl(value),
      style: base.copyWith(
        color: context.pnlColor(value),
        fontWeight: FontWeight.w600,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

/// Yüzdeyi küçük renkli bir hap içinde gösterir.
class PnlChip extends StatelessWidget {
  const PnlChip(this.value, {super.key});
  final double value;

  @override
  Widget build(BuildContext context) {
    final c = context.pnlColor(value);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        Fmt.signedPct(value),
        style: TextStyle(
          color: c,
          fontWeight: FontWeight.w700,
          fontSize: 12.5,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label,
            style: t.textTheme.labelMedium
                ?.copyWith(color: t.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 4),
        DefaultTextStyle.merge(
          style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          child: child,
        ),
      ],
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(title,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 36,
              backgroundColor: t.colorScheme.primaryContainer,
              child: Icon(icon, size: 34, color: t.colorScheme.onPrimaryContainer),
            ),
            const SizedBox(height: 16),
            Text(title,
                style: t.textTheme.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(message,
                textAlign: TextAlign.center,
                style: t.textTheme.bodyMedium
                    ?.copyWith(color: t.colorScheme.onSurfaceVariant)),
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, this.onRetry});
  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.cloud_off_rounded,
      title: 'Veri alınamadı',
      message: '$error',
      action: onRetry == null
          ? null
          : FilledButton.tonalIcon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Tekrar dene'),
            ),
    );
  }
}

/// Demo kaynağı seçiliyse ekranın üstünde uyarı.
class DemoBanner extends ConsumerWidget {
  const DemoBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final src = ref.watch(settingsProvider.select((s) => s.source));
    final url = ref.watch(settingsProvider.select((s) => s.staticUrl));
    final isDemo = src == SourceKind.demo ||
        (src == SourceKind.staticJson && url.isEmpty);
    if (!isDemo) return const SizedBox.shrink();
    final t = Theme.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: t.colorScheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.science_outlined, color: t.colorScheme.onTertiaryContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Demo veri kaynağı açık: fiyatlar gerçek değildir. Ayarlar\'dan değiştirebilirsiniz.',
              style: TextStyle(color: t.colorScheme.onTertiaryContainer),
            ),
          ),
        ],
      ),
    );
  }
}

/// Fon kodunu gösteren yuvarlak rozet.
class FundAvatar extends StatelessWidget {
  const FundAvatar(this.code, {super.key, this.size = 44});
  final String code;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = [
      (scheme.primaryContainer, scheme.onPrimaryContainer),
      (scheme.secondaryContainer, scheme.onSecondaryContainer),
      (scheme.tertiaryContainer, scheme.onTertiaryContainer),
    ];
    final c = palette[code.codeUnits.fold(0, (a, b) => a + b) % palette.length];
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.$1,
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Text(
        code,
        style: TextStyle(
          color: c.$2,
          fontWeight: FontWeight.w800,
          fontSize: size * (code.length > 3 ? 0.24 : 0.3),
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}
