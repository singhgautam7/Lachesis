import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/motion/motion.dart';
import '../../core/services/native_bridge.dart';
import '../../core/services/settings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/units/units.dart';
import '../../shared/widgets/widgets.dart';
import '../lock/auth.dart';
import '../lock/lock_host.dart';
import 'photo_storage_screen.dart';
import 'ripple_tap.dart';

/// Look, units, photos, reminders, privacy.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    final c = context.scheme;
    final photos = ref.watch(photoStatsProvider).valueOrNull;

    Future<void> setLock(bool on) async {
      final ok = await holdLock(() => authenticate(on ? 'Turn on app lock' : 'Turn off app lock'));
      if (!context.mounted) return;
      if (!ok) {
        final m = authFailureMessage;
        if (m != null) showLachesisSnackBar(context, m, isError: true);
        return;
      }
      await n.setAppLock(on);
      ref.read(appLockedProvider.notifier).state = false;
    }

    return LachesisScaffold(
      header: LachesisHeader(title: 'Settings', onBack: () => context.pop()),
      body: ListView(
        padding: EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 0, LachesisSpace.screenMargin, LachesisSpace.xl + MediaQuery.viewPaddingOf(context).bottom),
        children: [
          LachesisScaffold.gap(),
          const SectionHeader(label: 'You'),
          LachesisGroup(children: [
            LachesisRow(
              leading: const IconTile(Icons.person_outline_rounded),
              title: 'Your name',
              subtitle: s.userName.isEmpty ? 'Not set' : s.userName,
              chevron: true,
              onTap: () => _editName(context, s.userName, n.setUserName),
            ),
          ]),
          const SizedBox(height: LachesisSpace.xl),
          const SectionHeader(label: 'Look'),
          RippleTap(
            builder: (pos) => LachesisCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('THEME', style: LachesisType.label.copyWith(color: c.onSurfaceVariant)),
                        const SizedBox(height: LachesisSpace.sm),
                        SegmentedToggle<ThemeMode>(
                          options: const [(ThemeMode.light, 'Light'), (ThemeMode.dark, 'Dark'), (ThemeMode.system, 'System')],
                          selected: s.themeMode,
                          onChanged: (m) => ThemeRipple.of(context).run(pos(), () => n.setThemeMode(m)),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: c.outlineVariant),
                  SwitchRow(
                    leading: const IconTile(Icons.dark_mode_outlined),
                    title: 'Pure black',
                    subtitle: 'Black background in dark theme',
                    value: s.pureBlack,
                    onChanged: (v) => ThemeRipple.of(context).run(pos(), () => n.setPureBlack(v)),
                  ),
                  Divider(height: 1, color: c.outlineVariant),
                  SwitchRow(
                    leading: const IconTile(Icons.animation_rounded),
                    title: 'Reduce motion',
                    subtitle: 'Cross-fades instead of movement',
                    value: s.reduceMotion,
                    onChanged: n.setReduceMotion,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: LachesisSpace.xl),
          const SectionHeader(label: 'Units'),
          LachesisCard(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SegmentedToggle<UnitSystem>(
                  options: const [(UnitSystem.metric, 'Metric'), (UnitSystem.imperial, 'Imperial')],
                  selected: s.unitSystem,
                  onChanged: n.setUnitSystem,
                ),
                const SizedBox(height: LachesisSpace.sm),
                Text('Changes how values show. Saved values are not converted.', style: LachesisType.caption.copyWith(color: c.onSurfaceVariant)),
              ],
            ),
          ),
          const SizedBox(height: LachesisSpace.xl),
          const SectionHeader(label: 'Photos'),
          LachesisGroup(children: [
            SwitchRow(
              leading: const IconTile(Icons.high_quality_outlined),
              title: 'Keep original photos',
              subtitle: s.keepOriginals ? 'On: photos are kept as taken' : 'Off: compressed to about 400 KB each',
              value: s.keepOriginals,
              onChanged: n.setKeepOriginals,
            ),
            LachesisRow(
              leading: const IconTile(Icons.photo_library_outlined),
              title: 'Photo storage',
              subtitle: photos == null ? null : '${photos.count} ${photos.count == 1 ? 'photo' : 'photos'} · ${formatBytes(photos.bytes)}',
              chevron: true,
              onTap: () => context.push('/settings/photos'),
            ),
          ]),
          const SizedBox(height: LachesisSpace.xl),
          const SectionHeader(label: 'Reminders'),
          LachesisGroup(children: [
            LachesisRow(leading: const IconTile(Icons.music_note_outlined), title: 'Reminder sound', subtitle: 'Set in Android settings', chevron: true, onTap: NativeBridge.openReminderSound),
            SwitchRow(leading: const IconTile(Icons.vibration_rounded), title: 'Vibrate', value: s.vibrate, onChanged: n.setVibrate),
          ]),
          const SizedBox(height: LachesisSpace.xl),
          const SectionHeader(label: 'Privacy'),
          LachesisGroup(children: [
            SwitchRow(
              leading: const IconTile(Icons.fingerprint_rounded),
              title: 'App lock',
              subtitle: 'Fingerprint, face or PIN each time Lachesis opens',
              value: s.appLock,
              onChanged: setLock,
            ),
            SwitchRow(
              leading: const IconTile(Icons.visibility_off_outlined),
              title: 'Hide values in recents',
              subtitle: 'Hides the app switcher preview',
              value: s.hideInRecents,
              onChanged: n.setHideInRecents,
            ),
          ]),
        ],
      ),
    );
  }
}

Future<void> _editName(BuildContext context, String name, Future<void> Function(String) save) async {
  final ctl = TextEditingController(text: name);
  final v = await showLachesisDialog<String>(
    context: context,
    title: 'Your name',
    content: LachesisField(controller: ctl, hint: 'Optional', autofocus: true, textCapitalization: TextCapitalization.words),
    actions: (c) => [
      AppButton(label: 'Cancel', type: AppButtonType.text, medium: true, onPressed: () => Navigator.of(c).pop()),
      AppButton(label: 'Save', medium: true, onPressed: () => Navigator.of(c).pop(ctl.text)),
    ],
  );
  ctl.dispose();
  if (v != null) await save(v);
}
