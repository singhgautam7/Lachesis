import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:lachesis/core/data/providers.dart';
import 'package:lachesis/core/data/calculated.dart';
import 'package:lachesis/core/formula/formula.dart';
import 'package:lachesis/core/model/entry.dart';
import 'package:lachesis/core/model/enums.dart';
import 'package:lachesis/core/model/field.dart';
import 'package:lachesis/core/model/photo.dart';
import 'package:lachesis/core/model/reminder.dart';
import 'package:lachesis/core/model/tracker.dart';
import 'package:lachesis/core/services/native_bridge.dart';
import 'package:lachesis/core/services/photo_service.dart';
import 'package:lachesis/core/services/preset_service.dart';
import 'package:lachesis/core/services/sample_data_service.dart';

import 'svc_support.dart';

void main() {
  late Env env;
  setUp(() async => env = await Env.open());
  tearDown(() => env.close());

  test('all 12 presets parse, create, check and create no reminder', () async {
    final presets = await PresetService().loadAll();
    expect(presets, hasLength(12));
    expect({for (final p in presets) p.id}, kPresetIds.toSet());
    for (final p in presets) {
      expect(p.draft.name, isNotEmpty, reason: p.id);
      final t = await env.trackers.create(p.draft);
      final fields = await env.trackers.fields(t.id, includeArchived: true);
      expect(fields, hasLength(p.draft.fields.length), reason: p.id);
      final ops = operandsOf(fields, dateAlias: t.dateAlias);
      for (final f in fields.where((f) => f.type == FieldType.calculated)) {
        final a = analyzeFormula(f.formula ?? '', ops, selfAlias: f.alias, selfLabel: f.label);
        expect(a.issues.where((i) => i.severity == IssueSeverity.error), isEmpty, reason: '${p.id}: ${f.label} = ${f.formula}');
        expect(a.resultType, isNotNull, reason: '${p.id}: ${f.label}');
      }
      expect(t.isSample, isFalse);
    }
    expect(await env.isar.trackers.count(), 12);
    expect(await env.isar.reminders.count(), 0);
    expect(await env.isar.entrys.count(), 0);
  });

  group('sample data', () {
    late SampleDataService svc;
    setUp(() {
      svc = SampleDataService(
        isar: env.isar,
        trackers: env.trackers,
        entries: env.entries,
        photos: PhotoService(processPhoto: NativeBridge.processPhoto, keepOriginals: () => false),
        presets: PresetService(),
        revisions: env.read(revisionsProvider),
        onWrite: () {},
        tempDir: () async => scratch,
        now: () => DateTime(2026, 12, 16, 12),
      );
    });

    test('loads only samples, no reminders; removing it leaves the user\'s data', () async {
      final mine = await env.trackers.create(logDraft(name: 'Mine'));
      final mw = (await env.trackers.fields(mine.id)).first.fieldNo;
      await env.entries.save(trackerId: mine.id, timestamp: DateTime(2026, 12, 1, 8), values: [EntryValue(fieldNo: mw, num: 60)]);

      final loaded = await svc.load(drawPhoto: (_, _, _) async => null);
      expect(loaded.trackers, 10);
      expect(loaded.entries, greaterThan(100));
      final sampleTrackers = await env.isar.trackers.filter().isSampleEqualTo(true).findAll();
      expect(sampleTrackers, hasLength(10));
      expect(await env.isar.trackers.filter().isSampleEqualTo(false).count(), 1);
      expect(await env.isar.entrys.filter().isSampleEqualTo(false).count(), 1, reason: 'only the user entry is not a sample');
      expect(await env.isar.photos.filter().isSampleEqualTo(false).count(), 0);
      expect(await env.isar.reminders.count(), 0);
      expect(await svc.load(drawPhoto: (_, _, _) async => null), isA<SampleCounts>(), reason: 'second load is a no-op');
      expect(await env.isar.trackers.count(), 11);

      // the user logs into a sample tracker: it must be kept
      final counter = sampleTrackers.firstWhere((t) => t.kind == TrackerKind.counter);
      final tap = await env.entries.addAmount(counter.id);
      expect(tap.isSample, isFalse);

      final gone = await svc.remove();
      expect(gone.kept, 1);
      expect(gone.trackers, 9);
      expect(await env.isar.trackers.filter().isSampleEqualTo(true).count(), 0);
      expect(await env.isar.entrys.filter().isSampleEqualTo(true).count(), 0);
      expect(await env.isar.photos.filter().isSampleEqualTo(true).count(), 0);
      expect(await env.isar.trackers.count(), 2, reason: 'Mine and the kept counter');
      expect(await env.isar.entrys.count(), 2, reason: 'the user entry and the user tap');
      expect(await env.isar.reminders.count(), 0);
      expect((await env.entries.all(mine.id)).single.value(mw)!.num, 60);
      expect(await env.isar.fields.filter().trackerIdEqualTo(counter.id).count(), greaterThanOrEqualTo(0));
    });
  });
}
