import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachesis/core/data/drafts.dart';
import 'package:lachesis/core/data/photo_repository.dart';
import 'package:lachesis/core/model/config.dart';
import 'package:lachesis/core/model/entry.dart';
import 'package:lachesis/core/model/enums.dart';
import 'package:lachesis/core/motion/motion.dart';
import 'package:lachesis/core/theme/app_theme.dart';
import 'package:lachesis/core/utils/day.dart';
import 'package:lachesis/features/detail/compare_screen.dart';
import 'package:lachesis/features/detail/entries_screen.dart';
import 'package:lachesis/features/detail/entry_screen.dart';
import 'package:lachesis/features/detail/tracker_screen.dart';
import 'package:lachesis/features/detail/views/log_view.dart';
import 'package:lachesis/features/lock/auth.dart';
import 'package:lachesis/features/share/share_card_screen.dart';

import '../../core/data/support.dart';
import '../../kit/kit_helpers.dart' as kit;

final _nav = GlobalKey<NavigatorState>();

Future<void> _wait(WidgetTester t, [int ms = 250]) async {
  for (var i = 0; i < ms ~/ 10; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pump(const Duration(milliseconds: 30));
  }
  await t.pump(const Duration(milliseconds: 500));
}

/// 360 x 780, status bar 24, gesture bar 48. [screen] is pushed above an empty home.
Future<void> _show(WidgetTester t, Env env, Widget screen, {double scale = 1, bool dark = false}) async {
  kit.phone(t, bottom: 48, height: 780);
  await t.pumpWidget(UncontrolledProviderScope(
    container: env.container,
    child: MaterialApp(
      navigatorKey: _nav,
      theme: dark ? AppTheme.dark : AppTheme.light,
      debugShowCheckedModeBanner: false,
      builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: MotionHost(child: child!)),
      home: const SizedBox(),
    ),
  ));
  _nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => screen));
  await _wait(t);
}

Future<void> _end(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  // Finish every query that is still running: an abandoned one keeps an Isar thread busy for good.
  for (var i = 0; i < 10; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await t.pump(const Duration(milliseconds: 100));
  }
}

DateTime _ago(int days) => DateTime.now().subtract(Duration(days: days));

TrackerDraft _d(TrackerKind k, {TrackerConfig config = const TrackerConfig(), List<FieldDraft> fields = const []}) => TrackerDraft(name: k.label, kind: k, config: config, fields: fields);

typedef _Case = ({TrackerDraft draft, Future<void> Function(Env, int) fill});

final _cases = <String, _Case>{
  'log': (
    draft: logDraft(),
    fill: (env, id) async {
      final f = await env.trackers.fields(id);
      for (var i = 0; i < 6; i++) {
        await env.entries.save(trackerId: id, timestamp: _ago(i * 7), values: [EntryValue(fieldNo: f[0].fieldNo, num: 72 + i * 0.3), EntryValue(fieldNo: f[1].fieldNo, num: 170)]);
      }
    },
  ),
  'moment': (
    draft: _d(TrackerKind.momentLog, fields: const [FieldDraft(label: 'Place', type: FieldType.text)]),
    fill: (env, id) async {
      for (final n in [3, 27, 52, 75, 100]) {
        await env.entries.save(trackerId: id, timestamp: _ago(n), note: 'Sector 29');
      }
    },
  ),
  'milestone': (
    draft: _d(TrackerKind.milestone, config: TrackerConfig(startDay: dayOf(_ago(400))), fields: const [FieldDraft(label: 'Title', type: FieldType.text, role: FieldRole.title)]),
    fill: (env, id) async {
      final f = await env.trackers.fields(id);
      for (final n in [10, 100, 300]) {
        await env.entries.save(trackerId: id, timestamp: _ago(n), note: 'Dinner', values: [EntryValue(fieldNo: f[0].fieldNo, text: 'Moment $n')]);
      }
    },
  ),
  'counter': (
    draft: _d(TrackerKind.counter, config: const TrackerConfig(target: 3)),
    fill: (env, id) async {
      for (var i = 0; i < 4; i++) {
        await env.entries.addAmount(id);
      }
    },
  ),
  'abstinence': (
    draft: _d(TrackerKind.abstinence, config: TrackerConfig(startDay: dayOf(_ago(40)))),
    fill: (env, id) async {
      await env.entries.addSlip(id, at: _ago(20), note: 'Wedding');
      await env.entries.addNote(id, 'Evening walks');
    },
  ),
  'countdown': (
    draft: _d(TrackerKind.countdown, config: TrackerConfig(targetDay: dayOf(_ago(-12))), fields: const [FieldDraft(label: 'Pack', type: FieldType.checklist)]),
    fill: (env, id) async {
      final f = await env.trackers.fields(id);
      final e = await env.entries.countdownEntry(id);
      await env.entries.save(trackerId: id, entryId: e.id, timestamp: e.timestamp, values: [EntryValue(fieldNo: f[0].fieldNo, list: ['1|Cab|1', '2|Charger|0'])]);
    },
  ),
  'collection': (
    draft: _d(TrackerKind.collection, fields: const [
      FieldDraft(label: 'Title', type: FieldType.text, role: FieldRole.title),
      FieldDraft(label: 'Status', type: FieldType.singleSelect, role: FieldRole.status, config: FieldConfig(options: [SelectOption(id: 'want', label: 'Want'), SelectOption(id: 'done', label: 'Done')])),
      FieldDraft(label: 'Rating', type: FieldType.rating, role: FieldRole.rating),
    ]),
    fill: (env, id) async {
      final f = await env.trackers.fields(id);
      for (final (i, s) in ['done', 'want', 'done'].indexed) {
        await env.entries.save(trackerId: id, timestamp: _ago(i), values: [EntryValue(fieldNo: f[0].fieldNo, text: 'Book $i'), EntryValue(fieldNo: f[1].fieldNo, text: s), EntryValue(fieldNo: f[2].fieldNo, num: 4)]);
      }
    },
  ),
  'expiry': (
    draft: _d(TrackerKind.expiry, fields: const [
      FieldDraft(label: 'Name', type: FieldType.text, role: FieldRole.title),
      FieldDraft(label: 'Expires', type: FieldType.dateTime, role: FieldRole.expiry),
    ]),
    fill: (env, id) async {
      final f = await env.trackers.fields(id);
      for (final (i, n) in [-20, 30, 400].indexed) {
        await env.entries.save(trackerId: id, timestamp: _ago(i), values: [EntryValue(fieldNo: f[0].fieldNo, text: 'Item $i'), EntryValue(fieldNo: f[1].fieldNo, num: _ago(-n).millisecondsSinceEpoch.toDouble())]);
      }
    },
  ),
};

const _marks = {
  'log': 'WEIGHT · LATEST',
  'moment': 'DAYS SINCE LAST MOMENT LOG',
  'milestone': 'MILESTONE',
  'counter': 'TODAY',
  'abstinence': 'WITHOUT ABSTINENCE',
  'countdown': 'Cab',
  'collection': 'Book 0',
  'expiry': 'Item 0',
};

void main() {
  test('chart grid lines fall on round values', () {
    expect(niceStep(3.1), 2);
    expect(niceStep(0.9), 0.5);
    expect(niceStep(40), 20);
    expect(niceStep(3 * 3600, isDuration: true), 3600);
  });

  late Env env;

  void tw(String name, Future<void> Function(WidgetTester t) body) {
    testWidgets(name, (t) async {
      rootBundle.clear();
      final report = FlutterError.onError;
      FlutterError.onError = (d) {
        printOnFailure(d.toString());
        report?.call(d);
      };
      env = (await t.runAsync(Env.open))!;
      addTearDown(() async {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
        env.container.dispose();
        PhotoPaths.documentsOverride = null;
        authOverride = null;
      });
      await body(t);
      await _end(t);
    });
  }

  void clean(WidgetTester t) {
    final e = t.takeException();
    expect(e, isNull, reason: e is FlutterError ? e.toStringDeep() : '$e');
  }

  Future<int> make(WidgetTester t, TrackerDraft d, {Future<void> Function(Env, int)? fill}) async {
    final id = await t.runAsync(() async {
      final tr = await env.trackers.create(d);
      if (fill != null) await fill(env, tr.id);
      return tr.id as int;
    });
    return id!;
  }

  group('kinds', () {
    for (final e in _cases.entries) {
      for (final filled in [false, true]) {
        for (final scale in [1.0, 2.0]) {
          tw('${e.key} ${filled ? 'filled' : 'empty'} at $scale', (t) async {
            final id = await make(t, e.value.draft, fill: filled ? e.value.fill : null);
            await _show(t, env, TrackerScreen(trackerId: id), scale: scale, dark: scale > 1);
            if (filled) expect(find.text(_marks[e.key]!), findsWidgets);
            clean(t);
          });
        }
      }
    }
  });

  group('lists', () {
    for (final scale in [1.0, 2.0]) {
      tw('entries and entry at $scale', (t) async {
        final c = _cases['log']!;
        final id = await make(t, c.draft, fill: c.fill);
        await _show(t, env, EntriesScreen(trackerId: id), scale: scale);
        clean(t);
        expect(find.textContaining('72'), findsWidgets);
        final eid = (await t.runAsync(() => env.entries.latest(id)))!.id as int;
        await _show(t, env, EntryScreen(trackerId: id, entryId: eid), scale: scale, dark: true);
        expect(find.text('Weight'), findsOneWidget);
        clean(t);
      });
      tw('entries empty at $scale', (t) async {
        final id = await make(t, logDraft());
        await _show(t, env, EntriesScreen(trackerId: id), scale: scale);
        expect(find.text('No entries yet'), findsOneWidget);
        clean(t);
      });
      tw('compare at $scale', (t) async {
        final id = await make(t, _d(TrackerKind.log, fields: const [FieldDraft(label: 'Front', type: FieldType.photo), FieldDraft(label: 'W', type: FieldType.number)]), fill: (env, id) async {
          final f = await env.trackers.fields(id);
          for (final n in [60, 0]) {
            await env.entries.save(
              trackerId: id,
              timestamp: _ago(n),
              values: [EntryValue(fieldNo: f[1].fieldNo, num: 70.0 + n)],
              newPhotos: [StagedPhoto(trackerId: id, fieldNo: f[0].fieldNo, fileName: 'p$n.jpg', thumbName: 't$n.jpg')],
            );
          }
        });
        await _show(t, env, CompareScreen(trackerId: id), scale: scale);
        expect(find.text('BEFORE'), findsOneWidget);
        clean(t);
        await t.tap(find.text('Side by side'));
        await _wait(t);
        clean(t);
      });
      tw('compare without photos at $scale', (t) async {
        final id = await make(t, logDraft());
        await _show(t, env, CompareScreen(trackerId: id), scale: scale);
        expect(find.text('Two photos needed'), findsOneWidget);
        clean(t);
      });
      for (final style in ['Thread', 'Ink', 'Brass', 'Paper']) {
        tw('share $style at $scale', (t) async {
          final c = _cases['log']!;
          final id = await make(t, c.draft, fill: c.fill);
          await _show(t, env, ShareCardScreen(trackerId: id), scale: scale, dark: style == 'Ink');
          await t.drag(find.byType(ListView).first, const Offset(0, -200));
          await t.pump();
          await t.tap(find.text(style));
          await _wait(t, 1200);
          expect(find.text('Lachesis'), findsOneWidget);
          await t.tap(find.text('Values'));
          await _wait(t, 100);
          expect(find.text('••••'), findsOneWidget);
          clean(t);
        });
      }
    }
  });

  group('locked', () {
    for (final scale in [1.0, 2.0]) {
      tw('shows no value at $scale', (t) async {
        authOverride = (_) async => false;
        final c = _cases['log']!;
        final id = await make(t, logDraft(locked: true), fill: c.fill);
        for (final screen in <Widget>[
          TrackerScreen(trackerId: id),
          EntriesScreen(trackerId: id),
          EntryScreen(trackerId: id, entryId: 1),
          CompareScreen(trackerId: id),
          ShareCardScreen(trackerId: id),
        ]) {
          await _show(t, env, screen, scale: scale, dark: scale > 1);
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
      final c = _cases['log']!;
      final id = await make(t, logDraft(locked: true), fill: c.fill);
      await _show(t, env, TrackerScreen(trackerId: id));
      await _wait(t, 300);
      expect(find.text('Body is locked'), findsNothing);
      expect(find.text('WEIGHT · LATEST'), findsOneWidget);
      clean(t);
    });
  });

  group('actions', () {
    tw('counter +1 and undo', (t) async {
      final id = await make(t, _d(TrackerKind.counter, config: const TrackerConfig(target: 6)));
      await _show(t, env, TrackerScreen(trackerId: id));
      await t.tap(find.text('+1'));
      await _wait(t);
      expect(await t.runAsync(() => env.entries.counterToday(id)), 1);
      await t.tap(find.text('Undo'));
      await _wait(t);
      expect(await t.runAsync(() => env.entries.counterToday(id)), 0);
      clean(t);
    });

    tw('delete and Undo brings the tracker back', (t) async {
      final c = _cases['log']!;
      final id = await make(t, c.draft, fill: c.fill);
      await _show(t, env, TrackerScreen(trackerId: id));
      await t.tap(find.byIcon(Icons.more_vert_rounded));
      await _wait(t, 100);
      await t.tap(find.text('Delete tracker'));
      await _wait(t);
      expect(await t.runAsync(() => env.trackers.get(id)), isNull);
      expect(find.byType(TrackerScreen), findsNothing);
      await t.tap(find.text('Undo'));
      await _wait(t);
      expect(await t.runAsync(() => env.trackers.get(id)), isNotNull);
      expect(await t.runAsync(() => env.entries.count(id)), 6);
      clean(t);
    });
  });
}
