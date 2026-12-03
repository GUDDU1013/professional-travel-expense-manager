import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/budget_calculator.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/premium_widgets.dart';

class TripBudgetTab extends ConsumerWidget {
  const TripBudgetTab({super.key, required this.tripItem});

  final TripWithSpent tripItem;

  Future<void> _showConfigureBudgetsSheet(
    BuildContext context,
    WidgetRef ref,
    TripBudgetSummary summary,
  ) async {
    final formKey = GlobalKey<FormState>();
    final overallCtrl = TextEditingController(
      text: summary.overall.planned > 0
          ? summary.overall.planned.toStringAsFixed(0)
          : '',
    );
    final dailyCtrl = TextEditingController(
      text: summary.dailyLimit != null && summary.dailyLimit! > 0
          ? summary.dailyLimit!.toStringAsFixed(0)
          : '',
    );
    final catControllers = <String, TextEditingController>{
      for (final c in summary.categoryBudgets)
        c.label: TextEditingController(
          text: c.planned > 0 ? c.planned.toStringAsFixed(0) : '',
        ),
    };
    var alert80 = summary.overall.alertAt80;
    var alert100 = summary.overall.alertAt100;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
            final symbol = AppFormatters.currencySymbol(summary.currencyCode);
            return Padding(
              padding: EdgeInsets.fromLTRB(20, 4, 20, bottomInset + 24),
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Configure Trip Budgets',
                        style: Theme.of(ctx).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: overallCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: InputDecoration(
                                labelText: 'Overall Budget ($symbol)',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: dailyCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: InputDecoration(
                                labelText: 'Daily Limit ($symbol)',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Category Budgets (Optional)',
                        style: Theme.of(ctx).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 8),
                      ...DefaultCategories.parentGroups.map((group) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: TextFormField(
                            controller: catControllers[group],
                            keyboardType:
                                const TextInputType.numberWithOptions(
                                    decimal: true),
                            decoration: InputDecoration(
                              labelText: '$group Budget ($symbol)',
                              hintText: '0',
                            ),
                          ),
                        );
                      }),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        value: alert80,
                        onChanged: (v) => setSheetState(() => alert80 = v),
                        title: const Text('Warning at 80% Budget Used'),
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        value: alert100,
                        onChanged: (v) => setSheetState(() => alert100 = v),
                        title: const Text('Overrun Alert at 100%+'),
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: () => Navigator.of(ctx).pop(true),
                        icon: const Icon(Icons.check_rounded),
                        label: const Text('Save Budgets'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (saved == true) {
      final overall = double.tryParse(overallCtrl.text.trim()) ?? 0.0;
      final daily = double.tryParse(dailyCtrl.text.trim());
      final catMap = <String, double>{};
      for (final entry in catControllers.entries) {
        final v = double.tryParse(entry.value.text.trim()) ?? 0.0;
        if (v > 0) catMap[entry.key] = v;
      }
      await ref.read(appDatabaseProvider).saveTripBudgetSettings(
            tripId: tripItem.trip.id,
            overallPlanned: overall,
            dailyLimit: daily,
            alertAt80: alert80,
            alertAt100: alert100,
            categoryBudgets: catMap,
          );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final budgetAsync = ref.watch(tripBudgetSummaryProvider(tripItem.trip.id));

    return budgetAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error loading budget: $e')),
      data: (summary) {
        final alerts = summary.activeAlerts;
        final currency = summary.currencyCode;

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
          children: [
            if (alerts.isNotEmpty || summary.isDailyLimitExceeded) ...[
              _BudgetAlertBanner(
                alerts: alerts,
                dailyExceeded: summary.isDailyLimitExceeded,
                dailyLimit: summary.dailyLimit ?? 0,
                todaySpent: summary.todaySpent,
                currencyCode: currency,
              ),
              const SizedBox(height: 12),
            ],
            PremiumCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Trip Budget Overview',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () =>
                            _showConfigureBudgetsSheet(context, ref, summary),
                        icon: const Icon(Icons.tune_rounded, size: 17),
                        label: const Text('Configure'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _BudgetProgressRow(
                    item: summary.overall,
                    currencyCode: currency,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _MiniMetric(
                          label: 'Per Person Budget (${summary.travellerCount})',
                          value: summary.perPersonBudget > 0
                              ? AppFormatters.formatCurrency(
                                  summary.perPersonBudget,
                                  currencyCode: currency,
                                )
                              : 'Not Set',
                        ),
                      ),
                      Expanded(
                        child: _MiniMetric(
                          label: 'Per Person Spent',
                          value: AppFormatters.formatCurrency(
                            summary.perPersonSpent,
                            currencyCode: currency,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _MiniMetric(
                          label: 'Daily Spending Limit',
                          value: summary.dailyLimit != null &&
                                  summary.dailyLimit! > 0
                              ? AppFormatters.formatCurrency(
                                  summary.dailyLimit!,
                                  currencyCode: currency,
                                )
                              : 'Not Set',
                        ),
                      ),
                      Expanded(
                        child: _MiniMetric(
                          label: 'Spent Today',
                          value: AppFormatters.formatCurrency(
                            summary.todaySpent,
                            currencyCode: currency,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SectionHeader(
              title: 'Category Budgets',
              subtitle: '80% warning & 100% overrun alerts',
              actionLabel: 'Edit Limits',
              onActionTap: () =>
                  _showConfigureBudgetsSheet(context, ref, summary),
            ),
            const SizedBox(height: 10),
            ...summary.categoryBudgets.map((item) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: PremiumCard(
                  child: _BudgetProgressRow(
                    item: item,
                    currencyCode: currency,
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }
}

class _BudgetAlertBanner extends StatelessWidget {
  const _BudgetAlertBanner({
    required this.alerts,
    required this.dailyExceeded,
    required this.dailyLimit,
    required this.todaySpent,
    required this.currencyCode,
  });

  final List<BudgetProgressItem> alerts;
  final bool dailyExceeded;
  final double dailyLimit;
  final double todaySpent;
  final String currencyCode;

  @override
  Widget build(BuildContext context) {
    final hasOverrun = alerts.any((a) => a.alertLevel == BudgetAlertLevel.overrun100) ||
        dailyExceeded;
    final color = hasOverrun ? AppColors.expenseCoral : AppColors.warningAmber;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            hasOverrun
                ? Icons.warning_amber_rounded
                : Icons.notifications_active_rounded,
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasOverrun ? 'Budget Overrun Alert' : 'Budget Warning (80%+)',
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                ...alerts.map(
                  (a) => Text(
                    '• ${a.label}: ${(a.ratio * 100).toStringAsFixed(0)}% used (${AppFormatters.formatCurrency(a.spent, currencyCode: currencyCode)} / ${AppFormatters.formatCurrency(a.planned, currencyCode: currencyCode)})',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
                if (dailyExceeded)
                  Text(
                    '• Daily limit exceeded today (${AppFormatters.formatCurrency(todaySpent, currencyCode: currencyCode)} / ${AppFormatters.formatCurrency(dailyLimit, currencyCode: currencyCode)})',
                    style: const TextStyle(fontSize: 12.5),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BudgetProgressRow extends StatelessWidget {
  const _BudgetProgressRow({
    required this.item,
    required this.currencyCode,
  });

  final BudgetProgressItem item;
  final String currencyCode;

  @override
  Widget build(BuildContext context) {
    final color = switch (item.alertLevel) {
      BudgetAlertLevel.overrun100 => AppColors.expenseCoral,
      BudgetAlertLevel.warning80 => AppColors.warningAmber,
      BudgetAlertLevel.normal => AppColors.successEmerald,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                item.label,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14.5,
                ),
              ),
            ),
            if (item.alertLevel == BudgetAlertLevel.overrun100)
              const StatusPill(status: 'Cancelled')
            else if (item.alertLevel == BudgetAlertLevel.warning80)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.warningAmber.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  '80%+ Warning',
                  style: TextStyle(
                    color: AppColors.warningAmber,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Spent: ${AppFormatters.formatCurrency(item.spent, currencyCode: currencyCode)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            Text(
              item.planned > 0
                  ? 'Budget: ${AppFormatters.formatCurrency(item.planned, currencyCode: currencyCode)}'
                  : 'No limit set',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ],
        ),
        if (item.planned > 0) ...[
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: item.clampedProgress,
              minHeight: 8,
              backgroundColor: color.withValues(alpha: 0.14),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          const SizedBox(height: 5),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${(item.ratio * 100).toStringAsFixed(0)}% used',
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                item.remaining >= 0
                    ? 'Remaining: ${AppFormatters.formatCurrency(item.remaining, currencyCode: currencyCode)}'
                    : 'Over by: ${AppFormatters.formatCurrency(item.remaining.abs(), currencyCode: currencyCode)}',
                style: TextStyle(
                  color: item.remaining >= 0
                      ? AppColors.successEmerald
                      : AppColors.expenseCoral,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
        ),
      ],
    );
  }
}
