/// Mobile recharge rules (display only; the server computes the real debit).
const int rechargeMinBdt = 20;
const int rechargeMaxBdt = 50000;

/// From [minAmount] taka upwards, the wallet pays [per100] taka less per 100.
class RechargeRule {
  final int minAmount;
  final double per100;
  const RechargeRule({required this.minAmount, required this.per100});
}

List<RechargeRule> parseRechargeRules(List raw) => [
      for (final r in raw)
        if (r is Map && r['minAmount'] is num && r['per100'] is num)
          RechargeRule(minAmount: (r['minAmount'] as num).toInt(), per100: (r['per100'] as num).toDouble()),
    ];

/// Wallet discount in poisha: the rule with the highest minAmount not above
/// [amountBdt] applies to the whole amount. Must match the backend's
/// rechargeDiscountPoisha.
int rechargeDiscountPoisha(int amountBdt, List<RechargeRule> rules) {
  RechargeRule? best;
  for (final r in rules) {
    if (r.minAmount <= amountBdt && (best == null || r.minAmount > best.minAmount)) best = r;
  }
  if (best == null) return 0;
  return amountBdt * (best.per100 * 100).round() ~/ 100;
}
