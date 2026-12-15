import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drive_offer_customer_app/core/app_state.dart';
import 'package:drive_offer_customer_app/features/auth/registration_screen.dart';

void main() {
  testWidgets('registration asks only for name, phone, email and PIN, then review', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ChangeNotifierProvider(
      create: (_) => AppState(),
      child: const MaterialApp(home: RegistrationScreen()),
    ));
    await tester.pump();

    expect(find.byType(TextFormField), findsNWidgets(5)); // name, phone, email, PIN, confirm PIN
    expect(find.textContaining('NID'), findsNothing);
    expect(find.textContaining('এনআইডি'), findsNothing);

    // Empty form does not advance.
    await tester.tap(find.byType(ElevatedButton));
    await tester.pumpAndSettle();
    expect(find.byType(CheckboxListTile), findsNothing);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Rahim Uddin');
    await tester.enterText(fields.at(1), '01712345678');
    await tester.enterText(fields.at(2), 'rahim@example.com');
    await tester.enterText(fields.at(3), '1234');
    await tester.enterText(fields.at(4), '1234');
    await tester.tap(find.byType(ElevatedButton));
    await tester.pumpAndSettle();

    expect(find.byType(CheckboxListTile), findsOneWidget);
    expect(find.text('Rahim Uddin'), findsOneWidget);
    expect(find.text('01712345678'), findsOneWidget);
  });
}
