import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/providers.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/insets.dart';
import '../../shared/widgets/widgets.dart';
import '../settings/settings_pages.dart';
import 'about_screen.dart';

/// More: tools, learn, about. Everything about your data is in Settings.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.scheme;
    final archived = ref.watch(archivedTrackersProvider.select((v) => v.valueOrNull?.length)) ?? 0;
    final version = ref.watch(appVersionProvider).valueOrNull ?? '1.0.0';

    LachesisRow row(IconData icon, String title, String sub, String route) =>
        LachesisRow(leading: IconTile(icon), title: title, subtitle: sub, chevron: true, onTap: () => context.push(route));

    return LachesisScaffold(
      header: LachesisHeader(
        title: 'More',
        actions: [AppIconButton(icon: Icons.search_rounded, semanticLabel: 'Search', onPressed: () => context.push('/search'))],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: LachesisSpace.screenMargin),
        children: [
          LachesisScaffold.gap(),
          SettingsBlock(title: 'Tools', children: [
            row(Icons.widgets_rounded, 'Widgets', 'Counters, days since, countdowns', '/widgets'),
            row(
              Icons.archive_rounded,
              'Archived trackers',
              archived == 0 ? 'None yet, entries are always kept' : '$archived ${archived == 1 ? 'tracker' : 'trackers'}, entries kept',
              '/archived',
            ),
          ]),
          SettingsBlock(title: 'Learn', children: [
            row(Icons.help_rounded, 'How to use', 'Every tracker type and feature', '/how-to-use'),
            row(Icons.functions_rounded, 'Calculated fields guide', 'BMI, weekly change, worked examples', '/guide'),
          ]),
          SettingsBlock(title: 'About', children: [
            row(Icons.settings_rounded, 'Settings', 'Theme, units, reminders, lock, backup', '/settings'),
            row(Icons.shield_rounded, 'Privacy', 'Offline, no account, nothing collected', '/privacy'),
            row(Icons.info_rounded, 'About Lachesis', 'Version, the name, the family', '/about'),
          ]),
          Text('Made in India · v$version', textAlign: TextAlign.center, style: LachesisType.small.copyWith(color: c.onSurfaceVariant)),
          SizedBox(height: navBarBottomPadding(context)),
        ],
      ),
    );
  }
}
