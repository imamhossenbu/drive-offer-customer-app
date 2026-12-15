import 'package:flutter_test/flutter_test.dart';
import 'package:drive_offer_customer_app/core/recharge.dart';

void main() {
  const rules = [
    RechargeRule(minAmount: 1000, per100: 3),
    RechargeRule(minAmount: 20, per100: 2),
    RechargeRule(minAmount: 500, per100: 2.5),
  ];

  // Same cases as the backend's recharge.test.ts.
  test('discount is exact to the poisha and uses the highest matching rule', () {
    expect(rechargeDiscountPoisha(100, rules), 200);
    expect(rechargeDiscountPoisha(55, rules), 110);
    expect(rechargeDiscountPoisha(333, rules), 666);
    expect(rechargeDiscountPoisha(499, rules), 998);
    expect(rechargeDiscountPoisha(500, rules), 1250);
    expect(rechargeDiscountPoisha(999, rules), 2497);
    expect(rechargeDiscountPoisha(1000, rules), 3000);
  });

  test('no matching rule means no discount', () {
    expect(rechargeDiscountPoisha(100, const []), 0);
    expect(rechargeDiscountPoisha(19, rules), 0);
  });

  test('no floating point drift', () {
    expect(rechargeDiscountPoisha(100, const [RechargeRule(minAmount: 20, per100: 2.35)]), 235);
    expect(rechargeDiscountPoisha(100, const [RechargeRule(minAmount: 20, per100: 4.35)]), 435);
  });

  test('parses server rules and skips malformed ones', () {
    final parsed = parseRechargeRules([
      {'minAmount': 20, 'per100': 2},
      {'minAmount': 'x'},
      null,
    ]);
    expect(parsed.length, 1);
    expect(parsed.first.per100, 2.0);
  });

  test('limits', () {
    expect(rechargeMinBdt, 20);
    expect(rechargeMaxBdt, 50000);
  });
}
