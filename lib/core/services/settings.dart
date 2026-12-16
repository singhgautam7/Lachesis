import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/theme_families.dart';
import '../units/units.dart';
import '../utils/prefs_keys.dart';
import 'native_bridge.dart';

/// Overridden in main() with the instance loaded before runApp.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('Overridden in main()');
});

class SettingsState {
  const SettingsState({
    this.userName = '',
    this.onboarded = false,
    this.themeMode = ThemeMode.system,
    this.pureBlack = false,
    this.family = ThemeFamily.lachesis,
    this.expressive = true,
    this.wallpaper = false,
    this.wallpaperSeed,
    this.reduceMotion = false,
    this.unitSystem = UnitSystem.metric,
    this.keepOriginals = false,
    this.vibrate = true,
    this.appLock = false,
    this.hideInRecents = true,
    this.lastBackup,
  });

  final String userName;
  final bool onboarded;
  final ThemeMode themeMode;
  final bool pureBlack, reduceMotion, keepOriginals, vibrate, appLock, hideInRecents;
  final ThemeFamily family;

  /// Backgrounds take a tint of the theme. Off: neutral greys.
  final bool expressive;

  /// Colours from the wallpaper, once Android gave [wallpaperSeed].
  final bool wallpaper;
  final int? wallpaperSeed;
  final UnitSystem unitSystem;
  final DateTime? lastBackup;

  ThemeLook get look => (
    family: family,
    expressive: expressive,
    pureBlack: pureBlack,
    seed: wallpaper && wallpaperSeed != null ? Color(wallpaperSeed!) : null,
  );

  factory SettingsState.fromPrefs(SharedPreferences p) {
    final mode = p.getInt(kPrefThemeMode) ?? 0;
    final unit = p.getInt(kPrefUnitSystem) ?? 0;
    final lb = p.getInt(kPrefLastBackup);
    return SettingsState(
      userName: p.getString(kPrefUserName) ?? '',
      onboarded: p.getBool(kPrefOnboarded) ?? false,
      themeMode: switch (mode) {
        1 => ThemeMode.light,
        2 => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      pureBlack: p.getBool(kPrefPureBlack) ?? false,
      family: ThemeFamily.byName(p.getString(kPrefThemeFamily)),
      expressive: p.getBool(kPrefExpressive) ?? true,
      wallpaper: p.getBool(kPrefWallpaper) ?? false,
      wallpaperSeed: p.getInt(kPrefWallpaperSeed),
      reduceMotion: p.getBool(kPrefReduceMotion) ?? false,
      unitSystem: unit == 1 ? UnitSystem.imperial : UnitSystem.metric,
      keepOriginals: p.getBool(kPrefKeepOriginals) ?? false,
      vibrate: p.getBool(kPrefVibrate) ?? true,
      appLock: p.getBool(kPrefAppLock) ?? false,
      hideInRecents: p.getBool(kPrefHideInRecents) ?? true,
      lastBackup: lb == null ? null : DateTime.fromMillisecondsSinceEpoch(lb),
    );
  }
}

class SettingsNotifier extends Notifier<SettingsState> {
  SharedPreferences get _p => ref.read(sharedPreferencesProvider);

  @override
  SettingsState build() => SettingsState.fromPrefs(ref.watch(sharedPreferencesProvider));

  void _reload() => state = SettingsState.fromPrefs(_p);

  Future<void> setUserName(String v) async {
    await _p.setString(kPrefUserName, v.trim());
    _reload();
  }

  Future<void> setOnboarded(bool v) async {
    await _p.setBool(kPrefOnboarded, v);
    _reload();
  }

  Future<void> setThemeMode(ThemeMode m) async {
    await _p.setInt(kPrefThemeMode, switch (m) { ThemeMode.light => 1, ThemeMode.dark => 2, _ => 0 });
    _reload();
  }

  Future<void> setPureBlack(bool v) => _bool(kPrefPureBlack, v);
  Future<void> setExpressive(bool v) => _bool(kPrefExpressive, v);
  Future<void> setWallpaper(bool v) => _bool(kPrefWallpaper, v);

  /// Picking a family also leaves the wallpaper colours.
  Future<void> setFamily(ThemeFamily f) async {
    await _p.setString(kPrefThemeFamily, f.name);
    await _bool(kPrefWallpaper, false);
  }

  /// Asks Android for the wallpaper colour again. Null below Android 12.
  Future<int?> refreshWallpaper() async {
    final seed = await NativeBridge.wallpaperColor();
    if (seed != null && seed != state.wallpaperSeed) {
      await _p.setInt(kPrefWallpaperSeed, seed);
      _reload();
    }
    return seed;
  }
  Future<void> setReduceMotion(bool v) => _bool(kPrefReduceMotion, v);
  Future<void> setKeepOriginals(bool v) => _bool(kPrefKeepOriginals, v);
  Future<void> setVibrate(bool v) => _bool(kPrefVibrate, v);
  Future<void> setAppLock(bool v) => _bool(kPrefAppLock, v);
  Future<void> setHideInRecents(bool v) => _bool(kPrefHideInRecents, v);

  Future<void> setUnitSystem(UnitSystem s) async {
    await _p.setInt(kPrefUnitSystem, s.index);
    _reload();
  }

  Future<void> setLastBackup(DateTime t) async {
    await _p.setInt(kPrefLastBackup, t.millisecondsSinceEpoch);
    _reload();
  }

  /// After a restore wrote new preference values.
  void reload() => _reload();

  Future<void> _bool(String key, bool v) async {
    await _p.setBool(key, v);
    _reload();
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, SettingsState>(SettingsNotifier.new);

/// Units everywhere read this, so a change redraws only what shows units.
final unitSystemProvider = Provider<UnitSystem>((ref) => ref.watch(settingsProvider.select((s) => s.unitSystem)));
