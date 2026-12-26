import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klenz_app/core/theme/klenz_theme.dart';
import 'package:klenz_app/main.dart';
import 'package:klenz_app/screens/onboarding_screen.dart';
import 'package:klenz_app/state/klenz_app_state.dart';

void main() {
  testWidgets('KLENZ app renders splash brand mark', (WidgetTester tester) async {
    await tester.pumpWidget(const KlenzApp());
    expect(find.text('KLENZ'), findsOneWidget);
    expect(find.text('AI Health Insurance Claim Auditing'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Onboarding screen shows Claim Auditing & Get Started', (WidgetTester tester) async {
    final state = KlenzAppState();
    await tester.pumpWidget(
      KlenzScope(
        notifier: state,
        child: MaterialApp(
          theme: KlenzTheme.lightTheme,
          home: const OnboardingScreen(),
        ),
      ),
    );
    expect(find.text('KLENZ'), findsOneWidget);
    expect(find.text('Claim Auditing'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);
  });
}
