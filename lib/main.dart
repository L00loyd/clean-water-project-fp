import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'app_theme.dart';
import 'login_screen.dart';
import 'map_screen.dart';
import 'onboarding_screen.dart';
import 'register_screen.dart';
import 'store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux ||
          defaultTargetPlatform == TargetPlatform.macOS)) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  // Restore the previous login session and saved points.
  await UserStore.initialize();

  runApp(const CleanWaterApp());
}

class CleanWaterApp extends StatelessWidget {
  const CleanWaterApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Shah Alam Clean Water Map',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      initialRoute: UserStore.current.value == null ? '/onboarding' : '/home',
      routes: {
        '/onboarding': (_) => const OnboardingScreen(),
        '/login': (_) => const LoginScreen(),
        '/register': (_) => const RegisterScreen(),
        '/home': (_) => UserStore.current.value == null
            ? const LoginScreen()
            : const MapScreen(),
      },
    );
  }
}
