import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'config.dart';
import 'l10n/l10n.dart';
import 'services/audio_service.dart';
import 'services/storage.dart';
import 'ui/screens/splash_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: AppColors.bgBottom,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  await Storage.init();
  L10n.instance.load();
  runApp(const MergeBlockApp());
}

class MergeBlockApp extends StatefulWidget {
  const MergeBlockApp({super.key, this.home});

  /// Overridable for tests; defaults to the splash screen.
  final Widget? home;

  @override
  State<MergeBlockApp> createState() => _MergeBlockAppState();
}

class _MergeBlockAppState extends State<MergeBlockApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    L10n.instance.addListener(_relabelEverything);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    L10n.instance.removeListener(_relabelEverything);
    super.dispose();
  }

  /// Screens read strings via `tr()`, so after a language switch every
  /// mounted element (including routes below the current one) is rebuilt.
  void _relabelEverything() {
    void rebuild(Element el) {
      el.markNeedsBuild();
      el.visitChildren(rebuild);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) (context as Element).visitChildren(rebuild);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      AudioService.instance.pauseMusic();
    } else if (state == AppLifecycleState.resumed) {
      AudioService.instance.resumeMusic();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: L10n.instance,
      builder: (_, _) => MaterialApp(
        title: AppConfig.appName,
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        locale: L10n.instance.locale,
        supportedLocales: L10n.instance.supportedLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: widget.home ?? const SplashScreen(),
      ),
    );
  }
}
