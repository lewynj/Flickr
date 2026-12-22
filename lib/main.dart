import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'state/stores.dart';
import 'state/test_controller.dart';
import 'ui/history_screen.dart';
import 'ui/settings_screen.dart';
import 'ui/test_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final prefs = await SharedPreferences.getInstance();
  final settings = SettingsStore(prefs);
  final history = HistoryStore(prefs);
  runApp(FlickrApp(settings: settings, history: history));
}

class FlickrApp extends StatefulWidget {
  const FlickrApp({super.key, required this.settings, required this.history});

  final SettingsStore settings;
  final HistoryStore history;

  @override
  State<FlickrApp> createState() => _FlickrAppState();
}

class _FlickrAppState extends State<FlickrApp> {
  late final TestController _controller = TestController(
    settings: widget.settings,
    history: widget.history,
  );

  @override
  void initState() {
    super.initState();
    _controller.refreshClientMeta();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.settings,
      builder: (context, _) {
        final brightness = switch (widget.settings.appearance) {
          AppearanceMode.light => Brightness.light,
          AppearanceMode.dark => Brightness.dark,
          AppearanceMode.system => null,
        };
        return CupertinoApp(
          title: 'Flickr',
          debugShowCheckedModeBanner: false,
          theme: CupertinoThemeData(
            brightness: brightness,
            primaryColor: CupertinoColors.systemBlue,
          ),
          home: _Home(
            controller: _controller,
            settings: widget.settings,
            history: widget.history,
          ),
        );
      },
    );
  }
}

class _Home extends StatelessWidget {
  const _Home({
    required this.controller,
    required this.settings,
    required this.history,
  });

  final TestController controller;
  final SettingsStore settings;
  final HistoryStore history;

  @override
  Widget build(BuildContext context) {
    final dark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
          .copyWith(
            statusBarColor: const Color(0x00000000),
            systemNavigationBarColor: const Color(0x00000000),
          ),
      child: CupertinoTabScaffold(
        tabBar: CupertinoTabBar(
          items: const [
            BottomNavigationBarItem(
              icon: Icon(CupertinoIcons.speedometer),
              label: 'Test',
            ),
            BottomNavigationBarItem(
              icon: Icon(CupertinoIcons.clock),
              label: 'History',
            ),
            BottomNavigationBarItem(
              icon: Icon(CupertinoIcons.gear),
              label: 'Settings',
            ),
          ],
        ),
        tabBuilder: (context, index) => CupertinoTabView(
          builder: (context) => switch (index) {
            0 => TestScreen(controller: controller, settings: settings),
            1 => HistoryScreen(history: history, settings: settings),
            _ => SettingsScreen(settings: settings),
          },
        ),
      ),
    );
  }
}
