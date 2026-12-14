import 'package:flutter_test/flutter_test.dart';
import 'package:drive_offer_customer_app/core/recharge.dart';

void main() {
  test('rechargeBonus is 20 per 1000, rounded down to whole taka', () {
    expect(rechargeBonus(1000), 20);
    expect(rechargeBonus(500), 10);
    expect(rechargeBonus(750), 15);
    expect(rechargeBonus(333), 6);
    expect(rechargeBonus(49), 0);
    expect(rechargeBonus(50000), 1000);
  });

  test('limits', () {
    expect(rechargeMinBdt, 20);
    expect(rechargeMaxBdt, 50000);
  });
}
