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
import '../../expenses/presentation/quick_add_expense_sheet.dart';
import 'quick_create_trip_sheet.dart';

class MyTripsScreen extends ConsumerStatefulWidget {
  const MyTripsScreen({super.key});

  @override
  ConsumerState<MyTripsScreen> createState() => _MyTripsScreenState();
}

class _MyTripsScreenState extends ConsumerState<MyTripsScreen> {
  final _searchController = TextEditingController();
  String _statusFilter = 'All';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tripsAsync = ref.watch(allTripsProvider);
    final filterChoices = ['All', ...AppConstants.tripStatuses];
    final query = _searchController.text.trim().toLowerCase();

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('my_trips_title')),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: () => showQuickCreateTripSheet(context),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(context.tr('new_trip')),
            ),
          ),
        ],
      ),
      body: tripsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error loading trips: $e')),
        data: (allTrips) {
          final filtered = allTrips.where((item) {
            if (_statusFilter != 'All' && item.trip.status != _statusFilter) {
              return false;
            }
            if (query.isNotEmpty) {
              final haystack =
                  '${item.trip.name} ${item.routeSummary} ${item.trip.tripType}'
                      .toLowerCase();
              if (!haystack.contains(query)) return false;
            }
            return true;
          }).toList();

          return Column(
            children: [
              if (allTrips.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search trips, routes, destinations...',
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
              SizedBox(
                height: 46,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: filterChoices.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final status = filterChoices[index];
                    return ChoiceChip(
                      label: Text(status),
                      selected: _statusFilter == status,
                      onSelected: (_) => setState(() => _statusFilter = status),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: PremiumEmptyState(
                            icon: Icons.luggage_rounded,
                            title: _statusFilter == 'All' && query.isEmpty
                                ? 'No Trips Created Yet'
                                : 'No Matching Trips',
                            subtitle: _statusFilter == 'All' && query.isEmpty
                                ? 'Start planning a solo, family, road, or group trip with live budget and transport tracking.'
                                : 'Try another status filter or search query.',
                            actionLabel: 'Create New Trip',
                            onAction: () => showQuickCreateTripSheet(context),
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          return _TripListCard(item: filtered[index]);
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TripListCard extends ConsumerWidget {
  const _TripListCard({required this.item});

  final TripWithSpent item;

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Trip?'),
        content: Text(
          'Delete "${item.trip.name}" and all its linked expenses?',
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
    if (confirm == true) {
      await ref.read(appDatabaseProvider).deleteTrip(item.trip.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = item.trip;
    final budget = trip.plannedBudget;
    final ratio =
        budget > 0 ? (item.actualSpent / budget).clamp(0.0, 1.0) : 0.0;
    final isOver = budget > 0 && item.actualSpent > budget;
    final barColor = isOver
        ? AppColors.expenseCoral
        : (budget > 0 && item.actualSpent / budget >= 0.8)
            ? AppColors.warningAmber
            : AppColors.successEmerald;
    final coverPath = trip.coverImagePath;

    return PremiumCard(
      onTap: () => context.push('/trips/${trip.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  gradient: coverPath == null ? AppColors.accentGradient : null,
                  borderRadius: BorderRadius.circular(14),
                ),
                clipBehavior: Clip.antiAlias,
                child: coverPath != null
                    ? Image.file(
                        File(coverPath),
                        width: 46,
                        height: 46,
                        cacheWidth: 160,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          decoration: const BoxDecoration(
                            gradient: AppColors.accentGradient,
                          ),
                          child: const Icon(
                            Icons.flight_takeoff_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      )
                    : const Icon(
                        Icons.flight_takeoff_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trip.name,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    Text(
                      item.routeSummary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              StatusPill(status: trip.status),
              PopupMenuButton<String>(
                onSelected: (action) {
                  if (action == 'open') {
                    context.push('/trips/${trip.id}');
                  } else if (action == 'edit') {
                    showQuickCreateTripSheet(context, existingTrip: item);
                  } else if (action == 'delete') {
                    _confirmDelete(context, ref);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'open', child: Text('Open Dashboard')),
                  PopupMenuItem(value: 'edit', child: Text('Edit Trip')),
                  PopupMenuItem(value: 'delete', child: Text('Delete Trip')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              _InfoTag(
                icon: Icons.calendar_today_rounded,
                text:
                    '${AppFormatters.formatShortDate(trip.departureDate)} - ${AppFormatters.formatShortDate(trip.returnDate)}',
              ),
              _InfoTag(
                icon: Icons.group_rounded,
                text:
                    '${trip.travellerCount} Traveller${trip.travellerCount > 1 ? 's' : ''}',
              ),
              _InfoTag(
                icon: Icons.style_rounded,
                text: trip.tripType,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Spent: ${AppFormatters.formatCurrency(item.actualSpent, currencyCode: trip.currencyCode)}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              if (budget > 0)
                Text(
                  'Remaining: ${AppFormatters.formatCurrency(item.remainingBudget, currencyCode: trip.currencyCode)}',
                  style: TextStyle(
                    color: isOver
                        ? AppColors.expenseCoral
                        : AppColors.successEmerald,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
            ],
          ),
          if (budget > 0) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 7,
                backgroundColor: barColor.withValues(alpha: 0.14),
                valueColor: AlwaysStoppedAnimation<Color>(barColor),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: () => context.push('/trips/${trip.id}'),
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: const Text('Trip Details'),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () => showQuickAddExpenseSheet(
                  context,
                  preselectedTripId: trip.id,
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add Expense'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoTag extends StatelessWidget {
  const _InfoTag({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 4),
        Text(text, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
