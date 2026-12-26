import 'package:flutter/material.dart';
import 'core/theme/klenz_theme.dart';
import 'screens/splash_screen.dart';
import 'state/klenz_app_state.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const KlenzApp());
}

class KlenzApp extends StatefulWidget {
  const KlenzApp({super.key});

  @override
  State<KlenzApp> createState() => _KlenzAppState();
}

class _KlenzAppState extends State<KlenzApp> {
  final KlenzAppState _state = KlenzAppState();

  @override
  Widget build(BuildContext context) {
    return KlenzScope(
      notifier: _state,
      child: MaterialApp(
        title: 'KLENZ',
        debugShowCheckedModeBanner: false,
        theme: KlenzTheme.lightTheme,
        home: const SplashScreen(),
      ),
    );
  }
}
