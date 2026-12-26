import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/api_client.dart';
import 'core/config.dart';
import 'services/terop_api.dart';
import 'state/auth_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();
  final client = ApiClient(baseUrl: AppConfig.defaultBaseUrl);
  final api = TeropApi(client);
  final auth = AuthProvider(client: client, api: api, prefs: prefs);

  runApp(
    MultiProvider(
      providers: [
        Provider<TeropApi>.value(value: api),
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
      ],
      child: const TeropApp(),
    ),
  );

  // Pulihkan sesi tersimpan setelah UI tampil (layar pemuatan muncul dulu).
  auth.init();
}
