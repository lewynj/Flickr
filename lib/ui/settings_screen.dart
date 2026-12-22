import 'package:cupertino_ui/cupertino_ui.dart';

import '../engine/models.dart';
import '../state/stores.dart';
import 'style.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.settings});

  final SettingsStore settings;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        Widget check(bool on) => on
            ? Icon(
                CupertinoIcons.checkmark_alt,
                color: FlickrColors.resolve(
                  context,
                  CupertinoColors.activeBlue,
                ),
              )
            : const SizedBox.shrink();

        return CupertinoPageScaffold(
          backgroundColor: FlickrColors.background(context),
          child: CustomScrollView(
            slivers: [
              CupertinoSliverNavigationBar(
                largeTitle: const Text('Settings'),
                backgroundColor: FlickrColors.background(context)
                    .withValues(alpha: 0.9),
                border: null,
              ),
              SliverList.list(
                children: [
                  CupertinoListSection.insetGrouped(
                    header: const Text('TEST SERVER'),
                    footer: const Text(
                      'M-Lab runs open, independent servers in neutral locations, '
                      'so ISPs can\'t host or prioritise them. If M-Lab is '
                      'unavailable, Flickr falls back to Cloudflare automatically.',
                    ),
                    children: [
                      for (final p in ServerProvider.values)
                        CupertinoListTile(
                          title: Text(p.label),
                          subtitle: Text(p.description),
                          trailing: check(settings.provider == p),
                          onTap: () => settings.provider = p,
                        ),
                    ],
                  ),
                  CupertinoListSection.insetGrouped(
                    header: const Text('UNITS'),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: CupertinoSlidingSegmentedControl<SpeedUnit>(
                          groupValue: settings.unit,
                          onValueChanged: (v) {
                            if (v != null) settings.unit = v;
                          },
                          children: {
                            for (final u in SpeedUnit.values)
                              u: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                ),
                                child: Text(u.label),
                              ),
                          },
                        ),
                      ),
                    ],
                  ),
                  CupertinoListSection.insetGrouped(
                    header: const Text('APPEARANCE'),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: CupertinoSlidingSegmentedControl<AppearanceMode>(
                          groupValue: settings.appearance,
                          onValueChanged: (v) {
                            if (v != null) settings.appearance = v;
                          },
                          children: const {
                            AppearanceMode.system: Padding(
                              padding: EdgeInsets.symmetric(vertical: 6),
                              child: Text('System'),
                            ),
                            AppearanceMode.light: Text('Light'),
                            AppearanceMode.dark: Text('Dark'),
                          },
                        ),
                      ),
                    ],
                  ),
                  CupertinoListSection.insetGrouped(
                    header: const Text('ABOUT'),
                    footer: const Text(
                      'Flickr measures speed with long multi-second transfers to '
                      'independent servers, and reports latency under load '
                      '(bufferbloat) — the number that decides how calls and '
                      'games actually feel. Results stay on your device.',
                    ),
                    children: const [
                      CupertinoListTile(
                        title: Text('Version'),
                        additionalInfo: Text('1.0.0'),
                      ),
                      CupertinoListTile(
                        title: Text('Source'),
                        additionalInfo: Text('github.com/lewynj/Flickr'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 96),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
