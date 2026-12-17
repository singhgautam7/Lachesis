import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/service_providers.dart';
import '../../core/services/settings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/units/units.dart';
import '../../core/utils/day.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/widgets.dart';
import '../home/home_providers.dart';
import 'photo_storage_screen.dart';
import 'settings_pages.dart';

/// Kuber's settings: a short list of pages, each row saying what is set inside.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final photos = ref.watch(photoStatsProvider).valueOrNull;
    final c = context.scheme;

    LachesisRow row(IconData icon, String title, String? sub, String route) =>
        LachesisRow(leading: IconTile(icon), title: title, subtitle: sub, chevron: true, onTap: () => context.push(route));

    return SettingsPage(title: 'Settings', children: [
      SettingsBlock(title: 'Profile', children: [
        LachesisRow(
          leading: const IconTile(Icons.person_outline_rounded),
          title: 'Your name',
          trailing: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 120),
            child: Text(
              s.userName.isEmpty ? 'Not set' : s.userName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant),
            ),
          ),
          chevron: true,
          onTap: () => showLachesisSheet<void>(
            context: context,
            title: 'Your name',
            builder: (_) => _NameEditor(name: s.userName, onSave: ref.read(settingsProvider.notifier).setUserName),
          ),
        ),
      ]),
      SettingsBlock(title: 'Make it yours', children: [
        row(Icons.palette_outlined, 'Look and feel', '${themeName(s)} theme, motion', '/settings/look'),
        row(Icons.tune_rounded, 'Preferences', '${s.unitSystem == UnitSystem.metric ? 'Metric' : 'Imperial'} units, photo quality', '/settings/preferences'),
        row(Icons.notifications_outlined, 'Reminders', s.vibrate ? 'Sound, vibration on' : 'Sound, vibration off', '/settings/reminders'),
      ]),
      SettingsBlock(title: 'Safe and private', children: [
        row(Icons.shield_outlined, 'Privacy and security', s.appLock ? 'App lock on' : 'App lock off', '/settings/security'),
      ]),
      SettingsBlock(title: 'Data', children: [
        row(
          Icons.cloud_sync_rounded,
          'Backup & restore',
          s.lastBackup == null ? 'No backup yet' : 'Last backup: ${relativeDay(dayOf(s.lastBackup!), ref.watch(todayProvider))}',
          '/backup',
        ),
        row(
          Icons.photo_library_outlined,
          'Photo storage',
          photos == null ? null : '${photos.count} ${photos.count == 1 ? 'photo' : 'photos'} · ${formatBytes(photos.bytes)}',
          '/settings/photos',
        ),
        row(Icons.science_outlined, 'Sample data', 'Load or remove example trackers', '/sample'),
        LachesisRow(leading: const IconTile(Icons.delete_sweep_outlined), title: 'Clear all data', subtitle: 'Delete every tracker, entry and photo', chevron: true, onTap: () => _clearAll(context, ref)),
      ]),
    ]);
  }
}

Future<void> _clearAll(BuildContext context, WidgetRef ref) async {
  final ok = await showConfirmDialog(
    context,
    title: 'Clear all data?',
    message: 'Every tracker, entry, photo and reminder on this phone is deleted. This cannot be undone, so back up first if you may want them back. Your settings stay.',
    confirmLabel: 'Clear all',
  );
  if (!ok || !context.mounted) return;
  await ref.read(backupServiceProvider).clearAll();
  if (!context.mounted) return;
  context.go('/');
  showLachesisSnackBar(context, 'All data cleared');
}

class _NameEditor extends StatefulWidget {
  const _NameEditor({required this.name, required this.onSave});

  final String name;
  final Future<void> Function(String) onSave;

  @override
  State<_NameEditor> createState() => _NameEditorState();
}

class _NameEditorState extends State<_NameEditor> {
  late final _ctl = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  void _save() {
    widget.onSave(_ctl.text);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      LachesisField(
        controller: _ctl,
        hint: 'Optional',
        autofocus: true,
        maxLength: 24,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _save(),
      ),
      const SizedBox(height: LachesisSpace.lg),
      AppButton(label: 'Save', fullWidth: true, onPressed: _save),
    ],
  );
}
