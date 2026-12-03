import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/premium_widgets.dart';
import '../../dashboard/presentation/widgets/dashboard_charts.dart';
import '../../expenses/presentation/quick_add_expense_sheet.dart';

class AnalyticsOverviewScreen extends ConsumerStatefulWidget {
  const AnalyticsOverviewScreen({super.key});

  @override
  ConsumerState<AnalyticsOverviewScreen> createState() =>
      _AnalyticsOverviewScreenState();
}

class _AnalyticsOverviewScreenState
    extends ConsumerState<AnalyticsOverviewScreen> {
  String? _selectedTripId;

  void _showExpenseDrilldown(
    BuildContext context, {
    required String title,
    required List<ExpenseWithMeta> items,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(ctx).textTheme.titleLarge),
              Text(
                '${items.length} transaction${items.length == 1 ? '' : 's'}',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              if (items.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Text('No expenses match this selection.'),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (ctx, i) {
                      final tx = items[i];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CategoryIconBadge(
                          iconKey: tx.category.iconKey,
                          colorHex: tx.category.colorHex,
                        ),
                        title: Text(
                          tx.expense.title,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${tx.category.name} • ${tx.tripName} • ${AppFormatters.formatShortDate(tx.expense.occurredAt)}',
                        ),
                        trailing: Text(
                          AppFormatters.formatCurrency(
                            tx.expense.amount,
                            currencyCode: tx.tripCurrency,
                          ),
                          style: const TextStyle(
                            color: AppColors.expenseCoral,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tripsAsync = ref.watch(allTripsProvider);
    final analyticsAsync = ref.watch(fullAnalyticsProvider(_selectedTripId));
    final trips = tripsAsync.valueOrNull ?? const <TripWithSpent>[];

    if (_selectedTripId != null &&
        !trips.any((t) => t.trip.id == _selectedTripId)) {
      _selectedTripId = null;
    }

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('analytics_title'))),
      body: analyticsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error loading analytics: $e')),
        data: (data) {
          if (data.totalSpending <= 0) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: PremiumEmptyState(
                  icon: Icons.insights_rounded,
                  title: 'No Spending Data to Analyze',
                  subtitle:
                      'Log trip expenses, fuel refills, or stays to unlock all 10 interactive financial charts.',
                  actionLabel: context.tr('add_expense'),
                  onAction: () => showQuickAddExpenseSheet(context),
                ),
              ),
            );
          }

          final cards = <Widget Function()>[
            if (trips.isNotEmpty)
              () => DropdownButtonFormField<String?>(
                    initialValue: _selectedTripId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Analytics Scope',
                      prefixIcon: Icon(Icons.filter_alt_rounded),
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('All Trips (Combined)'),
                      ),
                      ...trips.map(
                        (t) => DropdownMenuItem<String?>(
                          value: t.trip.id,
                          child: Text(
                            t.trip.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (v) => setState(() => _selectedTripId = v),
                  ),
            () => PremiumCard(
                  gradient: AppColors.heroGradient,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Total Analyzed Spend',
                            style: TextStyle(color: Colors.white70, fontSize: 12.5),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            AppFormatters.formatCurrency(
                              data.totalSpending,
                              currencyCode: data.currencyCode,
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text(
                            'Avg / Trip',
                            style: TextStyle(color: Colors.white70, fontSize: 12.5),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            AppFormatters.formatCurrency(
                              data.averagePerTrip,
                              currencyCode: data.currencyCode,
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
            // 1. Pie Chart - Category-wise Expenses (Click-to-Inspect)
            () => _InteractiveCategoryPieCard(
                  slices: data.categorySlices,
                  currencyCode: data.currencyCode,
                  onSelectCategory: (group) {
                    final matched = data.matchingExpenses
                        .where((e) => e.category.parentGroup == group)
                        .toList();
                    _showExpenseDrilldown(
                      context,
                      title: '$group Expenses',
                      items: matched,
                    );
                  },
                ),
            // 2. Bar Chart - Daily Expenses (Click-to-Inspect)
            if (data.dailySpending.isNotEmpty)
              () => _DailyExpensesBarCard(
                    points: data.dailySpending,
                    currencyCode: data.currencyCode,
                    onSelectDay: (day) {
                      final matched = data.matchingExpenses.where((e) {
                        final d = e.expense.occurredAt;
                        return d.year == day.year &&
                            d.month == day.month &&
                            d.day == day.day;
                      }).toList();
                      _showExpenseDrilldown(
                        context,
                        title: 'Expenses on ${AppFormatters.formatDate(day)}',
                        items: matched,
                      );
                    },
                  ),
            // 3. Line Chart - Spending Trend
            if (data.spendingTrend.isNotEmpty)
              () => _SpendingTrendLineCard(
                    points: data.spendingTrend,
                    currencyCode: data.currencyCode,
                  ),
            // 4. Donut Chart - Transport Breakdown
            if (data.transportBreakdown.isNotEmpty)
              () => _TransportDonutCard(
                    slices: data.transportBreakdown,
                    currencyCode: data.currencyCode,
                    onTapBreakdown: () {
                      final matched = data.matchingExpenses
                          .where((e) => e.category.parentGroup == 'Transport')
                          .toList();
                      _showExpenseDrilldown(
                        context,
                        title: 'All Transport Expenses',
                        items: matched,
                      );
                    },
                  ),
            // 5. Monthly Travel Spending
            () => MonthlySpendingChartCard(
                  points: data.monthlySpending,
                  currencyCode: data.currencyCode,
                ),
            // 6. Trip Comparison (Planned vs Actual)
            if (data.tripComparisons.isNotEmpty)
              () => _TripComparisonCard(
                    points: data.tripComparisons,
                    currencyCode: data.currencyCode,
                    onSelectTrip: (tripPoint) {
                      final matched = data.matchingExpenses
                          .where((e) => e.expense.tripId == tripPoint.tripId)
                          .toList();
                      _showExpenseDrilldown(
                        context,
                        title: '${tripPoint.tripName} Expenses',
                        items: matched,
                      );
                    },
                  ),
            // 7. Budget vs Actual
            if (data.budgetVsActual.isNotEmpty)
              () => _BudgetVsActualCard(
                    points: data.budgetVsActual,
                    currencyCode: data.currencyCode,
                  ),
            // 8. Per Person Cost
            if (data.tripComparisons.isNotEmpty)
              () => _PerPersonCostCard(
                    points: data.tripComparisons,
                    currencyCode: data.currencyCode,
                  ),
            // 9. Fuel Cost Analysis
            () => _FuelAnalysisCard(
                  fuel: data.fuelAnalysis,
                  currencyCode: data.currencyCode,
                ),
            // 10. Accommodation Analysis
            () => _AccommodationAnalysisCard(
                  accom: data.accommodationAnalysis,
                  currencyCode: data.currencyCode,
                  onTapInspect: () {
                    final matched = data.matchingExpenses
                        .where((e) => e.category.parentGroup == 'Accommodation')
                        .toList();
                    _showExpenseDrilldown(
                      context,
                      title: 'Accommodation Expenses',
                      items: matched,
                    );
                  },
                ),
          ];

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            itemCount: cards.length,
            separatorBuilder: (_, _) => const SizedBox(height: 14),
            itemBuilder: (context, index) {
              return RepaintBoundary(child: cards[index]());
            },
          );
        },
      ),
    );
  }
}

class _InteractiveCategoryPieCard extends StatelessWidget {
  const _InteractiveCategoryPieCard({
    required this.slices,
    required this.currencyCode,
    required this.onSelectCategory,
  });

  final List<CategorySpendingSlice> slices;
  final String currencyCode;
  final ValueChanged<String> onSelectCategory;

  @override
  Widget build(BuildContext context) {
    return PremiumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '1. Category-wise Expenses (Tap to Inspect)',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 190,
            child: PieChart(
              PieChartData(
                centerSpaceRadius: 0,
                sectionsSpace: 2,
                pieTouchData: PieTouchData(
                  touchCallback: (event, response) {
                    if (event is FlTapUpEvent &&
                        response?.touchedSection != null) {
                      final idx = response!.touchedSection!.touchedSectionIndex;
                      if (idx >= 0 && idx < slices.length) {
                        onSelectCategory(slices[idx].parentGroup);
                      }
                    }
                  },
                ),
                sections: slices.map((s) {
                  return PieChartSectionData(
                    color: Color(s.colorHex),
                    value: s.amount,
                    radius: 82,
                    title: '${s.percentage.toStringAsFixed(0)}%',
                    titleStyle: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: slices.map((s) {
              return ActionChip(
                avatar: CircleAvatar(
                  backgroundColor: Color(s.colorHex),
                  radius: 6,
                ),
                label: Text(
                  '${s.parentGroup}: ${AppFormatters.formatCompactCurrency(s.amount, currencyCode: currencyCode)}',
                ),
                onPressed: () => onSelectCategory(s.parentGroup),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _DailyExpensesBarCard extends StatelessWidget {
  const _DailyExpensesBarCard({
    required this.points,
    required this.currencyCode,
    required this.onSelectDay,
  });

  final List<DailySpendingPoint> points;
  final String currencyCode;
  final ValueChanged<DateTime> onSelectDay;

  @override
  Widget build(BuildContext context) {
    final visible =
        points.length > 10 ? points.sublist(points.length - 10) : points;
    final maxY = visible.fold<double>(0, (m, p) => p.amount > m ? p.amount : m);

    return PremiumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '2. Daily Expenses (Tap Bar to Inspect)',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 180,
            child: BarChart(
              BarChartData(
                maxY: maxY <= 0 ? 1000 : maxY * 1.25,
                borderData: FlBorderData(show: false),
                gridData: const FlGridData(drawVerticalLine: false),
                barTouchData: BarTouchData(
                  touchCallback: (event, response) {
                    if (event is FlTapUpEvent && response?.spot != null) {
                      final idx = response!.spot!.touchedBarGroupIndex;
                      if (idx >= 0 && idx < visible.length) {
                        onSelectDay(visible[idx].day);
                      }
                    }
                  },
                ),
                titlesData: FlTitlesData(
                  topTitles:
                      const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles:
                      const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 44,
                      getTitlesWidget: (v, _) => v == 0
                          ? const SizedBox.shrink()
                          : Text(
                              AppFormatters.formatCompactCurrency(
                                v,
                                currencyCode: currencyCode,
                              ),
                              style: const TextStyle(fontSize: 10),
                            ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (v, _) {
                        final idx = v.toInt();
                        if (idx < 0 || idx >= visible.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            '${visible[idx].day.day}/${visible[idx].day.month}',
                            style: const TextStyle(fontSize: 10),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: List.generate(visible.length, (i) {
                  return BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: visible[i].amount,
                        width: 16,
                        color: AppColors.accentTeal,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(6),
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpendingTrendLineCard extends StatelessWidget {
  const _SpendingTrendLineCard({
    required this.points,
    required this.currencyCode,
  });

  final List<SpendingTrendPoint> points;
  final String currencyCode;

  @override
  Widget build(BuildContext context) {
    final maxY = points.fold<double>(
      0,
      (m, p) => p.cumulativeAmount > m ? p.cumulativeAmount : m,
    );

    return PremiumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '3. Cumulative Spending Trend',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 180,
            child: LineChart(
              LineChartData(
                minY: 0,
                maxY: maxY <= 0 ? 1000 : maxY * 1.2,
                borderData: FlBorderData(show: false),
                gridData: const FlGridData(drawVerticalLine: false),
                titlesData: FlTitlesData(
                  topTitles:
                      const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles:
                      const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  bottomTitles:
                      const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 48,
                      getTitlesWidget: (v, _) => v == 0
                          ? const SizedBox.shrink()
                          : Text(
                              AppFormatters.formatCompactCurrency(
                                v,
                                currencyCode: currencyCode,
                              ),
                              style: const TextStyle(fontSize: 10),
                            ),
                    ),
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    isCurved: true,
                    color: AppColors.secondaryPurple,
                    barWidth: 3,
                    dotData: const FlDotData(show: true),
                    belowBarData: BarAreaData(
                      show: true,
                      color: AppColors.secondaryPurple.withValues(alpha: 0.14),
                    ),
                    spots: List.generate(
                      points.length,
                      (i) => FlSpot(i.toDouble(), points[i].cumulativeAmount),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TransportDonutCard extends StatelessWidget {
  const _TransportDonutCard({
    required this.slices,
    required this.currencyCode,
    required this.onTapBreakdown,
  });

  final List<TransportBreakdownSlice> slices;
  final String currencyCode;
  final VoidCallback onTapBreakdown;

  @override
  Widget build(BuildContext context) {
    return PremiumCard(
      onTap: onTapBreakdown,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '4. Transport Breakdown (Donut)',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              SizedBox(
                width: 140,
                height: 140,
                child: PieChart(
                  PieChartData(
                    centerSpaceRadius: 36,
                    sectionsSpace: 2,
                    sections: slices.map((s) {
                      return PieChartSectionData(
                        color: Color(s.colorHex),
                        value: s.amount,
                        radius: 26,
                        title: '${s.percentage.toStringAsFixed(0)}%',
                        titleStyle: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: slices.map((s) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: Color(s.colorHex),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              s.label,
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ),
                          Text(
                            AppFormatters.formatCompactCurrency(
                              s.amount,
                              currencyCode: currencyCode,
                            ),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TripComparisonCard extends StatelessWidget {
  const _TripComparisonCard({
    required this.points,
    required this.currencyCode,
    required this.onSelectTrip,
  });

  final List<TripComparisonPoint> points;
  final String currencyCode;
  final ValueChanged<TripComparisonPoint> onSelectTrip;

  @override
  Widget build(BuildContext context) {
    final visible = points.take(5).toList();
    final maxY = visible.fold<double>(
      0,
      (m, p) {
        final top = p.plannedBudget > p.actualSpent
            ? p.plannedBudget
            : p.actualSpent;
        return top > m ? top : m;
      },
    );

    return PremiumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '6. Trip Comparison (Planned vs Actual)',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 180,
            child: BarChart(
              BarChartData(
                maxY: maxY <= 0 ? 1000 : maxY * 1.25,
                borderData: FlBorderData(show: false),
                gridData: const FlGridData(drawVerticalLine: false),
                barTouchData: BarTouchData(
                  touchCallback: (event, response) {
                    if (event is FlTapUpEvent && response?.spot != null) {
                      final idx = response!.spot!.touchedBarGroupIndex;
                      if (idx >= 0 && idx < visible.length) {
                        onSelectTrip(visible[idx]);
                      }
                    }
                  },
                ),
                titlesData: FlTitlesData(
                  topTitles:
                      const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles:
                      const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 44,
                      getTitlesWidget: (v, _) => v == 0
                          ? const SizedBox.shrink()
                          : Text(
                              AppFormatters.formatCompactCurrency(
                                v,
                                currencyCode: currencyCode,
                              ),
                              style: const TextStyle(fontSize: 10),
                            ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (v, _) {
                        final idx = v.toInt();
                        if (idx < 0 || idx >= visible.length) {
                          return const SizedBox.shrink();
                        }
                        final name = visible[idx].tripName;
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            name.length > 8 ? '${name.substring(0, 7)}…' : name,
                            style: const TextStyle(fontSize: 10),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: List.generate(visible.length, (i) {
                  return BarChartGroupData(
                    x: i,
                    barsSpace: 4,
                    barRods: [
                      BarChartRodData(
                        toY: visible[i].plannedBudget,
                        width: 10,
                        color: AppColors.royalBlue.withValues(alpha: 0.45),
                      ),
                      BarChartRodData(
                        toY: visible[i].actualSpent,
                        width: 10,
                        color: AppColors.expenseCoral,
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BudgetVsActualCard extends StatelessWidget {
  const _BudgetVsActualCard({
    required this.points,
    required this.currencyCode,
  });

  final List<BudgetVsActualPoint> points;
  final String currencyCode;

  @override
  Widget build(BuildContext context) {
    final maxY = points.fold<double>(0, (m, p) {
      final top = p.planned > p.actual ? p.planned : p.actual;
      return top > m ? top : m;
    });

    return PremiumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '7. Budget vs Actual by Category',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 170,
            child: BarChart(
              BarChartData(
                maxY: maxY <= 0 ? 1000 : maxY * 1.25,
                borderData: FlBorderData(show: false),
                gridData: const FlGridData(drawVerticalLine: false),
                titlesData: FlTitlesData(
                  topTitles:
                      const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles:
                      const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 44,
                      getTitlesWidget: (v, _) => v == 0
                          ? const SizedBox.shrink()
                          : Text(
                              AppFormatters.formatCompactCurrency(
                                v,
                                currencyCode: currencyCode,
                              ),
                              style: const TextStyle(fontSize: 10),
                            ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (v, _) {
                        final idx = v.toInt();
                        if (idx < 0 || idx >= points.length) {
                          return const SizedBox.shrink();
                        }
                        final g = points[idx].categoryGroup.split(' ').first;
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(g, style: const TextStyle(fontSize: 10)),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: List.generate(points.length, (i) {
                  return BarChartGroupData(
                    x: i,
                    barsSpace: 4,
                    barRods: [
                      BarChartRodData(
                        toY: points[i].planned,
                        width: 10,
                        color: AppColors.successEmerald.withValues(alpha: 0.45),
                      ),
                      BarChartRodData(
                        toY: points[i].actual,
                        width: 10,
                        color: AppColors.royalBlue,
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PerPersonCostCard extends StatelessWidget {
  const _PerPersonCostCard({
    required this.points,
    required this.currencyCode,
  });

  final List<TripComparisonPoint> points;
  final String currencyCode;

  @override
  Widget build(BuildContext context) {
    final visible = points.take(5).toList();
    final maxY = visible.fold<double>(
      0,
      (m, p) => p.perPersonCost > m ? p.perPersonCost : m,
    );

    return PremiumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '8. Per Person Cost Across Trips',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 160,
            child: BarChart(
              BarChartData(
                maxY: maxY <= 0 ? 1000 : maxY * 1.25,
                borderData: FlBorderData(show: false),
                gridData: const FlGridData(drawVerticalLine: false),
                titlesData: FlTitlesData(
                  topTitles:
                      const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles:
                      const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 44,
                      getTitlesWidget: (v, _) => v == 0
                          ? const SizedBox.shrink()
                          : Text(
                              AppFormatters.formatCompactCurrency(
                                v,
                                currencyCode: currencyCode,
                              ),
                              style: const TextStyle(fontSize: 10),
                            ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (v, _) {
                        final idx = v.toInt();
                        if (idx < 0 || idx >= visible.length) {
                          return const SizedBox.shrink();
                        }
                        final name = visible[idx].tripName;
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            name.length > 8 ? '${name.substring(0, 7)}…' : name,
                            style: const TextStyle(fontSize: 10),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: List.generate(visible.length, (i) {
                  return BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: visible[i].perPersonCost,
                        width: 18,
                        color: AppColors.warningAmber,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(6),
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FuelAnalysisCard extends StatelessWidget {
  const _FuelAnalysisCard({
    required this.fuel,
    required this.currencyCode,
  });

  final FuelAnalyticsSummary fuel;
  final String currencyCode;

  @override
  Widget build(BuildContext context) {
    return PremiumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '9. Fuel Cost Analysis',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 10),
          if (fuel.refillCount == 0)
            Text(
              'No fuel refills recorded yet.',
              style: Theme.of(context).textTheme.bodySmall,
            )
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _KeyVal('Refills', '${fuel.refillCount}'),
                _KeyVal('Total Fuel', '${fuel.totalLitres.toStringAsFixed(1)} L'),
                _KeyVal(
                  'Avg Price/L',
                  AppFormatters.formatCurrency(
                    fuel.avgPricePerLitre,
                    currencyCode: currencyCode,
                    decimalDigits: 1,
                  ),
                ),
                _KeyVal(
                  'Fuel Cost',
                  AppFormatters.formatCompactCurrency(
                    fuel.totalCost,
                    currencyCode: currencyCode,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _AccommodationAnalysisCard extends StatelessWidget {
  const _AccommodationAnalysisCard({
    required this.accom,
    required this.currencyCode,
    required this.onTapInspect,
  });

  final AccommodationAnalyticsSummary accom;
  final String currencyCode;
  final VoidCallback onTapInspect;

  @override
  Widget build(BuildContext context) {
    return PremiumCard(
      onTap: accom.totalCost > 0 ? onTapInspect : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '10. Accommodation Analysis',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                '${accom.sharePercentage.toStringAsFixed(1)}% of spend',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (accom.totalCost <= 0)
            Text(
              'No hotel, homestay, or resort expenses recorded yet.',
              style: Theme.of(context).textTheme.bodySmall,
            )
          else ...[
            Text(
              'Total Stays: ${AppFormatters.formatCurrency(accom.totalCost, currencyCode: currencyCode)}',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 17,
                color: AppColors.secondaryPurple,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: accom.bySubCategory.entries
                  .map(
                    (e) => Chip(
                      label: Text(
                        '${e.key}: ${AppFormatters.formatCompactCurrency(e.value, currencyCode: currencyCode)}',
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }
}

class _KeyVal extends StatelessWidget {
  const _KeyVal(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
      ],
    );
  }
}
