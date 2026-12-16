import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/motion/motion.dart';
import '../../core/services/settings.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/widgets.dart';
import 'ripple_tap.dart';
import 'settings_pages.dart';

/// The wallpaper colour, asked for again each time the page opens. Null below Android 12.
final _wallpaperProvider = FutureProvider.autoDispose<int?>((ref) => ref.read(settingsProvider.notifier).refreshWallpaper());

/// Kuber's Theme page: light and dark, surfaces, the colour families, the wallpaper, a preview.
class ThemeScreen extends ConsumerWidget {
  const ThemeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    final c = context.scheme;
    final light = s.themeMode == ThemeMode.light;
    final brightness = switch (s.themeMode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system => MediaQuery.platformBrightnessOf(context),
    };
    final wallpaper = ref.watch(_wallpaperProvider).valueOrNull;
    final look = s.look;

    ColorScheme scheme({ThemeFamily? family, bool? expressive, Color? seed}) => AppTheme.scheme((
      family: family ?? s.family,
      expressive: expressive ?? s.expressive,
      pureBlack: s.pureBlack,
      seed: seed,
    ), brightness);

    return RippleTap(
      builder: (pos) {
        void change(Future<void> Function() apply) => ThemeRipple.of(context).run(pos(), apply);
        return SettingsPage(title: 'Theme', children: [
          SegmentedToggle<ThemeMode>(
            options: const [(ThemeMode.light, 'Light'), (ThemeMode.dark, 'Dark'), (ThemeMode.system, 'System')],
            selected: s.themeMode,
            onChanged: (m) => change(() => n.setThemeMode(m)),
          ),
          const SizedBox(height: LachesisSpace.lg),
          LachesisGroup(children: [
            SwitchRow(
              leading: _Swatch([scheme(expressive: true, seed: look.seed).surfaceContainerHigh, scheme(expressive: false).surfaceContainerHigh]),
              title: 'Expressive colours',
              subtitle: 'Backgrounds take a tint of the theme',
              value: s.expressive,
              onChanged: (v) => change(() => n.setExpressive(v)),
            ),
            Opacity(
              opacity: light ? 0.38 : 1,
              child: SwitchRow(
                leading: _Swatch([AppTheme.pureBlack.colorScheme.surface]),
                title: 'Pure black',
                subtitle: 'Black background in dark theme',
                value: s.pureBlack && !light,
                onChanged: light ? null : (v) => change(() => n.setPureBlack(v)),
              ),
            ),
          ]),
          const SizedBox(height: LachesisSpace.sectionGap),
          const SectionHeader(label: 'Colours'),
          CardPairs(children: [
            for (final f in ThemeFamily.values)
              _FamilyCard(
                family: f,
                scheme: scheme(family: f),
                selected: look.seed == null && f == s.family,
                onTap: () => change(() => n.setFamily(f)),
              ),
          ]),
          const SizedBox(height: LachesisSpace.lg),
          LachesisCard(
            padding: EdgeInsets.zero,
            selected: look.seed != null,
            child: Opacity(
              opacity: wallpaper == null ? 0.38 : 1,
              child: SwitchRow(
                leading: wallpaper == null
                    ? const IconTile(Icons.wallpaper_rounded)
                    : _Swatch([scheme(seed: Color(wallpaper)).primary, scheme(seed: Color(wallpaper)).primaryContainer]),
                title: 'From your wallpaper',
                subtitle: 'Android 12 and later',
                value: look.seed != null,
                onChanged: wallpaper == null ? null : (v) => change(() => n.setWallpaper(v)),
              ),
            ),
          ),
          const SizedBox(height: LachesisSpace.sectionGap),
          const SectionHeader(label: 'Preview'),
          LachesisCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('DAYS SINCE LAST HAIRCUT', style: LachesisType.label.copyWith(color: c.onSurfaceVariant)),
                Text.rich(TextSpan(children: [
                  TextSpan(text: '20', style: LachesisType.hero(40).copyWith(color: c.onSurface)),
                  TextSpan(text: ' days', style: LachesisType.body.copyWith(color: c.onSurfaceVariant)),
                ])),
                const SizedBox(height: LachesisSpace.sm),
                const LachesisProgress(percent: 71),
                const SizedBox(height: LachesisSpace.sm),
                Text('Due in 8 days', style: LachesisType.titleSmall.copyWith(color: c.tertiary)),
                const SizedBox(height: LachesisSpace.lg),
                Row(spacing: LachesisSpace.sm, children: [
                  AppButton(label: 'Primary', medium: true, onPressed: () {}),
                  AppButton(label: 'Outlined', type: AppButtonType.outline, medium: true, onPressed: () {}),
                ]),
              ],
            ),
          ),
        ]);
      },
    );
  }
}

/// One or two colours in the 40 dp slot of a row.
class _Swatch extends StatelessWidget {
  const _Swatch(this.colors);

  final List<Color> colors;

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(borderRadius: LachesisShape.mediumR, border: Border.all(color: context.scheme.outlineVariant)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (final v in colors) Expanded(child: ColoredBox(color: v))],
    ),
  );
}

class _FamilyCard extends StatelessWidget {
  const _FamilyCard({required this.family, required this.scheme, required this.selected, required this.onTap});

  final ThemeFamily family;
  final ColorScheme scheme;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.scheme;
    Widget dot(Color v) => Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(color: v, shape: BoxShape.circle, border: Border.all(color: c.outlineVariant)),
    );
    return LachesisCard(
      selected: selected,
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(spacing: 6, children: [dot(scheme.primary), dot(scheme.primaryContainer), dot(scheme.surfaceContainerHigh)]),
          const SizedBox(height: LachesisSpace.md),
          Text(family.label, style: LachesisType.title.copyWith(color: c.onSurface)),
          Text(family.blurb, style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant)),
        ],
      ),
    );
  }
}
