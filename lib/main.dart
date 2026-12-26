import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/glass/theme_controller.dart';
import 'core/state/schedule_controller.dart';
import 'core/update/ota_controller.dart';
import 'l10n/app_ui_localizations.dart';
import 'shell/home_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final prefs = await SharedPreferences.getInstance();
  runApp(OpenWakeUpApp(prefs: prefs));
}

class OpenWakeUpApp extends StatefulWidget {
  const OpenWakeUpApp({super.key, this.prefs});

  final SharedPreferences? prefs;

  @override
  State<OpenWakeUpApp> createState() => _OpenWakeUpAppState();
}

class _OpenWakeUpAppState extends State<OpenWakeUpApp> {
  late final ThemeController _themeController = ThemeController(
    prefs: widget.prefs,
  );
  late final ScheduleController _scheduleController = ScheduleController(
    prefs: widget.prefs,
  );
  late final OtaController _otaController = OtaController(
    prefs: widget.prefs,
  );

  @override
  void initState() {
    super.initState();
    _themeController.attachFrameMetrics();
    _otaController.initialize();
  }

  @override
  void dispose() {
    _otaController.dispose();
    _scheduleController.dispose();
    _themeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _themeController,
      builder: (context, _) {
        final lightTheme = _themeController.buildTheme(Brightness.light);
        final darkTheme = _themeController.buildTheme(Brightness.dark);
        return PrismApp(
          debugShowCheckedModeBanner: false,
          title: 'OpenWakeUp',
          themeMode: _themeController.themeMode,
          theme: lightTheme,
          darkTheme: darkTheme,
          liquidGlass: _themeController.effectiveLiquidGlass,
          locale: const Locale('zh', 'CN'),
          supportedLocales: const [Locale('zh', 'CN'), Locale('en', 'US')],
          localizationsDelegates: const [
            AppUiLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          bannerTopInset: 68,
          builder: (context, child) {
            final size = MediaQuery.sizeOf(context);
            return ViewScope(
              size: size,
              isMobile: size.width < 600,
              child: child!,
            );
          },
          home: HomeShell(
            scheduleController: _scheduleController,
            themeController: _themeController,
            otaController: _otaController,
          ),
        );
      },
    );
  }
}
