import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_colors.dart';
import 'package:reelgatha/core/constants/app_constants.dart';
import 'package:reelgatha/core/constants/app_strings.dart';
import 'package:reelgatha/core/widgets/reelgatha_logo.dart';
import 'package:reelgatha/core/widgets/responsive_center.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/features/auth/login_screen.dart';
import 'package:reelgatha/features/auth/register_screen.dart';
import 'package:reelgatha/features/shell/main_shell_screen.dart';

/// 4-step onboarding flow: Welcome, Fair Access, Language Selection, and Genre Interests.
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
      badge: 'WELCOME TO REELGATHA',
      title: 'Binge Short Indian Dramas Anywhere',
      description:
          '30–40 gripping vertical episodes crafted for mobile screens across Romance, Mafia, Thriller, Mystery, and Family.',
    ),
    _OnboardingSlideData(
      icon: Icons.lock_open_rounded,
      badge: 'FAIR & TRANSPARENT',
      title: 'First 6 Episodes Free on Every Series',
      description:
          'Unlock extra episodes with optional rewarded ads (up to 10/day IST) or unlock a full series permanently for ₹2.',
    ),
    _OnboardingSlideData(
      icon: Icons.translate_rounded,
      badge: 'MADE FOR INDIA',
      title: 'Choose Your Preferred Language',
      description:
          'Start in English with Telugu and Hindi series catalog support built right in. Switch anytime in Settings.',
    ),
    _OnboardingSlideData(
      icon: Icons.auto_awesome_rounded,
      badge: 'PERSONALIZE YOUR FEED',
      title: 'Pick Your Favourite Genres',
      description:
          'Select at least one drama style below so ReelGatha tailors your Recommended shelf.',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _enterAsGuest() {
    widget.appState.enterGuestMode();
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

  void _finishToRegister() {
    widget.appState.completeOnboarding();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => RegisterScreen(appState: widget.appState),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final isLast = _currentPage == _slides.length - 1;
        final genres = widget.appState.repository.getGenres();

        return Scaffold(
          body: SafeArea(
            child: ResponsiveCenter(
              maxWidth: 560,
              child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 14, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Flexible(child: ReelGathaWordmark(markSize: 28)),
                      TextButton(
                        onPressed: _enterAsGuest,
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
                          vertical: 12,
                        ),
                        child: Column(
                          children: [
                            const SizedBox(height: 12),
                            Container(
                              width: 108,
                              height: 108,
                              decoration: BoxDecoration(
                                gradient: RadialGradient(
                                  colors: [
                                    AppColors.goldBright.withValues(alpha: 0.28),
                                    AppColors.goldSurface,
                                  ],
                                ),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.goldBright.withValues(alpha: 0.55),
                                  width: 1.6,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.goldBright.withValues(alpha: 0.16),
                                    blurRadius: 28,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                              child: Icon(
                                slide.icon,
                                size: 46,
                                color: AppColors.goldBright,
                              ),
                            ),
                            const SizedBox(height: 20),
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
                            const SizedBox(height: 14),
                            Text(
                              slide.title,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              slide.description,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                            if (index == 2) ...[
                              const SizedBox(height: 22),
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
                            if (index == 3) ...[
                              const SizedBox(height: 20),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                alignment: WrapAlignment.center,
                                children: [
                                  for (final genre in genres)
                                    FilterChip(
                                      avatar: Icon(
                                        genre.icon,
                                        size: 16,
                                        color: widget.appState.isFavouriteGenre(
                                                genre.id,
                                              )
                                            ? AppColors.goldBright
                                            : genre.accentColor,
                                      ),
                                      label: Text(
                                        genre.localizedName(
                                          widget.appState.languageCode,
                                        ),
                                      ),
                                      selected: widget.appState.isFavouriteGenre(
                                        genre.id,
                                      ),
                                      showCheckmark: false,
                                      onSelected: (_) => widget.appState
                                          .toggleFavouriteGenre(genre.id),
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
                      const SizedBox(height: 16),
                      if (isLast) ...[
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _enterAsGuest,
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text('Watch as Guest'),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: _finishToLogin,
                                child: const Text('Login'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: _finishToRegister,
                                child: const Text('Create Account'),
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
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
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _enterAsGuest,
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(
                                color: AppColors.goldBorder,
                              ),
                            ),
                            icon: const Icon(
                              Icons.play_circle_outline_rounded,
                              color: AppColors.goldBright,
                              size: 18,
                            ),
                            label: const Text(
                              'Watch as Guest',
                              style: TextStyle(color: AppColors.goldBright),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              ),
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
