import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/premium_widgets.dart';
import '../../budgets/presentation/trip_budget_tab.dart';
import '../../expenses/presentation/quick_add_expense_sheet.dart';
import '../../group_split/presentation/trip_travellers_tab.dart';
import '../../itinerary/presentation/trip_itinerary_tab.dart';
import '../../receipts/presentation/receipt_manager_sheet.dart';
import '../../reports/presentation/trip_reports_tab.dart';
import '../../transport/presentation/trip_transport_tab.dart';
import 'quick_create_trip_sheet.dart';

class TripDetailsScreen extends ConsumerStatefulWidget {
  const TripDetailsScreen({super.key, required this.tripId});

  final String tripId;

  @override
  ConsumerState<TripDetailsScreen> createState() => _TripDetailsScreenState();
}

class _TripDetailsScreenState extends ConsumerState<TripDetailsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 7, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _confirmDeleteTrip(Trip trip) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Trip?'),
        content: Text(
          'Delete "${trip.name}" and all its linked expenses? This action updates your totals immediately.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.expenseCoral,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      await ref.read(appDatabaseProvider).deleteTrip(trip.id);
      if (mounted) {
        context.pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Trip "${trip.name}" deleted')),
        );
      }
    }
  }

  Future<void> _changeStatus(Trip trip) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  'Update Trip Status',
                  style: Theme.of(ctx).textTheme.titleMedium,
                ),
              ),
              ...AppConstants.tripStatuses.map(
                (status) => ListTile(
                  leading: StatusPill(status: status),
                  title: Text(status),
                  trailing: trip.status == status
                      ? const Icon(Icons.check_rounded,
                          color: AppColors.successEmerald)
                      : null,
                  onTap: () => Navigator.of(ctx).pop(status),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
    if (selected != null && selected != trip.status) {
      await ref.read(appDatabaseProvider).updateTripStatus(trip.id, selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tripAsync = ref.watch(tripByIdProvider(widget.tripId));
    final expensesAsync = ref.watch(tripExpensesProvider(widget.tripId));

    return tripAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text('Error loading trip: $e')),
      ),
      data: (tripItem) {
        if (tripItem == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Trip Not Found')),
            body: const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: PremiumEmptyState(
                  icon: Icons.luggage_rounded,
                  title: 'Trip Unavailable',
                  subtitle: 'This trip may have been deleted.',
                ),
              ),
            ),
          );
        }

        final trip = tripItem.trip;
        final hasCover = trip.coverImagePath != null &&
            File(trip.coverImagePath!).existsSync();

        return Scaffold(
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => showQuickAddExpenseSheet(
              context,
              preselectedTripId: trip.id,
            ),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add Expense'),
          ),
          body: NestedScrollView(
            headerSliverBuilder: (context, innerBoxIsScrolled) {
              return [
                SliverAppBar(
                  expandedHeight: 210,
                  pinned: true,
                  title: Text(
                    trip.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  actions: [
                    IconButton(
                      tooltip: 'Edit Trip',
                      onPressed: () => showQuickCreateTripSheet(
                        context,
                        existingTrip: tripItem,
                      ),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    IconButton(
                      tooltip: 'Delete Trip',
                      onPressed: () => _confirmDeleteTrip(trip),
                      icon: const Icon(Icons.delete_outline_rounded),
                    ),
                  ],
                  flexibleSpace: FlexibleSpaceBar(
                    background: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (hasCover)
                          Image.file(
                            File(trip.coverImagePath!),
                            fit: BoxFit.cover,
                            cacheWidth: 900,
                            errorBuilder: (_, _, _) => Container(
                              decoration: const BoxDecoration(
                                gradient: AppColors.heroGradient,
                              ),
                            ),
                          )
                        else
                          Container(
                            decoration: const BoxDecoration(
                              gradient: AppColors.heroGradient,
                            ),
                          ),
                        Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.35),
                                Colors.black.withValues(alpha: 0.72),
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          left: 16,
                          right: 16,
                          bottom: 58,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  GestureDetector(
                                    onTap: () => _changeStatus(trip),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: Colors.white
                                            .withValues(alpha: 0.2),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            trip.status,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          const Icon(
                                            Icons.expand_more_rounded,
                                            color: Colors.white,
                                            size: 16,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${tripItem.durationDays} Day${tripItem.durationDays > 1 ? 's' : ''} • ${trip.tripType}',
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.88),
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                tripItem.routeSummary,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${AppFormatters.formatDate(trip.departureDate)} – ${AppFormatters.formatDate(trip.returnDate)}',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.82),
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  bottom: TabBar(
                    controller: _tabController,
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    labelColor: Colors.white,
                    unselectedLabelColor: Colors.white70,
                    indicatorColor: AppColors.brightTurquoise,
                    tabs: [
                      Tab(text: context.tr('tab_overview')),
                      Tab(text: context.tr('tab_expenses')),
                      Tab(text: context.tr('tab_transport')),
                      Tab(text: context.tr('tab_budget')),
                      Tab(text: context.tr('tab_itinerary')),
                      Tab(text: context.tr('tab_travellers')),
                      Tab(text: context.tr('tab_reports')),
                    ],
                  ),
                ),
              ];
            },
            body: expensesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error loading expenses: $e')),
              data: (tripExpenses) {
                return TabBarView(
                  controller: _tabController,
                  children: [
                    _TripOverviewTab(
                      tripItem: tripItem,
                      expenses: tripExpenses,
                      onEditTrip: () => showQuickCreateTripSheet(
                        context,
                        existingTrip: tripItem,
                      ),
                    ),
                    _TripExpensesTab(
                      tripItem: tripItem,
                      expenses: tripExpenses,
                    ),
                    TripTransportTab(tripItem: tripItem),
                    TripBudgetTab(tripItem: tripItem),
                    TripItineraryTab(tripItem: tripItem),
                    TripTravellersTab(tripItem: tripItem),
                    TripReportsTab(tripItem: tripItem),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _TripOverviewTab extends StatelessWidget {
  const _TripOverviewTab({
    required this.tripItem,
    required this.expenses,
    required this.onEditTrip,
  });

  final TripWithSpent tripItem;
  final List<ExpenseWithMeta> expenses;
  final VoidCallback onEditTrip;

  @override
  Widget build(BuildContext context) {
    final trip = tripItem.trip;
    final budget = trip.plannedBudget;
    final remaining = tripItem.remainingBudget;
    final progress =
        budget > 0 ? (tripItem.actualSpent / budget).clamp(0.0, 1.0) : 0.0;
    final isOver = budget > 0 && remaining < 0;

    final groupTotals = <String, double>{};
    for (final item in expenses) {
      final g = item.category.parentGroup;
      groupTotals[g] = (groupTotals[g] ?? 0) + item.expense.amount;
    }
    final sortedGroups = groupTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
      children: [
        PremiumCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Financial Summary',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    trip.currencyCode,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _OverviewStat(
                      label: 'Actual Spent',
                      value: AppFormatters.formatCurrency(
                        tripItem.actualSpent,
                        currencyCode: trip.currencyCode,
                      ),
                      color: AppColors.expenseCoral,
                    ),
                  ),
                  Expanded(
                    child: _OverviewStat(
                      label: 'Planned Budget',
                      value: budget > 0
                          ? AppFormatters.formatCurrency(
                              budget,
                              currencyCode: trip.currencyCode,
                            )
                          : 'Not Set',
                      color: AppColors.royalBlue,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _OverviewStat(
                      label: isOver ? 'Over Budget' : 'Remaining',
                      value: budget > 0
                          ? AppFormatters.formatCurrency(
                              remaining.abs(),
                              currencyCode: trip.currencyCode,
                            )
                          : '—',
                      color: isOver
                          ? AppColors.expenseCoral
                          : AppColors.successEmerald,
                    ),
                  ),
                  Expanded(
                    child: _OverviewStat(
                      label: 'Per Person (${trip.travellerCount})',
                      value: AppFormatters.formatCurrency(
                        tripItem.perPersonAverage,
                        currencyCode: trip.currencyCode,
                      ),
                      color: AppColors.secondaryPurple,
                    ),
                  ),
                ],
              ),
              if (budget > 0) ...[
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    backgroundColor: AppColors.royalBlue.withValues(alpha: 0.12),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      isOver
                          ? AppColors.expenseCoral
                          : (progress >= 0.8
                              ? AppColors.warningAmber
                              : AppColors.successEmerald),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        PremiumCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Route & Destinations',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  TextButton.icon(
                    onPressed: onEditTrip,
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Edit'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: List.generate(tripItem.fullRouteStops.length, (i) {
                  final stop = tripItem.fullRouteStops[i];
                  final isFirst = i == 0;
                  final isLast = i == tripItem.fullRouteStops.length - 1;
                  return Chip(
                    avatar: Icon(
                      isFirst
                          ? Icons.my_location_rounded
                          : isLast
                              ? Icons.flag_rounded
                              : Icons.place_rounded,
                      size: 16,
                    ),
                    label: Text(stop),
                  );
                }),
              ),
              if (trip.description.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  trip.description,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
        if (sortedGroups.isNotEmpty) ...[
          const SizedBox(height: 14),
          PremiumCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Spending by Category',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                ...sortedGroups.map((entry) {
                  final pct = tripItem.actualSpent > 0
                      ? (entry.value / tripItem.actualSpent).clamp(0.0, 1.0)
                      : 0.0;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              entry.key,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              '${AppFormatters.formatCurrency(entry.value, currencyCode: trip.currencyCode)} (${(pct * 100).toStringAsFixed(0)}%)',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: pct,
                            minHeight: 6,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _OverviewStat extends StatelessWidget {
  const _OverviewStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _TripExpensesTab extends ConsumerStatefulWidget {
  const _TripExpensesTab({
    required this.tripItem,
    required this.expenses,
  });

  final TripWithSpent tripItem;
  final List<ExpenseWithMeta> expenses;

  @override
  ConsumerState<_TripExpensesTab> createState() => _TripExpensesTabState();
}

class _TripExpensesTabState extends ConsumerState<_TripExpensesTab> {
  final _searchController = TextEditingController();
  String _selectedGroup = 'All';
  String _selectedPayment = 'All';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _deleteExpense(ExpenseWithMeta item) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Expense?'),
        content: Text('Delete "${item.expense.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.expenseCoral,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await ref.read(appDatabaseProvider).deleteExpense(item.expense.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();
    final filtered = widget.expenses.where((item) {
      if (_selectedGroup != 'All' &&
          item.category.parentGroup != _selectedGroup) {
        return false;
      }
      if (_selectedPayment != 'All' &&
          item.expense.paymentMethod != _selectedPayment) {
        return false;
      }
      if (query.isNotEmpty) {
        final matchTitle = item.expense.title.toLowerCase().contains(query);
        final matchCat = item.category.name.toLowerCase().contains(query);
        final matchLoc = item.expense.location.toLowerCase().contains(query);
        if (!matchTitle && !matchCat && !matchLoc) return false;
      }
      return true;
    }).toList();

    final groupChoices = ['All', ...DefaultCategories.parentGroups];
    final attachCounts =
        ref.watch(tripAttachmentCountsProvider(widget.tripItem.trip.id)).valueOrNull ??
            const <String, int>{};

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search expenses, category, location...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: query.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
                            },
                            icon: const Icon(Icons.clear_rounded),
                          )
                        : null,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              PopupMenuButton<String>(
                tooltip: 'Filter by Payment Method',
                initialValue: _selectedPayment,
                onSelected: (v) => setState(() => _selectedPayment = v),
                icon: Icon(
                  Icons.filter_list_rounded,
                  color: _selectedPayment == 'All'
                      ? null
                      : Theme.of(context).colorScheme.primary,
                ),
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'All', child: Text('All Payments')),
                  ...AppConstants.paymentMethods.map(
                    (m) => PopupMenuItem(value: m, child: Text(m)),
                  ),
                ],
              ),
            ],
          ),
        ),
        SizedBox(
          height: 40,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: groupChoices.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final g = groupChoices[index];
              return ChoiceChip(
                label: Text(g),
                selected: _selectedGroup == g,
                onSelected: (_) => setState(() => _selectedGroup = g),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: PremiumEmptyState(
                      icon: Icons.receipt_long_rounded,
                      title: widget.expenses.isEmpty
                          ? 'No Expenses Logged Yet'
                          : 'No Matching Expenses',
                      subtitle: widget.expenses.isEmpty
                          ? 'Tap + Add Expense below to record transport, stays, meals, or tickets for this trip.'
                          : 'Try clearing your search or category filter.',
                      actionLabel:
                          widget.expenses.isEmpty ? 'Add Expense' : null,
                      onAction: widget.expenses.isEmpty
                          ? () => showQuickAddExpenseSheet(
                                context,
                                preselectedTripId: widget.tripItem.trip.id,
                              )
                          : null,
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = filtered[index];
                    final exp = item.expense;
                    final receiptCount = attachCounts[exp.id] ?? 0;
                    final hasForeignCurrency =
                        exp.originalCurrency != widget.tripItem.trip.currencyCode;
                    return PremiumCard(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      onTap: () => showQuickAddExpenseSheet(
                        context,
                        existingExpense: item,
                      ),
                      child: Row(
                        children: [
                          CategoryIconBadge(
                            iconKey: item.category.iconKey,
                            colorHex: item.category.colorHex,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  exp.title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${item.category.name} • ${exp.paymentMethod} • ${AppFormatters.formatShortDate(exp.occurredAt)}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                if (exp.location.isNotEmpty)
                                  Text(
                                    exp.location,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(fontSize: 11.5),
                                  ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                AppFormatters.formatCurrency(
                                  exp.amount,
                                  currencyCode:
                                      widget.tripItem.trip.currencyCode,
                                ),
                                style: const TextStyle(
                                  color: AppColors.expenseCoral,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                              if (hasForeignCurrency)
                                Text(
                                  '(${AppFormatters.formatCurrency(exp.originalAmount, currencyCode: exp.originalCurrency, decimalDigits: 2)})',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(fontSize: 11),
                                ),
                            ],
                          ),
                          IconButton(
                            tooltip: 'Receipts ($receiptCount)',
                            onPressed: () => showReceiptManagerSheet(
                              context,
                              ownerType: 'expense',
                              ownerId: exp.id,
                              title: exp.title,
                            ),
                            icon: Badge(
                              isLabelVisible: receiptCount > 0,
                              label: Text('$receiptCount'),
                              child: const Icon(Icons.attach_file_rounded,
                                  size: 19),
                            ),
                          ),
                          PopupMenuButton<String>(
                            onSelected: (action) {
                              if (action == 'edit') {
                                showQuickAddExpenseSheet(
                                  context,
                                  existingExpense: item,
                                );
                              } else if (action == 'receipts') {
                                showReceiptManagerSheet(
                                  context,
                                  ownerType: 'expense',
                                  ownerId: exp.id,
                                  title: exp.title,
                                );
                              } else if (action == 'delete') {
                                _deleteExpense(item);
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 'edit', child: Text('Edit')),
                              PopupMenuItem(
                                  value: 'receipts',
                                  child: Text('Receipts & Bills')),
                              PopupMenuItem(
                                  value: 'delete', child: Text('Delete')),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
