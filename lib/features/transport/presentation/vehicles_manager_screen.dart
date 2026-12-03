import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/premium_widgets.dart';

class VehiclesManagerScreen extends ConsumerWidget {
  const VehiclesManagerScreen({super.key});

  Future<void> _showVehicleForm(
    BuildContext context,
    WidgetRef ref, {
    Vehicle? existing,
  }) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final regCtrl =
        TextEditingController(text: existing?.registrationNumber ?? '');
    final mileageCtrl = TextEditingController(
      text: existing != null ? existing.mileage.toString() : '18',
    );
    final tankCtrl = TextEditingController(
      text: existing != null && existing.tankCapacity > 0
          ? existing.tankCapacity.toString()
          : '',
    );
    final odoCtrl = TextEditingController(
      text: existing != null && existing.defaultStartOdometer > 0
          ? existing.defaultStartOdometer.toString()
          : '',
    );
    var vehicleType = existing?.vehicleType ?? AppConstants.vehicleTypes.first;
    var fuelType = existing?.fuelType ?? AppConstants.fuelTypes.first;
    var isDefault = existing?.isDefault ?? false;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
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
                        existing == null ? 'Add Private Vehicle' : 'Edit Vehicle',
                        style: Theme.of(ctx).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: nameCtrl,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Vehicle Name *',
                          hintText: 'e.g., Swift Dzire / Himalayan 450',
                          prefixIcon: Icon(Icons.directions_car_rounded),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Enter vehicle name'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: vehicleType,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Vehicle Type',
                              ),
                              items: AppConstants.vehicleTypes
                                  .map((t) => DropdownMenuItem(
                                      value: t, child: Text(t)))
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setSheetState(() => vehicleType = v);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: fuelType,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Fuel Type',
                              ),
                              items: AppConstants.fuelTypes
                                  .map((f) => DropdownMenuItem(
                                      value: f, child: Text(f)))
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setSheetState(() => fuelType = v);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: mileageCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'Mileage (km/L) *',
                                prefixIcon: Icon(Icons.speed_rounded),
                              ),
                              validator: (v) {
                                final val = double.tryParse(v?.trim() ?? '');
                                if (val == null || val <= 0) {
                                  return 'Invalid mileage';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: tankCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'Tank Capacity (L)',
                                prefixIcon:
                                    Icon(Icons.local_gas_station_rounded),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: regCtrl,
                              textCapitalization: TextCapitalization.characters,
                              decoration: const InputDecoration(
                                labelText: 'Reg. No. (Optional)',
                                hintText: 'WB02AB1234',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: odoCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'Start Odometer (km)',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        value: isDefault,
                        onChanged: (v) => setSheetState(() => isDefault = v),
                        title: const Text('Set as Default Vehicle'),
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: () {
                          if (formKey.currentState!.validate()) {
                            Navigator.of(ctx).pop(true);
                          }
                        },
                        icon: const Icon(Icons.check_rounded),
                        label: Text(
                            existing == null ? 'Save Vehicle' : 'Update Vehicle'),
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
      final db = ref.read(appDatabaseProvider);
      final mileage = double.tryParse(mileageCtrl.text.trim()) ?? 18.0;
      final tank = double.tryParse(tankCtrl.text.trim()) ?? 0.0;
      final odo = double.tryParse(odoCtrl.text.trim()) ?? 0.0;

      if (existing == null) {
        await db.createVehicle(
          name: nameCtrl.text,
          vehicleType: vehicleType,
          fuelType: fuelType,
          mileage: mileage,
          registrationNumber: regCtrl.text.trim().isEmpty ? null : regCtrl.text,
          tankCapacity: tank,
          defaultStartOdometer: odo,
          isDefault: isDefault,
        );
      } else {
        await db.updateVehicle(
          id: existing.id,
          name: nameCtrl.text,
          vehicleType: vehicleType,
          fuelType: fuelType,
          mileage: mileage,
          registrationNumber: regCtrl.text.trim().isEmpty ? null : regCtrl.text,
          tankCapacity: tank,
          defaultStartOdometer: odo,
          isDefault: isDefault,
        );
      }
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Vehicle v,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Vehicle?'),
        content: Text('Remove "${v.name}" from your vehicle garage?'),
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
      await ref.read(appDatabaseProvider).deleteVehicle(v.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehiclesAsync = ref.watch(vehiclesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Vehicles'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: () => _showVehicleForm(context, ref),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add'),
            ),
          ),
        ],
      ),
      body: vehiclesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error loading vehicles: $e')),
        data: (list) {
          if (list.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: PremiumEmptyState(
                  icon: Icons.directions_car_rounded,
                  title: 'No Vehicles Added Yet',
                  subtitle:
                      'Add your Car, SUV, Bike, or Scooter with mileage and tank capacity for instant fuel calculations.',
                  actionLabel: 'Add Vehicle',
                  onAction: () => _showVehicleForm(context, ref),
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final v = list[index];
              final isBike =
                  v.vehicleType == 'Bike' || v.vehicleType == 'Scooter';
              return PremiumCard(
                onTap: () => _showVehicleForm(context, ref, existing: v),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        gradient: AppColors.accentGradient,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        isBike
                            ? Icons.two_wheeler_rounded
                            : Icons.directions_car_rounded,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  v.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15.5,
                                  ),
                                ),
                              ),
                              if (v.isDefault) ...[
                                const SizedBox(width: 8),
                                const StatusPill(status: 'Default'),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${v.vehicleType} • ${v.fuelType} • ${v.mileage.toStringAsFixed(1)} km/L${v.registrationNumber != null && v.registrationNumber!.isNotEmpty ? ' • ${v.registrationNumber}' : ''}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Delete',
                      onPressed: () => _confirmDelete(context, ref, v),
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: AppColors.expenseCoral,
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
