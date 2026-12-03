import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/app_database.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/premium_widgets.dart';
import '../../expenses/presentation/quick_add_expense_sheet.dart';
import '../../notifications/presentation/notifications_sheet.dart';
import '../../trips/presentation/quick_create_trip_sheet.dart';
import 'widgets/dashboard_charts.dart';

class HomeDashboardScreen extends ConsumerWidget {
  const HomeDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(dashboardSummaryProvider);
    final userAsync = ref.watch(primaryUserProvider);
    final unreadAlerts =
        ref.watch(unreadNotificationCountProvider).valueOrNull ?? 0;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: summaryAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: PremiumEmptyState(
                icon: Icons.error_outline_rounded,
                title: 'Unable to Load Dashboard',
                subtitle: error.toString(),
              ),
            ),
          ),
          data: (summary) {
            final userName = userAsync.valueOrNull?.name ?? 'Traveller';
            return CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  sliver: SliverToBoxAdapter(
                    child: _DashboardHeader(
                      userName: userName,
                      isDark: isDark,
                      unreadAlerts: unreadAlerts,
                      onOpenNotifications: () =>
                          showNotificationsSheet(context),
                      onToggleTheme: () {
                        ref
                            .read(appDatabaseProvider)
                            .updateThemeMode(isDark ? 'light' : 'dark');
                      },
                      onNewTrip: () => showQuickCreateTripSheet(context),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverToBoxAdapter(
                    child: RepaintBoundary(
                      child: _FinancialOverviewHeroCard(summary: summary),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  sliver: SliverToBoxAdapter(
                    child: _QuickMetricsGrid(summary: summary),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                  sliver: SliverToBoxAdapter(
                    child: RepaintBoundary(
                      child: MonthlySpendingChartCard(
                        points: summary.monthlySpending,
                        currencyCode: summary.currencyCode,
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  sliver: SliverToBoxAdapter(
                    child: RepaintBoundary(
                      child: CategoryExpenseChartCard(
                        slices: summary.categoryBreakdown,
                        currencyCode: summary.currencyCode,
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 22, 16, 10),
                  sliver: SliverToBoxAdapter(
                    child: SectionHeader(
                      title: context.tr('upcoming_active_trips'),
                      subtitle: context.tr('plan_budgets_route'),
                      actionLabel: summary.totalTrips > 0
                          ? context.tr('view_all')
                          : context.tr('new_trip'),
                      onActionTap: () {
                        if (summary.totalTrips > 0) {
                          context.go('/trips');
                        } else {
                          showQuickCreateTripSheet(context);
                        }
                      },
                    ),
                  ),
                ),
                if (summary.upcomingTrips.isEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverToBoxAdapter(
                      child: PremiumEmptyState(
                        icon: Icons.flight_takeoff_rounded,
                        title: context.tr('no_trips_planned'),
                        subtitle: context.tr('create_first_trip_sub'),
                        actionLabel: context.tr('create_new_trip'),
                        onAction: () => showQuickCreateTripSheet(context),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverList.separated(
                      itemCount: summary.upcomingTrips.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        return _UpcomingTripCard(
                          item: summary.upcomingTrips[index],
                        );
                      },
                    ),
                  ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 22, 16, 10),
                  sliver: SliverToBoxAdapter(
                    child: SectionHeader(
                      title: context.tr('recent_transactions'),
                      subtitle: context.tr('latest_expenses'),
                      actionLabel: context.tr('add_expense'),
                      onActionTap: () => showQuickAddExpenseSheet(context),
                    ),
                  ),
                ),
                if (summary.recentTransactions.isEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                    sliver: SliverToBoxAdapter(
                      child: PremiumEmptyState(
                        icon: Icons.receipt_long_rounded,
                        title: context.tr('no_transactions_yet'),
                        subtitle: context.tr('no_transactions_sub'),
                        actionLabel: context.tr('log_first_expense'),
                        onAction: () => showQuickAddExpenseSheet(context),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                    sliver: SliverToBoxAdapter(
                      child: PremiumCard(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          children: List.generate(
                            summary.recentTransactions.length,
                            (index) {
                              final tx = summary.recentTransactions[index];
                              return Column(
                                children: [
                                  _TransactionTile(
                                    item: tx,
                                    currencyCode: tx.tripCurrency,
                                  ),
                                  if (index <
                                      summary.recentTransactions.length - 1)
                                    const Divider(indent: 68, endIndent: 16),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader({
    required this.userName,
    required this.isDark,
    required this.unreadAlerts,
    required this.onOpenNotifications,
    required this.onToggleTheme,
    required this.onNewTrip,
  });

  final String userName;
  final bool isDark;
  final int unreadAlerts;
  final VoidCallback onOpenNotifications;
  final VoidCallback onToggleTheme;
  final VoidCallback onNewTrip;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            gradient: AppColors.heroGradient,
            borderRadius: BorderRadius.circular(13),
          ),
          child: const Icon(
            Icons.explore_rounded,
            color: Colors.white,
            size: 22,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('app_name'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              Text(
                '${context.tr('welcome_back')}, $userName',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        Badge(
          isLabelVisible: unreadAlerts > 0,
          label: Text(unreadAlerts > 9 ? '9+' : '$unreadAlerts'),
          child: IconButton.outlined(
            tooltip: context.tr('notifications'),
            visualDensity: VisualDensity.compact,
            onPressed: onOpenNotifications,
            icon: const Icon(Icons.notifications_outlined, size: 20),
          ),
        ),
        const SizedBox(width: 4),
        IconButton.outlined(
          tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
          visualDensity: VisualDensity.compact,
          onPressed: onToggleTheme,
          icon: Icon(
            isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            size: 20,
          ),
        ),
        const SizedBox(width: 6),
        FilledButton.icon(
          onPressed: onNewTrip,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
          icon: const Icon(Icons.add_rounded, size: 18),
          label: Text(context.tr('new_trip')),
        ),
      ],
    );
  }
}

class _FinancialOverviewHeroCard extends StatelessWidget {
  const _FinancialOverviewHeroCard({required this.summary});

  final DashboardSummary summary;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: isDark ? AppColors.darkHeroGradient : AppColors.heroGradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryIndigo.withValues(alpha: 0.30),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.offline_pin_rounded,
                      color: Colors.white,
                      size: 14,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      context.tr('offline_overview'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Text(
                summary.currencyCode,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            context.tr('total_travel_spending'),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.82),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: summary.totalTravelExpenses),
            duration: const Duration(milliseconds: 550),
            curve: Curves.easeOutCubic,
            builder: (context, val, _) {
              return Text(
                AppFormatters.formatCurrency(
                  val,
                  currencyCode: summary.currencyCode,
                ),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                ),
              );
            },
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _HeroStatPill(
                    label: context.tr('this_month'),
                    value: AppFormatters.formatCurrency(
                      summary.monthlyTravelExpenses,
                      currencyCode: summary.currencyCode,
                    ),
                  ),
                ),
                Container(
                  width: 1,
                  height: 28,
                  color: Colors.white.withValues(alpha: 0.2),
                ),
                Expanded(
                  child: _HeroStatPill(
                    label: context.tr('active_trips'),
                    value: '${summary.activeTrips}',
                  ),
                ),
                Container(
                  width: 1,
                  height: 28,
                  color: Colors.white.withValues(alpha: 0.2),
                ),
                Expanded(
                  child: _HeroStatPill(
                    label: context.tr('completed'),
                    value: '${summary.completedTrips}',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroStatPill extends StatelessWidget {
  const _HeroStatPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.78),
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _QuickMetricsGrid extends StatelessWidget {
  const _QuickMetricsGrid({required this.summary});

  final DashboardSummary summary;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth >= 680 ? 4 : 2;
        return GridView.count(
          crossAxisCount: crossAxisCount,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: crossAxisCount == 4 ? 1.55 : 1.78,
          children: [
            _MetricCard(
              title: context.tr('total_trips'),
              value: '${summary.totalTrips}',
              icon: Icons.map_rounded,
              color: AppColors.royalBlue,
            ),
            _MetricCard(
              title: context.tr('this_month'),
              value: AppFormatters.formatCompactCurrency(
                summary.monthlyTravelExpenses,
                currencyCode: summary.currencyCode,
              ),
              icon: Icons.calendar_month_rounded,
              color: AppColors.secondaryPurple,
            ),
            _MetricCard(
              title: context.tr('avg_cost_trip'),
              value: AppFormatters.formatCompactCurrency(
                summary.averageCostPerTrip,
                currencyCode: summary.currencyCode,
              ),
              icon: Icons.analytics_rounded,
              color: AppColors.accentTeal,
            ),
            _MetricCard(
              title: context.tr('completed_trips'),
              value: '${summary.completedTrips}',
              icon: Icons.verified_rounded,
              color: AppColors.successEmerald,
            ),
          ],
        );
      },
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return PremiumCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
              const Spacer(),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontSize: 19,
                    ),
              ),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _UpcomingTripCard extends StatelessWidget {
  const _UpcomingTripCard({required this.item});

  final TripWithSpent item;

  @override
  Widget build(BuildContext context) {
    final trip = item.trip;
    final budget = trip.plannedBudget;
    final progress = budget > 0 ? (item.actualSpent / budget).clamp(0.0, 1.0) : 0.0;
    final isOver = budget > 0 && item.actualSpent > budget;
    final isWarning = budget > 0 && !isOver && (item.actualSpent / budget) >= 0.8;
    final barColor = isOver
        ? AppColors.expenseCoral
        : isWarning
            ? AppColors.warningAmber
            : AppColors.successEmerald;

    return PremiumCard(
      onTap: () => context.push('/trips/${trip.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  trip.name,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              StatusPill(status: trip.status),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                Icons.route_rounded,
                size: 15,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  item.routeSummary,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${AppFormatters.formatShortDate(trip.departureDate)} - ${AppFormatters.formatShortDate(trip.returnDate)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          if (budget > 0) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 7,
                backgroundColor: barColor.withValues(alpha: 0.15),
                valueColor: AlwaysStoppedAnimation<Color>(barColor),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Spent: ${AppFormatters.formatCurrency(item.actualSpent, currencyCode: trip.currencyCode)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                Text(
                  'Budget: ${AppFormatters.formatCurrency(budget, currencyCode: trip.currencyCode)}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({
    required this.item,
    required this.currencyCode,
  });

  final ExpenseWithMeta item;
  final String currencyCode;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: CategoryIconBadge(
        iconKey: item.category.iconKey,
        colorHex: item.category.colorHex,
      ),
      title: Text(
        item.expense.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
      ),
      subtitle: Text(
        '${item.category.name} • ${item.tripName} • ${AppFormatters.formatShortDate(item.expense.occurredAt)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.bodySmall,
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            '-${AppFormatters.formatCurrency(item.expense.amount, currencyCode: currencyCode)}',
            style: const TextStyle(
              color: AppColors.expenseCoral,
              fontWeight: FontWeight.w700,
              fontSize: 14.5,
            ),
          ),
          Text(
            item.expense.paymentMethod,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11),
          ),
        ],
      ),
    );
  }
}
