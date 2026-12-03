import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/premium_widgets.dart';

/// Interactive 6-month travel spending bar chart.
class MonthlySpendingChartCard extends StatefulWidget {
  const MonthlySpendingChartCard({
    super.key,
    required this.points,
    required this.currencyCode,
  });

  final List<MonthlySpendingPoint> points;
  final String currencyCode;

  @override
  State<MonthlySpendingChartCard> createState() =>
      _MonthlySpendingChartCardState();
}

class _MonthlySpendingChartCardState extends State<MonthlySpendingChartCard> {
  int? _touchedIndex;

  @override
  Widget build(BuildContext context) {
    final hasData = widget.points.any((p) => p.amount > 0);
    final maxAmount = widget.points.fold<double>(
      0,
      (prev, e) => e.amount > prev ? e.amount : prev,
    );
    final maxY = maxAmount <= 0 ? 1000.0 : maxAmount * 1.25;

    return PremiumCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.royalBlue.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.bar_chart_rounded,
                  color: AppColors.royalBlue,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Monthly Spending',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      'Last 6 months travel expenses',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (_touchedIndex != null &&
                  _touchedIndex! >= 0 &&
                  _touchedIndex! < widget.points.length)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.royalBlue.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    AppFormatters.formatCurrency(
                      widget.points[_touchedIndex!].amount,
                      currencyCode: widget.currencyCode,
                    ),
                    style: const TextStyle(
                      color: AppColors.royalBlue,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          if (!hasData)
            SizedBox(
              height: 150,
              child: Center(
                child: Text(
                  'Add expenses to visualize monthly travel trends.',
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            RepaintBoundary(
              child: SizedBox(
                height: 180,
                child: BarChart(
                  BarChartData(
                    maxY: maxY,
                    barTouchData: BarTouchData(
                      touchCallback: (event, response) {
                        final nextIndex =
                            (!event.isInterestedForInteractions ||
                                    response == null ||
                                    response.spot == null)
                                ? null
                                : response.spot!.touchedBarGroupIndex;
                        if (nextIndex != _touchedIndex) {
                          setState(() => _touchedIndex = nextIndex);
                        }
                      },
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final point = widget.points[group.x];
                        return BarTooltipItem(
                          '${AppFormatters.formatMonthYear(point.month)}\n${AppFormatters.formatCurrency(point.amount, currencyCode: widget.currencyCode)}',
                          const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        );
                      },
                    ),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: maxY / 4,
                    getDrawingHorizontalLine: (value) => FlLine(
                      color: Theme.of(context)
                          .dividerColor
                          .withValues(alpha: 0.35),
                      strokeWidth: 1,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 48,
                        getTitlesWidget: (value, meta) {
                          if (value == 0) return const SizedBox.shrink();
                          return Text(
                            AppFormatters.formatCompactCurrency(
                              value,
                              currencyCode: widget.currencyCode,
                            ),
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(fontSize: 10),
                          );
                        },
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          final idx = value.toInt();
                          if (idx < 0 || idx >= widget.points.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              AppFormatters.formatMonthYear(
                                widget.points[idx].month,
                              ).split(' ').first,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(fontSize: 11),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: List.generate(widget.points.length, (i) {
                    final isTouched = _touchedIndex == i;
                    return BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: widget.points[i].amount,
                          width: 20,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(8),
                          ),
                          gradient: isTouched
                              ? AppColors.accentGradient
                              : AppColors.heroGradient,
                        ),
                      ],
                    );
                  }),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Interactive Donut/Pie chart showing Category-wise expense breakdown.
class CategoryExpenseChartCard extends StatefulWidget {
  const CategoryExpenseChartCard({
    super.key,
    required this.slices,
    required this.currencyCode,
  });

  final List<CategorySpendingSlice> slices;
  final String currencyCode;

  @override
  State<CategoryExpenseChartCard> createState() =>
      _CategoryExpenseChartCardState();
}

class _CategoryExpenseChartCardState extends State<CategoryExpenseChartCard> {
  int _touchedIndex = -1;

  @override
  Widget build(BuildContext context) {
    return PremiumCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.secondaryPurple.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.donut_large_rounded,
                  color: AppColors.secondaryPurple,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Category Breakdown',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      'Tap a slice to inspect spending share',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (widget.slices.isEmpty)
            SizedBox(
              height: 140,
              child: Center(
                child: Text(
                  'No categorized expenses recorded yet.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            )
          else
            Row(
              children: [
                RepaintBoundary(
                  child: SizedBox(
                    width: 146,
                    height: 146,
                    child: PieChart(
                      PieChartData(
                        centerSpaceRadius: 38,
                        sectionsSpace: 2,
                        pieTouchData: PieTouchData(
                          touchCallback: (event, response) {
                            final nextIndex =
                                (!event.isInterestedForInteractions ||
                                        response == null ||
                                        response.touchedSection == null)
                                    ? -1
                                    : response
                                        .touchedSection!.touchedSectionIndex;
                            if (nextIndex != _touchedIndex) {
                              setState(() => _touchedIndex = nextIndex);
                            }
                          },
                        ),
                      sections: List.generate(widget.slices.length, (i) {
                        final slice = widget.slices[i];
                        final isTouched = i == _touchedIndex;
                        return PieChartSectionData(
                          color: Color(slice.colorHex),
                          value: slice.amount,
                          radius: isTouched ? 32 : 25,
                          title: isTouched
                              ? '${slice.percentage.toStringAsFixed(0)}%'
                              : '',
                          titleStyle: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                          ),
                        );
                      }),
                    ),
                  ),
                ),
              ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: List.generate(widget.slices.length, (i) {
                      final slice = widget.slices[i];
                      final isSelected = i == _touchedIndex;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: Color(slice.colorHex),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                slice.parentGroup,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                            Text(
                              AppFormatters.formatCompactCurrency(
                                slice.amount,
                                currencyCode: widget.currencyCode,
                              ),
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: isSelected
                                    ? Color(slice.colorHex)
                                    : null,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
