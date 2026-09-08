import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hypertension_reminder/app/adhera_brand.dart';

void main() {
  test('public app name is AdheRaly', () {
    expect(AdheraBrand.name, 'AdheRaly');
  });

  testWidgets('AdheRaly wordmark uses the bundled logo asset',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: AdheraWordmark()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(AdheraBrand.name), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
