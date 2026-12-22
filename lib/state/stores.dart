import 'dart:convert';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../engine/models.dart';

enum AppearanceMode { system, light, dark }

enum SpeedUnit {
  mbps('Mbps'),
  mBps('MB/s');

  const SpeedUnit(this.label);
  final String label;

  double convert(double mbps) => this == SpeedUnit.mbps ? mbps : mbps / 8;
}

/// User preferences, persisted locally.
class SettingsStore extends ChangeNotifier {
  SettingsStore(this._prefs)
    : _provider = ServerProvider.fromName(_prefs.getString('provider')),
      _appearance = AppearanceMode.values.firstWhere(
        (m) => m.name == _prefs.getString('appearance'),
        orElse: () => AppearanceMode.system,
      ),
      _unit = SpeedUnit.values.firstWhere(
        (u) => u.name == _prefs.getString('unit'),
        orElse: () => SpeedUnit.mbps,
      );

  final SharedPreferences _prefs;
  ServerProvider _provider;
  AppearanceMode _appearance;
  SpeedUnit _unit;

  ServerProvider get provider => _provider;
  AppearanceMode get appearance => _appearance;
  SpeedUnit get unit => _unit;

  set provider(ServerProvider v) {
    _provider = v;
    _prefs.setString('provider', v.name);
    notifyListeners();
  }

  set appearance(AppearanceMode v) {
    _appearance = v;
    _prefs.setString('appearance', v.name);
    notifyListeners();
  }

  set unit(SpeedUnit v) {
    _unit = v;
    _prefs.setString('unit', v.name);
    notifyListeners();
  }
}

/// Past results, newest first, stored on-device only.
class HistoryStore extends ChangeNotifier {
  HistoryStore(this._prefs) {
    final raw = _prefs.getStringList(_key) ?? const [];
    for (final s in raw) {
      try {
        _items.add(
          SpeedTestResult.fromJson(jsonDecode(s) as Map<String, dynamic>),
        );
      } catch (_) {
        // Skip corrupt entries.
      }
    }
  }

  static const _key = 'history_v1';
  static const _maxItems = 500;
  final SharedPreferences _prefs;
  final List<SpeedTestResult> _items = [];

  List<SpeedTestResult> get items => List.unmodifiable(_items);

  void add(SpeedTestResult r) {
    _items.insert(0, r);
    if (_items.length > _maxItems) _items.removeRange(_maxItems, _items.length);
    _save();
  }

  void remove(SpeedTestResult r) {
    _items.remove(r);
    _save();
  }

  void clear() {
    _items.clear();
    _save();
  }

  void _save() {
    _prefs.setStringList(_key, [
      for (final r in _items) jsonEncode(r.toJson()),
    ]);
    notifyListeners();
  }
}
