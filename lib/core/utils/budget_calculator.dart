// Pure budget threshold evaluation helpers (80% warning & 100% overrun).

enum BudgetAlertLevel { normal, warning80, overrun100 }

class BudgetProgressItem {
  const BudgetProgressItem({
    required this.label,
    required this.planned,
    required this.spent,
    this.alertAt80 = true,
    this.alertAt100 = true,
  });

  final String label;
  final double planned;
  final double spent;
  final bool alertAt80;
  final bool alertAt100;

  double get remaining => planned - spent;

  double get ratio => planned > 0 ? spent / planned : 0.0;

  double get clampedProgress => ratio.clamp(0.0, 1.0);

  BudgetAlertLevel get alertLevel {
    if (planned <= 0) return BudgetAlertLevel.normal;
    if (alertAt100 && ratio >= 1.0) return BudgetAlertLevel.overrun100;
    if (alertAt80 && ratio >= 0.8) return BudgetAlertLevel.warning80;
    return BudgetAlertLevel.normal;
  }
}
