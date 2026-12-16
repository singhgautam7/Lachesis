import 'dart:io';
import 'dart:math';

import 'package:image_picker/image_picker.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:isar_community/isar.dart';
import 'package:path/path.dart' as p;

import '../data/photo_repository.dart';
import '../model/photo.dart';

/// `NativeBridge.processPhoto`: `{width, height, bytes, originalBytes, compressed}`, or null on failure.
typedef ProcessPhoto = Future<Map<String, Object?>?> Function(String src, String dest, String thumb,
    {bool keepOriginal});

String randomName() {
  final r = Random.secure();
  return List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
}

/// Picks and processes photos. A processed photo is only *staged*: the file
/// exists but there is no row until the entry is saved with it
/// (`EntryRepository.save(newPhotos:)`). Cancelling the form calls
/// [PhotoRepository.discardStaged]; whatever is left is swept after a day.
class PhotoService {
  PhotoService({required this.processPhoto, required this.keepOriginals, ImagePicker? picker}) : _picker = picker ?? ImagePicker() {
    try {
      final platform = ImagePickerPlatform.instance;
      if (platform is ImagePickerAndroid) platform.useAndroidPhotoPicker = true;
    } catch (_) {}
  }

  final ProcessPhoto processPhoto;
  final bool Function() keepOriginals;
  final ImagePicker _picker;

  /// Up to [limit] photos from the gallery (the system Photo Picker, no permission).
  Future<List<StagedPhoto>> pickFromGallery({required int trackerId, required int fieldNo, required int limit}) async {
    final List<XFile> files;
    if (limit <= 1) {
      final f = await _picker.pickImage(source: ImageSource.gallery);
      files = f == null ? const [] : [f];
    } else {
      files = await _picker.pickMultiImage(limit: limit);
    }
    return _stageAll(files, trackerId, fieldNo, limit);
  }

  Future<StagedPhoto?> takePhoto({required int trackerId, required int fieldNo}) async {
    final f = await _picker.pickImage(source: ImageSource.camera);
    if (f == null) return null;
    return stageFile(File(f.path), trackerId: trackerId, fieldNo: fieldNo);
  }

  /// After the system killed the app behind the camera or picker: stages what it still holds.
  Future<List<StagedPhoto>> recoverLostData({required int trackerId, required int fieldNo, int limit = 10}) async {
    final r = await _picker.retrieveLostData();
    if (r.isEmpty || r.files == null) return const [];
    return _stageAll(r.files!, trackerId, fieldNo, limit);
  }

  Future<List<StagedPhoto>> _stageAll(List<XFile> files, int trackerId, int fieldNo, int limit) async {
    final out = <StagedPhoto>[];
    for (final f in files.take(limit)) {
      final s = await stageFile(File(f.path), trackerId: trackerId, fieldNo: fieldNo);
      if (s != null) out.add(s);
    }
    return out;
  }

  /// Compresses [src] into the tracker's photo folder. Null when processing failed.
  Future<StagedPhoto?> stageFile(File src, {required int trackerId, required int fieldNo, bool isSample = false}) async {
    final dir = await PhotoPaths.dirFor(trackerId);
    await dir.create(recursive: true);
    final base = randomName();
    final name = '$base.jpg', thumb = '${base}_t.jpg';
    final dest = p.join(dir.path, name), thumbPath = p.join(dir.path, thumb);
    Map<String, Object?>? r;
    try {
      r = await processPhoto(src.path, dest, thumbPath, keepOriginal: keepOriginals());
    } catch (_) {
      r = null;
    }
    if (r == null || !File(dest).existsSync() || !File(thumbPath).existsSync()) {
      for (final f in [dest, thumbPath]) {
        try {
          File(f).deleteSync();
        } catch (_) {}
      }
      return null;
    }
    int n(String k) => (r![k] as num?)?.toInt() ?? 0;
    return StagedPhoto(
      trackerId: trackerId,
      fieldNo: fieldNo,
      fileName: name,
      thumbName: thumb,
      width: n('width'),
      height: n('height'),
      bytes: n('bytes'),
      originalBytes: n('originalBytes'),
      isCompressed: r['compressed'] as bool? ?? true,
      isSample: isSample,
    );
  }

  /// Removes files in `photos/` that no row names and are older than [olderThan]
  /// (a crash between the file and the row, or a cancelled form). Returns the count.
  static Future<int> sweepStray(Isar isar, {Duration olderThan = const Duration(days: 1)}) async {
    final root = await PhotoPaths.root();
    if (!root.existsSync()) return 0;
    final known = <String>{};
    for (final ph in await isar.photos.where().findAll()) {
      known
        ..add('${ph.trackerId}/${ph.fileName}')
        ..add('${ph.trackerId}/${ph.thumbName}');
    }
    final cutoff = DateTime.now().subtract(olderThan);
    var removed = 0;
    for (final d in root.listSync().whereType<Directory>()) {
      final tid = p.basename(d.path);
      for (final f in d.listSync().whereType<File>()) {
        if (known.contains('$tid/${p.basename(f.path)}')) continue;
        if (f.lastModifiedSync().isAfter(cutoff)) continue;
        try {
          f.deleteSync();
          removed++;
        } catch (_) {}
      }
    }
    return removed;
  }
}
