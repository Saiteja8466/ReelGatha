import 'package:material_ui/material_ui.dart';
import 'package:reelgatha/app/app.dart';
import 'package:reelgatha/core/config/app_config.dart';
import 'package:reelgatha/core/network/backend_api_client.dart';
import 'package:reelgatha/core/network/live_app_state.dart';
import 'package:reelgatha/core/storage/key_value_storage.dart';
import 'package:reelgatha/data/repositories/backend_catalog_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await SharedPreferencesStorage.create();
  final apiClient = BackendApiClient(baseUrl: AppConfig.apiBaseUrl);
  final backendCatalog = BackendCatalogRepository(apiClient: apiClient);
  final backendVideoStream = BackendVideoStreamRepository(apiClient: apiClient);

  final appState = LiveReelGathaAppState(
    apiClient: apiClient,
    backendCatalog: backendCatalog,
    backendVideoStream: backendVideoStream,
    persistentStorage: storage,
    initialOnboardingComplete: false,
  );
  await appState.hydrate();

  runApp(ReelGathaApp(appState: appState));
}
