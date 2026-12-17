import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:lachesis/core/database/isar_service.dart';
import 'package:lachesis/core/database/migrations.dart';
import 'package:lachesis/core/model/entry.dart';
import 'package:lachesis/core/model/field.dart';
import 'package:lachesis/core/model/photo.dart';
import 'package:lachesis/core/model/reminder.dart';
import 'package:lachesis/core/model/tracker.dart';
import 'package:lachesis/core/services/backup_service.dart';
import 'package:path/path.dart' as p;

import 'svc_support.dart';

void main() {
  late Env env;
  late BackupService svc;
  late String before;
  late File zip;

  setUp(() async {
    env = await Env.open();
    svc = backupOf(env);
    await seedAll(env);
    before = await dumpAll(env);
    zip = await svc.export();
  });
  tearDown(() async {
    try {
      await env.close();
    } catch (_) {
      // the half-way test closes Isar itself
      if (env.docs.existsSync()) env.docs.deleteSync(recursive: true);
    }
  });

  Future<void> expectUntouched() async {
    expect(await dumpAll(env), before);
    expect(docsChildren(env), ['photos'], reason: 'no restore_* or photos_old folder left behind');
  }

  test('export, wipe, restore gives identical data, photos bytes and settings', () async {
    await wipeAll(env);
    expect(await env.isar.entrys.count(), 0);
    final counts = await svc.restoreFile(zip);
    expect(counts.trackers, 2);
    expect(counts.photos, 1);
    expect(counts.reminders, 1);
    expect(await dumpAll(env), before);
    // the archived field and its values survived
    final fields = await env.isar.fields.where().findAll();
    expect(fields.where((f) => f.archivedAt != null), hasLength(1));
    expect(await env.isar.photos.count(), 1);
    expect(docsChildren(env), ['photos']);
  });

  test('clear all deletes every record and photo file, and a backup still restores after it', () async {
    await svc.clearAll();
    expect(await env.isar.trackers.count(), 0);
    expect(await env.isar.fields.count(), 0);
    expect(await env.isar.entrys.count(), 0);
    expect(await env.isar.photos.count(), 0);
    expect(await env.isar.reminders.count(), 0);
    expect(Directory(p.join(env.docs.path, 'photos')).existsSync(), isFalse);
    await svc.restoreFile(zip);
    expect(await dumpAll(env), before);
  });

  test('a lost photo file is left out, so the backup still restores', () async {
    final lost = Directory(p.join(env.docs.path, 'photos')).listSync(recursive: true).whereType<File>().firstWhere((f) => p.basename(f.path) == 'p1.jpg');
    lost.deleteSync();
    final counts = await svc.restoreFile(await svc.export());
    expect(counts.photos, 0);
    expect(counts.trackers, 2);
  });

  test('a newer data version is refused and nothing changes', () async {
    final bad = rezip(zip, replace: {'manifest.json': manifestWith(zip, {'dataVersion': kDataVersion + 1})});
    await expectLater(svc.inspect(bad), throwsA(isA<BackupTooNewException>()));
    await expectLater(svc.restoreFile(bad), throwsA(isA<BackupTooNewException>()));
    await expectUntouched();
  });

  test('another app, a damaged, a truncated and a wrong-checksum zip are refused and change nothing', () async {
    final bytes = zip.readAsBytesSync();
    final flipped = List<int>.of(bytes)..[bytes.length ~/ 3] ^= 0xff;
    final cases = <String, File>{
      'garbage': File(p.join(scratch.path, 'g.zip'))..writeAsBytesSync(List.generate(500, (i) => i % 251)),
      'truncated': File(p.join(scratch.path, 't.zip'))..writeAsBytesSync(bytes.sublist(0, bytes.length ~/ 2)),
      'flipped byte': File(p.join(scratch.path, 'f.zip'))..writeAsBytesSync(flipped),
      'wrong checksum': rezip(zip, replace: {'manifest.json': manifestWith(zip, {'sha256': 'ab' * 32})}),
      'wrong app': rezip(zip, replace: {'manifest.json': manifestWith(zip, {'app': 'kuber'})}),
      'no manifest': rezip(zip, replace: {'manifest.json': <int>[]}),
    };
    for (final c in cases.entries) {
      await expectLater(svc.restoreFile(c.value), throwsA(isA<BackupException>()), reason: c.key);
      await expectUntouched();
    }
  });

  test('path traversal and absolute names are refused', () async {
    for (final n in ['../x', '/abs/x.txt', 'photos/../../x', 'photos/1/sub/a.jpg', 'other.txt']) {
      final bad = rezip(zip, add: {n: [1, 2, 3]});
      await expectLater(svc.restoreFile(bad), throwsA(isA<BackupException>()), reason: n);
      await expectUntouched();
    }
    expect(File(p.join(env.docs.parent.path, 'x')).existsSync(), isFalse);
    for (final ok in ['manifest.json', 'data.json', 'photos/12/a_b-1.jpg']) {
      expect(isSafeBackupName(ok), isTrue, reason: ok);
    }
    for (final no in ['../x', '/x', 'photos/../x', 'photos/1/../../x', r'a\b', 'photos/x/a.jpg', 'photos/1/', 'photos/1/a/b.jpg']) {
      expect(isSafeBackupName(no), isFalse, reason: no);
    }
  });

  test('a photo listed in data.json but missing from the zip is refused', () async {
    final noPhoto = rezip(zip, drop: 'photos/');
    await expectLater(svc.restoreFile(noPhoto), throwsA(isA<BackupException>()));
    await expectUntouched();
  });

  test('a failure half way puts the old photos and data back', () async {
    // Wipe to a different state first, so "old" differs from the backup.
    final prepared = await svc.prepare(zip);
    await env.entries.save(trackerId: (await env.isar.trackers.where().findFirst())!.id, timestamp: DateTime(2026, 12, 20, 8));
    final changed = await dumpAll(env);
    final dir = env.isar.directory!, name = env.isar.name;
    await env.isar.close(); // the write transaction cannot run
    await expectLater(svc.restore(prepared), throwsA(isA<BackupException>()));
    final again = await Isar.open(kIsarSchemas, directory: dir, name: name, inspector: false);
    addTearDown(() => again.close());
    expect(await again.entrys.count(), 7);
    expect(File(p.join(env.docs.path, 'photos', '${(await again.trackers.where().findAll()).last.id}', 'p1.jpg')).existsSync(), isTrue);
    expect(Directory(p.join(env.docs.path, 'photos_old')).existsSync(), isFalse);
    expect(changed, isNot(before)); // sanity: the live state was not the backup
  });
}
