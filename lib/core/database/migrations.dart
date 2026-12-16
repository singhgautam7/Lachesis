import 'package:shared_preferences/shared_preferences.dart';

import '../utils/prefs_keys.dart';

/// Goes up when old data needs a change. A backup carries the number it was made with.
const int kDataVersion = 1;

/// Steps from version n-1 to n on the live database. Each must be safe to run twice.
/// Add `1: (isar) async {...}` style entries when [kDataVersion] goes up.
final Map<int, Future<void> Function()> _liveSteps = {};

/// Steps that upgrade a parsed backup (`data.json` map) from version n-1 to n.
final Map<int, void Function(Map<String, dynamic> data)> _backupSteps = {};

/// Runs missing steps in order and stores the new number.
Future<void> runMigrations(SharedPreferences prefs) async {
  var v = prefs.getInt(kPrefDataVersion) ?? 0;
  while (v < kDataVersion) {
    v++;
    await _liveSteps[v]?.call();
    await prefs.setInt(kPrefDataVersion, v);
  }
}

/// The upgrade hook for backup restore: brings [data] from [fromVersion] to [kDataVersion].
void upgradeBackupData(Map<String, dynamic> data, int fromVersion) {
  for (var v = fromVersion + 1; v <= kDataVersion; v++) {
    _backupSteps[v]?.call(data);
  }
}
