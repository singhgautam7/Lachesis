import 'package:flutter/services.dart';

/// The Android side (`MainActivity`, widgets, reminders, photos). Channel `com.grs.lachesis/native`,
/// contracts §3. Every method fails soft: a missing plugin (tests, other platforms) or a platform
/// error returns the empty value, [processPhoto] returns null.
class NativeBridge {
  NativeBridge._();

  static const MethodChannel _ch = MethodChannel('com.grs.lachesis/native');

  static Future<T> _call<T>(String method, T fallback, [Object? args]) async {
    try {
      final Object? r = await _ch.invokeMethod<Object?>(method, args);
      return r is T ? r : fallback;
    } on MissingPluginException {
      return fallback;
    } on PlatformException {
      return fallback;
    }
  }

  static Future<List<Map<String, Object?>>> _maps(String method) async {
    final List<Object?> raw = await _call<List<Object?>>(method, const <Object?>[]);
    return <Map<String, Object?>>[
      for (final Object? m in raw)
        if (m is Map) m.map((Object? k, Object? v) => MapEntry<String, Object?>('$k', v)),
    ];
  }

  static Future<bool> isLowRam() => _call<bool>('isLowRam', false);

  /// The accent Android took from the wallpaper (Android 12 and up), else null.
  static Future<int?> wallpaperColor() => _call<int?>('wallpaperColor', null);

  /// `{id: String, trackerId: int, amount: int, timeMs: int, day: int}` per +1 taken outside the app.
  static Future<List<Map<String, Object?>>> readInbox() => _maps('inboxRead');

  static Future<void> ackInbox(List<String> ids) => _call<Object?>('inboxAck', null, ids);

  /// Saves the snapshot JSON and redraws placed widgets.
  static Future<void> saveSnapshot(String json) => _call<Object?>('saveSnapshot', null, json);

  /// Saves the enabled reminder rows (a JSON list) and re-arms every alarm.
  static Future<void> saveReminders(String json) => _call<Object?>('saveReminders', null, json);

  /// `{reminderId, trackerId, timeMs}` per reminder that fired today.
  static Future<List<Map<String, Object?>>> firedToday() => _maps('firedToday');

  static Future<void> clearFired() => _call<Object?>('clearFired', null);

  static Future<bool> notificationsAllowed() => _call<bool>('notificationsAllowed', false);

  static Future<bool> requestNotifications() => _call<bool>('requestNotifications', false);

  static Future<void> openReminderSound() => _call<Object?>('openReminderSound', null);

  static Future<void> openBatterySettings() => _call<Object?>('openBatterySettings', null);

  /// Upright, long edge 1600, JPEG 80, plus a 400 px thumbnail. Returns
  /// `{width, height, bytes, originalBytes, compressed}`, or null on any failure.
  static Future<Map<String, Object?>?> processPhoto(
    String src,
    String dest,
    String thumb, {
    bool keepOriginal = false,
  }) async {
    try {
      final Map<Object?, Object?>? r = await _ch.invokeMethod<Map<Object?, Object?>>(
        'processPhoto',
        <String, Object?>{'src': src, 'dest': dest, 'thumb': thumb, 'keepOriginal': keepOriginal},
      );
      return r?.map((Object? k, Object? v) => MapEntry<String, Object?>('$k', v));
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Hides the app in the recents list (locks).
  static Future<void> setRecentsHidden(bool hidden) => _call<Object?>('setRecentsHidden', null, hidden);

  static Future<bool> hasWidgets() => _call<bool>('hasWidgets', false);

  static Future<bool> isPinSupported() => _call<bool>('isPinSupported', false);

  /// [kind]: `counter`, `since`, `countdown`, `latest` or `due`. [configJson] is the widget config.
  static Future<bool> pinWidget(String kind, String configJson) =>
      _call<bool>('pinWidget', false, <String, Object?>{'kind': kind, 'config': configJson});

  /// Config JSON of a placed widget, or a default for its kind (so the screen knows the kind).
  static Future<String?> widgetConfig(int widgetId) async {
    final String s = await _call<String>('widgetConfig', '', widgetId);
    return s.isEmpty ? null : s;
  }

  static Future<void> saveWidgetConfig(int widgetId, String json) =>
      _call<Object?>('saveWidgetConfig', null, <String, Object?>{'id': widgetId, 'json': json});

  /// Ends the configure activity: [ok] keeps the widget, false cancels its placement.
  static Future<void> finishWidgetConfig(bool ok) => _call<Object?>('finishWidgetConfig', null, ok);
}
