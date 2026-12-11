import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../data/models/fund.dart';

/// Grafikte çizilecek bir seri.
class ChartSeries {
  const ChartSeries({
    required this.label,
    required this.points,
    required this.color,
    this.dashed = false,
    this.fill = false,
  });

  final String label;
  final List<(DateTime, double)> points;
  final Color color;
  final bool dashed;
  final bool fill;
}

/// Zaman ekseninde bir ya da daha çok çizgi; dokununca değerleri gösterir.
class TimeLineChart extends StatelessWidget {
  const TimeLineChart({
    super.key,
    required this.series,
    required this.valueFormatter,
    this.height = 220,
    this.showLeftAxis = false,
    this.markers = const [],
    this.zeroLine = false,
    this.axisFormatter,
  });

  /// Sol eksen etiketleri için kısa biçim (verilmezse [valueFormatter]).
  final String Function(double)? axisFormatter;

  final List<ChartSeries> series;
  final String Function(double) valueFormatter;
  final double height;
  final bool showLeftAxis;

  /// Dikey işaret çizgileri: (tarih, etiket, renk).
  final List<(DateTime, String, Color)> markers;

  /// 0 seviyesinde kesikli yatay çizgi (yüzde grafikleri için).
  final bool zeroLine;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final nonEmpty = series.where((s) => s.points.length >= 2).toList();
    if (nonEmpty.isEmpty) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text(
            'Grafik için yeterli veri yok',
            style: TextStyle(color: t.colorScheme.onSurfaceVariant),
          ),
        ),
      );
    }
    final origin = nonEmpty
        .map((s) => s.points.first.$1)
        .reduce((a, b) => a.isBefore(b) ? a : b);
    double x(DateTime d) => d.difference(origin).inHours / 24.0;

    var minY = double.infinity, maxY = -double.infinity, maxX = 0.0;
    for (final s in nonEmpty) {
      for (final p in s.points) {
        minY = min(minY, p.$2);
        maxY = max(maxY, p.$2);
      }
      maxX = max(maxX, x(s.points.last.$1));
    }
    if (zeroLine) {
      minY = min(minY, 0);
      maxY = max(maxY, 0);
    }
    final pad = (maxY - minY).abs() * 0.08 + (maxY.abs() * 0.001) + 1e-9;

    return SizedBox(
      height: height,
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: maxX,
          minY: minY - pad,
          maxY: maxY + pad,
          clipData: const FlClipData.all(),
          gridData: FlGridData(
            show: showLeftAxis,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) => FlLine(
              color: t.colorScheme.outlineVariant,
              strokeWidth: 1,
              dashArray: [2, 4],
            ),
          ),
          extraLinesData: ExtraLinesData(
            horizontalLines: [
              if (zeroLine)
                HorizontalLine(
                  y: 0,
                  color: t.colorScheme.outline.withValues(alpha: 0.6),
                  strokeWidth: 1,
                  dashArray: [4, 4],
                ),
            ],
            verticalLines: [
              for (final m in markers)
                if (x(m.$1) >= 0 && x(m.$1) <= maxX)
                  VerticalLine(
                    x: x(m.$1),
                    color: m.$3.withValues(alpha: 0.7),
                    strokeWidth: 1,
                    dashArray: [3, 3],
                    label: VerticalLineLabel(
                      show: m.$2.isNotEmpty,
                      alignment: Alignment.topRight,
                      padding: const EdgeInsets.only(left: 4, top: 2),
                      style: t.textTheme.labelSmall?.copyWith(
                        color: m.$3,
                        fontWeight: FontWeight.w600,
                      ),
                      labelResolver: (_) => m.$2,
                    ),
                  ),
            ],
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: showLeftAxis,
                reservedSize: 46,
                getTitlesWidget: (v, meta) {
                  if (v == meta.min || v == meta.max) return const SizedBox();
                  return Text(
                    (axisFormatter ?? valueFormatter)(v),
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.fade,
                    style: t.textTheme.labelSmall?.copyWith(
                      color: t.colorScheme.onSurfaceVariant,
                    ),
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 26,
                interval: max(1, maxX / 4),
                getTitlesWidget: (v, meta) {
                  // Uçlardaki etiketler kenardan taşar; atla.
                  if (v == meta.max || v == meta.min) return const SizedBox();
                  final d = origin.add(Duration(hours: (v * 24).round()));
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      maxX > 120 ? Fmt.monthYear(d) : Fmt.dateShort(d),
                      style: t.textTheme.labelSmall?.copyWith(
                        color: t.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            handleBuiltInTouches: true,
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => t.colorScheme.onSurface,
              tooltipBorderRadius: BorderRadius.circular(10),
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipItems: (spots) => [
                for (final (i, s) in spots.indexed)
                  LineTooltipItem(
                    '${i == 0 ? '${Fmt.date(origin.add(Duration(hours: (s.x * 24).round())))}\n' : ''}'
                    '${nonEmpty[s.barIndex].label}: ${valueFormatter(s.y)}',
                    TextStyle(
                      color: t.colorScheme.surface,
                      fontFamily: 'Inter',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
          lineBarsData: [
            for (final s in nonEmpty)
              LineChartBarData(
                spots: [for (final p in s.points) FlSpot(x(p.$1), p.$2)],
                isCurved: false,
                color: s.color,
                barWidth: s.dashed ? 1.4 : 2,
                isStrokeCapRound: true,
                dashArray: s.dashed ? [5, 4] : null,
                dotData: const FlDotData(show: false),
                belowBarData: BarAreaData(
                  show: s.fill,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      s.color.withValues(alpha: 0.14),
                      s.color.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
          ],
        ),
        duration: const Duration(milliseconds: 250),
      ),
    );
  }
}

/// Dönem seçici (1H, 1A, 3A ...).
class PeriodSelector extends StatelessWidget {
  const PeriodSelector({
    super.key,
    required this.value,
    required this.onChanged,
    this.periods = FundPeriod.values,
  });

  final FundPeriod value;
  final ValueChanged<FundPeriod> onChanged;
  final List<FundPeriod> periods;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final p in periods)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                label: Text(p.label),
                selected: p == value,
                showCheckmark: false,
                onSelected: (_) => onChanged(p),
                visualDensity: VisualDensity.compact,
              ),
            ),
        ],
      ),
    );
  }
}

/// Dağılım için halka grafik.
class AllocationDonut extends StatelessWidget {
  const AllocationDonut({super.key, required this.slices});

  /// (etiket, değer, renk)
  final List<(String, double, Color)> slices;

  @override
  Widget build(BuildContext context) {
    final total = slices.fold(0.0, (a, s) => a + s.$2);
    if (total <= 0) return const SizedBox.shrink();
    final t = Theme.of(context);
    return Row(
      children: [
        SizedBox(
          width: 130,
          height: 130,
          child: PieChart(
            PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: 38,
              sections: [
                for (final s in slices)
                  PieChartSectionData(
                    value: s.$2,
                    color: s.$3,
                    radius: 24,
                    showTitle: false,
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 20),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final s in slices)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: s.$3,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          s.$1,
                          overflow: TextOverflow.ellipsis,
                          style: t.textTheme.bodyMedium,
                        ),
                      ),
                      Text(
                        Fmt.pct(s.$2 / total * 100),
                        style: t.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Grafik/dağılım için birbirinden ayırt edilebilir renkler.
List<Color> chartPalette(BuildContext context) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return dark
      ? const [
          Color(0xFF2DD4BF),
          Color(0xFF818CF8),
          Color(0xFFFBBF24),
          Color(0xFFF472B6),
          Color(0xFF60A5FA),
          Color(0xFFA3E635),
          Color(0xFFFB923C),
          Color(0xFFC084FC),
        ]
      : const [
          Color(0xFF0F766E),
          Color(0xFF4F46E5),
          Color(0xFFD97706),
          Color(0xFFDB2777),
          Color(0xFF2563EB),
          Color(0xFF65A30D),
          Color(0xFFEA580C),
          Color(0xFF9333EA),
        ];
}
