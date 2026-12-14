/// Mobile recharge rules (display only; the server computes the real bonus).
const int rechargeMinBdt = 20;
const int rechargeMaxBdt = 50000;

/// Bonus of 20 ৳ per 1000 ৳, rounded down so it is always whole taka.
int rechargeBonus(int amountBdt) => amountBdt * 20 ~/ 1000;
