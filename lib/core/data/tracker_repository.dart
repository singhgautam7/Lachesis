import 'dart:io';

import 'package:isar_community/isar.dart';

import '../domain/evolution.dart';
import '../model/config.dart';
import '../model/enums.dart';
import '../model/entry.dart';
import '../model/field.dart';
import '../model/photo.dart';
import '../model/reminder.dart';
import '../model/tracker.dart';
import '../utils/day.dart';
import 'drafts.dart';
import 'photo_repository.dart';
import 'revisions.dart';

/// `a`..`z`, `aa`..`zz`. Alias number n is never given twice to a tracker.
String aliasFor(int n) {
  const l = 'abcdefghijklmnopqrstuvwxyz';
  if (n < 26) return l[n];
  final m = n - 26;
  return l[(m ~/ 26) % 26] + l[m % 26];
}

class FormEvolutionError implements Exception {
  FormEvolutionError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Everything a deleted tracker took with it, kept until the undo window ends.
class DeletedTracker {
  DeletedTracker(this.tracker, this.fields, this.entries, this.photos, this.reminders);
  final Tracker tracker;
  final List<Field> fields;
  final List<Entry> entries;
  final List<Photo> photos;
  final List<Reminder> reminders;
}

class TrackerRepository {
  TrackerRepository(this.isar, this.revisions, this.gate, this.onWrite);
  final Isar isar;
  final Revisions revisions;
  final LockGate gate;
  final void Function() onWrite;

  /// One transaction. The revision goes up inside it, before the commit, so a
  /// listener woken by the commit never sees an old revision.
  Future<T> _write<T>(Iterable<int> ids, Future<T> Function() body) async {
    final r = await isar.writeTxn(() async {
      final v = await body();
      for (final id in ids) {
        revisions.bump(id);
      }
      return v;
    });
    onWrite();
    return r;
  }

  // ---- reads ----------------------------------------------------------

  Future<Tracker?> get(int id) => isar.trackers.get(id);

  /// Active trackers by Trackers-tab order.
  Future<List<Tracker>> active() async => isar.trackers
      .filter()
      .archivedAtIsNull()
      .sortBySortOrder()
      .thenByCreatedAt()
      .findAll();

  Future<List<Tracker>> archived() =>
      isar.trackers.filter().archivedAtIsNotNull().sortByArchivedAtDesc().findAll();

  Future<List<Field>> fields(int trackerId, {bool includeArchived = false}) async {
    final q = isar.fields.filter().trackerIdEqualTo(trackerId);
    final list = await (includeArchived ? q : q.and().archivedAtIsNull()).sortByOrder().findAll();
    return list;
  }

  /// True when any entry holds a value for [fieldNo].
  Future<bool> fieldHasValues(int trackerId, int fieldNo) async =>
      (await isar.entrys
          .filter()
          .trackerIdEqualTo(trackerId)
          .valuesElement((v) => v.fieldNoEqualTo(fieldNo))
          .count()) >
      0;

  // ---- create ---------------------------------------------------------

  /// Creates the tracker and its fields in one transaction. Field numbers and
  /// aliases come from the tracker's counters, so they are never reused.
  /// Never creates a reminder.
  Future<Tracker> create(TrackerDraft d, {DateTime? createdAt}) async {
    late Tracker t;
    final ids = <int>{};
    await _write(ids, () async {
      final last = await isar.trackers.filter().archivedAtIsNull().sortBySortOrderDesc().findFirst();
      t = Tracker()
        ..name = d.name.trim()
        ..kind = d.kind
        ..category = d.category
        ..icon = d.icon
        ..color = d.color
        ..isLocked = d.isLocked
        ..sortOrder = (last?.sortOrder ?? -1) + 1
        ..isSample = d.isSample
        ..createdAt = createdAt ?? DateTime.now();
      await isar.trackers.put(t);
      ids.add(t.id);
      final (fields, primaryNo) = _buildFields(t, d.fields, startOrder: 0, primaryKey: d.primaryKey);
      t.config = d.config.patch({'primary': primaryNo ?? d.config.primary});
      await isar.fields.putAll(fields);
      await isar.trackers.put(t);
    });
    return t;
  }

  /// Gives numbers to [drafts]. Returns the rows and the primary fieldNo.
  (List<Field>, int?) _buildFields(Tracker t, List<FieldDraft> drafts,
      {required int startOrder, String? primaryKey}) {
    int? primary;
    final out = <Field>[];
    var order = startOrder;
    for (final fd in drafts) {
      final f = Field()
        ..trackerId = t.id
        ..fieldNo = t.nextFieldNo++
        ..label = fd.label
        ..order = order++
        ..type = fd.type
        ..unit = fd.unit
        ..displayUnit = fd.displayUnit
        ..isRequired = fd.isRequired
        ..alias = fd.type.isOperand ? aliasFor(t.nextAlias++) : null
        ..formula = fd.type == FieldType.calculated ? fd.formula : null
        ..role = fd.role
        ..config = fd.config;
      if (primaryKey != null && fd.key == primaryKey) primary = f.fieldNo;
      out.add(f);
    }
    return (out, primary);
  }

  // ---- edit -----------------------------------------------------------

  Future<void> _patch(int id, void Function(Tracker t) f, {bool schema = false}) => _write([id], () async {
        final t = await isar.trackers.get(id);
        if (t == null) return;
        f(t);
        if (schema) t.schemaVersion++;
        await isar.trackers.put(t);
      });

  Future<void> rename(int id, String name) => _patch(id, (t) => t.name = name.trim());
  Future<void> setLooks(int id, {String? icon, String? color, String? category}) => _patch(id, (t) {
        t.icon = icon ?? t.icon;
        t.color = color ?? t.color;
        t.category = category ?? t.category;
      });
  Future<void> setLocked(int id, bool locked) => _patch(id, (t) => t.isLocked = locked);
  Future<void> setPinned(int id, bool pinned) => _patch(id, (t) {
        t.isPinned = pinned;
        if (pinned) t.pinOrder = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      });
  Future<void> saveConfig(int id, TrackerConfig c) => _patch(id, (t) => t.config = c);
  Future<void> setAnniversarySeen(int id) => _patch(id, (t) => t.anniversarySeenAt = DateTime.now());
  Future<void> setDateAlias(int id) => _patch(id, (t) => t.dateAlias ??= aliasFor(t.nextAlias++));

  /// [idsInOrder] is the new Trackers-tab order (active trackers).
  Future<void> reorder(List<int> idsInOrder) => _write(idsInOrder, () async {
        final ts = await isar.trackers.getAll(idsInOrder);
        for (var i = 0; i < ts.length; i++) {
          ts[i]?.sortOrder = i;
        }
        await isar.trackers.putAll([for (final t in ts) ?t]);
      });

  /// New Home order of pinned trackers.
  Future<void> reorderPinned(List<int> idsInOrder) => _write(idsInOrder, () async {
        final ts = await isar.trackers.getAll(idsInOrder);
        for (var i = 0; i < ts.length; i++) {
          ts[i]?.pinOrder = i;
        }
        await isar.trackers.putAll([for (final t in ts) ?t]);
      });

  Future<void> setArchived(int id, bool archived) =>
      _patch(id, (t) => t.archivedAt = archived ? DateTime.now() : null);

  // ---- fields ---------------------------------------------------------

  Future<Field> addField(int trackerId, FieldDraft d) async {
    late Field f;
    await _write([trackerId], () async {
      final t = (await isar.trackers.get(trackerId))!;
      final all = await isar.fields.filter().trackerIdEqualTo(trackerId).findAll();
      final order = all.isEmpty ? 0 : all.map((x) => x.order).reduce((a, b) => a > b ? a : b) + 1;
      f = _buildFields(t, [d], startOrder: order).$1.single;
      t.schemaVersion++;
      await isar.fields.put(f);
      await isar.trackers.put(t);
    });
    return f;
  }

  /// Saves an edited field. Blocked changes throw [FormEvolutionError] with the
  /// message to show (data-model.md §3). Tighter limits and `required` apply to
  /// new saves only: old entries are never touched.
  Future<void> updateField(Field edited) async {
    final old = await isar.fields.getByTrackerIdFieldNo(edited.trackerId, edited.fieldNo);
    if (old == null) return;
    final typeErr = canChangeType(old.type, edited.type);
    if (typeErr != null) throw FormEvolutionError(typeErr);
    if (old.unit != edited.unit) {
      final hasValues = await fieldHasValues(old.trackerId, old.fieldNo);
      final usedByFormula = old.alias != null && await _usedByFormula(old);
      final unitErr = canChangeUnit(old.unit, edited.unit, hasValues: hasValues, usedByFormula: usedByFormula);
      if (unitErr != null) throw FormEvolutionError(unitErr);
    }
    final dispErr = canChangeDisplayUnit(edited.unit, edited.displayUnit);
    if (dispErr != null) throw FormEvolutionError(dispErr);
    await _write([edited.trackerId], () async {
      edited.id = old.id;
      edited.alias = old.alias;
      await isar.fields.put(edited);
      await _bumpSchema(edited.trackerId);
    });
  }

  Future<bool> _usedByFormula(Field f) async {
    final calc = await isar.fields
        .filter()
        .trackerIdEqualTo(f.trackerId)
        .typeEqualTo(FieldType.calculated)
        .and()
        .archivedAtIsNull()
        .findAll();
    final re = RegExp('(?<![A-Za-z_])${f.alias}(?![A-Za-z_(])');
    return calc.any((c) => c.formula != null && re.hasMatch(c.formula!));
  }

  Future<void> _bumpSchema(int trackerId) async {
    final t = await isar.trackers.get(trackerId);
    if (t == null) return;
    t.schemaVersion++;
    await isar.trackers.put(t);
  }

  /// "Delete" a field: it leaves forms, charts and CSV. Its values stay.
  Future<void> archiveField(int trackerId, int fieldNo) => _setFieldArchived(trackerId, fieldNo, true);
  Future<void> restoreField(int trackerId, int fieldNo) => _setFieldArchived(trackerId, fieldNo, false);

  Future<void> _setFieldArchived(int trackerId, int fieldNo, bool archived) => _write([trackerId], () async {
        final f = await isar.fields.getByTrackerIdFieldNo(trackerId, fieldNo);
        if (f == null) return;
        f.archivedAt = archived ? DateTime.now() : null;
        await isar.fields.put(f);
        await _bumpSchema(trackerId);
      });

  Future<void> renameField(int trackerId, int fieldNo, String label) => _write([trackerId], () async {
        final f = await isar.fields.getByTrackerIdFieldNo(trackerId, fieldNo);
        if (f == null) return;
        f.label = label.trim();
        await isar.fields.put(f);
      });

  Future<void> reorderFields(int trackerId, List<int> fieldNosInOrder) => _write([trackerId], () async {
        for (var i = 0; i < fieldNosInOrder.length; i++) {
          final f = await isar.fields.getByTrackerIdFieldNo(trackerId, fieldNosInOrder[i]);
          if (f == null) continue;
          f.order = i;
          await isar.fields.put(f);
        }
      });

  // ---- delete with undo -----------------------------------------------

  /// Removes the tracker and everything it owns from the database in one
  /// transaction. Files stay on disk until [purge], so [restore] can put it all back.
  Future<DeletedTracker> delete(int id) async {
    late DeletedTracker snap;
    await _write([id], () async {
      final t = (await isar.trackers.get(id))!;
      final fields = await isar.fields.filter().trackerIdEqualTo(id).findAll();
      final entries = await isar.entrys.filter().trackerIdEqualTo(id).findAll();
      final photos = await isar.photos.filter().trackerIdEqualTo(id).findAll();
      final reminders = await isar.reminders.filter().trackerIdEqualTo(id).findAll();
      snap = DeletedTracker(t, fields, entries, photos, reminders);
      await isar.reminders.deleteAll([for (final r in reminders) r.id]);
      await isar.photos.deleteAll([for (final p in photos) p.id]);
      await isar.entrys.deleteAll([for (final e in entries) e.id]);
      await isar.fields.deleteAll([for (final f in fields) f.id]);
      await isar.trackers.delete(id);
    });
    return snap;
  }

  Future<void> restore(DeletedTracker s) => _write([s.tracker.id], () async {
        await isar.trackers.put(s.tracker);
        await isar.fields.putAll(s.fields);
        await isar.entrys.putAll(s.entries);
        await isar.photos.putAll(s.photos);
        await isar.reminders.putAll(s.reminders);
      });

  /// After the undo window: removes the photo files for good.
  Future<void> purge(DeletedTracker s) async {
    if (await isar.trackers.get(s.tracker.id) != null) return; // it was restored
    final dir = await PhotoPaths.dirFor(s.tracker.id);
    if (dir.existsSync()) {
      try {
        await dir.delete(recursive: true);
      } on FileSystemException {
        await PhotoRepository.deleteFiles(s.photos);
      }
    }
  }

  /// Day the tracker was created, for limit streaks.
  static int createdDay(Tracker t) => dayOf(t.createdAt);
}
