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

  test('RECHARGE order shows amount sent to the number, price is wallet debit', () {
    final o = OrderModel.fromJson({
      '_id': '3',
      'orderStatus': 'ACTIVATION_PENDING',
      'offerType': 'RECHARGE',
      'price': 100000,
      'rechargeAmount': 102000,
    });
    expect(o.offerTitle, 'মোবাইল রিচার্জ ৳1020');
    expect(o.price, 1000);
  });

  test('discounted RECHARGE keeps poisha in the price', () {
    final o = OrderModel.fromJson({
      '_id': '4',
      'orderStatus': 'ACTIVATION_PENDING',
      'offerType': 'RECHARGE',
      'price': 32634,
      'rechargeAmount': 33300,
      'discountAmount': 666,
    });
    expect(o.offerTitle, 'মোবাইল রিচার্জ ৳333');
    expect(o.price, 326.34);
  });
}
