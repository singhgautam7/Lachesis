import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachesis/core/data/drafts.dart';
import 'package:lachesis/core/data/photo_repository.dart';
import 'package:lachesis/core/model/entry.dart';
import 'package:lachesis/core/model/enums.dart';
import 'package:lachesis/features/detail/compare_screen.dart';
import 'package:lachesis/features/detail/entries_screen.dart';
import 'package:lachesis/features/detail/entry_screen.dart';
import 'package:lachesis/features/detail/tracker_screen.dart';
import 'package:lachesis/features/detail/views/log_view.dart';
import 'package:lachesis/features/entry/entry_form_screen.dart';
import 'package:lachesis/features/lock/auth.dart';
import 'package:lachesis/features/share/share_card_screen.dart';

import '../../core/data/support.dart';

import '../../kit/kit_helpers.dart' show loadFonts;
import 'harness.dart';

void main() {
  test('chart grid lines fall on round values', () {
    expect(niceStep(3.1), 2);
    expect(niceStep(0.9), 0.5);
    expect(niceStep(40), 20);
    expect(niceStep(3 * 3600, isDuration: true), 3600);
  });

  group('kinds', () {
    for (final e in cases.entries) {
      for (final filled in [false, true]) {
        for (final scale in [1.0, 2.0]) {
          tw('${e.key} ${filled ? 'filled' : 'empty'} at $scale', (t) async {
            final id = await make(t, e.value.draft, fill: filled ? e.value.fill : null);
            await showPage(t, env, TrackerScreen(trackerId: id), scale: scale, dark: scale > 1);
            if (filled) expect(find.text(marks[e.key]!), findsWidgets);
            clean(t);
          });
        }
      }
    }
  });

  tw('the usual gap and the time of an entry are not cut off', (t) async {
    await t.runAsync(loadFonts);
    bool cut(Finder f) => t.renderObject<RenderParagraph>(find.descendant(of: f, matching: find.byType(RichText))).didExceedMaxLines;
    final night = DateTime.now().copyWith(hour: 22, minute: 58);
    final id = await make(t, draftOf(TrackerKind.momentLog), fill: (env, id) async {
      for (final n in [84, 56, 28, 0]) {
        await env.entries.save(trackerId: id, timestamp: DateTime(night.year, night.month, night.day - n - 1, 22, 58), values: <EntryValue>[]);
      }
    });
    await showPage(t, env, TrackerScreen(trackerId: id));
    expect(cut(find.text('Usually every 28 days')), isFalse);
    expect(cut(find.text('Due in 27 days')), isFalse);
    final eid = (await t.runAsync(() => env.entries.latest(id)))!.id as int;
    await showPage(t, env, EntryFormScreen(trackerId: id, entryId: eid));
    expect(cut(find.text('10:58 pm')), isFalse);
    expect(cut(find.text('Yesterday')), isFalse);
    clean(t);
  });

  group('lists', () {
    for (final scale in [1.0, 2.0]) {
      tw('entries and entry at $scale', (t) async {
        final c = cases['log']!;
        final id = await make(t, c.draft, fill: c.fill);
        await showPage(t, env, EntriesScreen(trackerId: id), scale: scale);
        clean(t);
        expect(find.textContaining('72'), findsWidgets);
        final eid = (await t.runAsync(() => env.entries.latest(id)))!.id as int;
        await showPage(t, env, EntryScreen(trackerId: id, entryId: eid), scale: scale, dark: true);
        expect(find.text('Weight'), findsOneWidget);
        clean(t);
      });
      tw('entries empty at $scale', (t) async {
        final id = await make(t, logDraft());
        await showPage(t, env, EntriesScreen(trackerId: id), scale: scale);
        expect(find.text('No entries yet'), findsOneWidget);
        clean(t);
      });
      tw('compare at $scale', (t) async {
        final id = await make(t, draftOf(TrackerKind.log, fields: const [FieldDraft(label: 'Front', type: FieldType.photo), FieldDraft(label: 'W', type: FieldType.number)]), fill: (env, id) async {
          final f = await env.trackers.fields(id);
          for (final n in [60, 0]) {
            await env.entries.save(
              trackerId: id,
              timestamp: ago(n),
              values: [EntryValue(fieldNo: f[1].fieldNo, num: 70.0 + n)],
              newPhotos: [StagedPhoto(trackerId: id, fieldNo: f[0].fieldNo, fileName: 'p$n.jpg', thumbName: 't$n.jpg')],
            );
          }
        });
        await showPage(t, env, CompareScreen(trackerId: id), scale: scale);
        expect(find.text('BEFORE'), findsOneWidget);
        clean(t);
        await t.tap(find.text('Side by side'));
        await settle(t);
        clean(t);
      });
      tw('compare without photos at $scale', (t) async {
        final id = await make(t, logDraft());
        await showPage(t, env, CompareScreen(trackerId: id), scale: scale);
        expect(find.text('Two photos needed'), findsOneWidget);
        clean(t);
      });
      for (final style in ['Soft', 'Ink', 'Brass', 'Paper']) {
        tw('share $style at $scale', (t) async {
          final c = cases['log']!;
          final id = await make(t, c.draft, fill: c.fill);
          await showPage(t, env, ShareCardScreen(trackerId: id), scale: scale, dark: style == 'Ink');
          await t.drag(find.byType(ListView).first, const Offset(0, -200));
          await t.pump();
          await t.tap(find.text(style));
          await settle(t, 1200);
          expect(find.text('Lachesis'), findsWidgets);
          // The designs are drawn in every colour by the previews, so one colour is enough here.
          for (final design in [if (style == 'Soft') ...['Waves', 'Reel', 'Sunrise', 'Days', 'Trend', 'Thread']]) {
            final f = find.bySemanticsLabel(design);
            await t.ensureVisible(f);
            await t.pump();
            await t.tap(f);
            await settle(t, 1200);
            clean(t);
          }
          expect(find.textContaining('since'), findsWidgets);
          await t.ensureVisible(find.text('Values'));
          await t.pump();
          await t.tap(find.text('Values'));
          await settle(t, 100);
          expect(find.text('••••'), findsWidgets);
          expect(find.textContaining('since'), findsNothing);
          clean(t);
        });
      }
    }
  });

  tw('the share card offers Days and Trend only with data to draw', (t) async {
    final id = await make(t, logDraft());
    await showPage(t, env, ShareCardScreen(trackerId: id));
    expect(find.bySemanticsLabel('Sunrise'), findsOneWidget);
    expect(find.bySemanticsLabel('Days'), findsNothing);
    expect(find.bySemanticsLabel('Trend'), findsNothing);
    clean(t);
  });

  group('locked', () {
    for (final scale in [1.0, 2.0]) {
      tw('shows no value at $scale', (t) async {
        authOverride = (_) async => false;
        final c = cases['log']!;
        final id = await make(t, logDraft(locked: true), fill: c.fill);
        for (final screen in <Widget>[
          TrackerScreen(trackerId: id),
          EntriesScreen(trackerId: id),
          EntryScreen(trackerId: id, entryId: 1),
          CompareScreen(trackerId: id),
          ShareCardScreen(trackerId: id),
        ]) {
          await showPage(t, env, screen, scale: scale, dark: scale > 1);
          expect(find.text('Body is locked'), findsOneWidget);
          expect(find.textContaining('72'), findsNothing);
          expect(find.textContaining('kg'), findsNothing);
          expect(find.text('Not recognised. Try again.'), findsOneWidget);
          clean(t);
        }
      });
    }
    tw('unlocks through the phone lock', (t) async {
      authOverride = (_) async => true;
      final c = cases['log']!;
      final id = await make(t, logDraft(locked: true), fill: c.fill);
      await showPage(t, env, TrackerScreen(trackerId: id));
      await settle(t, 300);
      expect(find.text('Body is locked'), findsNothing);
      expect(find.text('WEIGHT · LATEST'), findsOneWidget);
      clean(t);
    });
  });

}
