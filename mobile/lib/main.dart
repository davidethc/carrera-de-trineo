import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'data/app_state.dart';
import 'data/local_db.dart';
import 'data/sync_service.dart';
import 'ui/home_screen.dart';
import 'ui/theme.dart';

/// Se cambia con --dart-define=API_URL=http://192.168.1.20:8090
const _apiUrl = String.fromEnvironment('API_URL');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  // El emulador de Android ve al equipo anfitrión en 10.0.2.2.
  final fallback = Platform.isAndroid ? 'http://10.0.2.2:8090' : 'http://127.0.0.1:8090';
  final db = await LocalDb.open();
  final sync = SyncService(db, http.Client(), Uri.parse(_apiUrl.isEmpty ? fallback : _apiUrl));
  runApp(TrineoApp(state: AppState(db, sync)));
}

class TrineoApp extends StatelessWidget {
  const TrineoApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Carrera de Trineo',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    home: HomeScreen(state: state),
  );
}
