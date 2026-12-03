import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/premium_widgets.dart';

class TripItineraryTab extends ConsumerWidget {
  const TripItineraryTab({super.key, required this.tripItem});

  final TripWithSpent tripItem;

  Future<void> _showActivitySheet(
    BuildContext context,
    WidgetRef ref, {
    DailyItinerary? existing,
    int? initialDay,
  }) async {
    final formKey = GlobalKey<FormState>();
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final locationCtrl = TextEditingController(text: existing?.location ?? '');
    final timeCtrl = TextEditingController(text: existing?.timeLabel ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final estCtrl = TextEditingController(
      text: existing != null && existing.estimatedCost > 0
          ? existing.estimatedCost.toStringAsFixed(0)
          : '',
    );
    final actualCtrl = TextEditingController(
      text: existing != null && existing.actualCost > 0
          ? existing.actualCost.toStringAsFixed(0)
          : '',
    );
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    var dayNum = existing?.dayNumber ?? initialDay ?? 1;
    final maxDays = tripItem.durationDays < dayNum ? dayNum : tripItem.durationDays;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          final symbol =
              AppFormatters.currencySymbol(tripItem.trip.currencyCode);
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
                      existing == null
                          ? 'Add Itinerary Activity'
                          : 'Edit Activity',
                      style: Theme.of(ctx).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            initialValue: dayNum,
                            isExpanded: true,
                            decoration: const InputDecoration(labelText: 'Day'),
                            items: List.generate(
                              maxDays + 2,
                              (i) => DropdownMenuItem(
                                value: i + 1,
                                child: Text('Day ${i + 1}'),
                              ),
                            ),
                            onChanged: (v) {
                              if (v != null) setSheetState(() => dayNum = v);
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: timeCtrl,
                            decoration: InputDecoration(
                              labelText: 'Time',
                              hintText: '09:30 AM',
                              suffixIcon: IconButton(
                                icon: const Icon(Icons.access_time_rounded),
                                onPressed: () async {
                                  final picked = await showTimePicker(
                                    context: ctx,
                                    initialTime: TimeOfDay.now(),
                                  );
                                  if (picked != null && ctx.mounted) {
                                    timeCtrl.text = picked.format(ctx);
                                  }
                                },
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: titleCtrl,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Activity Title *',
                        hintText: 'e.g., Mirik Lake & Tea Garden',
                      ),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: locationCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Location (Optional)',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: estCtrl,
                            keyboardType:
                                const TextInputType.numberWithOptions(
                                    decimal: true),
                            decoration: InputDecoration(
                              labelText: 'Est. Cost ($symbol)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: actualCtrl,
                            keyboardType:
                                const TextInputType.numberWithOptions(
                                    decimal: true),
                            decoration: InputDecoration(
                              labelText: 'Actual Cost ($symbol)',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: descCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Description (Optional)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: notesCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Notes (Optional)',
                      ),
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: () {
                        if (formKey.currentState!.validate()) {
                          Navigator.of(ctx).pop(true);
                        }
                      },
                      icon: const Icon(Icons.check_rounded),
                      label: Text(
                          existing == null ? 'Add Activity' : 'Update Activity'),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    if (saved == true) {
      final db = ref.read(appDatabaseProvider);
      final activityDate =
          tripItem.trip.departureDate.add(Duration(days: dayNum - 1));
      final est = double.tryParse(estCtrl.text.trim()) ?? 0.0;
      final act = double.tryParse(actualCtrl.text.trim()) ?? 0.0;

      if (existing == null) {
        await db.addItineraryItem(
          tripId: tripItem.trip.id,
          dayNumber: dayNum,
          activityDate: activityDate,
          title: titleCtrl.text,
          timeLabel: timeCtrl.text,
          location: locationCtrl.text,
          description: descCtrl.text,
          estimatedCost: est,
          actualCost: act,
          notes: notesCtrl.text,
        );
      } else {
        await db.updateItineraryItem(
          id: existing.id,
          dayNumber: dayNum,
          activityDate: activityDate,
          title: titleCtrl.text,
          timeLabel: timeCtrl.text,
          location: locationCtrl.text,
          description: descCtrl.text,
          estimatedCost: est,
          actualCost: act,
          notes: notesCtrl.text,
          isCompleted: existing.isCompleted,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = tripItem.trip;
    final itineraryAsync = ref.watch(tripItinerariesProvider(trip.id));

    return itineraryAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error loading itinerary: $e')),
      data: (items) {
        final completedCount = items.where((i) => i.isCompleted).length;
        final totalEst =
            items.fold<double>(0.0, (sum, i) => sum + i.estimatedCost);
        final totalAct =
            items.fold<double>(0.0, (sum, i) => sum + i.actualCost);

        final byDay = <int, List<DailyItinerary>>{};
        for (final item in items) {
          byDay.putIfAbsent(item.dayNumber, () => []).add(item);
        }
        final days = byDay.keys.toList()..sort();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
          children: [
            PremiumCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Itinerary Progress',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$completedCount/${items.length} Done • Est: ${AppFormatters.formatCurrency(totalEst, currencyCode: trip.currencyCode)} • Act: ${AppFormatters.formatCurrency(totalAct, currencyCode: trip.currencyCode)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => _showActivitySheet(context, ref),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Activity'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (items.isEmpty)
              PremiumEmptyState(
                icon: Icons.timeline_rounded,
                title: 'No Itinerary Planned Yet',
                subtitle:
                    'Build a day-by-day schedule with timings, locations, estimated vs actual costs, and completion checkboxes.',
                actionLabel: 'Add Day 1 Activity',
                onAction: () =>
                    _showActivitySheet(context, ref, initialDay: 1),
              )
            else
              ...days.map((day) {
                final dayDate =
                    trip.departureDate.add(Duration(days: day - 1));
                final dayItems = byDay[day]!;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionHeader(
                        title: 'Day $day',
                        subtitle: AppFormatters.formatDate(dayDate),
                        actionLabel: '+ Add',
                        onActionTap: () =>
                            _showActivitySheet(context, ref, initialDay: day),
                      ),
                      const SizedBox(height: 8),
                      ...dayItems.map((act) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: PremiumCard(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 8),
                            onTap: () => _showActivitySheet(
                              context,
                              ref,
                              existing: act,
                            ),
                            child: Row(
                              children: [
                                Checkbox(
                                  value: act.isCompleted,
                                  onChanged: (val) => ref
                                      .read(appDatabaseProvider)
                                      .toggleItineraryCompleted(
                                        act.id,
                                        val ?? false,
                                      ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        act.title,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          decoration: act.isCompleted
                                              ? TextDecoration.lineThrough
                                              : null,
                                        ),
                                      ),
                                      if (act.timeLabel.isNotEmpty ||
                                          act.location.isNotEmpty)
                                        Text(
                                          [
                                            if (act.timeLabel.isNotEmpty)
                                              act.timeLabel,
                                            if (act.location.isNotEmpty)
                                              act.location,
                                          ].join(' • '),
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                      if (act.estimatedCost > 0 ||
                                          act.actualCost > 0)
                                        Text(
                                          'Est: ${AppFormatters.formatCurrency(act.estimatedCost, currencyCode: trip.currencyCode)} • Actual: ${AppFormatters.formatCurrency(act.actualCost, currencyCode: trip.currencyCode)}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(fontSize: 11.5),
                                        ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Delete Activity',
                                  onPressed: () => ref
                                      .read(appDatabaseProvider)
                                      .deleteItineraryItem(act.id),
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 19,
                                    color: AppColors.expenseCoral,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                );
              }),
          ],
        );
      },
    );
  }
}
