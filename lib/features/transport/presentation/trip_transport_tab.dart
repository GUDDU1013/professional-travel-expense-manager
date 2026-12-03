import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/app_database.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/transport_calculator.dart';
import '../../../core/widgets/premium_widgets.dart';
import 'transport_sheets.dart';

class TripTransportTab extends ConsumerStatefulWidget {
  const TripTransportTab({
    super.key,
    required this.tripItem,
  });

  final TripWithSpent tripItem;

  @override
  ConsumerState<TripTransportTab> createState() => _TripTransportTabState();
}

class _TripTransportTabState extends ConsumerState<TripTransportTab> {
  final _distanceCtrl = TextEditingController(text: '250');
  final _mileageCtrl = TextEditingController(text: '18');
  final _fuelPriceCtrl = TextEditingController(text: '105');
  String? _calcVehicleId;
  bool _syncedOdoOnce = false;

  @override
  void dispose() {
    _distanceCtrl.dispose();
    _mileageCtrl.dispose();
    _fuelPriceCtrl.dispose();
    super.dispose();
  }

  Future<void> _deleteTimelineItem(TransportTimelineItem item) async {
    final db = ref.read(appDatabaseProvider);
    switch (item.kind) {
      case TransportTimelineKind.publicLeg:
      case TransportTimelineKind.privateLeg:
        await db.deleteTransportLeg(item.id);
      case TransportTimelineKind.fuel:
        await db.deleteFuelEntry(item.id);
      case TransportTimelineKind.toll:
        await db.deleteTollEntry(item.id);
      case TransportTimelineKind.annualPass:
        await db.removeAnnualPassAllocation(item.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final trip = widget.tripItem.trip;
    final transportAsync = ref.watch(tripTransportSummaryProvider(trip.id));
    final vehicles = ref.watch(vehiclesProvider).valueOrNull ?? const <Vehicle>[];

    return transportAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error loading transport: $e')),
      data: (summary) {
        if (!_syncedOdoOnce && summary.odometerDistanceKm > 0) {
          _distanceCtrl.text = summary.odometerDistanceKm.toStringAsFixed(1);
          _syncedOdoOnce = true;
        }
        if (_calcVehicleId == null && vehicles.isNotEmpty) {
          _calcVehicleId = vehicles.first.id;
          _mileageCtrl.text = vehicles.first.mileage.toStringAsFixed(1);
        }

        final calc = TransportCalculator.calculateFuel(
          distanceKm: double.tryParse(_distanceCtrl.text.trim()) ?? 0.0,
          mileageKmPerLitre: double.tryParse(_mileageCtrl.text.trim()) ?? 0.0,
          fuelPricePerLitre: double.tryParse(_fuelPriceCtrl.text.trim()) ?? 0.0,
          actualFuelLitres: summary.totalFuelLitres,
          actualFuelCost: summary.totalFuelCost,
        );

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
          children: [
            // Total Transport Cost Overview
            PremiumCard(
              gradient: AppColors.accentGradient,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Total Transport Cost',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${summary.timelineItems.length} entr${summary.timelineItems.length == 1 ? 'y' : 'ies'}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppFormatters.formatCurrency(
                      summary.totalTransportCost,
                      currencyCode: trip.currencyCode,
                    ),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _WhiteChip(
                        label:
                            'Legs/Veh: ${AppFormatters.formatCompactCurrency(summary.totalLegsCost, currencyCode: trip.currencyCode)}',
                      ),
                      _WhiteChip(
                        label:
                            'Fuel: ${AppFormatters.formatCompactCurrency(summary.totalFuelCost, currencyCode: trip.currencyCode)}',
                      ),
                      _WhiteChip(
                        label:
                            'Tolls: ${AppFormatters.formatCompactCurrency(summary.totalTollCost + summary.totalAnnualPassAllocated, currencyCode: trip.currencyCode)}',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Quick Actions for Mixed Transport
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ActionChip(
                  avatar: const Icon(Icons.train_rounded, size: 17),
                  label: const Text('+ Public / Local'),
                  onPressed: () => showAddPublicTransportSheet(
                    context,
                    tripId: trip.id,
                    tripCurrency: trip.currencyCode,
                  ),
                ),
                ActionChip(
                  avatar: const Icon(Icons.directions_car_rounded, size: 17),
                  label: const Text('+ Private / Vehicle'),
                  onPressed: () => showAddPrivateVehicleExpenseSheet(
                    context,
                    tripId: trip.id,
                    tripCurrency: trip.currencyCode,
                  ),
                ),
                ActionChip(
                  avatar: const Icon(Icons.local_gas_station_rounded, size: 17),
                  label: const Text('+ Fuel Refill'),
                  onPressed: () => showAddFuelEntrySheet(
                    context,
                    tripId: trip.id,
                    tripCurrency: trip.currencyCode,
                  ),
                ),
                ActionChip(
                  avatar: const Icon(Icons.toll_rounded, size: 17),
                  label: const Text('+ Toll Entry'),
                  onPressed: () => showAddTollEntrySheet(
                    context,
                    tripId: trip.id,
                    tripCurrency: trip.currencyCode,
                  ),
                ),
                ActionChip(
                  avatar: const Icon(Icons.garage_rounded, size: 17),
                  label: const Text('My Vehicles'),
                  onPressed: () => context.push('/vehicles'),
                ),
                ActionChip(
                  avatar: const Icon(Icons.confirmation_number_rounded, size: 17),
                  label: const Text('Annual Passes'),
                  onPressed: () => context.push('/annual-passes'),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Fuel Calculator Card
            PremiumCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.local_gas_station_rounded,
                          color: AppColors.royalBlue, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        'Fuel Calculator & Refill Tracker',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (vehicles.isNotEmpty) ...[
                    DropdownButtonFormField<String>(
                      initialValue: _calcVehicleId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Vehicle for Mileage',
                      ),
                      items: vehicles
                          .map((v) => DropdownMenuItem(
                                value: v.id,
                                child: Text(
                                    '${v.name} (${v.mileage.toStringAsFixed(1)} km/L)'),
                              ))
                          .toList(),
                      onChanged: (id) {
                        if (id == null) return;
                        final v = vehicles.firstWhere((e) => e.id == id);
                        setState(() {
                          _calcVehicleId = id;
                          _mileageCtrl.text = v.mileage.toStringAsFixed(1);
                        });
                      },
                    ),
                    const SizedBox(height: 10),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _distanceCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          onChanged: (_) => setState(() {}),
                          decoration:
                              const InputDecoration(labelText: 'Distance (km)'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _mileageCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          onChanged: (_) => setState(() {}),
                          decoration:
                              const InputDecoration(labelText: 'Mileage (km/L)'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _fuelPriceCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          onChanged: (_) => setState(() {}),
                          decoration:
                              const InputDecoration(labelText: 'Price / L'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _CalcStat(
                          label: 'Est. Fuel Needed',
                          value: '${calc.fuelRequiredLitres.toStringAsFixed(2)} L',
                        ),
                      ),
                      Expanded(
                        child: _CalcStat(
                          label: 'Est. Fuel Cost',
                          value: AppFormatters.formatCurrency(
                            calc.estimatedFuelCost,
                            currencyCode: trip.currencyCode,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _CalcStat(
                          label: 'Actual Refilled',
                          value: '${calc.actualFuelLitres.toStringAsFixed(2)} L',
                        ),
                      ),
                      Expanded(
                        child: _CalcStat(
                          label: 'Actual Fuel Cost',
                          value: AppFormatters.formatCurrency(
                            calc.actualFuelCost,
                            currencyCode: trip.currencyCode,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Toll & Annual Pass Summary
            if (summary.tollEntries.isNotEmpty ||
                summary.passAllocations.isNotEmpty) ...[
              PremiumCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.toll_rounded,
                            color: AppColors.secondaryPurple, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          'Toll & Annual Pass Breakdown',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Verified Tolls: ${AppFormatters.formatCurrency(summary.totalTollCost, currencyCode: trip.currencyCode)} • Pass Share Allocated: ${AppFormatters.formatCurrency(summary.totalAnnualPassAllocated, currencyCode: trip.currencyCode)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (summary.eligibleTollCount > 0 ||
                        summary.nonEligibleTollCount > 0) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Annual Pass Eligible: ${summary.eligibleTollCount} (${AppFormatters.formatCurrency(summary.eligibleTollAmount, currencyCode: trip.currencyCode)}) • Non-Eligible: ${summary.nonEligibleTollCount} (${AppFormatters.formatCurrency(summary.nonEligibleTollAmount, currencyCode: trip.currencyCode)})',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            SectionHeader(
              title: 'Mixed Transport Timeline',
              subtitle: 'All private, public, fuel, and toll entries',
            ),
            const SizedBox(height: 10),
            if (summary.timelineItems.isEmpty)
              PremiumEmptyState(
                icon: Icons.commute_rounded,
                title: 'No Transport Entries Yet',
                subtitle:
                    'Combine Train, Auto, Cab, Private Car, Fuel Refills, and Tolls for this trip using the quick buttons above.',
                actionLabel: '+ Public / Local Leg',
                onAction: () => showAddPublicTransportSheet(
                  context,
                  tripId: trip.id,
                  tripCurrency: trip.currencyCode,
                ),
              )
            else
              ...summary.timelineItems.map((item) {
                final icon = switch (item.kind) {
                  TransportTimelineKind.publicLeg => Icons.train_rounded,
                  TransportTimelineKind.privateLeg =>
                    Icons.directions_car_rounded,
                  TransportTimelineKind.fuel => Icons.local_gas_station_rounded,
                  TransportTimelineKind.toll => Icons.toll_rounded,
                  TransportTimelineKind.annualPass =>
                    Icons.confirmation_number_rounded,
                };
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: PremiumCard(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: AppColors.royalBlue.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(icon, color: AppColors.royalBlue, size: 21),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 14.5),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${item.subtitle} • ${AppFormatters.formatShortDate(item.occurredAt)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              AppFormatters.formatCurrency(
                                item.amount,
                                currencyCode: trip.currencyCode,
                              ),
                              style: const TextStyle(
                                color: AppColors.expenseCoral,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              item.paymentMethod,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(fontSize: 11),
                            ),
                          ],
                        ),
                        IconButton(
                          tooltip: 'Delete Entry',
                          onPressed: () => _deleteTimelineItem(item),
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
        );
      },
    );
  }
}

class _WhiteChip extends StatelessWidget {
  const _WhiteChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _CalcStat extends StatelessWidget {
  const _CalcStat({required this.label, required this.value});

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
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ],
    );
  }
}
