import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/group_split_calculator.dart';
import '../../trips/presentation/quick_create_trip_sheet.dart';

Future<void> showQuickAddExpenseSheet(
  BuildContext context, {
  String? preselectedTripId,
  ExpenseWithMeta? existingExpense,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => QuickAddExpenseSheet(
      preselectedTripId: preselectedTripId,
      existingExpense: existingExpense,
    ),
  );
}

class QuickAddExpenseSheet extends ConsumerStatefulWidget {
  const QuickAddExpenseSheet({
    super.key,
    this.preselectedTripId,
    this.existingExpense,
  });

  final String? preselectedTripId;
  final ExpenseWithMeta? existingExpense;

  @override
  ConsumerState<QuickAddExpenseSheet> createState() =>
      _QuickAddExpenseSheetState();
}

class _QuickAddExpenseSheetState extends ConsumerState<QuickAddExpenseSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();
  final _rateController = TextEditingController(text: '1.0');
  final _locationController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _notesController = TextEditingController();

  String? _selectedTripId;
  String? _selectedCategoryId;
  String _selectedGroup = DefaultCategories.parentGroups.first;
  String _paymentMethod = AppConstants.paymentMethods.first;
  String? _originalCurrency;
  String? _paidByMemberId;
  String _splitType = 'Equally';
  String? _individualMemberId;
  final Map<String, TextEditingController> _splitValueControllers = {};
  DateTime _expenseDate = DateTime.now();
  bool _isSaving = false;

  bool get _isEditing => widget.existingExpense != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingExpense;
    if (existing != null) {
      final e = existing.expense;
      _selectedTripId = e.tripId;
      _selectedCategoryId = e.categoryId;
      _selectedGroup = existing.category.parentGroup;
      _paymentMethod = AppConstants.paymentMethods.contains(e.paymentMethod)
          ? e.paymentMethod
          : AppConstants.paymentMethods.first;
      _originalCurrency = e.originalCurrency;
      _paidByMemberId = e.paidByMemberId;
      _splitType = AppConstants.splitTypes.contains(e.splitType)
          ? e.splitType
          : 'Equally';
      _expenseDate = e.occurredAt;
      _titleController.text = e.title;
      _amountController.text = e.originalAmount.toString();
      _rateController.text = e.exchangeRate.toString();
      _locationController.text = e.location;
      _descriptionController.text = e.description;
      _notesController.text = e.notes;
    } else {
      _selectedTripId = widget.preselectedTripId;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _rateController.dispose();
    _locationController.dispose();
    _descriptionController.dispose();
    _notesController.dispose();
    for (final c in _splitValueControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _syncExchangeRate(
    String fromCurrency,
    String tripCurrency,
    Map<String, double> ratesToInr,
  ) {
    if (fromCurrency == tripCurrency) {
      _rateController.text = '1.0';
      return;
    }
    final computed = AppDatabase.convertCurrency(
      amount: 1.0,
      fromCurrency: fromCurrency,
      toCurrency: tripCurrency,
      ratesToInr: ratesToInr,
    );
    _rateController.text = computed.toStringAsFixed(4);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _expenseDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    setState(() {
      _expenseDate = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _expenseDate.hour,
        _expenseDate.minute,
      );
    });
  }

  Future<void> _saveExpense({
    required String tripCurrency,
    required List<TripMember> members,
    bool allowDuplicate = false,
  }) async {
    if (!_formKey.currentState!.validate() || _isSaving) return;
    if (_selectedTripId == null || _selectedCategoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a trip and category')),
      );
      return;
    }

    final originalAmount = double.parse(_amountController.text.trim());
    final expCurrency = _originalCurrency ?? tripCurrency;
    final exchangeRate = expCurrency == tripCurrency
        ? 1.0
        : (double.tryParse(_rateController.text.trim()) ?? 1.0);
    final convertedTotal = originalAmount * exchangeRate;

    List<ComputedMemberSplit>? explicitSplits;
    if (members.length > 1) {
      final participantIds = members.map((m) => m.id).toList();
      final customInputs = members.map((m) {
        final raw =
            double.tryParse(_splitValueControllers[m.id]?.text.trim() ?? '') ??
                0.0;
        return SplitAllocationInput(
          memberId: m.id,
          customAmount: _splitType == 'Custom Amount' ? raw : 0.0,
          percentage: _splitType == 'Percentage Based' ? raw : 0.0,
        );
      }).toList();

      if (_splitType == 'Custom Amount') {
        final sumAmt =
            customInputs.fold<double>(0.0, (s, c) => s + c.customAmount);
        if ((sumAmt - convertedTotal).abs() > 0.1) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Custom split total (${sumAmt.toStringAsFixed(2)}) must equal expense (${convertedTotal.toStringAsFixed(2)})',
              ),
            ),
          );
          return;
        }
      } else if (_splitType == 'Percentage Based') {
        final sumPct =
            customInputs.fold<double>(0.0, (s, c) => s + c.percentage);
        if ((sumPct - 100.0).abs() > 0.2) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Percentages (${sumPct.toStringAsFixed(1)}%) must total 100%',
              ),
            ),
          );
          return;
        }
      }

      explicitSplits = GroupSplitCalculator.computeSplits(
        totalAmount: convertedTotal,
        splitType: _splitType,
        participantIds: participantIds,
        individualMemberId: _individualMemberId ?? _paidByMemberId,
        customInputs: customInputs,
      );
    }

    setState(() => _isSaving = true);
    try {
      final db = ref.read(appDatabaseProvider);

      if (_isEditing) {
        await db.updateExpense(
          expenseId: widget.existingExpense!.expense.id,
          tripId: _selectedTripId!,
          categoryId: _selectedCategoryId!,
          title: _titleController.text,
          amount: originalAmount,
          dateTime: _expenseDate,
          paymentMethod: _paymentMethod,
          location: _locationController.text,
          description: _descriptionController.text,
          notes: _notesController.text,
          originalCurrency: expCurrency,
          exchangeRate: exchangeRate,
          paidByMemberId: _paidByMemberId,
          splitType: _splitType,
          explicitSplits: explicitSplits,
        );
      } else {
        await db.addExpense(
          tripId: _selectedTripId!,
          categoryId: _selectedCategoryId!,
          title: _titleController.text,
          amount: originalAmount,
          dateTime: _expenseDate,
          paymentMethod: _paymentMethod,
          location: _locationController.text,
          description: _descriptionController.text,
          notes: _notesController.text,
          originalCurrency: expCurrency,
          exchangeRate: exchangeRate,
          paidByMemberId: _paidByMemberId,
          splitType: _splitType,
          explicitSplits: explicitSplits,
          allowDuplicate: allowDuplicate,
        );
      }

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${_isEditing ? "Updated" : "Added"} "${_titleController.text.trim()}" (${AppFormatters.formatCurrency(convertedTotal, currencyCode: tripCurrency)})',
            ),
          ),
        );
      }
    } on DuplicateExpenseException catch (dup) {
      if (mounted) {
        setState(() => _isSaving = false);
        final proceed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Possible Duplicate Expense'),
            content: Text(
              'A matching expense "${dup.existingExpense.title}" (${AppFormatters.formatCurrency(dup.existingExpense.originalAmount, currencyCode: dup.existingExpense.originalCurrency)}) was just logged. Save anyway?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Save Anyway'),
              ),
            ],
          ),
        );
        if (proceed == true) {
          await _saveExpense(
            tripCurrency: tripCurrency,
            members: members,
            allowDuplicate: true,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save expense: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tripsAsync = ref.watch(allTripsProvider);
    final categoriesAsync = ref.watch(allCategoriesProvider);
    final ratesAsync = ref.watch(currencyRatesProvider);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    final ratesToInr = <String, double>{
      for (final c in AppConstants.supportedCurrencies)
        c.code: c.defaultRateToInr,
    };
    if (ratesAsync.valueOrNull != null) {
      for (final r in ratesAsync.valueOrNull!) {
        ratesToInr[r.currencyCode] = r.rateToInr;
      }
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, bottomInset + 24),
      child: tripsAsync.when(
        loading: () => const SizedBox(
          height: 200,
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (e, _) => Center(child: Text('Error loading trips: $e')),
        data: (trips) {
          if (trips.isEmpty) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.luggage_rounded, size: 48),
                const SizedBox(height: 12),
                Text(
                  'Create a Trip First',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 6),
                Text(
                  'Expenses are linked to a trip so TripLedger can track budgets, transport, and analytics accurately.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: () async {
                    final nav = Navigator.of(context);
                    nav.pop();
                    await showQuickCreateTripSheet(context);
                  },
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Create New Trip'),
                ),
              ],
            );
          }

          _selectedTripId ??= trips.first.trip.id;
          final selectedTrip = trips.firstWhere(
            (t) => t.trip.id == _selectedTripId,
            orElse: () => trips.first,
          );
          final tripCurrency = selectedTrip.trip.currencyCode;
          _originalCurrency ??= tripCurrency;
          final expCurrency = _originalCurrency!;
          final showConversion = expCurrency != tripCurrency;

          final parsedAmount =
              double.tryParse(_amountController.text.trim()) ?? 0.0;
          final parsedRate = showConversion
              ? (double.tryParse(_rateController.text.trim()) ?? 1.0)
              : 1.0;
          final members = ref
                  .watch(tripMembersProvider(selectedTrip.trip.id))
                  .valueOrNull ??
              const <TripMember>[];
          if (members.isNotEmpty &&
              (_paidByMemberId == null ||
                  !members.any((m) => m.id == _paidByMemberId))) {
            _paidByMemberId = members.first.id;
          }
          if (members.isNotEmpty &&
              (_individualMemberId == null ||
                  !members.any((m) => m.id == _individualMemberId))) {
            _individualMemberId = members.first.id;
          }
          for (final m in members) {
            _splitValueControllers.putIfAbsent(
                m.id, () => TextEditingController());
          }

          return categoriesAsync.when(
            loading: () => const SizedBox(
              height: 200,
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => Center(child: Text('Error loading categories: $e')),
            data: (categories) {
              final groupCategories = categories
                  .where((c) => c.parentGroup == _selectedGroup)
                  .toList();
              if (groupCategories.isNotEmpty &&
                  !groupCategories.any((c) => c.id == _selectedCategoryId)) {
                _selectedCategoryId = groupCategories.first.id;
              }

              return SingleChildScrollView(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _isEditing ? 'Edit Travel Expense' : 'Add Travel Expense',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        initialValue: _selectedTripId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Trip *',
                          prefixIcon: Icon(Icons.luggage_rounded),
                        ),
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
                        onChanged: _isEditing
                            ? null
                            : (v) {
                                if (v == null) return;
                                final newTrip = trips.firstWhere(
                                  (t) => t.trip.id == v,
                                  orElse: () => trips.first,
                                );
                                setState(() {
                                  _selectedTripId = v;
                                  _originalCurrency = newTrip.trip.currencyCode;
                                  _rateController.text = '1.0';
                                });
                              },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _titleController,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Expense Title *',
                          hintText:
                              'e.g., Highway Toll / Hotel Check-in / Lunch',
                          prefixIcon: Icon(Icons.receipt_long_rounded),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Enter expense title'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextFormField(
                              controller: _amountController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                labelText:
                                    'Amount (${AppFormatters.currencySymbol(expCurrency)}) *',
                                prefixIcon:
                                    const Icon(Icons.payments_outlined),
                              ),
                              validator: (v) {
                                final val = double.tryParse(v?.trim() ?? '');
                                if (val == null || val <= 0) {
                                  return 'Enter valid amount';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: expCurrency,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Currency',
                              ),
                              items: AppConstants.supportedCurrencies
                                  .map(
                                    (c) => DropdownMenuItem(
                                      value: c.code,
                                      child: Text('${c.symbol} ${c.code}',
                                          overflow: TextOverflow.ellipsis),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (code) {
                                if (code == null) return;
                                setState(() {
                                  _originalCurrency = code;
                                  _syncExchangeRate(
                                    code,
                                    tripCurrency,
                                    ratesToInr,
                                  );
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                      if (showConversion) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _rateController,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  labelText:
                                      'Rate (1 $expCurrency → $tripCurrency)',
                                  prefixIcon: const Icon(
                                      Icons.currency_exchange_rounded),
                                ),
                                validator: (v) {
                                  final val = double.tryParse(v?.trim() ?? '');
                                  if (val == null || val <= 0) {
                                    return 'Invalid rate';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 14),
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .primaryContainer
                                    .withValues(alpha: 0.45),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                '= ${AppFormatters.formatCurrency(parsedAmount * parsedRate, currencyCode: tripCurrency, decimalDigits: 2)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: _pickDate,
                        borderRadius: BorderRadius.circular(14),
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Date',
                            prefixIcon: Icon(Icons.calendar_today_rounded),
                          ),
                          child: Text(AppFormatters.formatDate(_expenseDate)),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Category Group',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          TextButton.icon(
                            onPressed: () {
                              Navigator.of(context).pop();
                              context.push('/categories');
                            },
                            icon: const Icon(Icons.tune_rounded, size: 16),
                            label: const Text('Manage'),
                          ),
                        ],
                      ),
                      SizedBox(
                        height: 38,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: DefaultCategories.parentGroups.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (context, index) {
                            final group = DefaultCategories.parentGroups[index];
                            final selected = group == _selectedGroup;
                            return ChoiceChip(
                              label: Text(group),
                              selected: selected,
                              onSelected: (_) {
                                setState(() {
                                  _selectedGroup = group;
                                  _selectedCategoryId = null;
                                });
                              },
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _selectedCategoryId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Sub-Category *',
                          prefixIcon: Icon(Icons.category_rounded),
                        ),
                        items: groupCategories
                            .map(
                              (c) => DropdownMenuItem(
                                value: c.id,
                                child: Row(
                                  children: [
                                    Icon(
                                      DefaultCategories.resolveIcon(c.iconKey),
                                      size: 18,
                                      color: Color(c.colorHex),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        c.name,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) =>
                            setState(() => _selectedCategoryId = v),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _paymentMethod,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Payment Method',
                                prefixIcon: Icon(Icons.payments_rounded),
                              ),
                              items: AppConstants.paymentMethods
                                  .map((m) => DropdownMenuItem(
                                      value: m, child: Text(m)))
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() => _paymentMethod = v);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: _locationController,
                              decoration: const InputDecoration(
                                labelText: 'Location',
                                hintText: 'Optional',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (members.length > 1) ...[
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                initialValue: _paidByMemberId,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Paid By',
                                  prefixIcon: Icon(Icons.person_rounded),
                                ),
                                items: members
                                    .map((m) => DropdownMenuItem(
                                          value: m.id,
                                          child: Text(m.name),
                                        ))
                                    .toList(),
                                onChanged: (v) =>
                                    setState(() => _paidByMemberId = v),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                initialValue: _splitType,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Split Mode',
                                  prefixIcon: Icon(Icons.call_split_rounded),
                                ),
                                items: AppConstants.splitTypes
                                    .map((s) => DropdownMenuItem(
                                          value: s,
                                          child: Text(s,
                                              overflow: TextOverflow.ellipsis),
                                        ))
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() => _splitType = v);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        if (_splitType == 'Individually') ...[
                          const SizedBox(height: 10),
                          DropdownButtonFormField<String>(
                            initialValue: _individualMemberId,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Expense For (Individual)',
                            ),
                            items: members
                                .map((m) => DropdownMenuItem(
                                      value: m.id,
                                      child: Text(m.name),
                                    ))
                                .toList(),
                            onChanged: (v) =>
                                setState(() => _individualMemberId = v),
                          ),
                        ] else if (_splitType == 'Custom Amount' ||
                            _splitType == 'Percentage Based') ...[
                          const SizedBox(height: 10),
                          ...members.map((m) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: TextFormField(
                                controller: _splitValueControllers[m.id],
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                decoration: InputDecoration(
                                  labelText: _splitType == 'Custom Amount'
                                      ? '${m.name} (${AppFormatters.currencySymbol(tripCurrency)})'
                                      : '${m.name} (%)',
                                ),
                              ),
                            );
                          }),
                        ],
                        const SizedBox(height: 12),
                      ],
                      TextFormField(
                        controller: _descriptionController,
                        decoration: const InputDecoration(
                          labelText: 'Description (Optional)',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _notesController,
                        decoration: const InputDecoration(
                          labelText: 'Notes (Optional)',
                        ),
                      ),
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        onPressed: _isSaving
                            ? null
                            : () => _saveExpense(
                                  tripCurrency: tripCurrency,
                                  members: members,
                                ),
                        icon: _isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.check_rounded),
                        label: Text(_isSaving
                            ? 'Saving...'
                            : (_isEditing ? 'Update Expense' : 'Save Expense')),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
