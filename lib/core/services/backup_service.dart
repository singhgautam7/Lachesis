import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:isar_community/isar.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/model_json.dart';
import '../data/photo_repository.dart';
import '../data/queries.dart';
import '../data/revisions.dart';
import '../database/migrations.dart';
import '../model/entry.dart';
import '../model/field.dart';
import '../model/photo.dart';
import '../model/reminder.dart';
import '../model/tracker.dart';
import '../utils/day.dart';
import '../utils/prefs_keys.dart';
import 'sha256.dart';

/// A backup that cannot be restored. [message] is for the screen.
class BackupException implements Exception {
  BackupException([this.message = "Can't restore this file"]);
  final String message;
  @override
  String toString() => message;
}

/// `dataVersion` of the file is newer than this app.
class BackupTooNewException extends BackupException {
  BackupTooNewException(this.backupAppVersion, String thisAppVersion)
      : super('It was made by Lachesis $backupAppVersion, which is newer than this app ($thisAppVersion). '
            'Update Lachesis from the Play Store, then try again.');
  final String backupAppVersion;
}

class BackupCounts {
  const BackupCounts({this.trackers = 0, this.fields = 0, this.entries = 0, this.photos = 0, this.reminders = 0});
  final int trackers, fields, entries, photos, reminders;

  Map<String, int> toJson() =>
      {'trackers': trackers, 'fields': fields, 'entries': entries, 'photos': photos, 'reminders': reminders};

  factory BackupCounts.fromJson(Map<String, dynamic> j) => BackupCounts(
        trackers: (j['trackers'] as num?)?.toInt() ?? 0,
        fields: (j['fields'] as num?)?.toInt() ?? 0,
        entries: (j['entries'] as num?)?.toInt() ?? 0,
        photos: (j['photos'] as num?)?.toInt() ?? 0,
        reminders: (j['reminders'] as num?)?.toInt() ?? 0,
      );
}

class BackupInfo {
  const BackupInfo({required this.appVersion, required this.dataVersion, required this.createdAt, required this.counts, required this.sha256});
  final String appVersion;
  final int dataVersion;
  final DateTime createdAt;
  final BackupCounts counts;
  final String sha256;
}

/// A backup unpacked and checked, waiting for the user to confirm.
class PreparedBackup {
  PreparedBackup._(this.info, this.dir, this._parsed);
  final BackupInfo info;
  final Directory dir;
  final ParsedBackup _parsed;
}

class ParsedBackup {
  ParsedBackup(this.trackers, this.fields, this.entries, this.photos, this.reminders, this.settings);
  final List<Tracker> trackers;
  final List<Field> fields;
  final List<Entry> entries;
  final List<Photo> photos;
  final List<Reminder> reminders;
  final Map<String, Object?> settings;
}

const _maxUnpackedBytes = 8 * 1024 * 1024 * 1024; // 8 GiB
const _maxFiles = 200000;
final _photoName = RegExp(r'^photos/\d+/[A-Za-z0-9_.-]+$');

/// True for the only names a backup may contain. Anything else, including
/// `../`, absolute paths, backslashes and folders, is refused.
bool isSafeBackupName(String name) {
  if (name == 'manifest.json' || name == 'data.json') return true;
  if (name.contains('..') || name.contains('\\') || name.startsWith('/')) return false;
  return _photoName.hasMatch(name);
}

/// Export and restore (data-model.md §9). Restore replaces everything and the
/// current data stays untouched until the file has passed every check.
class BackupService {
  BackupService({
    required this.isar,
    required this.prefs,
    required this.revisions,
    required this.appVersion,
    required this.afterRestore,
    Future<Directory> Function()? tempDir,
  }) : _tempDir = tempDir ?? getTemporaryDirectory;

  final Isar isar;
  final SharedPreferences prefs;
  final Revisions revisions;
  final String appVersion;

  /// Re-arms reminders and widgets after a restore or a clear, and nowhere else.
  final Future<void> Function() afterRestore;
  final Future<Directory> Function() _tempDir;

  static String fileNameFor(DateTime d) => 'Lachesis-${isoOfDay(dayOf(d))}.zip';

  // ---- export ----------------------------------------------------------------

  Map<String, Object?> _settings() => {
        for (final k in kBackedUpPrefs)
          if (prefs.containsKey(k)) k: prefs.get(k),
      };

  /// Writes the zip to a temp file and returns it. Photos are stored, not
  /// compressed again, and added one file at a time.
  Future<File> export({void Function(double)? onProgress}) async {
    final tmp = await _tempDir();
    final work = await tmp.createTemp('lachesis_export_');
    try {
      final dataPath = p.join(work.path, 'data.json');
      final settings = _settings();
      final photoRoot = (await PhotoPaths.root()).path;
      final r = await Heavy.run(isar, (h) => writeBackupData(h, dataPath, settings, photoRoot));
      final counts = BackupCounts.fromJson((r['counts'] as Map).cast<String, dynamic>());
      final now = DateTime.now();
      final manifest = {
        'app': 'lachesis',
        'appVersion': appVersion,
        'dataVersion': kDataVersion,
        'createdAt': now.toIso8601String(),
        'counts': counts.toJson(),
        'sha256': r['sha256'],
      };
      final zipPath = p.join(tmp.path, fileNameFor(now));
      if (File(zipPath).existsSync()) File(zipPath).deleteSync();
      final enc = ZipFileEncoder()..create(zipPath);
      try {
        enc.addArchiveFile(ArchiveFile.bytes('manifest.json', Uint8List.fromList(utf8.encode(jsonEncode(manifest)))));
        await enc.addFile(File(dataPath), 'data.json');
        final photos = await isar.photos.where().findAll();
        var i = 0;
        for (final ph in photos) {
          for (final name in [ph.fileName, ph.thumbName]) {
            final f = await PhotoPaths.file(ph.trackerId, name);
            if (f.existsSync()) await enc.addFile(f, 'photos/${ph.trackerId}/$name', ZipFileEncoder.store);
          }
          onProgress?.call(++i / (photos.length + 1));
        }
      } finally {
        await enc.close();
      }
      onProgress?.call(1);
      return File(zipPath);
    } finally {
      try {
        work.deleteSync(recursive: true);
      } catch (_) {}
    }
  }

  // ---- inspect and prepare ------------------------------------------------------

  /// Reads the manifest only. Throws [BackupTooNewException] or [BackupException].
  Future<BackupInfo> inspect(File zip) async {
    final input = InputFileStream(zip.path);
    try {
      final Archive a;
      try {
        a = ZipDecoder().decodeStream(input, verify: true);
      } catch (_) {
        throw BackupException();
      }
      final m = a.files.where((f) => f.name == 'manifest.json').firstOrNull;
      if (m == null || m.size > 1 << 20) throw BackupException();
      return _checkManifest(m.content);
    } finally {
      await input.close();
    }
  }

  BackupInfo _checkManifest(List<int> bytes) {
    try {
      final j = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      if (j['app'] != 'lachesis') throw BackupException();
      final v = (j['dataVersion'] as num).toInt();
      final av = j['appVersion'] as String? ?? '?';
      if (v > kDataVersion) throw BackupTooNewException(av, appVersion);
      return BackupInfo(
        appVersion: av,
        dataVersion: v,
        createdAt: DateTime.parse(j['createdAt'] as String),
        counts: BackupCounts.fromJson((j['counts'] as Map).cast<String, dynamic>()),
        sha256: j['sha256'] as String,
      );
    } on BackupException {
      rethrow;
    } catch (_) {
      throw BackupException();
    }
  }

  /// Unpacks to a folder next to the photos, checks the hash, parses, and
  /// checks every reference. Nothing live is touched. Call [discard] if the user backs out.
  Future<PreparedBackup> prepare(File zip) async {
    final info = await inspect(zip);
    final docs = await PhotoPaths.documents();
    final dir = Directory(p.join(docs.path, 'restore_${DateTime.now().microsecondsSinceEpoch}'));
    await dir.create(recursive: true);
    final input = InputFileStream(zip.path);
    try {
      final Archive a;
      try {
        a = ZipDecoder().decodeStream(input, verify: true);
      } catch (_) {
        throw BackupException();
      }
      if (a.files.length > _maxFiles) throw BackupException();
      var declared = 0;
      for (final f in a.files) {
        if (!f.isFile) {
          if (f.name.endsWith('/') && f.name.replaceAll('/', '').isEmpty) throw BackupException();
          continue;
        }
        if (!isSafeBackupName(f.name) || f.isSymbolicLink) throw BackupException();
        declared += f.size;
        if (declared > _maxUnpackedBytes) throw BackupException();
      }
      var written = 0;
      for (final f in a.files) {
        if (!f.isFile) continue;
        final out = File(p.join(dir.path, f.name));
        if (!p.isWithin(dir.path, out.path)) throw BackupException();
        await out.parent.create(recursive: true);
        final os = OutputFileStream(out.path);
        try {
          f.writeContent(os);
        } finally {
          await os.close();
        }
        written += out.lengthSync();
        if (written > _maxUnpackedBytes) throw BackupException();
      }
      final dataFile = File(p.join(dir.path, 'data.json'));
      if (!dataFile.existsSync() || await sha256OfFile(dataFile) != info.sha256) throw BackupException();
      final parsed = await Heavy.compute(() => parseBackupData(dataFile.path, info.dataVersion));
      for (final ph in parsed.photos) {
        if (!_photoName.hasMatch('photos/${ph.trackerId}/${ph.fileName}') ||
            !File(p.join(dir.path, 'photos', '${ph.trackerId}', ph.fileName)).existsSync()) {
          throw BackupException();
        }
      }
      return PreparedBackup._(info, dir, parsed);
    } catch (e) {
      try {
        dir.deleteSync(recursive: true);
      } catch (_) {}
      if (e is BackupException) rethrow;
      throw BackupException();
    } finally {
      await input.close();
    }
  }

  Future<void> discard(PreparedBackup b) async {
    try {
      if (b.dir.existsSync()) await b.dir.delete(recursive: true);
    } catch (_) {}
  }

  // ---- restore --------------------------------------------------------------------

  /// One write transaction and a folder swap. If the transaction fails the old
  /// photos are put back and nothing has changed.
  Future<BackupCounts> restore(PreparedBackup b) async {
    final docs = await PhotoPaths.documents();
    final photos = Directory(p.join(docs.path, 'photos'));
    final old = Directory(p.join(docs.path, 'photos_old'));
    final fresh = Directory(p.join(b.dir.path, 'photos'));
    if (old.existsSync()) old.deleteSync(recursive: true);
    final hadPhotos = photos.existsSync();
    if (hadPhotos) await photos.rename(old.path);
    try {
      if (fresh.existsSync()) {
        await fresh.rename(photos.path);
      } else {
        await photos.create(recursive: true);
      }
      final d = b._parsed;
      await isar.writeTxn(() async {
        await isar.reminders.clear();
        await isar.photos.clear();
        await isar.entrys.clear();
        await isar.fields.clear();
        await isar.trackers.clear();
        await isar.trackers.putAll(d.trackers);
        await isar.fields.putAll(d.fields);
        await isar.entrys.putAll(d.entries);
        await isar.photos.putAll(d.photos);
        await isar.reminders.putAll(d.reminders);
      });
    } catch (e) {
      try {
        if (photos.existsSync()) photos.deleteSync(recursive: true);
        if (hadPhotos) await old.rename(photos.path);
      } catch (_) {}
      throw BackupException('Restoring failed. Your data was not changed.');
    }
    try {
      if (old.existsSync()) old.deleteSync(recursive: true);
      b.dir.deleteSync(recursive: true);
    } catch (_) {}
    for (final e in b._parsed.settings.entries) {
      final v = e.value;
      if (!kBackedUpPrefs.contains(e.key)) continue;
      if (v is bool) {
        await prefs.setBool(e.key, v);
      } else if (v is int) {
        await prefs.setInt(e.key, v);
      } else if (v is String) {
        await prefs.setString(e.key, v);
      }
    }
    revisions.bumpAll();
    await afterRestore();
    return b.info.counts;
  }

  Future<BackupCounts> restoreFile(File zip) async => restore(await prepare(zip));

  /// Deletes every tracker, field, entry, photo and reminder, in one transaction, then the photo
  /// files. Settings (name, theme, lock) stay. Reminders and widgets are re-armed empty.
  Future<void> clearAll() async {
    await isar.writeTxn(() async {
      await isar.reminders.clear();
      await isar.photos.clear();
      await isar.entrys.clear();
      await isar.fields.clear();
      await isar.trackers.clear();
    });
    try {
      final photos = Directory(p.join((await PhotoPaths.documents()).path, 'photos'));
      if (photos.existsSync()) photos.deleteSync(recursive: true);
    } catch (_) {}
    revisions.bumpAll();
    await afterRestore();
  }
}

/// Writes `data.json` and returns `{counts, sha256}`. Runs on a helper isolate.
Future<Map<String, Object?>> writeBackupData(Isar h, String path, Map<String, Object?> settings, String photoRoot) async {
  final trackers = await h.trackers.where().findAll();
  final fields = await h.fields.where().findAll();
  final entries = await h.entrys.where().findAll();
  // Restore refuses a row without its file, so one lost photo must not spoil the backup.
  final photos = [
    for (final x in await h.photos.where().findAll())
      if (File(p.join(photoRoot, '${x.trackerId}', x.fileName)).existsSync()) x,
  ];
  final reminders = await h.reminders.where().findAll();
  final data = {
    'trackers': [for (final x in trackers) trackerToJson(x)],
    'fields': [for (final x in fields) fieldToJson(x)],
    'entries': [for (final x in entries) entryToJson(x)],
    'photos': [for (final x in photos) photoToJson(x)],
    'reminders': [for (final x in reminders) reminderToJson(x)],
    'settings': settings,
  };
  final f = File(path);
  await f.writeAsString(jsonEncode(data));
  return {
    'counts': BackupCounts(
      trackers: trackers.length,
      fields: fields.length,
      entries: entries.length,
      photos: photos.length,
      reminders: reminders.length,
    ).toJson(),
    'sha256': await sha256OfFile(f),
  };
}

/// Reads `data.json`, upgrades it from [fromVersion], builds the rows and
/// checks references. Throws [BackupException]. Runs on a helper isolate.
ParsedBackup parseBackupData(String path, int fromVersion) {
  try {
    final j = jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
    upgradeBackupData(j, fromVersion);
    List<Map<String, dynamic>> rows(String k) => [for (final x in j[k] as List) (x as Map).cast<String, dynamic>()];
    final trackers = [for (final x in rows('trackers')) trackerFromJson(x)];
    final fields = [for (final x in rows('fields')) fieldFromJson(x)];
    final entries = [for (final x in rows('entries')) entryFromJson(x)];
    final photos = [for (final x in rows('photos')) photoFromJson(x)];
    final reminders = [for (final x in rows('reminders')) reminderFromJson(x)];
    final tids = {for (final t in trackers) t.id};
    final eids = {for (final e in entries) e.id};
    final fieldKeys = <(int, int)>{};
    if (tids.length != trackers.length) throw BackupException();
    for (final f in fields) {
      if (!tids.contains(f.trackerId) || !fieldKeys.add((f.trackerId, f.fieldNo))) throw BackupException();
    }
    for (final e in entries) {
      if (!tids.contains(e.trackerId)) throw BackupException();
    }
    for (final ph in photos) {
      if (!tids.contains(ph.trackerId) || !eids.contains(ph.entryId)) throw BackupException();
    }
    for (final r in reminders) {
      if (!tids.contains(r.trackerId)) throw BackupException();
    }
    return ParsedBackup(trackers, fields, entries, photos, reminders, (j['settings'] as Map? ?? const {}).cast<String, Object?>());
  } on BackupException {
    rethrow;
  } catch (_) {
    throw BackupException();
  }
}
