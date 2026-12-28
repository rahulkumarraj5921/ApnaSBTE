import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/constants/app_constants.dart';
import 'core/providers/app_preferences_provider.dart';
import 'core/services/firebase_service.dart';
import 'core/theme/app_theme.dart';
import 'features/home/main_shell.dart';
import 'features/onboarding/onboarding_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await FirebaseService.initialize();
  final sharedPreferences = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sharedPreferences),
      ],
      child: const ApnaSbteApp(),
    ),
  );
}

/// Root widget wiring Material 3 themes, persisted preferences, and launch flow.
class ApnaSbteApp extends ConsumerWidget {
  const ApnaSbteApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider);

    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: prefs.themeMode,
      home: Builder(
        builder: (context) {
          final reduceMotion = MediaQuery.disableAnimationsOf(context);
          return AnimatedSwitcher(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 280),
            child: prefs.onboardingCompleted
                ? const MainShell(key: ValueKey<String>('main_shell'))
                : const OnboardingScreen(key: ValueKey<String>('onboarding')),
          );
        },
      ),
    );
  }
}
