import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart' show HSLColor;
import 'package:flutter/services.dart';
import 'package:isar_community/isar.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/drafts.dart';
import '../data/entry_repository.dart';
import '../data/photo_repository.dart';
import '../data/revisions.dart';
import '../data/tracker_repository.dart';
import '../model/entry.dart';
import '../model/enums.dart';
import '../model/field.dart';
import '../model/photo.dart';
import '../model/reminder.dart';
import '../model/tracker.dart';
import '../utils/day.dart';
import 'photo_service.dart';
import 'preset_service.dart';

/// What was loaded or is there now. Real counts, not the design's.
class SampleCounts {
  const SampleCounts({this.trackers = 0, this.entries = 0, this.photos = 0});
  final int trackers, entries, photos;
  @override
  String toString() => '$trackers trackers · $entries entries · $photos photos';
}

class SampleRemoved {
  const SampleRemoved({this.trackers = 0, this.entries = 0, this.photos = 0, this.kept = 0});
  final int trackers, entries, photos;

  /// Sample trackers kept because they hold the user's own entries.
  final int kept;
}

/// Draws a placeholder photo (a tinted striped card with a label) into [dir] and returns the file.
typedef DrawPhoto = Future<File?> Function(int seed, String label, Directory dir);

/// Loads and removes the sample trackers (data-model.md §10, presets.md).
/// Everything it creates has `isSample = true` and no reminder is ever created.
class SampleDataService {
  SampleDataService({
    required this.isar,
    required this.trackers,
    required this.entries,
    required this.photos,
    required this.presets,
    required this.revisions,
    required this.onWrite,
    AssetBundle? bundle,
    Future<Directory> Function()? tempDir,
    DateTime Function()? now,
  })  : _bundle = bundle ?? rootBundle,
        _tempDir = tempDir ?? getTemporaryDirectory,
        _now = now ?? DateTime.now;

  final Isar isar;
  final TrackerRepository trackers;
  final EntryRepository entries;
  final PhotoService photos;
  final PresetService presets;
  final Revisions revisions;
  final void Function() onWrite;
  final AssetBundle _bundle;
  final Future<Directory> Function() _tempDir;
  final DateTime Function() _now;

  Future<bool> isLoaded() async => await isar.trackers.filter().isSampleEqualTo(true).count() > 0;

  Future<SampleCounts> counts() async => SampleCounts(
        trackers: await isar.trackers.filter().isSampleEqualTo(true).count(),
        entries: await isar.entrys.filter().isSampleEqualTo(true).count(),
        photos: await isar.photos.filter().isSampleEqualTo(true).count(),
      );

  // ---- load -----------------------------------------------------------------------

  /// [onProgress] gets 0 to 1 and the name of the tracker being built.
  Future<SampleCounts> load({void Function(double, String)? onProgress, DrawPhoto? drawPhoto}) async {
    if (await isLoaded()) return counts();
    final spec = jsonDecode(await _bundle.loadString('assets/sample/sample.json')) as Map<String, dynamic>;
    final list = (spec['trackers'] as List).cast<Map<String, dynamic>>();
    final tmp = await (await _tempDir()).createTemp('lachesis_sample_');
    final draw = drawPhoto ?? drawSamplePhoto;
    final today = dayOf(_now());
    var photosMade = 0, entriesMade = 0;
    try {
      for (var i = 0; i < list.length; i++) {
        final j = list[i];
        final draft = await _draft(j, today);
        onProgress?.call(i / list.length, draft.name);
        final created = _at(addDays(today, (j['createdOffset'] as num?)?.toInt() ?? 0), 8, 0);
        final t = await trackers.create(draft.copyWith(isSample: true), createdAt: created);
        final fields = await trackers.fields(t.id);
        final byKey = <String, Field>{
          for (var k = 0; k < draft.fields.length && k < fields.length; k++)
            if (draft.fields[k].key != null) draft.fields[k].key!: fields[k],
        };
        final built = <Entry>[];
        final staged = <int, List<StagedPhoto>>{};
        void add(Entry e) => built.add(e);

        for (final m in (j['entries'] as List? ?? const []).cast<Map<String, dynamic>>()) {
          final day = addDays(today, (m['d'] as num).toInt());
          final (h, mi) = _hm(m['t'] as String?);
          final e = _entry(t, day, h, mi)
            ..note = m['note'] as String?
            ..isNote = m['isNote'] as bool? ?? false
            ..amount = (m['amount'] as num?)?.toInt()
            ..values = _values(byKey, (m['v'] as Map?)?.cast<String, dynamic>() ?? const {}, today);
          add(e);
          final ph = (m['photos'] as Map?)?.cast<String, dynamic>();
          if (ph != null) {
            for (final kv in ph.entries) {
              final f = byKey[kv.key];
              if (f == null) continue;
              for (var n = 0; n < (kv.value as num).toInt(); n++) {
                final label = '${t.name} · ${formatSampleDay(day)}';
                final file = await draw(built.length * 31 + n * 7 + i, label, tmp);
                if (file == null) continue;
                final s = await photos.stageFile(file, trackerId: t.id, fieldNo: f.fieldNo, isSample: true);
                if (s != null) (staged[built.length - 1] ??= []).add(s);
              }
            }
          }
        }
        final gen = (j['generate'] as Map?)?.cast<String, dynamic>();
        if (gen != null) {
          for (final e in _generateTaps(t, gen, today)) {
            add(e);
          }
        }
        await entries.importBatch(t.id, built, photos: staged);
        entriesMade += built.length;
        photosMade += staged.values.fold<int>(0, (a, b) => a + b.length);
      }
      onProgress?.call(1, '');
    } finally {
      try {
        tmp.deleteSync(recursive: true);
      } catch (_) {}
    }
    onWrite();
    return SampleCounts(trackers: list.length, entries: entriesMade, photos: photosMade);
  }

  Future<TrackerDraft> _draft(Map<String, dynamic> j, int today) async {
    var d = j['preset'] != null ? (await presets.load(j['preset'] as String)).draft : parseTrackerDraft(j);
    final cfg = <String, dynamic>{...?(j['config'] as Map<String, dynamic>?)};
    if (j['startOffset'] != null) cfg['startDay'] = addDays(today, (j['startOffset'] as num).toInt());
    if (j['targetOffset'] != null) cfg['targetDay'] = addDays(today, (j['targetOffset'] as num).toInt());
    d = d.copyWith(
      name: j['preset'] != null ? (j['name'] as String? ?? d.name) : null,
      isLocked: j['locked'] as bool?,
      config: cfg.isEmpty ? null : d.config.patch(cfg),
    );
    return d;
  }

  DateTime _at(int day, int h, int m) => DateTime(day ~/ 10000, day ~/ 100 % 100, day % 100, h, m);

  (int, int) _hm(String? s) {
    if (s == null) return (9, 0);
    final a = s.split(':');
    return (int.parse(a[0]), int.parse(a[1]));
  }

  Entry _entry(Tracker t, int day, int h, int m) {
    final ts = _at(day, h, m);
    return Entry()
      ..trackerId = t.id
      ..timestamp = ts
      ..day = dayOf(ts)
      ..schemaVersion = t.schemaVersion
      ..createdAt = ts
      ..updatedAt = ts
      ..isSample = true;
  }

  List<EntryValue> _values(Map<String, Field> byKey, Map<String, dynamic> v, int today) {
    final out = <EntryValue>[];
    for (final kv in v.entries) {
      final f = byKey[kv.key];
      if (f == null) continue;
      final x = kv.value;
      switch (f.type) {
        case FieldType.number || FieldType.slider || FieldType.counter || FieldType.rating || FieldType.duration:
          out.add(EntryValue(fieldNo: f.fieldNo, num: (x as num).toDouble()));
        case FieldType.yesNo:
          out.add(EntryValue(fieldNo: f.fieldNo, num: x == true || x == 1 ? 1 : 0));
        case FieldType.dateTime:
          final ms = x is Map
              ? _at(addDays(today, (x['d'] as num).toInt()), 0, 0).millisecondsSinceEpoch.toDouble()
              : (x as num).toDouble();
          out.add(EntryValue(fieldNo: f.fieldNo, num: ms));
        case FieldType.text || FieldType.longNote || FieldType.singleSelect:
          out.add(EntryValue(fieldNo: f.fieldNo, text: x as String));
        case FieldType.multiSelect:
          out.add(EntryValue(fieldNo: f.fieldNo, list: (x as List).cast<String>()));
        case FieldType.checklist:
          final items = (x as List).cast<Map<String, dynamic>>();
          out.add(EntryValue(fieldNo: f.fieldNo, list: [
            for (var i = 0; i < items.length; i++) 'c${i + 1}|${items[i]['t']}|${items[i]['done'] == true ? 1 : 0}',
          ]));
        case FieldType.photo || FieldType.calculated:
          break;
      }
    }
    return out;
  }

  /// Counter history from a fixed seed: the same taps on every load.
  List<Entry> _generateTaps(Tracker t, Map<String, dynamic> g, int today) {
    final rnd = Random((g['seed'] as num).toInt());
    final days = (g['days'] as num).toInt();
    final mean = (g['mean'] as num).toDouble(), sd = (g['sd'] as num).toDouble();
    final max = (g['max'] as num).toInt();
    final step = t.config.step;
    final now = _now();
    double gauss() => sqrt(-2 * log(1 - rnd.nextDouble())) * cos(2 * pi * rnd.nextDouble());
    final out = <Entry>[];
    for (var back = days - 1; back >= 0; back--) {
      final day = addDays(today, -back);
      var n = (mean + sd * gauss()).round().clamp(0, max);
      final times = <int>[for (var k = 0; k < n; k++) 7 * 60 + rnd.nextInt(15 * 60 + 30)]..sort();
      for (final minute in times) {
        if (back == 0 && minute > now.hour * 60 + now.minute) continue;
        out.add(_entry(t, day, minute ~/ 60, minute % 60)..amount = step);
      }
    }
    return out;
  }

  // ---- remove ---------------------------------------------------------------------

  /// Removes sample photos, entries and trackers. A sample tracker that holds
  /// the user's own entries is kept and becomes theirs.
  Future<SampleRemoved> remove() async {
    var removedTrackers = 0, kept = 0;
    late List<Photo> gonePhotos;
    late int goneEntries;
    final touched = <int>{};
    await isar.writeTxn(() async {
      final samplePhotos = await isar.photos.filter().isSampleEqualTo(true).findAll();
      final sampleEntries = await isar.entrys.filter().isSampleEqualTo(true).findAll();
      final entryIds = {for (final e in sampleEntries) e.id};
      // A photo the user added to a sample entry goes with that entry.
      final orphans = <Photo>[];
      for (final id in entryIds) {
        orphans.addAll(await isar.photos.filter().entryIdEqualTo(id).isSampleEqualTo(false).findAll());
      }
      gonePhotos = [...samplePhotos, ...orphans];
      goneEntries = sampleEntries.length;
      await isar.photos.deleteAll([for (final x in gonePhotos) x.id]);
      await isar.entrys.deleteAll([for (final e in sampleEntries) e.id]);
      for (final e in sampleEntries) {
        touched.add(e.trackerId);
      }
      for (final t in await isar.trackers.filter().isSampleEqualTo(true).findAll()) {
        touched.add(t.id);
        final own = await isar.entrys.filter().trackerIdEqualTo(t.id).count();
        if (own > 0) {
          t.isSample = false;
          await isar.trackers.put(t);
          kept++;
        } else {
          await isar.reminders.filter().trackerIdEqualTo(t.id).deleteAll();
          await isar.fields.filter().trackerIdEqualTo(t.id).deleteAll();
          await isar.trackers.delete(t.id);
          removedTrackers++;
        }
      }
      for (final id in touched) {
        revisions.bump(id);
      }
    });
    await PhotoRepository.deleteFiles(gonePhotos);
    onWrite();
    return SampleRemoved(trackers: removedTrackers, entries: goneEntries, photos: gonePhotos.length, kept: kept);
  }
}

String formatSampleDay(int day) {
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${day % 100} ${m[day ~/ 100 % 100 - 1]} ${day ~/ 10000}';
}

/// Draws a tinted striped card with [label], 600 x 800, as a PNG.
Future<File?> drawSamplePhoto(int seed, String label, Directory dir) async {
  try {
    const w = 600.0, h = 800.0;
    final rec = ui.PictureRecorder();
    final c = ui.Canvas(rec, const ui.Rect.fromLTWH(0, 0, w, h));
    final hue = (seed * 47) % 360.0;
    final base = HSLColor.fromAHSL(1, hue, 0.35, 0.78).toColor();
    final stripe = HSLColor.fromAHSL(1, hue, 0.35, 0.70).toColor();
    c.drawRect(const ui.Rect.fromLTWH(0, 0, w, h), ui.Paint()..color = base);
    final sp = ui.Paint()
      ..color = stripe
      ..strokeWidth = 28;
    for (var x = -h; x < w; x += 72) {
      c.drawLine(ui.Offset(x, h), ui.Offset(x + h, 0), sp);
    }
    final pb = ui.ParagraphBuilder(ui.ParagraphStyle(textAlign: ui.TextAlign.center, fontSize: 34))
      ..pushStyle(ui.TextStyle(color: HSLColor.fromAHSL(1, hue, 0.4, 0.22).toColor()))
      ..addText(label);
    final para = pb.build()..layout(const ui.ParagraphConstraints(width: w - 80));
    c.drawParagraph(para, ui.Offset(40, h / 2 - para.height / 2));
    final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) return null;
    final f = File(p.join(dir.path, 'sample_${seed}_${label.hashCode.toUnsigned(20)}.png'));
    await f.writeAsBytes(data.buffer.asUint8List());
    return f;
  } catch (_) {
    return null;
  }
}
