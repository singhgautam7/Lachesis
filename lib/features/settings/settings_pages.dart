import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/native_bridge.dart';
import '../../core/services/settings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/units/units.dart';
import '../../core/utils/insets.dart';
import '../../shared/widgets/widgets.dart';
import '../lock/auth.dart';
import '../lock/lock_host.dart';

/// What the theme row calls the current colours.
String themeName(SettingsState s) => s.look.seed == null ? s.family.label : 'Wallpaper';

String _modeName(ThemeMode m) => switch (m) {
  ThemeMode.light => 'Light',
  ThemeMode.dark => 'Dark',
  ThemeMode.system => 'System',
};

/// The frame of Settings and its pages.
class SettingsPage extends StatelessWidget {
  const SettingsPage({required this.title, required this.children, super.key});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LachesisScaffold(
    header: LachesisHeader(title: title, onBack: () => Navigator.of(context).maybePop()),
    body: ListView(
      padding: EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 0, LachesisSpace.screenMargin, systemNavBarInset(context) + LachesisSpace.xl),
      children: [LachesisScaffold.gap(), ...children],
    ),
  );
}

/// A heading, its rows in one card, then the gap to the next block. More uses it too.
class SettingsBlock extends StatelessWidget {
  const SettingsBlock({required this.children, this.title, super.key});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: LachesisSpace.sectionGap),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [if (title != null) SectionHeader(label: title!), LachesisGroup(children: children)],
    ),
  );
}

class LookScreen extends ConsumerWidget {
  const LookScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    return SettingsPage(title: 'Look and feel', children: [
      SettingsBlock(children: [
        LachesisRow(
          leading: const IconTile(Icons.contrast_rounded),
          title: 'Theme',
          subtitle: '${themeName(s)} · ${_modeName(s.themeMode)}',
          chevron: true,
          onTap: () => context.push('/settings/theme'),
        ),
        SwitchRow(
          leading: const IconTile(Icons.animation_rounded),
          title: 'Reduce motion',
          subtitle: 'Cross-fades instead of movement',
          value: s.reduceMotion,
          onChanged: ref.read(settingsProvider.notifier).setReduceMotion,
        ),
      ]),
    ]);
  }
}

class PreferencesScreen extends ConsumerWidget {
  const PreferencesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    return SettingsPage(title: 'Preferences', children: [
      SettingsBlock(title: 'Units', children: [
        LachesisRow(
          leading: const IconTile(Icons.straighten_rounded),
          title: 'Units',
          subtitle: 'Weight, length, distance and more',
          trailing: Text(
            s.unitSystem == UnitSystem.metric ? 'Metric' : 'Imperial',
            style: LachesisType.bodySmall.copyWith(color: context.scheme.onSurfaceVariant),
          ),
          chevron: true,
          onTap: () => showUnitsSheet(context, s.unitSystem, n.setUnitSystem),
        ),
      ]),
      SettingsBlock(title: 'Photos', children: [
        SwitchRow(
          leading: const IconTile(Icons.high_quality_outlined),
          title: 'Keep original photos',
          subtitle: s.keepOriginals ? 'On: photos are kept as taken' : 'Off: compressed to about 400 KB each',
          value: s.keepOriginals,
          onChanged: n.setKeepOriginals,
        ),
      ]),
    ]);
  }
}

/// Metric or imperial, picked like Kuber's currency.
Future<void> showUnitsSheet(BuildContext context, UnitSystem current, ValueChanged<UnitSystem> onPick) => showLachesisSheet<void>(
  context: context,
  title: 'Units',
  builder: (sheet) {
    final c = sheet.scheme;
    LachesisRow row(UnitSystem u, String sign, String name, String sub) => LachesisRow(
      leading: IconTile.text(sign),
      title: name,
      subtitle: sub,
      trailing: u == current ? Icon(Icons.check_rounded, size: 20, color: c.primary, semanticLabel: 'Selected') : null,
      onTap: () {
        onPick(u);
        Navigator.of(sheet).pop();
      },
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LachesisGroup(children: [
          row(UnitSystem.metric, 'kg', 'Metric', 'Kilograms, centimetres, litres'),
          row(UnitSystem.imperial, 'lb', 'Imperial', 'Pounds, inches, fluid ounces'),
        ]),
        const SizedBox(height: LachesisSpace.md),
        Text('Only how values show. What you saved stays the same.', style: LachesisType.caption.copyWith(color: c.onSurfaceVariant)),
      ],
    );
  },
);

class ReminderSettingsScreen extends ConsumerWidget {
  const ReminderSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SettingsPage(title: 'Reminders', children: [
    SettingsBlock(children: [
      const LachesisRow(
        leading: IconTile(Icons.music_note_outlined),
        title: 'Reminder sound',
        subtitle: 'Set in Android settings',
        chevron: true,
        onTap: NativeBridge.openReminderSound,
      ),
      SwitchRow(
        leading: const IconTile(Icons.vibration_rounded),
        title: 'Vibrate',
        value: ref.watch(settingsProvider.select((s) => s.vibrate)),
        onChanged: ref.read(settingsProvider.notifier).setVibrate,
      ),
    ]),
  ]);
}

class SecurityScreen extends ConsumerWidget {
  const SecurityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);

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

    return SettingsPage(title: 'Privacy and security', children: [
      SettingsBlock(children: [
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
    ]);
  }
}
