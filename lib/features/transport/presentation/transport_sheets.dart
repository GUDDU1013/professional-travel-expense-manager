import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/transport_calculator.dart';

Future<void> showAddPublicTransportSheet(
  BuildContext context, {
  required String tripId,
  required String tripCurrency,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _PublicTransportSheet(
      tripId: tripId,
      tripCurrency: tripCurrency,
    ),
  );
}

Future<void> showAddPrivateVehicleExpenseSheet(
  BuildContext context, {
  required String tripId,
  required String tripCurrency,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _PrivateVehicleExpenseSheet(
      tripId: tripId,
      tripCurrency: tripCurrency,
    ),
  );
}

Future<void> showAddFuelEntrySheet(
  BuildContext context, {
  required String tripId,
  required String tripCurrency,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _FuelEntrySheet(
      tripId: tripId,
      tripCurrency: tripCurrency,
    ),
  );
}

Future<void> showAddTollEntrySheet(
  BuildContext context, {
  required String tripId,
  required String tripCurrency,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _TollEntrySheet(
      tripId: tripId,
      tripCurrency: tripCurrency,
    ),
  );
}

class _PublicTransportSheet extends ConsumerStatefulWidget {
  const _PublicTransportSheet({
    required this.tripId,
    required this.tripCurrency,
  });

  final String tripId;
  final String tripCurrency;

  @override
  ConsumerState<_PublicTransportSheet> createState() =>
      _PublicTransportSheetState();
}

class _PublicTransportSheetState extends ConsumerState<_PublicTransportSheet> {
  final _formKey = GlobalKey<FormState>();
  final _fromCtrl = TextEditingController();
  final _toCtrl = TextEditingController();
  final _ticketsCtrl = TextEditingController(text: '1');
  final _passengersCtrl = TextEditingController(text: '1');
  final _perPersonCtrl = TextEditingController();
  final _bookingChargesCtrl = TextEditingController(text: '0');
  final _totalCtrl = TextEditingController();
  final _bookingIdCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  String _category = AppConstants.publicTransportCategories.first;
  String _paymentMethod = AppConstants.paymentMethods.first;
  DateTime _travelDate = DateTime.now();
  bool _manualTotal = false;
  bool _saving = false;

  @override
  void dispose() {
    _fromCtrl.dispose();
    _toCtrl.dispose();
    _ticketsCtrl.dispose();
    _passengersCtrl.dispose();
    _perPersonCtrl.dispose();
    _bookingChargesCtrl.dispose();
    _totalCtrl.dispose();
    _bookingIdCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _recalculateTotal() {
    if (_manualTotal) return;
    final perPerson = double.tryParse(_perPersonCtrl.text.trim()) ?? 0.0;
    final pax = int.tryParse(_passengersCtrl.text.trim()) ?? 1;
    final booking = double.tryParse(_bookingChargesCtrl.text.trim()) ?? 0.0;
    final total = TransportCalculator.calculatePublicFare(
      perPersonFare: perPerson,
      passengerCount: pax,
      bookingCharges: booking,
    );
    _totalCtrl.text = total > 0 ? total.toStringAsFixed(2) : '';
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() => _saving = true);
    try {
      final total = double.tryParse(_totalCtrl.text.trim()) ?? 0.0;
      await ref.read(appDatabaseProvider).addTransportLeg(
            tripId: widget.tripId,
            mode: 'public',
            category: _category,
            fromLocation: _fromCtrl.text,
            toLocation: _toCtrl.text,
            travelDate: _travelDate,
            ticketCount: int.tryParse(_ticketsCtrl.text.trim()) ?? 1,
            passengerCount: int.tryParse(_passengersCtrl.text.trim()) ?? 1,
            perPersonFare: double.tryParse(_perPersonCtrl.text.trim()) ?? 0.0,
            bookingCharges:
                double.tryParse(_bookingChargesCtrl.text.trim()) ?? 0.0,
            totalFare: total,
            paymentMethod: _paymentMethod,
            bookingId: _bookingIdCtrl.text.trim().isEmpty
                ? null
                : _bookingIdCtrl.text.trim(),
            notes: _notesCtrl.text,
          );
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final symbol = AppFormatters.currencySymbol(widget.tripCurrency);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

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
                'Add Public / Local Transport',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _category,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Transport Type *',
                  prefixIcon: Icon(Icons.train_rounded),
                ),
                items: AppConstants.publicTransportCategories
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _category = v);
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _fromCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'From *',
                        hintText: 'Howrah',
                      ),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _toCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'To *',
                        hintText: 'New Jalpaiguri',
                      ),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _ticketsCtrl,
                      keyboardType: TextInputType.number,
                      decoration:
                          const InputDecoration(labelText: 'Ticket Count'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _passengersCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(_recalculateTotal),
                      decoration:
                          const InputDecoration(labelText: 'Passengers'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _perPersonCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) {
                        _manualTotal = false;
                        setState(_recalculateTotal);
                      },
                      decoration: InputDecoration(
                        labelText: 'Per Person ($symbol)',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _bookingChargesCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) {
                        _manualTotal = false;
                        setState(_recalculateTotal);
                      },
                      decoration: InputDecoration(
                        labelText: 'Booking Fee ($symbol)',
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
                      controller: _totalCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => _manualTotal = true,
                      decoration: InputDecoration(
                        labelText: 'Total Fare ($symbol) *',
                      ),
                      validator: (v) {
                        final val = double.tryParse(v?.trim() ?? '');
                        if (val == null || val < 0) return 'Invalid fare';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: () async {
                        final p = await showDatePicker(
                          context: context,
                          initialDate: _travelDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2035),
                        );
                        if (p != null) setState(() => _travelDate = p);
                      },
                      borderRadius: BorderRadius.circular(14),
                      child: InputDecorator(
                        decoration:
                            const InputDecoration(labelText: 'Travel Date'),
                        child: Text(AppFormatters.formatShortDate(_travelDate)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _paymentMethod,
                      isExpanded: true,
                      decoration:
                          const InputDecoration(labelText: 'Payment Method'),
                      items: AppConstants.paymentMethods
                          .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _paymentMethod = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _bookingIdCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Booking ID / PNR',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notesCtrl,
                decoration:
                    const InputDecoration(labelText: 'Notes (Optional)'),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.check_rounded),
                label: Text(_saving ? 'Saving...' : 'Save Transport Leg'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PrivateVehicleExpenseSheet extends ConsumerStatefulWidget {
  const _PrivateVehicleExpenseSheet({
    required this.tripId,
    required this.tripCurrency,
  });

  final String tripId;
  final String tripCurrency;

  @override
  ConsumerState<_PrivateVehicleExpenseSheet> createState() =>
      _PrivateVehicleExpenseSheetState();
}

class _PrivateVehicleExpenseSheetState
    extends ConsumerState<_PrivateVehicleExpenseSheet> {
  final _formKey = GlobalKey<FormState>();
  final _fromCtrl = TextEditingController();
  final _toCtrl = TextEditingController();
  final _startOdoCtrl = TextEditingController();
  final _endOdoCtrl = TextEditingController();
  final _amountCtrl = TextEditingController(text: '0');
  final _notesCtrl = TextEditingController();

  String? _vehicleId;
  String _expenseType = AppConstants.privateVehicleExpenseTypes.first;
  String _paymentMethod = AppConstants.paymentMethods.first;
  DateTime _travelDate = DateTime.now();
  bool _saving = false;

  @override
  void dispose() {
    _fromCtrl.dispose();
    _toCtrl.dispose();
    _startOdoCtrl.dispose();
    _endOdoCtrl.dispose();
    _amountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() => _saving = true);
    try {
      final startOdo = double.tryParse(_startOdoCtrl.text.trim());
      final endOdo = double.tryParse(_endOdoCtrl.text.trim());
      final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;

      await ref.read(appDatabaseProvider).addTransportLeg(
            tripId: widget.tripId,
            mode: 'private',
            category: _expenseType,
            vehicleId: _vehicleId,
            fromLocation: _fromCtrl.text.trim().isEmpty
                ? _expenseType
                : _fromCtrl.text,
            toLocation:
                _toCtrl.text.trim().isEmpty ? 'Trip' : _toCtrl.text,
            travelDate: _travelDate,
            startOdometer: startOdo,
            endOdometer: endOdo,
            totalFare: amount,
            paymentMethod: _paymentMethod,
            notes: _notesCtrl.text,
          );
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vehiclesAsync = ref.watch(vehiclesProvider);
    final vehicles = vehiclesAsync.valueOrNull ?? const <Vehicle>[];
    if (_vehicleId == null && vehicles.isNotEmpty) {
      _vehicleId = vehicles.first.id;
    }

    final startOdo = double.tryParse(_startOdoCtrl.text.trim()) ?? 0.0;
    final endOdo = double.tryParse(_endOdoCtrl.text.trim()) ?? 0.0;
    final distance = TransportCalculator.odometerDistance(startOdo, endOdo);
    final symbol = AppFormatters.currencySymbol(widget.tripCurrency);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, bottomInset + 24),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Private Vehicle / Expense',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      context.push('/vehicles');
                    },
                    child: const Text('My Vehicles'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (vehicles.isNotEmpty) ...[
                DropdownButtonFormField<String>(
                  initialValue: _vehicleId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Select Vehicle',
                    prefixIcon: Icon(Icons.directions_car_rounded),
                  ),
                  items: vehicles
                      .map(
                        (v) => DropdownMenuItem(
                          value: v.id,
                          child: Text(
                            '${v.name} (${v.mileage.toStringAsFixed(1)} km/L)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _vehicleId = v),
                ),
                const SizedBox(height: 12),
              ],
              DropdownButtonFormField<String>(
                initialValue: _expenseType,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Entry Type *'),
                items: AppConstants.privateVehicleExpenseTypes
                    .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _expenseType = v);
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _fromCtrl,
                      decoration: const InputDecoration(
                        labelText: 'From / Place',
                        hintText: 'Kolkata',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _toCtrl,
                      decoration: const InputDecoration(
                        labelText: 'To / Vendor',
                        hintText: 'Siliguri',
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
                      controller: _startOdoCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Start Odometer',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _endOdoCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'End Odometer',
                      ),
                    ),
                  ),
                ],
              ),
              if (distance > 0) ...[
                const SizedBox(height: 6),
                Text(
                  'Calculated Distance: ${distance.toStringAsFixed(1)} km',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _amountCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Amount ($symbol)',
                        helperText: '0 for drive log only',
                      ),
                      validator: (v) {
                        final val = double.tryParse(v?.trim() ?? '');
                        if (val == null || val < 0) return 'Invalid amount';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _paymentMethod,
                      isExpanded: true,
                      decoration:
                          const InputDecoration(labelText: 'Payment Method'),
                      items: AppConstants.paymentMethods
                          .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _paymentMethod = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: () async {
                  final p = await showDatePicker(
                    context: context,
                    initialDate: _travelDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2035),
                  );
                  if (p != null) setState(() => _travelDate = p);
                },
                borderRadius: BorderRadius.circular(14),
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Date'),
                  child: Text(AppFormatters.formatDate(_travelDate)),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notesCtrl,
                decoration:
                    const InputDecoration(labelText: 'Notes (Optional)'),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.check_rounded),
                label: Text(_saving ? 'Saving...' : 'Save Private Vehicle Entry'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FuelEntrySheet extends ConsumerStatefulWidget {
  const _FuelEntrySheet({
    required this.tripId,
    required this.tripCurrency,
  });

  final String tripId;
  final String tripCurrency;

  @override
  ConsumerState<_FuelEntrySheet> createState() => _FuelEntrySheetState();
}

class _FuelEntrySheetState extends ConsumerState<_FuelEntrySheet> {
  final _formKey = GlobalKey<FormState>();
  final _stationCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _totalCtrl = TextEditingController();
  final _odoCtrl = TextEditingController();

  String? _vehicleId;
  String _paymentMethod = AppConstants.paymentMethods.first;
  DateTime _occurredAt = DateTime.now();
  bool _manualTotal = false;
  bool _saving = false;

  @override
  void dispose() {
    _stationCtrl.dispose();
    _locationCtrl.dispose();
    _qtyCtrl.dispose();
    _priceCtrl.dispose();
    _totalCtrl.dispose();
    _odoCtrl.dispose();
    super.dispose();
  }

  void _recalc() {
    if (_manualTotal) return;
    final q = double.tryParse(_qtyCtrl.text.trim()) ?? 0.0;
    final p = double.tryParse(_priceCtrl.text.trim()) ?? 0.0;
    final t = q * p;
    _totalCtrl.text = t > 0 ? t.toStringAsFixed(2) : '';
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() => _saving = true);
    try {
      await ref.read(appDatabaseProvider).addFuelEntry(
            tripId: widget.tripId,
            vehicleId: _vehicleId,
            occurredAt: _occurredAt,
            quantityLitres: double.parse(_qtyCtrl.text.trim()),
            pricePerLitre: double.parse(_priceCtrl.text.trim()),
            totalAmountOverride: double.tryParse(_totalCtrl.text.trim()),
            location: _locationCtrl.text,
            fuelStation: _stationCtrl.text,
            odometerReading: double.tryParse(_odoCtrl.text.trim()),
            paymentMethod: _paymentMethod,
          );
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vehicles = ref.watch(vehiclesProvider).valueOrNull ?? const <Vehicle>[];
    if (_vehicleId == null && vehicles.isNotEmpty) {
      _vehicleId = vehicles.first.id;
    }
    final symbol = AppFormatters.currencySymbol(widget.tripCurrency);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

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
                'Add Fuel Refill',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 14),
              if (vehicles.isNotEmpty) ...[
                DropdownButtonFormField<String>(
                  initialValue: _vehicleId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Vehicle'),
                  items: vehicles
                      .map((v) => DropdownMenuItem(
                            value: v.id,
                            child: Text(v.name),
                          ))
                      .toList(),
                  onChanged: (v) => setState(() => _vehicleId = v),
                ),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _stationCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Fuel Station',
                        hintText: 'IndianOil / HP / Shell',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _locationCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Location',
                        hintText: 'Durgapur',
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
                      controller: _qtyCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) {
                        _manualTotal = false;
                        setState(_recalc);
                      },
                      decoration: const InputDecoration(
                        labelText: 'Quantity (L) *',
                      ),
                      validator: (v) {
                        final val = double.tryParse(v?.trim() ?? '');
                        if (val == null || val <= 0) return 'Required';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _priceCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) {
                        _manualTotal = false;
                        setState(_recalc);
                      },
                      decoration: InputDecoration(
                        labelText: 'Price / L ($symbol) *',
                      ),
                      validator: (v) {
                        final val = double.tryParse(v?.trim() ?? '');
                        if (val == null || val <= 0) return 'Required';
                        return null;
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
                      controller: _totalCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => _manualTotal = true,
                      decoration: InputDecoration(
                        labelText: 'Total Amount ($symbol) *',
                      ),
                      validator: (v) {
                        final val = double.tryParse(v?.trim() ?? '');
                        if (val == null || val <= 0) return 'Invalid';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _odoCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Odometer (km)',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _paymentMethod,
                      isExpanded: true,
                      decoration:
                          const InputDecoration(labelText: 'Payment Method'),
                      items: AppConstants.paymentMethods
                          .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _paymentMethod = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: () async {
                        final p = await showDatePicker(
                          context: context,
                          initialDate: _occurredAt,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2035),
                        );
                        if (p != null) setState(() => _occurredAt = p);
                      },
                      borderRadius: BorderRadius.circular(14),
                      child: InputDecorator(
                        decoration: const InputDecoration(labelText: 'Date'),
                        child: Text(AppFormatters.formatShortDate(_occurredAt)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.local_gas_station_rounded),
                label: Text(_saving ? 'Saving...' : 'Save Fuel Entry'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TollEntrySheet extends ConsumerStatefulWidget {
  const _TollEntrySheet({
    required this.tripId,
    required this.tripCurrency,
  });

  final String tripId;
  final String tripCurrency;

  @override
  ConsumerState<_TollEntrySheet> createState() => _TollEntrySheetState();
}

class _TollEntrySheetState extends ConsumerState<_TollEntrySheet> {
  final _formKey = GlobalKey<FormState>();
  final _plazaCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();

  String _paymentMode = AppConstants.tollPaymentModes.first;
  String _passType = AppConstants.tollPassTypes.first;
  bool _isEligible = false;
  String? _annualPassId;
  DateTime _occurredAt = DateTime.now();
  bool _saving = false;

  @override
  void dispose() {
    _plazaCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() => _saving = true);
    try {
      await ref.read(appDatabaseProvider).addTollEntry(
            tripId: widget.tripId,
            annualPassId: _passType == 'Annual Pass' ? _annualPassId : null,
            plazaName: _plazaCtrl.text,
            amount: double.parse(_amountCtrl.text.trim()),
            occurredAt: _occurredAt,
            paymentMode: _paymentMode,
            tollPassType: _passType,
            isEligibleForAnnualPass:
                _passType == 'Annual Pass' ? _isEligible : false,
          );
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final passes = ref.watch(annualTollPassesProvider).valueOrNull ??
        const <AnnualPassWithAllocations>[];
    if (_annualPassId == null && passes.isNotEmpty) {
      _annualPassId = passes.first.pass.id;
    }
    final symbol = AppFormatters.currencySymbol(widget.tripCurrency);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, bottomInset + 24),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Add Toll Plaza Entry',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      context.push('/annual-passes');
                    },
                    child: const Text('Annual Passes'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _plazaCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Toll Plaza Name *',
                  hintText: 'e.g., Dankuni / Palsit Toll Plaza',
                  prefixIcon: Icon(Icons.toll_rounded),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _amountCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Verified Toll Amount ($symbol) *',
                        helperText: 'Enter exact paid/verified amount',
                      ),
                      validator: (v) {
                        final val = double.tryParse(v?.trim() ?? '');
                        if (val == null || val < 0) return 'Invalid amount';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _paymentMode,
                      isExpanded: true,
                      decoration:
                          const InputDecoration(labelText: 'Payment Mode'),
                      items: AppConstants.tollPaymentModes
                          .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _paymentMode = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _passType,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Toll Pass Type'),
                items: AppConstants.tollPassTypes
                    .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _passType = v);
                },
              ),
              if (_passType == 'Annual Pass') ...[
                const SizedBox(height: 10),
                if (passes.isNotEmpty)
                  DropdownButtonFormField<String>(
                    initialValue: _annualPassId,
                    isExpanded: true,
                    decoration:
                        const InputDecoration(labelText: 'Select Annual Pass'),
                    items: passes
                        .map((p) => DropdownMenuItem(
                              value: p.pass.id,
                              child: Text(p.pass.passName),
                            ))
                        .toList(),
                    onChanged: (v) => setState(() => _annualPassId = v),
                  ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: _isEligible,
                  onChanged: (v) => setState(() => _isEligible = v),
                  title: const Text('Eligible under Annual Pass'),
                  subtitle: const Text(
                    'Explicitly mark pass-eligible vs non-eligible tolls',
                  ),
                ),
              ],
              const SizedBox(height: 12),
              InkWell(
                onTap: () async {
                  final p = await showDatePicker(
                    context: context,
                    initialDate: _occurredAt,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2035),
                  );
                  if (p != null) setState(() => _occurredAt = p);
                },
                borderRadius: BorderRadius.circular(14),
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Date'),
                  child: Text(AppFormatters.formatDate(_occurredAt)),
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.check_rounded),
                label: Text(_saving ? 'Saving...' : 'Save Toll Entry'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
