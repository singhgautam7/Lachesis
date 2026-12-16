import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../data/providers.dart';
import '../database/isar_service.dart';
import 'backup_service.dart';
import 'csv_service.dart';
import 'inbox_service.dart';
import 'native_bridge.dart';
import 'photo_service.dart';
import 'preset_service.dart';
import 'sample_data_service.dart';
import 'save_file_service.dart';
import 'settings.dart';
import 'snapshot_service.dart';

final photoServiceProvider = Provider<PhotoService>((ref) => PhotoService(
      processPhoto: NativeBridge.processPhoto,
      keepOriginals: () => ref.read(settingsProvider).keepOriginals,
    ));

final inboxServiceProvider = Provider<InboxService>((ref) => InboxService(
      readInbox: NativeBridge.readInbox,
      ackInbox: NativeBridge.ackInbox,
      entries: ref.read(entryRepositoryProvider),
    ));

final presetServiceProvider = Provider<PresetService>((ref) => PresetService());

final saveFileServiceProvider = Provider<SaveFileService>((ref) => const SaveFileService());

final csvServiceProvider =
    Provider<CsvService>((ref) => CsvService(ref.watch(isarProvider), ref.read(lockGateProvider.notifier)));

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(
    isar: ref.watch(isarProvider),
    prefs: ref.watch(sharedPreferencesProvider),
    revisions: ref.watch(revisionsProvider),
    appVersion: _appVersion,
    afterRestore: () async {
      ref.read(settingsProvider.notifier).reload();
      await ref.read(snapshotServiceProvider).flush(force: true);
    },
  );
});

final sampleDataServiceProvider = Provider<SampleDataService>((ref) => SampleDataService(
      isar: ref.watch(isarProvider),
      trackers: ref.read(trackerRepositoryProvider),
      entries: ref.read(entryRepositoryProvider),
      photos: ref.read(photoServiceProvider),
      presets: ref.read(presetServiceProvider),
      revisions: ref.watch(revisionsProvider),
      onWrite: () => ref.read(snapshotServiceProvider).schedule(),
    ));

String _appVersion = '1.0.0';

/// Reads the version once, at start. Backups carry it in their manifest.
Future<void> loadAppVersion() async {
  try {
    _appVersion = (await PackageInfo.fromPlatform()).version;
  } catch (_) {}
}
