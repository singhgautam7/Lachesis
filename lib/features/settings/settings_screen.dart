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
                    title: 'Pure black',
                    subtitle: 'Black background in dark theme',
                    value: s.pureBlack,
                    onChanged: (v) => ThemeRipple.of(context).run(pos(), () => n.setPureBlack(v)),
                  ),
                  Divider(height: 1, color: c.outlineVariant),
                  SwitchRow(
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
              title: 'Keep original photos',
              subtitle: s.keepOriginals ? 'On: photos are kept as taken' : 'Off: compressed to about 400 KB each',
              value: s.keepOriginals,
              onChanged: n.setKeepOriginals,
            ),
            LachesisRow(
              title: 'Photo storage',
              subtitle: photos == null ? null : '${photos.count} ${photos.count == 1 ? 'photo' : 'photos'} · ${formatBytes(photos.bytes)}',
              chevron: true,
              onTap: () => context.push('/settings/photos'),
            ),
          ]),
          const SizedBox(height: LachesisSpace.xl),
          const SectionHeader(label: 'Reminders'),
          LachesisGroup(children: [
            LachesisRow(title: 'Reminder sound', subtitle: 'Set in Android settings', chevron: true, onTap: NativeBridge.openReminderSound),
            SwitchRow(title: 'Vibrate', value: s.vibrate, onChanged: n.setVibrate),
          ]),
          const SizedBox(height: LachesisSpace.xl),
          const SectionHeader(label: 'Privacy'),
          LachesisGroup(children: [
            SwitchRow(
              title: 'App lock',
              subtitle: 'Fingerprint, face or PIN each time Lachesis opens',
              value: s.appLock,
              onChanged: setLock,
            ),
            SwitchRow(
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
