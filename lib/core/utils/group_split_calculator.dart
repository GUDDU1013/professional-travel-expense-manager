// Pure, unit-testable group expense splitting & minimum-transfer settlement solver.

class SplitAllocationInput {
  const SplitAllocationInput({
    required this.memberId,
    this.customAmount = 0.0,
    this.percentage = 0.0,
  });

  final String memberId;
  final double customAmount;
  final double percentage;
}

class ComputedMemberSplit {
  const ComputedMemberSplit({
    required this.memberId,
    required this.shareAmount,
    required this.sharePercentage,
  });

  final String memberId;
  final double shareAmount;
  final double sharePercentage;
}

class MemberLedgerSummary {
  const MemberLedgerSummary({
    required this.memberId,
    required this.name,
    required this.initialContribution,
    required this.paidExpenses,
    required this.totalShare,
    required this.settlementsPaid,
    required this.settlementsReceived,
  });

  final String memberId;
  final String name;
  final double initialContribution;
  final double paidExpenses;
  final double totalShare;
  final double settlementsPaid;
  final double settlementsReceived;

  double get totalPaid => initialContribution + paidExpenses;

  /// Positive = member should receive money; Negative = member owes money.
  double get netBalance =>
      (totalPaid - totalShare) + settlementsPaid - settlementsReceived;
}

class SuggestedSettlementTransfer {
  const SuggestedSettlementTransfer({
    required this.fromMemberId,
    required this.fromName,
    required this.toMemberId,
    required this.toName,
    required this.amount,
  });

  final String fromMemberId;
  final String fromName;
  final String toMemberId;
  final String toName;
  final double amount;
}

abstract final class GroupSplitCalculator {
  static double _round2(double v) => (v * 100).roundToDouble() / 100.0;

  /// Computes exact member splits for Equally, Individually, Custom Amount, or Percentage Based.
  static List<ComputedMemberSplit> computeSplits({
    required double totalAmount,
    required String splitType,
    required List<String> participantIds,
    String? individualMemberId,
    List<SplitAllocationInput> customInputs = const [],
  }) {
    if (totalAmount <= 0 || participantIds.isEmpty) {
      return const [];
    }

    switch (splitType) {
      case 'Individually':
        final targetId = (individualMemberId != null &&
                participantIds.contains(individualMemberId))
            ? individualMemberId
            : participantIds.first;
        return [
          ComputedMemberSplit(
            memberId: targetId,
            shareAmount: _round2(totalAmount),
            sharePercentage: 100.0,
          ),
        ];

      case 'Custom Amount':
        final inputMap = {for (final c in customInputs) c.memberId: c.customAmount};
        return participantIds.map((id) {
          final amt = _round2((inputMap[id] ?? 0.0).clamp(0.0, totalAmount));
          final pct = totalAmount > 0 ? _round2((amt / totalAmount) * 100) : 0.0;
          return ComputedMemberSplit(
            memberId: id,
            shareAmount: amt,
            sharePercentage: pct,
          );
        }).toList();

      case 'Percentage Based':
        final pctMap = {for (final c in customInputs) c.memberId: c.percentage};
        final results = <ComputedMemberSplit>[];
        double assigned = 0.0;
        for (var i = 0; i < participantIds.length; i++) {
          final id = participantIds[i];
          final pct = (pctMap[id] ?? 0.0).clamp(0.0, 100.0);
          final share = i == participantIds.length - 1
              ? _round2((totalAmount - assigned).clamp(0.0, totalAmount))
              : _round2(totalAmount * (pct / 100.0));
          assigned += share;
          results.add(
            ComputedMemberSplit(
              memberId: id,
              shareAmount: share,
              sharePercentage: _round2(pct),
            ),
          );
        }
        return results;

      case 'Equally':
      default:
        final count = participantIds.length;
        final baseShare = _round2(totalAmount / count);
        final basePct = _round2(100.0 / count);
        final results = <ComputedMemberSplit>[];
        double running = 0.0;
        for (var i = 0; i < count; i++) {
          final share = i == 0
              ? _round2(totalAmount - (baseShare * (count - 1)))
              : baseShare;
          running += share;
          results.add(
            ComputedMemberSplit(
              memberId: participantIds[i],
              shareAmount: share,
              sharePercentage: basePct,
            ),
          );
        }
        // Defensive guard if floating subtraction differs by 0.01
        if ((running - totalAmount).abs() > 0.02 && results.isNotEmpty) {
          final diff = _round2(totalAmount - running);
          results[0] = ComputedMemberSplit(
            memberId: results[0].memberId,
            shareAmount: _round2(results[0].shareAmount + diff),
            sharePercentage: results[0].sharePercentage,
          );
        }
        return results;
    }
  }

  /// Solves minimum-transfer settlements across group members using greedy matching.
  static List<SuggestedSettlementTransfer> solveSettlements(
    List<MemberLedgerSummary> summaries,
  ) {
    final debtors = <_BalanceNode>[];
    final creditors = <_BalanceNode>[];

    for (final s in summaries) {
      final bal = _round2(s.netBalance);
      if (bal < -0.01) {
        debtors.add(_BalanceNode(s.memberId, s.name, -bal));
      } else if (bal > 0.01) {
        creditors.add(_BalanceNode(s.memberId, s.name, bal));
      }
    }

    debtors.sort((a, b) => b.amount.compareTo(a.amount));
    creditors.sort((a, b) => b.amount.compareTo(a.amount));

    final transfers = <SuggestedSettlementTransfer>[];
    var i = 0;
    var j = 0;

    while (i < debtors.length && j < creditors.length) {
      final debtor = debtors[i];
      final creditor = creditors[j];
      final settleAmount = _round2(
        debtor.amount < creditor.amount ? debtor.amount : creditor.amount,
      );

      if (settleAmount > 0.01) {
        transfers.add(
          SuggestedSettlementTransfer(
            fromMemberId: debtor.id,
            fromName: debtor.name,
            toMemberId: creditor.id,
            toName: creditor.name,
            amount: settleAmount,
          ),
        );
      }

      debtor.amount = _round2(debtor.amount - settleAmount);
      creditor.amount = _round2(creditor.amount - settleAmount);

      if (debtor.amount <= 0.01) i++;
      if (creditor.amount <= 0.01) j++;
    }

    return transfers;
  }
}

class _BalanceNode {
  _BalanceNode(this.id, this.name, this.amount);

  final String id;
  final String name;
  double amount;
}
