import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;

import '../../core/data/providers.dart';
import '../../core/model/tracker.dart';
import '../../core/services/backup_service.dart';
import '../../core/services/service_providers.dart';
import '../../core/services/settings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/day.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/insets.dart';
import '../../shared/widgets/widgets.dart';
import '../lock/lock_host.dart';

/// Trackers and entries on this phone, for the Backup card.
final backupStatsProvider = FutureProvider.autoDispose<({int trackers, int entries})>((ref) async {
  final repo = ref.read(trackerRepositoryProvider);
  final entries = ref.read(entryRepositoryProvider);
  final all = [...await repo.active(), ...await repo.archived()];
  var n = 0;
  for (final t in all) {
    n += await entries.count(t.id);
  }
  return (trackers: all.length, entries: n);
});

final csvRowsProvider = FutureProvider.autoDispose.family<int, int>((ref, id) => ref.read(entryRepositoryProvider).count(id));

String _n(int n, String one, [String? many]) => '$n ${n == 1 ? one : (many ?? '${one}s')}';

enum _Phase { idle, exporting, restoring }

class _Outcome {
  const _Outcome.ok(this.text)
      : ok = true,
        title = 'Restored';
  const _Outcome.fail(this.title, this.text) : ok = false;
  final bool ok;
  final String title, text;
}

/// Export, restore and CSV.
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  _Phase _phase = _Phase.idle;
  double _progress = 0;
  _Outcome? _outcome;

  Future<bool> _export() async {
    setState(() {
      _phase = _Phase.exporting;
      _progress = 0;
    });
    try {
      final file = await ref.read(backupServiceProvider).export(onProgress: (v) {
        if (mounted) setState(() => _progress = v);
      });
      final saved = await holdLock(() => ref.read(saveFileServiceProvider).saveFile(file, p.basename(file.path), mimeType: 'application/zip'));
      try {
        await file.delete();
      } catch (_) {}
      if (saved) {
        await ref.read(settingsProvider.notifier).setLastBackup(DateTime.now());
        if (mounted) showLachesisSnackBar(context, 'Backup saved');
      }
      return saved;
    } catch (_) {
      if (mounted) showLachesisSnackBar(context, "Couldn't make the backup. Check there is room on the phone.", isError: true);
      return false;
    } finally {
      if (mounted) setState(() => _phase = _Phase.idle);
    }
  }

  Future<void> _restore() async {
    final picked = await holdLock(() => FilePicker.pickFile(dialogTitle: 'Choose a Lachesis backup'));
    final path = picked?.path;
    if (path == null || !mounted) return;
    final svc = ref.read(backupServiceProvider);
    final file = File(path);
    BackupInfo info;
    try {
      info = await svc.inspect(file);
    } on BackupTooNewException catch (e) {
      setState(() => _outcome = _Outcome.fail(
          "Can't restore this file", 'It was made by Lachesis ${e.backupAppVersion}, which is newer than this app. Update Lachesis, then try again.'));
      return;
    } on BackupException catch (e) {
      setState(() => _outcome = _Outcome.fail("Can't restore this file", e.message));
      return;
    } catch (_) {
      setState(() => _outcome = const _Outcome.fail("Can't restore this file", 'It is not a Lachesis backup, or it is damaged.'));
      return;
    }
    if (!mounted) return;
    while (true) {
      final choice = await _confirm(p.basename(path), info);
      if (!mounted || choice == null) return;
      if (choice == 'export') {
        await _export();
        continue;
      }
      break;
    }
    setState(() => _phase = _Phase.restoring);
    try {
      final r = await svc.restoreFile(file);
      ref.read(lockGateProvider.notifier).relockAll();
      ref.invalidate(backupStatsProvider);
      if (mounted) {
        setState(() => _outcome = _Outcome.ok(
            '${_n(r.trackers, 'tracker')}, ${_n(r.entries, 'entry', 'entries')} and ${_n(r.photos, 'photo')} are back.'));
      }
    } on BackupException catch (e) {
      if (mounted) setState(() => _outcome = _Outcome.fail("Can't restore this file", '${e.message} Nothing on this phone was changed.'));
    } catch (_) {
      if (mounted) setState(() => _outcome = const _Outcome.fail('Restore failed', 'Something went wrong. Nothing on this phone was changed.'));
    } finally {
      if (mounted) setState(() => _phase = _Phase.idle);
    }
  }

  Future<String?> _confirm(String name, BackupInfo info) {
    return showLachesisSheet<String>(
      context: context,
      title: 'Restore this backup?',
      builder: (sheet) {
        final c = sheet.scheme;
        final d = dayOf(info.createdAt);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LachesisCard(
              child: Row(
                children: [
                  Icon(Icons.folder_zip_rounded, size: 24, color: c.primary),
                  const SizedBox(width: LachesisSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: LachesisType.menu.copyWith(color: c.onSurface)),
                        Text(
                          'Made with v${info.appVersion} · ${formatDay(d)} · ${_n(info.counts.trackers, 'tracker')}',
                          style: LachesisType.caption.copyWith(color: c.onSurfaceVariant),
                        ),
                        Text(
                          '${_n(info.counts.entries, 'entry', 'entries')} · ${_n(info.counts.photos, 'photo')}',
                          style: LachesisType.caption.copyWith(color: c.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: LachesisSpace.lg),
            Text(
              'This replaces everything on this phone with the backup. Entries added since ${formatDay(d)} will be lost. Export a backup first if you are not sure.',
              style: LachesisType.body.copyWith(color: c.onSurfaceVariant),
            ),
            const SizedBox(height: LachesisSpace.xl),
            AppButton(label: 'Replace and restore', type: AppButtonType.danger, filled: true, fullWidth: true, onPressed: () => Navigator.of(sheet).pop('restore')),
            const SizedBox(height: LachesisSpace.sm),
            AppButton(label: 'Export a backup first', type: AppButtonType.outline, fullWidth: true, onPressed: () => Navigator.of(sheet).pop('export')),
          ],
        );
      },
    );
  }

  Future<void> _csv(Tracker t) async {
    try {
      final text = await ref.read(csvServiceProvider).build(t.id, ref.read(unitSystemProvider));
      final name = '${t.name.replaceAll(RegExp(r'[^A-Za-z0-9 _-]'), '').trim().replaceAll(' ', '-')}.csv';
      final ok = await holdLock(() => ref.read(saveFileServiceProvider).saveBytes(name.length > 4 ? name : 'Lachesis.csv', utf8.encode(text), mimeType: 'text/csv'));
      if (ok && mounted) showLachesisSnackBar(context, 'CSV saved');
    } catch (_) {
      if (mounted) showLachesisSnackBar(context, t.isLocked ? 'Unlock ${t.name} first, then export it.' : "Couldn't make the CSV.", isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scheme;
    final last = ref.watch(settingsProvider.select((s) => s.lastBackup));
    final stats = ref.watch(backupStatsProvider).valueOrNull;
    final trackers = ref.watch(trackersProvider).valueOrNull ?? const <Tracker>[];
    final busy = _phase != _Phase.idle;
    final o = _outcome;

    Widget body;
    if (o != null) {
      body = _Result(outcome: o, onDone: () {
        if (o.ok) {
          context.go('/');
        } else {
          setState(() => _outcome = null);
        }
      });
    } else if (_phase == _Phase.restoring) {
      body = const Center(child: LoadingView(label: 'Restoring'));
    } else {
      body = ListView(
        padding: EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 0, LachesisSpace.screenMargin, navBarBottomPadding(context)),
        children: [
          LachesisScaffold.gap(),
          const SectionHeader(label: 'Backup'),
          LachesisCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Everything in one zip', style: LachesisType.title.copyWith(color: c.onSurface)),
                const SizedBox(height: 2),
                stats == null
                    ? const Skeleton(width: 180, height: 14)
                    : Text('${_n(stats.trackers, 'tracker')} · ${_n(stats.entries, 'entry', 'entries')} · photos included',
                        style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant)),
                const SizedBox(height: 14),
                if (_phase == _Phase.exporting) ...[
                  ThreadProgress(percent: (_progress * 100).clamp(0, 100), endKnot: false, semanticLabel: 'Exporting'),
                  const SizedBox(height: LachesisSpace.sm),
                ],
                AppButton(label: 'Export backup', icon: Icons.download_rounded, medium: true, fullWidth: true, isLoading: _phase == _Phase.exporting, onPressed: busy ? null : _export),
                if (last != null) ...[
                  const SizedBox(height: 10),
                  Text('Last backup: ${formatDay(dayOf(last))}', style: LachesisType.small.copyWith(color: c.onSurfaceVariant)),
                ],
              ],
            ),
          ),
          const SizedBox(height: LachesisSpace.xl),
          const SectionHeader(label: 'Restore'),
          LachesisGroup(children: [
            LachesisRow(
              leading: _tile(context, 'blue', Icons.upload_file_rounded),
              title: 'Restore from a zip',
              subtitle: 'Replaces what is on this phone',
              chevron: true,
              onTap: busy ? null : _restore,
            ),
          ]),
          if (trackers.isNotEmpty) ...[
            const SizedBox(height: LachesisSpace.xl),
            const SectionHeader(label: 'CSV per tracker'),
            LachesisGroup(children: [
              for (final t in trackers) _CsvRow(key: ValueKey(t.id), tracker: t, onTap: busy ? null : () => _csv(t)),
            ]),
          ],
        ],
      );
    }
    return LachesisScaffold(header: LachesisHeader(title: 'Backup & restore', onBack: () => context.pop()), body: body);
  }

  static Widget _tile(BuildContext context, String name, IconData icon) {
    final (bg, fg) = context.colors.tile(name);
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(color: bg, borderRadius: LachesisShape.mediumR),
      child: Icon(icon, size: 22, color: fg),
    );
  }
}

class _CsvRow extends ConsumerWidget {
  const _CsvRow({required this.tracker, required this.onTap, super.key});

  final Tracker tracker;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(csvRowsProvider(tracker.id)).valueOrNull;
    final c = context.scheme;
    return LachesisRow(
      tile: (icon: tracker.icon, color: tracker.color),
      title: tracker.name,
      subtitle: tracker.isLocked ? 'Locked' : (rows == null ? null : _n(rows, 'row')),
      trailing: Icon(tracker.isLocked ? Icons.lock_rounded : Icons.download_rounded, size: 20, color: tracker.isLocked ? c.onSurfaceVariant : c.primary),
      onTap: onTap,
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({required this.outcome, required this.onDone});

  final _Outcome outcome;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final c = context.scheme;
    final ok = outcome.ok;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(LachesisSpace.screenMargin),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(color: ok ? c.secondaryContainer : c.errorContainer, borderRadius: BorderRadius.circular(ok ? 999 : 24)),
              child: Icon(ok ? Icons.check_rounded : Icons.error_rounded, size: 36, color: ok ? c.onSecondaryContainer : c.onErrorContainer),
            ),
            const SizedBox(height: LachesisSpace.md),
            Text(outcome.title, textAlign: TextAlign.center, style: LachesisType.headerTitle.copyWith(color: c.onSurface)),
            const SizedBox(height: LachesisSpace.sm),
            Text(outcome.text, textAlign: TextAlign.center, style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant)),
            const SizedBox(height: LachesisSpace.xl),
            AppButton(label: ok ? 'Open Home' : 'Back', medium: true, type: ok ? AppButtonType.primary : AppButtonType.tonal, onPressed: onDone),
          ],
        ),
      ),
    );
  }
}
