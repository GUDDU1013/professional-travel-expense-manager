import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/group_split_calculator.dart';
import '../../../core/widgets/premium_widgets.dart';

class TripTravellersTab extends ConsumerWidget {
  const TripTravellersTab({super.key, required this.tripItem});

  final TripWithSpent tripItem;

  Future<void> _showMemberDialog(
    BuildContext context,
    WidgetRef ref, {
    TripMember? existing,
  }) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final contactCtrl =
        TextEditingController(text: existing?.phoneOrEmail ?? '');
    final contribCtrl = TextEditingController(
      text: existing != null && existing.initialContribution > 0
          ? existing.initialContribution.toStringAsFixed(0)
          : '',
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Add Traveller' : 'Edit Traveller'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Traveller Name *',
                  hintText: 'e.g., Rahul / Priya',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: contactCtrl,
                decoration: const InputDecoration(
                  labelText: 'Phone / Email (Optional)',
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: contribCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Pool Contribution (Optional)',
                  hintText: '0',
                ),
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
            child: Text(existing == null ? 'Add' : 'Save'),
          ),
        ],
      ),
    );

    if (saved == true) {
      final db = ref.read(appDatabaseProvider);
      final contrib = double.tryParse(contribCtrl.text.trim()) ?? 0.0;
      if (existing == null) {
        await db.addTripMember(
          tripId: tripItem.trip.id,
          name: nameCtrl.text,
          phoneOrEmail:
              contactCtrl.text.trim().isEmpty ? null : contactCtrl.text,
          initialContribution: contrib,
        );
      } else {
        await db.updateTripMember(
          memberId: existing.id,
          name: nameCtrl.text,
          phoneOrEmail:
              contactCtrl.text.trim().isEmpty ? null : contactCtrl.text,
          initialContribution: contrib,
        );
      }
    }
  }

  Future<void> _recordSettlementDialog(
    BuildContext context,
    WidgetRef ref,
    SuggestedSettlementTransfer transfer,
    String currencyCode,
  ) async {
    var paymentMethod = AppConstants.paymentMethods.first;
    final amountCtrl =
        TextEditingController(text: transfer.amount.toStringAsFixed(2));
    final notesCtrl = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Record Settlement'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${transfer.fromName} pays ${transfer.toName}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amountCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText:
                      'Amount (${AppFormatters.currencySymbol(currencyCode)})',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: paymentMethod,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Payment Method'),
                items: AppConstants.paymentMethods
                    .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setDialogState(() => paymentMethod = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(labelText: 'Notes (Optional)'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Mark Settled'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      final amt = double.tryParse(amountCtrl.text.trim()) ?? transfer.amount;
      if (amt > 0) {
        await ref.read(appDatabaseProvider).recordSettlement(
              tripId: tripItem.trip.id,
              fromMemberId: transfer.fromMemberId,
              toMemberId: transfer.toMemberId,
              amount: amt,
              paymentMethod: paymentMethod,
              notes: notesCtrl.text,
            );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groupAsync = ref.watch(tripGroupSummaryProvider(tripItem.trip.id));

    return groupAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error loading travellers: $e')),
      data: (summary) {
        final currency = summary.currencyCode;
        final memberById = {for (final m in summary.members) m.id: m};

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
          children: [
            PremiumCard(
              gradient: AppColors.heroGradient,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Group Expense Ledger',
                        style: TextStyle(color: Colors.white70, fontSize: 12.5),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        AppFormatters.formatCurrency(
                          summary.totalTripExpense,
                          currencyCode: currency,
                        ),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => _showMemberDialog(context, ref),
                    icon: const Icon(Icons.person_add_rounded, size: 18),
                    label: const Text('Add'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SectionHeader(
              title: 'Travellers (${summary.members.length})',
              subtitle: 'Paid amount, pool contribution & fair share',
            ),
            const SizedBox(height: 10),
            ...summary.memberLedgers.map((ledger) {
              final member = memberById[ledger.memberId];
              final net = ledger.netBalance;
              final statusColor = net > 0.5
                  ? AppColors.successEmerald
                  : (net < -0.5
                      ? AppColors.expenseCoral
                      : AppColors.accentTeal);
              final netLabel = net > 0.5
                  ? 'Gets back ${AppFormatters.formatCurrency(net, currencyCode: currency)}'
                  : (net < -0.5
                      ? 'Owes ${AppFormatters.formatCurrency(net.abs(), currencyCode: currency)}'
                      : 'Settled');

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: PremiumCard(
                  onTap: member == null
                      ? null
                      : () => _showMemberDialog(context, ref, existing: member),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor:
                            AppColors.royalBlue.withValues(alpha: 0.14),
                        child: Text(
                          ledger.name.isNotEmpty
                              ? ledger.name[0].toUpperCase()
                              : '?',
                          style: const TextStyle(
                            color: AppColors.royalBlue,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ledger.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Paid: ${AppFormatters.formatCurrency(ledger.totalPaid, currencyCode: currency)} • Share: ${AppFormatters.formatCurrency(ledger.totalShare, currencyCode: currency)}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            netLabel,
                            style: TextStyle(
                              color: statusColor,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          if (member != null && !member.isSelf)
                            InkWell(
                              onTap: () => ref
                                  .read(appDatabaseProvider)
                                  .deleteTripMember(member.id),
                              child: const Padding(
                                padding: EdgeInsets.only(top: 4),
                                child: Text(
                                  'Remove',
                                  style: TextStyle(
                                    color: AppColors.expenseCoral,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 14),
            SectionHeader(
              title: 'Settlement Dashboard',
              subtitle: 'Minimum transfers to balance everyone',
            ),
            const SizedBox(height: 10),
            if (summary.suggestedTransfers.isEmpty)
              const PremiumCard(
                child: Row(
                  children: [
                    Icon(Icons.verified_rounded,
                        color: AppColors.successEmerald),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'All balances are settled! Add more travellers or expenses to calculate splits.',
                      ),
                    ),
                  ],
                ),
              )
            else
              ...summary.suggestedTransfers.map((tr) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: PremiumCard(
                    child: Row(
                      children: [
                        const Icon(Icons.swap_horiz_rounded,
                            color: AppColors.secondaryPurple),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${tr.fromName} → ${tr.toName}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              Text(
                                AppFormatters.formatCurrency(
                                  tr.amount,
                                  currencyCode: currency,
                                ),
                                style: const TextStyle(
                                  color: AppColors.expenseCoral,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        FilledButton.tonal(
                          onPressed: () => _recordSettlementDialog(
                            context,
                            ref,
                            tr,
                            currency,
                          ),
                          child: const Text('Settle'),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            if (summary.settlementHistory.isNotEmpty) ...[
              const SizedBox(height: 14),
              const SectionHeader(title: 'Settlement History'),
              const SizedBox(height: 10),
              ...summary.settlementHistory.map((h) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: PremiumCard(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    child: Row(
                      children: [
                        const Icon(Icons.check_circle_rounded,
                            color: AppColors.successEmerald, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${h.fromName} paid ${h.toName}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600),
                              ),
                              Text(
                                '${h.settlement.paymentMethod} • ${AppFormatters.formatShortDate(h.settlement.settledAt)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Text(
                          AppFormatters.formatCurrency(
                            h.settlement.amount,
                            currencyCode: currency,
                          ),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        IconButton(
                          tooltip: 'Undo Settlement',
                          onPressed: () => ref
                              .read(appDatabaseProvider)
                              .deleteSettlement(h.settlement.id),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                            color: AppColors.expenseCoral,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ],
        );
      },
    );
  }
}
