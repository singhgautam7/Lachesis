import 'package:flutter_test/flutter_test.dart';
import 'package:lachesis/core/data/drafts.dart';
import 'package:lachesis/core/model/config.dart';
import 'package:lachesis/core/model/entry.dart';
import 'package:lachesis/core/model/enums.dart';
import 'package:lachesis/core/utils/day.dart';
import 'package:lachesis/features/detail/entry_screen.dart';
import 'package:lachesis/shared/widgets/widgets.dart';

import 'harness.dart';

void main() {
  tw('a text field reads as a section: its label as the title, the text below', (t) async {
    final id = await make(
      t,
      draftOf(
        TrackerKind.milestone,
        config: TrackerConfig(startDay: dayOf(DateTime(2022, 2, 14))),
        fields: const [FieldDraft(label: 'What happened', type: FieldType.text, role: FieldRole.title)],
      ),
      fill: (env, id) async {
        await env.entries.save(
          trackerId: id,
          timestamp: DateTime(2026, 11, 2, 19),
          values: [EntryValue(fieldNo: 1, text: 'Moved into our first flat')],
          note: 'Rained all day',
        );
      },
    );
    final eid = (await t.runAsync(() => env.entries.latest(id)))!.id;
    await showPage(t, env, EntryScreen(trackerId: id, entryId: eid));
    clean(t);
    expect(find.widgetWithText(SectionHeader, 'WHAT HAPPENED'), findsOneWidget);
    expect(find.widgetWithText(SectionHeader, 'NOTE'), findsOneWidget);
    expect(find.widgetWithText(LachesisRow, 'What happened'), findsNothing);
    expect(find.widgetWithText(LachesisCard, 'Moved into our first flat'), findsOneWidget);
  });

  tw('a long multi select value reads as a section too', (t) async {
    final opts = [for (final w in ['Family', 'Friends', 'Travel', 'Food', 'Weekend']) SelectOption(id: w, label: w)];
    final id = await make(t, draftOf(TrackerKind.momentLog, fields: [FieldDraft(label: 'Tags', type: FieldType.multiSelect, config: FieldConfig(options: opts))]), fill: (env, id) async {
      await env.entries.save(trackerId: id, timestamp: DateTime(2026, 11, 2, 19), values: [EntryValue(fieldNo: 1, list: [for (final o in opts) o.id])]);
    });
    final eid = (await t.runAsync(() => env.entries.latest(id)))!.id;
    await showPage(t, env, EntryScreen(trackerId: id, entryId: eid));
    clean(t);
    expect(find.widgetWithText(SectionHeader, 'TAGS'), findsOneWidget);
    expect(find.widgetWithText(LachesisRow, 'Tags'), findsNothing);
  });
}
