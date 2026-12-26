import 'package:flutter/material.dart';
import '../core/theme/klenz_theme.dart';
import '../core/widgets/klenz_widgets.dart';
import '../widgets/klenz_illustrations.dart';
import 'auth_screens.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _currentPage = 0;

  static const _slides = [
    (
      title: 'Claim Auditing',
      subtitle: 'Verify your health insurance claim documents with AI before you submit.',
      illustration: KlenzIllustrationType.claimAuditing,
    ),
    (
      title: 'Policy Compliance',
      subtitle: 'Cross-check bills against real policy clauses using RAG.',
      illustration: KlenzIllustrationType.policyVerification,
    ),
    (
      title: 'Instant Reports',
      subtitle: 'Catch duplicates, math errors, and missing documents with PDF exports.',
      illustration: KlenzIllustrationType.instantReports,
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goToLogin() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  void _onNext() {
    if (_currentPage < _slides.length - 1) {
      _controller.nextPage(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    } else {
      _goToLogin();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KlenzColors.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: KlenzColors.blue,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(Icons.verified_user_rounded, color: KlenzColors.lime, size: 20),
                  ),
                  const SizedBox(width: 9),
                  Text('KLENZ', style: KlenzTheme.heading(24)),
                ],
              ),
              const Spacer(),
              Expanded(
                flex: 8,
                child: PageView.builder(
                  controller: _controller,
                  itemCount: _slides.length,
                  onPageChanged: (i) => setState(() => _currentPage = i),
                  itemBuilder: (context, index) {
                    final slide = _slides[index];
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: KlenzMedicalIllustration(type: slide.illustration, size: 250),
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(slide.title, textAlign: TextAlign.center, style: KlenzTheme.heading(28)),
                        const SizedBox(height: 10),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            slide.subtitle,
                            textAlign: TextAlign.center,
                            style: KlenzTheme.body(14.5),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_slides.length, (i) {
                  final active = _currentPage == i;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: active ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: active ? KlenzColors.blue : KlenzColors.soft,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 24),
              KlenzButton(
                label: 'Get Started',
                variant: KlenzButtonVariant.blue,
                trailingIcon: Icons.arrow_forward_rounded,
                height: 56,
                onPressed: _onNext,
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _goToLogin,
                child: Text(
                  'Already have an account? Sign in',
                  style: KlenzTheme.body(13.5, color: KlenzColors.muted, weight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
