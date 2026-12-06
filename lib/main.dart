import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'services/app_repository.dart';
import 'services/app_settings.dart';
import 'services/starter_pack.dart';
import 'services/storage_root.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final root = await resolvePicoPagesRoot();
  Hive.init(root.path);
  final repository = AppRepository(root: root);
  await repository.init();
  final settings = await AppSettings.open();
  // Someone who already has pages from before onboarding existed doesn't
  // need to be welcomed to their own shelf.
  if (!settings.onboardingSeen && repository.listApps().isNotEmpty) {
    await settings.markOnboardingSeen();
  }
  final starterPack = StarterPackService(repository: repository, settings: settings);
  final starterPackAvailable = (await starterPack.pending()).isNotEmpty;
  runApp(PicoPagesApp(
    repository: repository,
    settings: settings,
    starterPack: starterPack,
    starterPackAvailable: starterPackAvailable,
  ));
}

class PicoPagesApp extends StatelessWidget {
  final AppRepository repository;
  final AppSettings settings;
  final StarterPackService starterPack;
  final bool starterPackAvailable;

  const PicoPagesApp({
    super.key,
    required this.repository,
    required this.settings,
    required this.starterPack,
    required this.starterPackAvailable,
  });

  @override
  Widget build(BuildContext context) {
    Widget home() => HomeScreen(repository: repository, starterPack: starterPack);
    return MaterialApp(
      title: 'PicoPages',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6A5AE0)),
        useMaterial3: true,
      ),
      home: settings.onboardingSeen
          ? home()
          : Builder(
              builder: (context) => OnboardingScreen(
                starterPackAvailable: starterPackAvailable,
                onDone: (install) async {
                  await settings.markOnboardingSeen();
                  if (install) {
                    try {
                      await starterPack.install();
                    } catch (_) {
                      // The shelf still opens; the pack stays offered in
                      // the + menu.
                    }
                  }
                  if (!context.mounted) return;
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (_) => home()),
                  );
                },
              ),
            ),
    );
  }
}
