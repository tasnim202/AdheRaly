import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hypertension_reminder/app/app_theme.dart';
import 'package:hypertension_reminder/presentation/today/dose_celebration.dart';

void main() {
  testWidgets('dose celebration shows confetti and closes automatically',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightAppTheme(),
        home: const _CelebrationLauncher(reduceMotion: false),
      ),
    );

    await tester.tap(find.byKey(const ValueKey<String>('show-celebration')));
    await tester.pump(const Duration(milliseconds: 200));

    expect(
      find.byKey(const ValueKey<String>('dose-celebration')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('dose-confetti')), findsOneWidget);
    expect(find.text('Well done!'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 2200));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('dose-celebration')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion shows a static success message',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightAppTheme(),
        home: const _CelebrationLauncher(reduceMotion: true),
      ),
    );

    await tester.tap(find.byKey(const ValueKey<String>('show-celebration')));
    await tester.pump();

    expect(
      find.byKey(const ValueKey<String>('dose-celebration')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('dose-confetti')), findsNothing);

    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('dose-celebration')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });
}

class _CelebrationLauncher extends StatelessWidget {
  const _CelebrationLauncher({required this.reduceMotion});

  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
      child: Builder(
        builder: (BuildContext context) {
          return Scaffold(
            body: Center(
              child: FilledButton(
                key: const ValueKey<String>('show-celebration'),
                onPressed: () {
                  showDoseCelebration(
                    context: context,
                    message: 'Well done!',
                    subtitle: 'A positive step for your health today',
                  );
                },
                child: const Text('Show'),
              ),
            ),
          );
        },
      ),
    );
  }
}
