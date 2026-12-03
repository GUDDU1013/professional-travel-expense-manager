import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/utils/formatters.dart';

Future<String?> showQuickCreateTripSheet(
  BuildContext context, {
  TripWithSpent? existingTrip,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => QuickCreateTripSheet(existingTrip: existingTrip),
  );
}

class QuickCreateTripSheet extends ConsumerStatefulWidget {
  const QuickCreateTripSheet({super.key, this.existingTrip});

  final TripWithSpent? existingTrip;

  @override
  ConsumerState<QuickCreateTripSheet> createState() =>
      _QuickCreateTripSheetState();
}

class _QuickCreateTripSheetState extends ConsumerState<QuickCreateTripSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _startController = TextEditingController();
  final _destinationController = TextEditingController();
  final _stopController = TextEditingController();
  final _budgetController = TextEditingController();
  final _travellersController = TextEditingController(text: '1');
  final _descriptionController = TextEditingController();

  late DateTime _departureDate;
  late DateTime _returnDate;
  late String _tripType;
  late String _status;
  late String _currencyCode;
  late bool _isGroupTrip;
  final List<String> _stops = [];
  String? _coverImagePath;
  bool _clearCoverImage = false;
  bool _isSaving = false;

  bool get _isEditing => widget.existingTrip != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingTrip;
    if (existing != null) {
      final t = existing.trip;
      _nameController.text = t.name;
      _startController.text = t.startingLocation;
      _destinationController.text = t.destination;
      _stops.addAll(existing.additionalDestinations);
      _budgetController.text =
          t.plannedBudget > 0 ? t.plannedBudget.toStringAsFixed(0) : '';
      _travellersController.text = t.travellerCount.toString();
      _descriptionController.text = t.description;
      _departureDate = t.departureDate;
      _returnDate = t.returnDate;
      _tripType = AppConstants.tripTypes.contains(t.tripType)
          ? t.tripType
          : AppConstants.tripTypes.first;
      _status = AppConstants.tripStatuses.contains(t.status)
          ? t.status
          : 'Upcoming';
      _currencyCode = t.currencyCode;
      _isGroupTrip = t.isGroupTrip;
      _coverImagePath = t.coverImagePath;
    } else {
      _departureDate = DateTime.now();
      _returnDate = DateTime.now().add(const Duration(days: 3));
      _tripType = AppConstants.tripTypes.first;
      _status = 'Upcoming';
      _currencyCode = ref.read(primaryUserProvider).valueOrNull?.defaultCurrency ??
          AppConstants.defaultCurrencyCode;
      _isGroupTrip = false;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _startController.dispose();
    _destinationController.dispose();
    _stopController.dispose();
    _budgetController.dispose();
    _travellersController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickCoverImage() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (picked == null) return;

      final appDir = await getApplicationDocumentsDirectory();
      final coversDir = Directory(p.join(appDir.path, 'trip_covers'));
      if (!coversDir.existsSync()) {
        coversDir.createSync(recursive: true);
      }
      final ext = p.extension(picked.path).isNotEmpty
          ? p.extension(picked.path)
          : '.jpg';
      final destPath = p.join(
        coversDir.path,
        'cover_${DateTime.now().millisecondsSinceEpoch}$ext',
      );
      await File(picked.path).copy(destPath);

      if (mounted) {
        setState(() {
          _coverImagePath = destPath;
          _clearCoverImage = false;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not pick image: $e')),
        );
      }
    }
  }

  void _addStop() {
    final text = _stopController.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _stops.add(text);
      _stopController.clear();
    });
  }

  Future<void> _pickDate({required bool isDeparture}) async {
    final initial = isDeparture ? _departureDate : _returnDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    setState(() {
      if (isDeparture) {
        _departureDate = picked;
        if (_returnDate.isBefore(_departureDate)) {
          _returnDate = _departureDate;
        }
      } else {
        _returnDate = picked.isBefore(_departureDate) ? _departureDate : picked;
      }
    });
  }

  Future<void> _saveTrip() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;
    setState(() => _isSaving = true);

    try {
      final budget = double.tryParse(_budgetController.text.trim()) ?? 0.0;
      final travellers = int.tryParse(_travellersController.text.trim()) ?? 1;
      final db = ref.read(appDatabaseProvider);

      if (_isEditing) {
        final tripId = widget.existingTrip!.trip.id;
        await db.updateTrip(
          tripId: tripId,
          name: _nameController.text,
          startingLocation: _startController.text,
          destination: _destinationController.text,
          additionalDestinations: _stops,
          departureDate: _departureDate,
          returnDate: _returnDate,
          travellerCount: travellers < 1 ? 1 : travellers,
          tripType: _tripType,
          plannedBudget: budget < 0 ? 0 : budget,
          coverImagePath: _coverImagePath,
          clearCoverImage: _clearCoverImage,
          status: _status,
          description: _descriptionController.text,
          currencyCode: _currencyCode,
          isGroupTrip: _isGroupTrip || travellers > 1,
        );
        if (mounted) {
          Navigator.of(context).pop(tripId);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Trip "${_nameController.text.trim()}" updated'),
            ),
          );
        }
      } else {
        final tripId = await db.createTrip(
          name: _nameController.text,
          startingLocation: _startController.text,
          destination: _destinationController.text,
          additionalDestinations: _stops,
          departureDate: _departureDate,
          returnDate: _returnDate,
          travellerCount: travellers < 1 ? 1 : travellers,
          tripType: _tripType,
          plannedBudget: budget < 0 ? 0 : budget,
          coverImagePath: _coverImagePath,
          status: _status,
          description: _descriptionController.text,
          currencyCode: _currencyCode,
          isGroupTrip: _isGroupTrip || travellers > 1,
        );

        if (mounted) {
          Navigator.of(context).pop(tripId);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Trip "${_nameController.text.trim()}" created'),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save trip: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final symbol = AppFormatters.currencySymbol(_currencyCode);
    final hasCover =
        _coverImagePath != null && File(_coverImagePath!).existsSync();

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, bottomInset + 24),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _isEditing ? 'Edit Trip' : 'Create New Trip',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                'Plan your route, stopovers, dates, and budget offline.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              // Cover Image Picker
              InkWell(
                onTap: _pickCoverImage,
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  height: 112,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Theme.of(context).dividerColor),
                    image: hasCover
                        ? DecorationImage(
                            image: FileImage(File(_coverImagePath!)),
                            fit: BoxFit.cover,
                          )
                        : null,
                  ),
                  child: hasCover
                      ? Align(
                          alignment: Alignment.topRight,
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: IconButton.filledTonal(
                              tooltip: 'Remove Cover Image',
                              onPressed: () {
                                setState(() {
                                  _coverImagePath = null;
                                  _clearCoverImage = true;
                                });
                              },
                              icon: const Icon(Icons.close_rounded, size: 18),
                            ),
                          ),
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_photo_alternate_rounded,
                              size: 28,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Add Trip Cover Image (Optional)',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Trip Name *',
                  hintText: 'e.g., Darjeeling Weekend Escape',
                  prefixIcon: Icon(Icons.luggage_rounded),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Enter a trip name' : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _startController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'From *',
                        hintText: 'Kolkata',
                        prefixIcon: Icon(Icons.my_location_rounded),
                      ),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _destinationController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Destination *',
                        hintText: 'Darjeeling',
                        prefixIcon: Icon(Icons.place_rounded),
                      ),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Multiple Destinations / Stopovers
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _stopController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Additional Stopovers (Optional)',
                        hintText: 'e.g., Siliguri, Mirik',
                        prefixIcon: Icon(Icons.add_location_alt_rounded),
                      ),
                      onFieldSubmitted: (_) => _addStop(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: _addStop,
                    child: const Text('Add'),
                  ),
                ],
              ),
              if (_stops.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: List.generate(_stops.length, (i) {
                    return InputChip(
                      label: Text(_stops[i]),
                      onDeleted: () => setState(() => _stops.removeAt(i)),
                    );
                  }),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => _pickDate(isDeparture: true),
                      borderRadius: BorderRadius.circular(14),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Departure',
                          prefixIcon: Icon(Icons.calendar_today_rounded),
                        ),
                        child: Text(AppFormatters.formatDate(_departureDate)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: () => _pickDate(isDeparture: false),
                      borderRadius: BorderRadius.circular(14),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Return',
                          prefixIcon: Icon(Icons.event_rounded),
                        ),
                        child: Text(AppFormatters.formatDate(_returnDate)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _budgetController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Planned Budget ($symbol)',
                        hintText: '25000',
                        prefixIcon:
                            const Icon(Icons.account_balance_wallet_rounded),
                      ),
                      validator: (v) {
                        if (v != null && v.trim().isNotEmpty) {
                          final val = double.tryParse(v.trim());
                          if (val == null || val < 0) return 'Invalid amount';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _currencyCode,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Currency'),
                      items: AppConstants.supportedCurrencies
                          .map(
                            (c) => DropdownMenuItem(
                              value: c.code,
                              child: Text('${c.symbol} ${c.code}',
                                  overflow: TextOverflow.ellipsis),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _currencyCode = v);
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
                      controller: _travellersController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Travellers',
                        prefixIcon: Icon(Icons.group_rounded),
                      ),
                      validator: (v) {
                        final n = int.tryParse(v?.trim() ?? '');
                        if (n == null || n < 1) return 'Min 1';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _status,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Status'),
                      items: AppConstants.tripStatuses
                          .map(
                            (s) => DropdownMenuItem(
                              value: s,
                              child: Text(s, overflow: TextOverflow.ellipsis),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _status = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _tripType,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Trip Type'),
                items: AppConstants.tripTypes
                    .map(
                      (t) => DropdownMenuItem(
                        value: t,
                        child: Text(t, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _tripType = v);
                },
              ),
              const SizedBox(height: 8),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _isGroupTrip,
                onChanged: (v) => setState(() => _isGroupTrip = v),
                title: const Text('Group Trip (Enable Expense Splitting)'),
              ),
              TextFormField(
                controller: _descriptionController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Notes / Description (Optional)',
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _isSaving ? null : _saveTrip,
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_rounded),
                label: Text(_isSaving
                    ? 'Saving...'
                    : (_isEditing ? 'Update Trip' : 'Save Trip')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
