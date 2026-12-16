import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lachesis/core/data/drafts.dart';
import 'package:lachesis/core/data/providers.dart';
import 'package:lachesis/core/data/tracker_repository.dart';
import 'package:lachesis/core/model/config.dart';
import 'package:lachesis/core/model/entry.dart';
import 'package:lachesis/core/model/enums.dart';
import 'package:lachesis/core/model/field.dart';
import 'package:lachesis/core/model/photo.dart';
import 'package:lachesis/core/model/reminder.dart';
import 'package:lachesis/core/model/tracker.dart';

import 'package:lachesis/core/data/photo_repository.dart';

import 'support.dart';

Future<Directory> repoDir(Env env, int id) => PhotoPaths.dirFor(id);

class File2 {
  static Future<File> create(Uri u) async => File.fromUri(u);
}

void main() {
  late Env env;
  setUp(() async => env = await Env.open());
  tearDown(() => env.close());

  TrackerRepository repo() => env.container.read(trackerRepositoryProvider);

  test('create gives fieldNo and alias from the counters, in order', () async {
    final t = await repo().create(logDraft());
    final fs = await repo().fields(t.id);
    expect(fs.map((f) => f.fieldNo), [1, 2, 3, 4]);
    expect(fs.map((f) => f.alias), ['a', 'b', null, 'c'], reason: 'a select cannot be used in a formula');
    expect(t.config.primary, 1);
    final stored = (await repo().get(t.id))!;
    expect(stored.nextFieldNo, 5);
    expect(stored.nextAlias, 3);
    expect(fs.last.formula, 'round(a / (b/100)^2, 1)');
  });

  test('aliases past z are aa, ab', () {
    expect([for (final n in [0, 25, 26, 27, 51, 52]) aliasFor(n)], ['a', 'z', 'aa', 'ab', 'az', 'ba']);
  });

  test('fieldNo and alias are never reused after a field is archived', () async {
    final t = await repo().create(logDraft());
    await repo().archiveField(t.id, 2); // Height, alias b
    final f = await repo().addField(t.id, const FieldDraft(label: 'Waist', type: FieldType.number, unit: 'cm'));
    expect(f.fieldNo, 5);
    expect(f.alias, 'd', reason: 'b stays reserved by the archived Height');
    await repo().archiveField(t.id, 5);
    final g = await repo().addField(t.id, const FieldDraft(label: 'Chest', type: FieldType.number));
    expect((g.fieldNo, g.alias), (6, 'e'));
  });

  test('archive keeps values and restore brings the field back', () async {
    final t = await repo().create(logDraft());
    await env.entries.save(trackerId: t.id, timestamp: DateTime(2026, 11, 20, 8), values: [
      EntryValue(fieldNo: 1, num: 72.4),
      EntryValue(fieldNo: 2, num: 176),
    ]);
    await repo().archiveField(t.id, 2);
    expect((await repo().fields(t.id)).map((f) => f.fieldNo), [1, 3, 4]);
    expect((await repo().fields(t.id, includeArchived: true)).length, 4);
    final e = (await env.entries.latest(t.id))!;
    expect(e.value(2)!.num, 176, reason: 'values of an archived field stay');
    // editing and saving the entry keeps them too
    await env.entries.save(trackerId: t.id, entryId: e.id, timestamp: e.timestamp, values: [EntryValue(fieldNo: 1, num: 72.0)]);
    expect((await env.entries.latest(t.id))!.value(2)!.num, 176);
    await repo().restoreField(t.id, 2);
    expect((await repo().fields(t.id)).length, 4);
  });

  test('schemaVersion and revision go up on form changes', () async {
    final t = await repo().create(logDraft());
    final rev = env.container.read(revisionsProvider);
    final r0 = rev.of(t.id);
    await repo().archiveField(t.id, 2);
    expect((await repo().get(t.id))!.schemaVersion, 2);
    expect(rev.of(t.id), greaterThan(r0));
    await repo().renameField(t.id, 1, 'Body weight');
    expect((await repo().fields(t.id)).first.label, 'Body weight');
    await repo().reorderFields(t.id, [3, 1, 4]);
    expect((await repo().fields(t.id)).map((f) => f.fieldNo), [3, 1, 4]);
  });

  test('blocked evolutions throw the message and change nothing', () async {
    final t = await repo().create(logDraft());
    final f = (await repo().fields(t.id)).first;
    await env.entries.save(trackerId: t.id, timestamp: DateTime(2026, 11, 20), values: [EntryValue(fieldNo: 1, num: 72)]);
    expect(
      () => repo().updateField(Field()
        ..trackerId = t.id
        ..fieldNo = 1
        ..label = f.label
        ..type = FieldType.photo
        ..unit = 'kg'),
      throwsA(isA<FormEvolutionError>().having((e) => e.message, 'message', "You can't change Number to Photo. Archive this field and add a new one.")),
    );
    expect(
      () => repo().updateField(Field()
        ..trackerId = t.id
        ..fieldNo = 1
        ..label = f.label
        ..type = FieldType.number
        ..unit = 'cm'),
      throwsA(isA<FormEvolutionError>().having((e) => e.message, 'message', 'kg and cm measure different things. Add a new field.')),
    );
    // kg -> lb as display unit, fewer decimals, tighter max: all fine
    await repo().updateField(Field()
      ..trackerId = t.id
      ..fieldNo = 1
      ..label = 'Weight'
      ..type = FieldType.number
      ..unit = 'kg'
      ..displayUnit = 'lb'
      ..config = const FieldConfig(decimals: 0, min: 20, max: 200));
    final after = (await repo().fields(t.id)).first;
    expect(after.displayUnit, 'lb');
    expect(after.config.max, 200);
    expect((await env.entries.latest(t.id))!.value(1)!.num, 72, reason: 'old entries are never rewritten');
    expect(after.alias, 'a');
  });

  test('rename, reorder, pin, archive and restore a tracker', () async {
    final a = await repo().create(logDraft(name: 'A'));
    final b = await repo().create(logDraft(name: 'B'));
    final c = await repo().create(logDraft(name: 'C'));
    expect((await repo().active()).map((t) => t.name), ['A', 'B', 'C']);
    await repo().reorder([c.id, a.id, b.id]);
    expect((await repo().active()).map((t) => t.name), ['C', 'A', 'B']);
    await repo().rename(a.id, '  Alpha ');
    expect((await repo().get(a.id))!.name, 'Alpha');
    await repo().setArchived(b.id, true);
    expect((await repo().active()).map((t) => t.name), ['C', 'Alpha']);
    expect((await repo().archived()).map((t) => t.name), ['B']);
    await repo().setArchived(b.id, false);
    expect((await repo().active()).length, 3);
  });

  test('delete returns a snapshot, restore puts everything back, purge removes files', () async {
    final t = await repo().create(logDraft());
    final e = await env.entries.save(trackerId: t.id, timestamp: DateTime(2026, 11, 20), values: [EntryValue(fieldNo: 1, num: 72)]);
    await env.isar.writeTxn(() async {
      await env.isar.photos.put(Photo()
        ..entryId = e.id
        ..trackerId = t.id
        ..fieldNo = 1
        ..fileName = 'x.jpg'
        ..thumbName = 'x_t.jpg');
      await env.isar.reminders.put(Reminder()..trackerId = t.id);
    });
    final snap = await repo().delete(t.id);
    expect(await env.isar.trackers.count(), 0);
    expect(await env.isar.fields.count(), 0);
    expect(await env.isar.entrys.count(), 0);
    expect(await env.isar.photos.count(), 0);
    expect(await env.isar.reminders.count(), 0);
    await repo().restore(snap);
    expect(await env.isar.trackers.count(), 1);
    expect(await env.isar.fields.count(), 4);
    expect(await env.isar.entrys.count(), 1);
    expect(await env.isar.photos.count(), 1);
    expect(await env.isar.reminders.count(), 1);
    expect((await repo().get(t.id))!.nextFieldNo, 5);
    // delete again and purge: files go only now
    final dir = await repoDir(env, t.id);
    dir.createSync(recursive: true);
    final f = dir.uri.resolve('x.jpg');
    await (await File2.create(f)).writeAsString('x');
    final snap2 = await repo().delete(t.id);
    expect(dir.existsSync(), isTrue, reason: 'files stay during the undo window');
    await repo().purge(snap2);
    expect(dir.existsSync(), isFalse);
  });

  test('purge does nothing when the tracker was restored', () async {
    final t = await repo().create(logDraft());
    final dir = await repoDir(env, t.id);
    dir.createSync(recursive: true);
    final snap = await repo().delete(t.id);
    await repo().restore(snap);
    await repo().purge(snap);
    expect(dir.existsSync(), isTrue);
  });

  test('a tracker never gets a reminder from create', () async {
    await repo().create(logDraft());
    expect(await env.isar.reminders.count(), 0);
  });
}
