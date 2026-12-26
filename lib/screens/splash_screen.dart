import 'package:flutter/material.dart';
import '../core/theme/klenz_theme.dart';
import '../state/klenz_app_state.dart';
import 'main_shell.dart';
import 'onboarding_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  Future<void> _init() async {
    final state = KlenzScope.of(context);
    await state.bootstrap();
    await Future.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => state.isAuthenticated ? const MainShell() : const OnboardingScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KlenzColors.blue,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: KlenzColors.lime,
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(Icons.verified_user_rounded, color: KlenzColors.ink, size: 38),
            ),
            const SizedBox(height: 18),
            Text('KLENZ', style: KlenzTheme.heading(36, color: Colors.white)),
            const SizedBox(height: 6),
            Text(
              'AI Health Insurance Claim Auditing',
              style: KlenzTheme.body(13.5, color: Colors.white.withValues(alpha: 0.8)),
            ),
          ],
        ),
      ),
    );
  }
}
