import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/providers.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/insets.dart';
import '../../shared/widgets/widgets.dart';
import 'about_screen.dart';
import 'app_mark.dart';

/// More: settings, tools, data, about.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.scheme;
    final tint = context.colors;
    final archived = ref.watch(archivedTrackersProvider.select((v) => v.valueOrNull?.length));
    final version = ref.watch(appVersionProvider).valueOrNull ?? '1.0.0';

    Widget tile(String name, IconData icon) {
      final (bg, fg) = tint.tile(name);
      return Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: bg, borderRadius: LachesisShape.mediumR),
        child: Icon(icon, size: 22, color: fg),
      );
    }

    LachesisRow row(String color, IconData icon, String title, String sub, String route) =>
        LachesisRow(leading: tile(color, icon), title: title, subtitle: sub, chevron: true, onTap: () => context.push(route));

    return LachesisScaffold(
      header: LachesisHeader(
        title: 'More',
        actions: [AppIconButton(icon: Icons.search_rounded, semanticLabel: 'Search', onPressed: () => context.push('/search'))],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: LachesisSpace.screenMargin),
        children: [
          LachesisScaffold.gap(),
          LachesisCard(
            onTap: () => context.push('/settings'),
            child: Row(
              children: [
                const AppMark(),
                const SizedBox(width: LachesisSpace.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Settings', style: LachesisType.title.copyWith(color: c.onSurface)),
                      Text('Name, look, units, photos, reminders, lock', style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: 20, color: c.onSurfaceVariant),
              ],
            ),
          ),
          const SizedBox(height: LachesisSpace.xl),
          const SectionHeader(label: 'Tools'),
          LachesisGroup(children: [
            row('blue', Icons.widgets_rounded, 'Widgets', 'Counters, days since, countdowns', '/widgets'),
            row(
              'amber',
              Icons.archive_rounded,
              'Archived trackers',
              (archived ?? 0) == 0 ? 'None yet, entries are always kept' : '$archived ${archived == 1 ? 'tracker' : 'trackers'}, entries kept',
              '/archived',
            ),
          ]),
          const SizedBox(height: LachesisSpace.xl),
          const SectionHeader(label: 'Data'),
          LachesisGroup(children: [
            row('teal', Icons.cloud_download_rounded, 'Backup & restore', 'Zip with photos, CSV per tracker', '/backup'),
            row('orange', Icons.science_rounded, 'Sample data', 'Load or remove example trackers', '/sample'),
          ]),
          const SizedBox(height: LachesisSpace.xl),
          const SectionHeader(label: 'Help'),
          LachesisGroup(children: [
            row('blue', Icons.help_rounded, 'How to use', 'Every tracker type and feature', '/how-to-use'),
            row('purple', Icons.functions_rounded, 'Calculated fields guide', 'BMI, weekly change, worked examples', '/guide'),
          ]),
          const SizedBox(height: LachesisSpace.xl),
          const SectionHeader(label: 'About'),
          LachesisGroup(children: [
            row('green', Icons.shield_rounded, 'Privacy', 'Offline, no account, nothing collected', '/privacy'),
            row('pink', Icons.info_rounded, 'About Lachesis', 'Version, the name, the family', '/about'),
          ]),
          const SizedBox(height: LachesisSpace.xl),
          Text('Made in India · v$version', textAlign: TextAlign.center, style: LachesisType.small.copyWith(color: c.onSurfaceVariant)),
          SizedBox(height: navBarBottomPadding(context)),
        ],
      ),
    );
  }
}
