import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/model/enums.dart';
import '../../core/theme/tokens.dart';
import '../../shared/widgets/widgets.dart';
import 'guides.dart';

/// Every "How to use" sheet in one place (More, Help).
class HowToUseScreen extends StatelessWidget {
  const HowToUseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Widget row(IconData icon, String title, HowToUse guide) =>
        LachesisRow(leading: IconTile(icon), title: title, subtitle: guide.intro, chevron: true, onTap: () => showHowToUse(context, guide));
    return LachesisScaffold(
      header: LachesisHeader(title: 'How to use', onBack: () => context.pop()),
      body: ListView(
        padding: EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 0, LachesisSpace.screenMargin, LachesisSpace.xl + MediaQuery.viewPaddingOf(context).bottom),
        children: [
          LachesisScaffold.gap(),
          const SectionHeader(label: 'Start here'),
          LachesisGroup(children: [
            row(Icons.add_rounded, 'New tracker', newTrackerGuide),
            row(Icons.dashboard_rounded, 'Trackers', trackersGuide),
          ]),
          const SizedBox(height: LachesisSpace.xl),
          const SectionHeader(label: 'Tracker types'),
          LachesisGroup(children: [
            for (final (kind, icon) in const [
              (TrackerKind.log, Icons.show_chart_rounded),
              (TrackerKind.momentLog, Icons.history_rounded),
              (TrackerKind.milestone, Icons.favorite_rounded),
              (TrackerKind.counter, Icons.exposure_plus_1_rounded),
              (TrackerKind.abstinence, Icons.local_fire_department_rounded),
              (TrackerKind.countdown, Icons.flight_takeoff_rounded),
              (TrackerKind.collection, Icons.menu_book_rounded),
              (TrackerKind.expiry, Icons.badge_rounded),
            ])
              row(icon, kind.label, kindGuides[kind]!),
          ]),
          const SizedBox(height: LachesisSpace.xl),
          const SectionHeader(label: 'Features'),
          LachesisGroup(children: [
            row(Icons.calendar_month_rounded, 'Calendar', calendarGuide),
            row(Icons.insights_rounded, 'Insights', insightsGuide),
            row(Icons.notifications_rounded, 'Reminders', remindersGuide),
            row(Icons.widgets_rounded, 'Widgets', widgetsGuide),
            row(Icons.cloud_download_rounded, 'Backup and restore', backupGuide),
            row(Icons.search_rounded, 'Search', searchGuide),
            row(Icons.list_alt_rounded, 'Entries', entriesGuide),
            row(Icons.compare_rounded, 'Compare photos', compareGuide),
            row(Icons.inventory_2_outlined, 'Archived', archivedGuide),
            row(Icons.ios_share_rounded, 'Share', shareGuide),
            row(Icons.event_rounded, 'Coming up', comingUpGuide),
            row(Icons.science_outlined, 'Sample data', sampleGuide),
            row(Icons.photo_library_outlined, 'Photo storage', photoStorageGuide),
          ]),
        ],
      ),
    );
  }
}
