import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:isar_community/isar.dart';
import 'package:lachesis/core/data/model_json.dart';
import 'package:lachesis/core/data/photo_repository.dart';
import 'package:lachesis/core/data/providers.dart';
import 'package:lachesis/core/model/entry.dart';
import 'package:lachesis/core/model/field.dart';
import 'package:lachesis/core/model/photo.dart';
import 'package:lachesis/core/model/reminder.dart';
import 'package:lachesis/core/model/tracker.dart';
import 'package:lachesis/core/services/backup_service.dart';
import 'package:lachesis/core/services/settings.dart';
import 'package:lachesis/core/utils/prefs_keys.dart';
import 'package:path/path.dart' as p;

import '../data/support.dart';

export '../data/support.dart';

final Directory scratch = Directory.systemTemp.createTempSync('lachesis_scratch_');

BackupService backupOf(Env e) => BackupService(
      isar: e.isar,
      prefs: e.read(sharedPreferencesProvider),
      revisions: e.read(revisionsProvider),
      appVersion: '1.0.0',
      afterRestore: () async {},
      tempDir: () async => scratch,
    );

/// Everything a backup must carry, as one comparable string.
Future<String> dumpAll(Env e) async {
  final i = e.isar;
  final files = <String, String>{};
  final root = Directory(p.join(e.docs.path, 'photos'));
  if (root.existsSync()) {
    for (final f in root.listSync(recursive: true).whereType<File>()) {
      files[p.relative(f.path, from: root.path)] = base64Encode(f.readAsBytesSync());
    }
  }
  final prefs = e.read(sharedPreferencesProvider);
  return jsonEncode({
    'trackers': [for (final x in await i.trackers.where().anyId().findAll()) trackerToJson(x)],
    'fields': [for (final x in await i.fields.where().anyId().findAll()) fieldToJson(x)],
    'entries': [for (final x in await i.entrys.where().anyId().findAll()) entryToJson(x)],
    'photos': [for (final x in await i.photos.where().anyId().findAll()) photoToJson(x)],
    'reminders': [for (final x in await i.reminders.where().anyId().findAll()) reminderToJson(x)],
    'files': (files.entries.toList()..sort((a, b) => a.key.compareTo(b.key))).map((x) => [x.key, x.value]).toList(),
    'prefs': {for (final k in kBackedUpPrefs) if (prefs.containsKey(k)) k: prefs.get(k)},
  });
}

List<String> docsChildren(Env e) => e.docs.listSync().map((x) => p.basename(x.path)).toList()..sort();

class Seeded {
  Seeded(this.body, this.pics, this.weightNo, this.heightNo);
  final Tracker body, pics;
  final int weightNo, heightNo;
}

/// Two trackers, an archived field that still holds values, a photo with bytes, a reminder and settings.
Future<Seeded> seedAll(Env e) async {
  final body = await e.trackers.create(logDraft(name: 'Body'));
  final fs = await e.trackers.fields(body.id);
  final w = fs[0].fieldNo, h = fs[1].fieldNo;
  for (var d = 1; d <= 5; d++) {
    await e.entries.save(
      trackerId: body.id,
      timestamp: DateTime(2026, 12, d, 8),
      values: [EntryValue(fieldNo: w, num: 70.0 + d), EntryValue(fieldNo: h, num: 180)],
      note: d == 1 ? 'first, "quoted"\nline' : null,
    );
  }
  await e.trackers.archiveField(body.id, h);
  final pics = await e.trackers.create(logDraft(name: 'Pics'));
  final pf = (await e.trackers.fields(pics.id)).first.fieldNo;
  final bytes = List<int>.generate(2000, (i) => (i * 7) % 256);
  final f = await PhotoPaths.file(pics.id, 'p1.jpg');
  await f.parent.create(recursive: true);
  await f.writeAsBytes(bytes);
  await (await PhotoPaths.file(pics.id, 't1.jpg')).writeAsBytes(bytes.sublist(0, 200));
  await e.entries.save(
    trackerId: pics.id,
    timestamp: DateTime(2026, 12, 2, 9),
    values: [EntryValue(fieldNo: pf, num: 1)],
    newPhotos: [StagedPhoto(trackerId: pics.id, fieldNo: pf, fileName: 'p1.jpg', thumbName: 't1.jpg', bytes: bytes.length)],
  );
  await e.read(reminderRepositoryProvider).save(Reminder()
    ..trackerId = body.id
    ..message = 'Weigh in'
    ..minuteOfDay = 450);
  final prefs = e.read(sharedPreferencesProvider);
  await prefs.setString(kPrefUserName, 'Zed');
  await prefs.setInt(kPrefThemeMode, 2);
  return Seeded(body, pics, w, h);
}


Future<void> wipeAll(Env e) async {
  await e.isar.writeTxn(() async {
    await e.isar.reminders.clear();
    await e.isar.photos.clear();
    await e.isar.entrys.clear();
    await e.isar.fields.clear();
    await e.isar.trackers.clear();
  });
  final root = Directory(p.join(e.docs.path, 'photos'));
  if (root.existsSync()) root.deleteSync(recursive: true);
  final prefs = e.read(sharedPreferencesProvider);
  for (final k in kBackedUpPrefs) {
    await prefs.remove(k);
  }
}

/// Copies [src] to a new zip with some members replaced or added.
File rezip(File src, {Map<String, List<int>> replace = const {}, Map<String, List<int>> add = const {}, String? drop}) {
  final a = ZipDecoder().decodeBytes(src.readAsBytesSync());
  final o = Archive();
  for (final f in a.files) {
    if (drop != null && f.name.startsWith(drop)) continue;
    o.add(ArchiveFile.bytes(f.name, replace[f.name] ?? (f.content as List<int>)));
  }
  add.forEach((n, b) => o.add(ArchiveFile.bytes(n, b)));
  final out = File(p.join(scratch.path, 'z_${DateTime.now().microsecondsSinceEpoch}.zip'));
  out.writeAsBytesSync(ZipEncoder().encode(o));
  return out;
}

List<int> manifestWith(File zip, Map<String, Object?> patch) {
  final a = ZipDecoder().decodeBytes(zip.readAsBytesSync());
  final m = jsonDecode(utf8.decode(a.files.firstWhere((f) => f.name == 'manifest.json').content as List<int>)) as Map<String, dynamic>;
  return utf8.encode(jsonEncode({...m, ...patch}));
}
