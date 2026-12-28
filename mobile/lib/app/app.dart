import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/theme/app_theme.dart';
import 'package:reelgatha/core/constants/app_constants.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';
import 'package:reelgatha/features/splash/splash_screen.dart';

/// Root Material 3 application widget for ReelGatha.
class ReelGathaApp extends StatefulWidget {
  const ReelGathaApp({
    super.key,
    this.appState,
    this.splashDelay = const Duration(milliseconds: 1700),
  });

  final ReelGathaAppState? appState;
  final Duration splashDelay;

  @override
  State<ReelGathaApp> createState() => _ReelGathaAppState();
}

class _ReelGathaAppState extends State<ReelGathaApp> {
  late final ReelGathaAppState _appState;
  late final bool _ownsAppState;

  @override
  void initState() {
    super.initState();
    _ownsAppState = widget.appState == null;
    _appState = widget.appState ?? ReelGathaAppState();
  }

  @override
  void dispose() {
    if (_ownsAppState) {
      _appState.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _appState,
      builder: (context, _) {
        return MaterialApp(
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.buildDarkTheme(
            amoledBlack: _appState.playbackSettings.amoledHighContrast,
          ),
          home: SplashScreen(
            appState: _appState,
            autoNavigateDelay: widget.splashDelay,
          ),
        );
      },
    );
  }
}
