import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/app.dart';
import 'package:reelgatha/core/storage/key_value_storage.dart';
import 'package:reelgatha/data/repositories/catalog_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await SharedPreferencesStorage.create();
  final appState = ReelGathaAppState(
    storage: storage,
    initialOnboardingComplete: false,
  );
  await appState.hydrate();

  runApp(ReelGathaApp(appState: appState));
}
