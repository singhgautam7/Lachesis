import 'dart:io';

import 'package:isar_community/isar.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../model/entry.dart';
import '../model/photo.dart';
import 'revisions.dart';

/// Where photo files live: `<documents>/photos/<trackerId>/`.
abstract final class PhotoPaths {
  /// Tests point this at a temp folder.
  static Directory? documentsOverride;

  static Future<Directory> documents() async => documentsOverride ?? await getApplicationDocumentsDirectory();
  static Future<Directory> root() async => Directory(p.join((await documents()).path, 'photos'));
  static Future<Directory> dirFor(int trackerId) async =>
      Directory(p.join((await root()).path, '$trackerId'));
  static Future<File> file(int trackerId, String name) async =>
      File(p.join((await dirFor(trackerId)).path, name));
}

/// A photo that has been processed to disk but has no row yet. It is committed
/// only when the entry is saved.
class StagedPhoto {
  const StagedPhoto({
    required this.trackerId,
    required this.fieldNo,
    required this.fileName,
    required this.thumbName,
    this.width = 0,
    this.height = 0,
    this.bytes = 0,
    this.originalBytes = 0,
    this.isCompressed = true,
    this.isSample = false,
  });
  final int trackerId, fieldNo;
  final String fileName, thumbName;
  final int width, height, bytes, originalBytes;
  final bool isCompressed, isSample;

  Photo toPhoto(int entryId) => Photo()
    ..entryId = entryId
    ..trackerId = trackerId
    ..fieldNo = fieldNo
    ..fileName = fileName
    ..thumbName = thumbName
    ..width = width
    ..height = height
    ..bytes = bytes
    ..originalBytes = originalBytes
    ..isCompressed = isCompressed
    ..isSample = isSample;
}

class PhotoRepository {
  PhotoRepository(this.isar, this.gate);
  final Isar isar;
  final LockGate gate;

  Future<List<Photo>> forEntry(int entryId) async {
    final list = await isar.photos.filter().entryIdEqualTo(entryId).sortByCreatedAt().findAll();
    // A locked tracker's photos are not handed out.
    return [for (final ph in list) if (gate.canRead(ph.trackerId)) ph];
  }

  /// Newest entry first. The photo's own date is when it was added, which is
  /// wrong for entries logged for a past day.
  Future<List<Photo>> forTracker(int trackerId, {int? fieldNo}) async {
    if (!gate.canRead(trackerId)) return const [];
    final q = isar.photos.filter().trackerIdEqualTo(trackerId);
    final r = fieldNo == null ? q : q.and().fieldNoEqualTo(fieldNo);
    final list = await r.findAll();
    if (list.length < 2) return list;
    final entries = await isar.entrys.getAll([for (final ph in list) ph.entryId]);
    final at = {for (final e in entries) if (e != null) e.id: e.timestamp};
    final none = DateTime(0);
    return list..sort((a, b) {
      final c = (at[b.entryId] ?? none).compareTo(at[a.entryId] ?? none);
      return c != 0 ? c : a.id.compareTo(b.id);
    });
  }

  /// entryId -> photo count, one query, locked trackers left out. For rows that only show a count.
  Future<Map<int, int>> countsByEntry() async {
    final list = await isar.photos.where().findAll();
    final m = <int, int>{};
    for (final ph in list) {
      if (gate.canRead(ph.trackerId)) m.update(ph.entryId, (n) => n + 1, ifAbsent: () => 1);
    }
    return m;
  }

  Stream<void> watchEntry(int entryId) =>
      isar.photos.filter().entryIdEqualTo(entryId).watchLazy(fireImmediately: true);

  Future<File> file(Photo ph) => PhotoPaths.file(ph.trackerId, ph.fileName);

  /// The thumbnail, or the full photo when the thumbnail is gone.
  Future<File> thumb(Photo ph) async {
    final t = await PhotoPaths.file(ph.trackerId, ph.thumbName);
    return t.existsSync() ? t : file(ph);
  }

  static Future<void> deleteFiles(Iterable<Photo> photos) async {
    for (final ph in photos) {
      for (final n in [ph.fileName, ph.thumbName]) {
        try {
          final f = await PhotoPaths.file(ph.trackerId, n);
          if (f.existsSync()) await f.delete();
        } catch (_) {}
      }
    }
  }

  static Future<void> discardStaged(Iterable<StagedPhoto> staged) =>
      deleteFiles([for (final s in staged) s.toPhoto(0)]);
}
