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
import 'package:lachesis/features/lock/auth.dart';

import '../../core/data/support.dart';
import '../../kit/kit_helpers.dart' as kit;

final nav = GlobalKey<NavigatorState>();

Future<void> settle(WidgetTester t, [int ms = 250]) async {
  for (var i = 0; i < ms ~/ 10; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pump(const Duration(milliseconds: 30));
  }
  await t.pump(const Duration(milliseconds: 500));
}

/// 360 x 780, status bar 24, gesture bar 48. [screen] is pushed above an empty home.
Future<void> showPage(WidgetTester t, Env env, Widget screen, {double scale = 1, bool dark = false}) async {
  kit.phone(t, bottom: 48, height: 780);
  await t.pumpWidget(UncontrolledProviderScope(
    container: env.container,
    child: MaterialApp(
      navigatorKey: nav,
      theme: dark ? AppTheme.dark : AppTheme.light,
      debugShowCheckedModeBanner: false,
      builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: MotionHost(child: child!)),
      home: const SizedBox(),
    ),
  ));
  nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => screen));
  await settle(t);
}

Future<void> finish(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  // Finish every query that is still running: an abandoned one keeps an Isar thread busy for good.
  for (var i = 0; i < 10; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await t.pump(const Duration(milliseconds: 100));
  }
}

DateTime ago(int days) => DateTime.now().subtract(Duration(days: days));

TrackerDraft draftOf(TrackerKind k, {TrackerConfig config = const TrackerConfig(), List<FieldDraft> fields = const []}) => TrackerDraft(name: k.label, kind: k, config: config, fields: fields);

typedef Case = ({TrackerDraft draft, Future<void> Function(Env, int) fill});

final cases = <String, Case>{
  'log': (
    draft: logDraft(),
    fill: (env, id) async {
      final f = await env.trackers.fields(id);
      for (var i = 0; i < 6; i++) {
        await env.entries.save(trackerId: id, timestamp: ago(i * 7), values: [EntryValue(fieldNo: f[0].fieldNo, num: 72 + i * 0.3), EntryValue(fieldNo: f[1].fieldNo, num: 170)]);
      }
    },
  ),
  'moment': (
    draft: draftOf(TrackerKind.momentLog, fields: const [FieldDraft(label: 'Place', type: FieldType.text)]),
    fill: (env, id) async {
      for (final n in [3, 27, 52, 75, 100]) {
        await env.entries.save(trackerId: id, timestamp: ago(n), note: 'Sector 29');
      }
    },
  ),
  'milestone': (
    draft: draftOf(TrackerKind.milestone, config: TrackerConfig(startDay: dayOf(ago(400))), fields: const [FieldDraft(label: 'Title', type: FieldType.text, role: FieldRole.title)]),
    fill: (env, id) async {
      final f = await env.trackers.fields(id);
      for (final n in [10, 100, 300]) {
        await env.entries.save(trackerId: id, timestamp: ago(n), note: 'Dinner', values: [EntryValue(fieldNo: f[0].fieldNo, text: 'Moment $n')]);
      }
    },
  ),
  'counter': (
    draft: draftOf(TrackerKind.counter, config: const TrackerConfig(target: 3)),
    fill: (env, id) async {
      for (var i = 0; i < 4; i++) {
        await env.entries.addAmount(id);
      }
    },
  ),
  'abstinence': (
    draft: draftOf(TrackerKind.abstinence, config: TrackerConfig(startDay: dayOf(ago(40)))),
    fill: (env, id) async {
      await env.entries.addSlip(id, at: ago(20), note: 'Wedding');
      await env.entries.addNote(id, 'Evening walks');
    },
  ),
  'countdown': (
    draft: draftOf(TrackerKind.countdown, config: TrackerConfig(targetDay: dayOf(ago(-12))), fields: const [FieldDraft(label: 'Pack', type: FieldType.checklist)]),
    fill: (env, id) async {
      final f = await env.trackers.fields(id);
      final e = await env.entries.countdownEntry(id);
      await env.entries.save(trackerId: id, entryId: e.id, timestamp: e.timestamp, values: [EntryValue(fieldNo: f[0].fieldNo, list: ['1|Cab|1', '2|Charger|0'])]);
    },
  ),
  'collection': (
    draft: draftOf(TrackerKind.collection, fields: const [
      FieldDraft(label: 'Title', type: FieldType.text, role: FieldRole.title),
      FieldDraft(label: 'Status', type: FieldType.singleSelect, role: FieldRole.status, config: FieldConfig(options: [SelectOption(id: 'want', label: 'Want'), SelectOption(id: 'done', label: 'Done')])),
      FieldDraft(label: 'Rating', type: FieldType.rating, role: FieldRole.rating),
    ]),
    fill: (env, id) async {
      final f = await env.trackers.fields(id);
      for (final (i, s) in ['done', 'want', 'done'].indexed) {
        await env.entries.save(trackerId: id, timestamp: ago(i), values: [EntryValue(fieldNo: f[0].fieldNo, text: 'Book $i'), EntryValue(fieldNo: f[1].fieldNo, text: s), EntryValue(fieldNo: f[2].fieldNo, num: 4)]);
      }
    },
  ),
  'expiry': (
    draft: draftOf(TrackerKind.expiry, fields: const [
      FieldDraft(label: 'Name', type: FieldType.text, role: FieldRole.title),
      FieldDraft(label: 'Expires', type: FieldType.dateTime, role: FieldRole.expiry),
    ]),
    fill: (env, id) async {
      final f = await env.trackers.fields(id);
      for (final (i, n) in [-20, 30, 400].indexed) {
        await env.entries.save(trackerId: id, timestamp: ago(i), values: [EntryValue(fieldNo: f[0].fieldNo, text: 'Item $i'), EntryValue(fieldNo: f[1].fieldNo, num: ago(-n).millisecondsSinceEpoch.toDouble())]);
      }
    },
  ),
};

const marks = {
  'log': 'WEIGHT · LATEST',
  'moment': 'DAYS SINCE LAST MOMENT LOG',
  'milestone': 'MILESTONE',
  'counter': 'TODAY',
  'abstinence': 'WITHOUT ABSTINENCE',
  'countdown': 'Cab',
  'collection': 'Book 0',
  'expiry': 'Item 0',
};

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
    await finish(t);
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
