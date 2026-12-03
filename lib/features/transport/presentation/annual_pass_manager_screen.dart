import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/premium_widgets.dart';

class AnnualPassManagerScreen extends ConsumerWidget {
  const AnnualPassManagerScreen({super.key});

  Future<void> _showCreatePassDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: 'NHAI Annual Toll Pass');
    final costCtrl = TextEditingController(text: '3000');
    final notesCtrl = TextEditingController();
    var validFrom = DateTime.now();
    var validTo = DateTime.now().add(const Duration(days: 365));

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: const Text('Add Annual Toll Pass'),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Pass Name *',
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Required'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: costCtrl,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Purchase Cost (₹) *',
                        ),
                        validator: (v) {
                          final val = double.tryParse(v?.trim() ?? '');
                          if (val == null || val <= 0) return 'Invalid amount';
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () async {
                                final p = await showDatePicker(
                                  context: ctx,
                                  initialDate: validFrom,
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(2035),
                                );
                                if (p != null) {
                                  setDialogState(() => validFrom = p);
                                }
                              },
                              child: Text(
                                'From: ${AppFormatters.formatShortDate(validFrom)}',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () async {
                                final p = await showDatePicker(
                                  context: ctx,
                                  initialDate: validTo,
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(2035),
                                );
                                if (p != null) {
                                  setDialogState(() => validTo = p);
                                }
                              },
                              child: Text(
                                'To: ${AppFormatters.formatShortDate(validTo)}',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: notesCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Notes (Optional)',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    if (formKey.currentState!.validate()) {
                      Navigator.of(ctx).pop(true);
                    }
                  },
                  child: const Text('Save Pass'),
                ),
              ],
            );
          },
        );
      },
    );

    if (saved == true) {
      await ref.read(appDatabaseProvider).createAnnualTollPass(
            passName: nameCtrl.text,
            purchaseCost: double.parse(costCtrl.text.trim()),
            validFrom: validFrom,
            validTo: validTo,
            notes: notesCtrl.text,
          );
    }
  }

  Future<void> _showAllocateDialog(
    BuildContext context,
    WidgetRef ref,
    AnnualPassWithAllocations passItem,
    List<TripWithSpent> trips,
  ) async {
    if (trips.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Create a trip first to allocate pass cost')),
      );
      return;
    }

    var selectedTripId = trips.first.trip.id;
    final amountCtrl = TextEditingController(
      text: passItem.remainingBalance > 0
          ? passItem.remainingBalance.toStringAsFixed(0)
          : '500',
    );
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: Text('Allocate "${passItem.pass.passName}"'),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: selectedTripId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Trip *'),
                      items: trips
                          .map(
                            (t) => DropdownMenuItem(
                              value: t.trip.id,
                              child: Text(
                                t.trip.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setDialogState(() => selectedTripId = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: amountCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Allocated Amount *',
                      ),
                      validator: (v) {
                        final val = double.tryParse(v?.trim() ?? '');
                        if (val == null || val <= 0) return 'Invalid amount';
                        return null;
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    if (formKey.currentState!.validate()) {
                      Navigator.of(ctx).pop(true);
                    }
                  },
                  child: const Text('Allocate'),
                ),
              ],
            );
          },
        );
      },
    );

    if (saved == true) {
      await ref.read(appDatabaseProvider).allocateAnnualPassToTrip(
            passId: passItem.pass.id,
            tripId: selectedTripId,
            allocatedAmount: double.parse(amountCtrl.text.trim()),
          );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final passesAsync = ref.watch(annualTollPassesProvider);
    final tripsAsync = ref.watch(allTripsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Annual Toll Passes'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: () => _showCreatePassDialog(context, ref),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('New Pass'),
            ),
          ),
        ],
      ),
      body: passesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error loading passes: $e')),
        data: (passes) {
          if (passes.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: PremiumEmptyState(
                  icon: Icons.confirmation_number_rounded,
                  title: 'No Annual Toll Passes',
                  subtitle:
                      'Track your FASTag Annual Pass purchase cost and allocate shares across one or multiple road trips.',
                  actionLabel: 'Add Annual Pass',
                  onAction: () => _showCreatePassDialog(context, ref),
                ),
              ),
            );
          }

          final trips = tripsAsync.valueOrNull ?? const <TripWithSpent>[];

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemCount: passes.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final item = passes[index];
              final pass = item.pass;
              final pct = pass.purchaseCost > 0
                  ? (item.totalAllocated / pass.purchaseCost).clamp(0.0, 1.0)
                  : 0.0;

              return PremiumCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            gradient: AppColors.heroGradient,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.toll_rounded,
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
                                pass.passName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15.5,
                                ),
                              ),
                              Text(
                                '${AppFormatters.formatShortDate(pass.validFrom)} → ${AppFormatters.formatDate(pass.validTo)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Text(
                          AppFormatters.formatCurrency(pass.purchaseCost),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: pct,
                        minHeight: 7,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Allocated: ${AppFormatters.formatCurrency(item.totalAllocated)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        Text(
                          'Unallocated: ${AppFormatters.formatCurrency(item.remainingBalance)}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ],
                    ),
                    if (item.allocations.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: item.allocations.map((a) {
                          final tName =
                              item.tripNamesById[a.tripId] ?? 'Trip';
                          return InputChip(
                            label: Text(
                              '$tName: ${AppFormatters.formatCurrency(a.allocatedAmount)}',
                            ),
                            onDeleted: () => ref
                                .read(appDatabaseProvider)
                                .removeAnnualPassAllocation(a.id),
                          );
                        }).toList(),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            _showAllocateDialog(context, ref, item, trips),
                        icon: const Icon(Icons.call_split_rounded, size: 17),
                        label: const Text('Allocate to Trip'),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
