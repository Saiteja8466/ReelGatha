import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/constants/app_constants.dart';
import 'package:reelgatha/core/constants/app_strings.dart';
import 'package:reelgatha/core/widgets/reelgatha_logo.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/features/auth/login_screen.dart';
import 'package:reelgatha/features/shell/main_shell_screen.dart';

/// 3-step onboarding flow introducing vertical dramas, fair monetization, and language choice.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.appState});

  final ReelGathaAppState appState;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  static const List<_OnboardingSlideData> _slides = <_OnboardingSlideData>[
    _OnboardingSlideData(
      icon: Icons.amp_stories_rounded,
      badge: 'VERTICAL CINEMA',
      title: 'Binge Short Indian Dramas Anywhere',
      description:
          '30–40 gripping 2-minute episodes crafted for vertical mobile viewing across Romance, Mafia, Thriller, Mystery, and Family.',
    ),
    _OnboardingSlideData(
      icon: Icons.lock_open_rounded,
      badge: 'FAIR & TRANSPARENT',
      title: 'First 6 Episodes Free on Every Series',
      description:
          'Keep watching by unlocking episodes with rewarded ads (up to 10/day), or unlock an entire series permanently for ₹2 intro price.',
    ),
    _OnboardingSlideData(
      icon: Icons.translate_rounded,
      badge: 'MADE FOR INDIA',
      title: 'Choose Your Preferred Language',
      description:
          'Start with English UI today with built-in Telugu and Hindi catalog support. Switch anytime in Profile or Settings.',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _finishToShell() {
    widget.appState.completeOnboarding();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => MainShellScreen(appState: widget.appState),
      ),
    );
  }

  void _finishToLogin() {
    widget.appState.completeOnboarding();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => LoginScreen(appState: widget.appState),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final isLast = _currentPage == _slides.length - 1;

        return Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 14, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const ReelGathaWordmark(markSize: 28),
                      TextButton(
                        onPressed: _finishToShell,
                        child: const Text(
                          'Skip',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: _slides.length,
                    onPageChanged: (index) =>
                        setState(() => _currentPage = index),
                    itemBuilder: (context, index) {
                      final slide = _slides[index];
                      return SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 16,
                        ),
                        child: Column(
                          children: [
                            const SizedBox(height: 16),
                            Container(
                              width: 112,
                              height: 112,
                              decoration: BoxDecoration(
                                color: AppColors.goldSurface,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.goldBorder,
                                  width: 1.5,
                                ),
                              ),
                              child: Icon(
                                slide.icon,
                                size: 52,
                                color: AppColors.goldBright,
                              ),
                            ),
                            const SizedBox(height: 24),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.charcoalCard,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: AppColors.goldBorder),
                              ),
                              child: Text(
                                slide.badge,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.0,
                                  color: AppColors.goldBright,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              slide.title,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              slide.description,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                            if (index == 2) ...[
                              const SizedBox(height: 24),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                alignment: WrapAlignment.center,
                                children: [
                                  for (final code
                                      in AppConstants.supportedLanguages)
                                    ChoiceChip(
                                      label: Text(
                                        AppStrings.languageLabels[code] ?? code,
                                      ),
                                      selected:
                                          widget.appState.languageCode == code,
                                      onSelected: (_) =>
                                          widget.appState.setLanguage(code),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ),

                // Dots + CTAs
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List<Widget>.generate(_slides.length, (i) {
                          final active = i == _currentPage;
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: active ? 24 : 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: active
                                  ? AppColors.goldBright
                                  : AppColors.borderSubtle,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 18),
                      if (isLast) ...[
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _finishToShell,
                            child: const Text('Start Watching Free'),
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: _finishToLogin,
                            child: const Text('Sign In / Create Account'),
                          ),
                        ),
                      ] else
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: () {
                              _pageController.nextPage(
                                duration: const Duration(milliseconds: 300),
                                curve: Curves.easeOutCubic,
                              );
                            },
                            child: const Text('Next'),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _OnboardingSlideData {
  const _OnboardingSlideData({
    required this.icon,
    required this.badge,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String badge;
  final String title;
  final String description;
}
