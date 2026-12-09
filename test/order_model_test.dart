import 'package:flutter_test/flutter_test.dart';
import 'package:drive_offer_customer_app/core/app_state.dart';

void main() {
  test('reads backend orderStatus COMPLETED', () {
    final o = OrderModel.fromJson({'_id': '1', 'orderStatus': 'COMPLETED', 'userPhone': '01712345678', 'price': 49800});
    expect(o.status, 'COMPLETED');
    expect(o.phone, '01712345678');
  });

  test('ACTIVATION_PENDING shows as PENDING', () {
    final o = OrderModel.fromJson({'_id': '2', 'orderStatus': 'ACTIVATION_PENDING', 'price': 29900});
    expect(o.status, 'PENDING');
  });
}
