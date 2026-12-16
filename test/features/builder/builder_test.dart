import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachesis/core/data/drafts.dart';
import 'package:lachesis/core/formula/formula.dart';
import 'package:lachesis/core/model/config.dart';
import 'package:lachesis/core/model/entry.dart';
import 'package:lachesis/core/model/enums.dart';
import 'package:lachesis/core/motion/motion.dart';
import 'package:lachesis/core/theme/app_theme.dart';
import 'package:lachesis/features/builder/builder_state.dart';
import 'package:lachesis/features/builder/edit_tracker_screen.dart';
import 'package:lachesis/features/builder/field_editor.dart';
import 'package:lachesis/features/builder/new_tracker_screen.dart';
import 'package:lachesis/features/calculated/calculated_editor.dart';
import 'package:lachesis/features/calculated/formula_guide_screen.dart';
import 'package:lachesis/features/entry/entry_form_screen.dart';
import 'package:lachesis/features/trackers/archived_screen.dart';
import 'package:lachesis/features/trackers/search_screen.dart';
import 'package:lachesis/features/trackers/trackers_screen.dart';
import 'package:lachesis/shared/widgets/widgets.dart';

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
Future<void> _show(WidgetTester t, Env env, Widget screen, {double scale = 1}) async {
  kit.phone(t, bottom: 48, height: 780);
  await t.pumpWidget(UncontrolledProviderScope(
    container: env.container,
    child: MaterialApp(
      navigatorKey: _nav,
      theme: AppTheme.light,
      debugShowCheckedModeBanner: false,
      builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: MotionHost(child: child!)),
      home: const SizedBox(),
    ),
  ));
  _nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => screen));
  await _wait(t);
}

Future<void> _reveal(WidgetTester t, String text) async {
  final f = find.textContaining(text, findRichText: true);
  await t.scrollUntilVisible(f, 200, scrollable: find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first);
  expect(f, findsOneWidget);
}

void _clean(WidgetTester t) {
  expect(t.takeException(), isNull);
}

TrackerDraft _kind(TrackerKind k, List<FieldDraft> fields, {TrackerConfig config = const TrackerConfig()}) =>
    TrackerDraft(name: k.label, kind: k, config: config, fields: fields);

void main() {
  late Env env;

  Future<void> open(WidgetTester t) async {
    rootBundle.clear(); // a cached load belongs to the previous test's zone and never finishes here
    env = (await t.runAsync(Env.open))!;
    addTearDown(() async {
      await t.pumpWidget(const SizedBox());
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      // Isar.close waits on queries started in the fake zone and never returns here: drop the container and leave the temp db.
      env.container.dispose();
    });
  }

  group('trackers', () {
    for (final scale in [1.0, 2.0]) {
      testWidgets('empty at $scale', (t) async {
        await open(t);
        await _show(t, env, const TrackersScreen(), scale: scale);
        expect(find.text('No trackers yet'), findsOneWidget);
        _clean(t);
      });
      testWidgets('filled at $scale', (t) async {
        await open(t);
        await t.runAsync(() async {
          await env.trackers.create(logDraft());
          await env.trackers.create(_kind(TrackerKind.counter, const [], config: const TrackerConfig(target: 6)));
        });
        await _show(t, env, const TrackersScreen(), scale: scale);
        expect(find.text('Body'), findsWidgets);
        _clean(t);
      });
    }

    testWidgets('search and archived', (t) async {
      await open(t);
      await t.runAsync(() => env.trackers.create(logDraft()));
      await _show(t, env, const SearchScreen());
      await t.enterText(find.byType(TextField).first, 'bod');
      await _wait(t, 300);
      expect(find.text('Body'), findsWidgets);
      _clean(t);
      _nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const ArchivedScreen()));
      await _wait(t);
      expect(find.text('Nothing archived'), findsOneWidget);
      _clean(t);
    });
  });

  group('builder', () {
    for (final scale in [1.0, 2.0]) {
      testWidgets('presets, kind and form at $scale', (t) async {
        await open(t);
        await _show(t, env, const NewTrackerScreen(), scale: scale);
        expect(find.text('Start from scratch'), findsOneWidget);
        _clean(t);
        await t.tap(find.text('Start from scratch'));
        await _wait(t);
        expect(find.text('Moment log'), findsOneWidget);
        _clean(t);
        await Scrollable.ensureVisible(t.element(find.text('Counter').first), alignment: 0.5);
        await t.pump();
        await t.tap(find.text('Counter').first);
        await t.pump();
        await t.tap(find.text('Next'));
        await _wait(t);
        expect(find.text('Create tracker'), findsOneWidget);
        await _reveal(t, 'COUNTER SETTINGS');
        _clean(t);
      });
    }

    testWidgets('steps stay put, and back keeps what was typed', (t) async {
      await open(t);
      await _show(t, env, const NewTrackerScreen());
      final bar = t.getTopLeft(find.text('2 · Kind'));
      await t.tap(find.text('Start from scratch'));
      await _wait(t);
      expect(t.getTopLeft(find.text('2 · Kind')), bar);
      await t.tap(find.text('Next'));
      await _wait(t);
      expect(t.getTopLeft(find.text('2 · Kind')), bar);
      await t.enterText(find.byType(TextField).first, 'Pulse');
      await t.tap(find.text('Back'));
      await _wait(t);
      expect(find.text('Moment log'), findsOneWidget);
      await t.tap(find.text('Next'));
      await _wait(t);
      expect(find.text('Pulse'), findsOneWidget);
      _clean(t);
    });

    testWidgets('from scratch after a preset starts empty', (t) async {
      await open(t);
      await _show(t, env, const NewTrackerScreen());
      final n = env.container.read(builderProvider(-1).notifier);
      n.usePreset((await t.runAsync(() => env.container.read(presetsProvider.future)))!.first);
      n.back();
      expect(env.read(builderProvider(-1)).step, 0);
      n.goKind();
      expect(env.read(builderProvider(-1)).name, '');
      n.pickKind(TrackerKind.counter);
      n.back();
      expect(env.read(builderProvider(-1)).step, 1);
      await t.pumpWidget(const SizedBox());
    });

    for (final type in FieldType.values.where((e) => e != FieldType.calculated)) {
      testWidgets('field editor ${type.name}', (t) async {
        await open(t);
        for (final scale in [1.0, 2.0]) {
          await _show(t, env, Scaffold(body: SingleChildScrollView(padding: const EdgeInsets.all(20), child: FieldEditor(type: type, env: const FieldEditorEnv()))), scale: scale);
          expect(find.text('Save field'), findsOneWidget);
          _clean(t);
        }
      });
    }

    testWidgets('create from Body measurements, then log an entry', (t) async {
      await open(t);
      await _show(t, env, const NewTrackerScreen());
      await t.tap(find.text('Body measurements').first);
      await _wait(t);
      await t.ensureVisible(find.text('Use this preset'));
      await t.pump();
      await t.tap(find.text('Use this preset'));
      await _wait(t);
      await t.tap(find.text('Create tracker'));
      await _wait(t, 400);
      final list = (await t.runAsync(() => env.trackers.active()))! as List;
      expect(list, hasLength(1));
      final id = list.first.id as int;
      final fields = (await t.runAsync(() => env.trackers.fields(id)))! as List;
      expect(fields.length, greaterThanOrEqualTo(7));

      await _show(t, env, EntryFormScreen(trackerId: id));
      await t.enterText(find.byType(TextField).first, '72.4');
      await t.tap(find.text('Save entry'));
      await _wait(t, 400);
      final rows = (await t.runAsync(() => env.entries.all(id)))! as List<Entry>;
      expect(rows, hasLength(1));
      expect(rows.first.values.firstWhere((v) => v.num == 72.4).num, 72.4);
      await t.pump(const Duration(seconds: 8)); // the Undo snackbar
      await t.pump(const Duration(seconds: 1));
      _clean(t);
    });

    testWidgets('editing keeps old values and archives a deleted field', (t) async {
      await open(t);
      final tr = (await t.runAsync(() => env.trackers.create(logDraft())))!;
      final fields = (await t.runAsync(() => env.trackers.fields(tr.id)))! as List;
      final h = fields.firstWhere((f) => f.label == 'Height');
      await t.runAsync(() => env.entries.save(trackerId: tr.id, timestamp: DateTime.now(), values: [EntryValue(fieldNo: h.fieldNo, num: 176)]));
      await _show(t, env, EditTrackerScreen(trackerId: tr.id));
      final p = builderProvider(tr.id);
      final uid = env.read(p).fields.firstWhere((f) => f.d.label == 'Height').uid;
      env.container.read(p.notifier).removeField(uid);
      await t.pump(const Duration(milliseconds: 400));
      await _reveal(t, 'ARCHIVED FIELDS');
      await t.tap(find.text('Save'));
      await _wait(t, 400);
      final after = (await t.runAsync(() => env.trackers.fields(tr.id, includeArchived: true)))! as List;
      expect(after.firstWhere((f) => f.label == 'Height').archivedAt, isNotNull);
      final e = (await t.runAsync(() => env.entries.all(tr.id)))! as List<Entry>;
      expect(e.first.value(h.fieldNo)?.num, 176);
      _clean(t);
    });
  });

  group('entry form', () {
    final drafts = <String, TrackerDraft>{
      'log': logDraft(),
      'momentLog': _kind(TrackerKind.momentLog, const []),
      'milestone': _kind(TrackerKind.milestone, const [], config: const TrackerConfig(startDay: 20220214)),
      'counter': _kind(TrackerKind.counter, const [], config: const TrackerConfig(target: 6)),
      'abstinence': _kind(TrackerKind.abstinence, const [], config: const TrackerConfig(startDay: 20260101)),
      'countdown': _kind(TrackerKind.countdown, const [FieldDraft(label: 'Checklist', type: FieldType.checklist)], config: const TrackerConfig(targetDay: 20271210)),
      'collection': _kind(TrackerKind.collection, const [FieldDraft(label: 'Title', type: FieldType.text, isRequired: true, role: FieldRole.title), FieldDraft(label: 'Rating', type: FieldType.rating), FieldDraft(label: 'Front', type: FieldType.photo)]),
      'expiry': _kind(TrackerKind.expiry, const [FieldDraft(label: 'Name', type: FieldType.text, isRequired: true), FieldDraft(label: 'Expires on', type: FieldType.dateTime, config: FieldConfig(allowFuture: true))]),
      'allTypes': _kind(TrackerKind.log, const [
        FieldDraft(label: 'Num', type: FieldType.number, unit: 'kg'),
        FieldDraft(label: 'Yes', type: FieldType.yesNo),
        FieldDraft(label: 'One', type: FieldType.singleSelect, config: FieldConfig(options: [SelectOption(id: 'a', label: 'Alpha'), SelectOption(id: 'b', label: 'Beta')])),
        FieldDraft(label: 'Many', type: FieldType.multiSelect, config: FieldConfig(options: [SelectOption(id: 'a', label: 'Alpha')])),
        FieldDraft(label: 'Dur', type: FieldType.duration),
        FieldDraft(label: 'Count', type: FieldType.counter),
        FieldDraft(label: 'Slide', type: FieldType.slider, config: FieldConfig(min: 0, max: 10, step: 1)),
        FieldDraft(label: 'Long', type: FieldType.longNote),
      ]),
    };
    for (final e in drafts.entries) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('${e.key} at $scale', (t) async {
          await open(t);
          final tr = (await t.runAsync(() => env.trackers.create(e.value)))!;
          await _show(t, env, EntryFormScreen(trackerId: tr.id), scale: scale);
          expect(find.byType(LachesisFormScaffold), findsOneWidget);
          _clean(t);
        });
      }
    }

    testWidgets('min and max block saving', (t) async {
      await open(t);
      final tr = (await t.runAsync(() => env.trackers.create(logDraft())))!;
      await _show(t, env, EntryFormScreen(trackerId: tr.id));
      await t.enterText(find.byType(TextField).first, '900');
      await t.tap(find.text('Save entry'));
      await _wait(t);
      expect(find.text('Enter 500 kg or less'), findsOneWidget);
      expect((await t.runAsync(() => env.entries.count(tr.id))), 0);
      _clean(t);
    });

    testWidgets('system back asks before losing input, and Undo works after the page closed', (t) async {
      await open(t);
      final tr = (await t.runAsync(() => env.trackers.create(logDraft())))!;
      await _show(t, env, EntryFormScreen(trackerId: tr.id));
      await t.enterText(find.byType(TextField).first, '71');
      await t.pump();
      await t.binding.handlePopRoute();
      await _wait(t);
      expect(find.text('Discard this entry?'), findsOneWidget);
      await t.binding.handlePopRoute();
      await _wait(t);
      await t.tap(find.text('Save entry'));
      await _wait(t, 400);
      expect(await t.runAsync(() => env.entries.count(tr.id)), 1);
      await t.tap(find.text('Undo'));
      await _wait(t, 400);
      expect(await t.runAsync(() => env.entries.count(tr.id)), 0);
      _clean(t);
      await t.pump(const Duration(seconds: 8));
      await t.pump(const Duration(seconds: 1));
    });

    testWidgets('a second entry on the day opens the first', (t) async {
      await open(t);
      final tr = (await t.runAsync(() => env.trackers.create(logDraft(oneEntryPerDay: true))))!;
      final w = ((await t.runAsync(() => env.trackers.fields(tr.id)))! as List).first;
      await t.runAsync(() => env.entries.save(trackerId: tr.id, timestamp: DateTime.now(), values: [EntryValue(fieldNo: w.fieldNo, num: 70)]));
      await _show(t, env, EntryFormScreen(trackerId: tr.id));
      expect(find.text('Edit entry'), findsOneWidget);
      expect(t.widget<TextField>(find.byType(TextField).first).controller!.text, '70.0');
      _clean(t);
    });
  });

  group('calculated', () {
    final env0 = FieldEditorEnv(operands: [const FormulaOperand(alias: 'a', label: 'Weight', type: FormulaType.number)], selfAlias: 'b');
    for (final scale in [1.0, 2.0]) {
      testWidgets('editor and guide at $scale', (t) async {
        await open(t);
        await _show(t, env, CalculatedEditorScreen(env: env0), scale: scale);
        expect(find.text('Save field'), findsOneWidget);
        await t.enterText(find.byType(TextField).at(0), 'round(a, 1)');
        await _wait(t, 100);
        expect(find.textContaining('Valid'), findsOneWidget);
        _clean(t);
        _nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const FormulaGuideScreen()));
        await _wait(t);
        await _reveal(t, '1 · BMI');
        _clean(t);
      });
    }

    testWidgets('a cyclic formula shows its message and cannot be saved', (t) async {
      await open(t);
      await _show(t, env, CalculatedEditorScreen(env: env0));
      await t.enterText(find.byType(TextField).at(1), 'BMI');
      await t.enterText(find.byType(TextField).at(0), 'delta(b)');
      await _wait(t, 100);
      expect(find.text('Circular reference: BMI uses itself'), findsOneWidget);
      final b = t.widget<AppButton>(find.widgetWithText(AppButton, 'Save field'));
      expect(b.onPressed, isNull);
      _clean(t);
    });
  });
}
