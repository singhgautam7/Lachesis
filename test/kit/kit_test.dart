import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachesis/app/nav_bar.dart';
import 'package:lachesis/features/detail/detail_common.dart';
import 'package:lachesis/features/help/guides.dart';
import 'package:lachesis/core/motion/motion.dart';
import 'package:lachesis/core/theme/app_theme.dart';
import 'package:lachesis/core/utils/insets.dart';
import 'package:lachesis/shared/widgets/widgets.dart';

import 'kit_helpers.dart';

Material _materialIn(Finder f) => find
    .descendant(of: f, matching: find.byType(Material))
    .evaluate()
    .map((Element e) => e.widget as Material)
    .firstWhere((Material m) => m.shape is RoundedRectangleBorder && m.color != null);

double _radius(Material m) => ((m.shape! as RoundedRectangleBorder).borderRadius as BorderRadius).topLeft.x;

void main() {
  setUpAll(loadFonts);

  testWidgets('button corners morph to 12 while held and return to the pill', (WidgetTester t) async {
    phone(t);
    await t.pumpWidget(
      host(
        Center(
          child: AppButton(label: 'Save', onPressed: () {}),
        ),
      ),
    );
    final Finder b = find.byType(AppButton);
    expect(_radius(_materialIn(b)), 28);
    final TestGesture g = await t.startGesture(t.getCenter(b));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(_radius(_materialIn(b)), closeTo(12, 0.5));
    await g.up();
    await t.pumpAndSettle();
    expect(_radius(_materialIn(b)), 28);
  });

  test('motion levels: off for system or user, subtle on low RAM, else expressive', () {
    expect(resolveMotionLevel(), MotionLevel.expressive);
    expect(resolveMotionLevel(lowRam: true), MotionLevel.subtle);
    expect(resolveMotionLevel(userOff: true, lowRam: true), MotionLevel.off);
    expect(resolveMotionLevel(systemOff: true), MotionLevel.off);
    final ProviderContainer c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(motionLevelProvider), MotionLevel.expressive);
    c.read(lowRamProvider.notifier).state = true;
    expect(c.read(motionLevelProvider), MotionLevel.subtle);
    c.read(reduceMotionProvider.notifier).state = true;
    expect(c.read(motionLevelProvider), MotionLevel.off);
  });

  testWidgets('a row reads its title once, and its trailing value', (WidgetTester t) async {
    final SemanticsHandle handle = t.ensureSemantics();
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: LachesisRow(title: 'Weight', subtitle: 'Today', trailing: const Text('72.6 kg'), onTap: () {}),
        ),
      ),
    );
    expect(t.getSemantics(find.byType(LachesisRow)).label, 'Weight\nToday\n72.6 kg');
    handle.dispose();
  });

  testWidgets('closing a sheet does not bring the keyboard back', (WidgetTester t) async {
    late BuildContext ctx;
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Builder(
            builder: (BuildContext c) {
              ctx = c;
              return LachesisField(controller: TextEditingController(), label: 'Name');
            },
          ),
        ),
      ),
    );
    await t.tap(find.byType(TextField));
    await t.pumpAndSettle();
    expect(t.testTextInput.isVisible, isTrue);
    showLachesisSheet<void>(context: ctx, title: 'Pick', builder: (_) => const SizedBox(height: 40));
    await t.pumpAndSettle();
    Navigator.of(ctx, rootNavigator: true).pop();
    await t.pumpAndSettle();
    expect(t.testTextInput.isVisible, isFalse);
  });

  testWidgets('MotionHost follows disableAnimations', (WidgetTester t) async {
    late MotionLevel seen;
    await t.pumpWidget(
      host(
        Builder(
          builder: (BuildContext c) {
            seen = LachesisMotion.levelOf(c);
            return const SizedBox();
          },
        ),
        disableAnimations: true,
      ),
    );
    expect(seen, MotionLevel.off);
  });

  testWidgets('segmented selected pill is primary, squircle 12', (WidgetTester t) async {
    phone(t);
    await t.pumpWidget(host(SegmentedToggle<int>(options: const <(int, String)>[(0, 'A'), (1, 'B')], selected: 1, onChanged: (_) {})));
    await t.pumpAndSettle();
    final Finder sel = find.ancestor(of: find.text('B'), matching: find.byType(Material)).first;
    final Material m = t.widget<Material>(sel);
    expect(m.color, AppTheme.light.colorScheme.primary);
    expect(_radius(m), 12);
    final Material other = t.widget<Material>(find.ancestor(of: find.text('A'), matching: find.byType(Material)).first);
    expect(other.color, AppTheme.light.colorScheme.surfaceContainer);
    expect(_radius(other), 20);
  });

  testWidgets('selected chip is a 12 dp squircle in secondaryContainer', (WidgetTester t) async {
    phone(t);
    await t.pumpWidget(
      host(
        Column(
          children: <Widget>[
            LachesisChip(label: 'On', selected: true, onTap: () {}),
            LachesisChip(label: 'Off', selected: false, onTap: () {}),
          ],
        ),
      ),
    );
    await t.pumpAndSettle();
    final Material on = t.widget<Material>(find.ancestor(of: find.text('On'), matching: find.byType(Material)).first);
    expect(on.color, AppTheme.light.colorScheme.secondaryContainer);
    expect(_radius(on), 12);
    final Material off = t.widget<Material>(find.ancestor(of: find.text('Off'), matching: find.byType(Material)).first);
    expect(off.shape, isA<StadiumBorder>());
  });

  testWidgets('header pill round trip returns to the exact rest', (WidgetTester t) async {
    phone(t);
    final ScrollController sc = ScrollController();
    await t.pumpWidget(
      host(
        LachesisScaffold(
          header: const LachesisHeader(title: 'Trackers', actions: <Widget>[]),
          body: ListView(
            controller: sc,
            children: <Widget>[
              LachesisScaffold.gap(),
              for (int i = 0; i < 60; i++) SizedBox(height: 56, child: Text('row $i')),
            ],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final Rect rest = t.getRect(find.text('Trackers'));
    sc.jumpTo(300);
    await t.pumpAndSettle();
    expect(t.getRect(find.text('Trackers')), isNot(rest));
    sc.jumpTo(0);
    await t.pumpAndSettle();
    expect(t.getRect(find.text('Trackers')), rest);
  });

  testWidgets('header search bar pins and builds at text 2.0', (WidgetTester t) async {
    phone(t);
    final TextEditingController tc = TextEditingController();
    addTearDown(tc.dispose);
    await t.pumpWidget(host(textScale: 2, LachesisScaffold(
      header: const LachesisHeader(title: 'Trackers'),
      body: CustomScrollView(slivers: <Widget>[
        LachesisScaffold.sliverGap(),
        HeaderSearchBar(child: SearchField(controller: tc, hint: 'Search', onChanged: (_) {}, bare: true)),
        SliverList.builder(itemCount: 40, itemBuilder: (_, int i) => SizedBox(height: 56, child: Text('row $i'))),
      ]),
    )));
    await t.drag(find.byType(CustomScrollView), const Offset(0, -400));
    await t.pumpAndSettle();
    expect(find.byType(SearchField), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('nav insets: gesture bar 24 and 3-button bar 48', (WidgetTester t) async {
    late BuildContext ctx;
    Widget probe() => host(
      Builder(
        builder: (BuildContext c) {
          ctx = c;
          return const SizedBox();
        },
      ),
    );
    phone(t, bottom: 24);
    await t.pumpWidget(probe());
    expect(systemNavBarInset(ctx), 24);
    expect(navBarBottomPadding(ctx), 110);
    expect(navBarBottom(ctx), 22);
    phone(t, bottom: 48);
    await t.pumpWidget(probe());
    expect(systemNavBarInset(ctx), 48);
    expect(navBarBottom(ctx), 56);
    expect(navBarBottomPadding(ctx), 48 + 86 + 8);
    // The pill's top (56 + 56) plus 30 clearance is what the padding covers.
    expect(navBarBottomPadding(ctx), 56 + 56 + 30);
  });

  testWidgets('nav bar shows the selected label and is 56 tall', (WidgetTester t) async {
    phone(t);
    await t.pumpWidget(
      host(
        Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: LachesisNavBar(index: 1, onSelect: (_) {}),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Trackers'), findsOneWidget);
    expect(find.text('Home'), findsNothing);
    expect(t.getSize(find.byType(LachesisNavBar)).height, 56);
    expect(t.getSize(find.byType(LachesisNavBar)).width, inInclusiveRange(270, 310)); // as wide as its items
  });

  for (final double bar in <double>[24, 48]) {
    testWidgets('form scaffold keeps the button above a $bar dp bar', (WidgetTester t) async {
      phone(t, bottom: bar);
      await t.pumpWidget(
        host(
          LachesisFormScaffold(
            title: 'New',
            onClose: () {},
            submitLabel: 'Save',
            onSubmit: () {},
            children: const <Widget>[SizedBox(height: 200)],
          ),
        ),
      );
      await t.pumpAndSettle();
      final Rect r = t.getRect(find.byType(AppButton));
      expect(r.height, 56);
      expect(740 - r.bottom, bar + 16);
    });
  }

  for (final HowToUse guide in <HowToUse>[...kindGuides.values, trackersGuide, newTrackerGuide, calendarGuide, insightsGuide, remindersGuide, widgetsGuide, backupGuide, entriesGuide, compareGuide, archivedGuide, shareGuide, comingUpGuide, sampleGuide, photoStorageGuide, searchGuide]) {
    testWidgets('overflow opens "${guide.title}" and it fits at text 2.0', (WidgetTester t) async {
      phone(t);
      await t.pumpWidget(host(Align(alignment: Alignment.topRight, child: OverflowButton(help: guide)), textScale: 2));
      await t.tap(find.byIcon(Icons.more_vert_rounded));
      await t.pumpAndSettle();
      await t.tap(find.text('How to use'));
      await t.pumpAndSettle();
      expect(find.text(guide.title), findsOneWidget);
      expect(find.text(guide.steps.last.$2), findsOneWidget);
      await t.tap(find.text('Got it'));
      await t.pumpAndSettle();
      expect(find.text(guide.title), findsNothing);
    });
  }

  test('calendar day numbers read on every shade', () {
    for (final ThemeData th in <ThemeData>[AppTheme.light, AppTheme.dark]) {
      final ColorScheme c = th.colorScheme;
      for (int h = 0; h <= 4; h++) {
        final (Color bg, Color on) = dayShade(c, h);
        final double best = contrast(on, bg);
        expect(best, greaterThanOrEqualTo(4.5), reason: '${th.brightness} $h');
      }
    }
  });

  testWidgets('progress is a wave, a track and a stop dot; only the wave when full', (WidgetTester t) async {
    phone(t);
    Future<RenderObject> show(double p) async {
      await t.pumpWidget(host(LachesisProgress(key: ValueKey<double>(p), percent: p)));
      await t.pumpAndSettle();
      return t.renderObject(find.descendant(of: find.byType(LachesisProgress), matching: find.byType(CustomPaint)).first);
    }

    expect(await show(60), paints..line()..circle()..path());
    expect(await show(130), isNot(paints..circle()));
    expect(find.bySemanticsLabel('Progress 100 percent'), findsOneWidget);
  });

  testWidgets('thread paints a track, a progress line, knots and the brass knot', (WidgetTester t) async {
    phone(t);
    await t.pumpWidget(
      host(
        const Padding(
          padding: EdgeInsets.all(20),
          child: ThreadProgress(percent: 60, knots: <double>[0, 30], animate: false),
        ),
      ),
    );
    await t.pumpAndSettle();
    final RenderObject ro = t.renderObject(find.descendant(of: find.byType(ThreadProgress), matching: find.byType(CustomPaint)).first);
    expect(
      ro,
      paints
        ..line()
        ..line()
        ..circle()
        ..circle()
        ..circle()
        ..circle(),
    );
    await t.pumpWidget(
      host(
        const Padding(
          padding: EdgeInsets.all(20),
          child: ThreadProgress(percent: 60, knots: <double>[0, 30]),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 100));
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('Progress 60 percent, 2 marks')), findsOneWidget);
  });

  for (final MapEntry<String, ThemeData> th in kThemes.entries) {
    testWidgets('smoke: every widget at 360 dp, text 2.0, ${th.key}, no overflow', (WidgetTester t) async {
      phone(t, height: 2600);
      final TextEditingController tc = TextEditingController();
      addTearDown(tc.dispose);
      await t.pumpWidget(
        host(
          theme: th.value,
          textScale: 2,
          LachesisScaffold(
            header: LachesisHeader(
              title: 'A rather long header title',
              subtitle: 'Body measurements',
              onBack: () {},
              actions: <Widget>[AppIconButton(icon: Icons.search_rounded, semanticLabel: 'Search', badge: 2, onPressed: () {})],
            ),
            body: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: <Widget>[
                LachesisScaffold.gap(),
                const SectionHeader(label: 'Due soon', count: 3, actionLabel: 'See all'),
                LachesisGroup(
                  children: <Widget>[
                    const LachesisRow(
                      title: 'Body measurements with a long name',
                      subtitle: 'Latest today',
                      tile: (icon: 'monitor_weight', color: 'green'),
                      chevron: true,
                    ),
                    SwitchRow(
                      title: 'Remind me every morning',
                      subtitle: 'Nothing is scheduled until you add one',
                      value: true,
                      onChanged: (_) {},
                    ),
                    const StatRow(label: 'Average this month', value: '72.4 kg'),
                  ],
                ),
                const SizedBox(height: 12),
                const LachesisCard(child: ThreadProgress(percent: 70, knots: <double>[0, 30, 55], animate: false)),
                const BigNumber(label: 'Since', value: '1,748', unit: 'days', sub: 'Longest streak 58 days'),
                Wrap(
                  spacing: 8,
                  children: <Widget>[
                    LachesisChip(label: 'All', selected: true, onTap: () {}),
                    LachesisChip(label: 'Habits', onTap: () {}),
                  ],
                ),
                SegmentedToggle<int>(options: const <(int, String)>[(0, 'Month'), (1, 'Timeline')], selected: 0, onChanged: (_) {}),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: AppButton(label: 'Save changes', icon: Icons.check_rounded, fullWidth: true, onPressed: () {}),
                    ),
                    Expanded(
                      child: AppButton(label: 'Tonal', type: AppButtonType.tonal, fullWidth: true, onPressed: () {}),
                    ),
                  ],
                ),
                AppButton(label: 'Outline', type: AppButtonType.outline, onPressed: () {}),
                AppButton(label: 'Delete', type: AppButtonType.danger, onPressed: () {}),
                const AppButton(label: 'Disabled', onPressed: null, compact: true),
                LachesisField(controller: tc, label: 'Weight', unit: 'kg', errorText: 'Enter a number between 1 and 500'),
                const LachesisField(label: 'Notes', helpText: 'Shown on the entry', leadingIcon: Icons.notes_rounded),
                PickerField(label: 'Date and time', value: 'Thu 26 Nov 2026, 7:40 am', icon: Icons.event_rounded, onTap: () {}),
                SearchField(controller: tc, hint: 'Search trackers', onChanged: (_) {}),
                const Row(
                  children: <Widget>[
                    TrackerTile(icon: 'water_drop', color: 'blue'),
                    SizedBox(width: 8),
                    LockDots(),
                    SizedBox(width: 8),
                    StarRating(value: 3),
                  ],
                ),
                StarRating(value: 2, onChanged: (_) {}),
                const Sparkline(points: <double>[73.4, 73.1, 73.3, 72.9, 73.0, 72.6, 72.4], dotColor: Colors.orange),
                const ThreadTimelineItem(first: true, child: Text('28 Nov, 72.4 kg')),
                const ThreadTimelineItem(current: true, child: Text('21 Nov, 72.9 kg')),
                const ThreadTimelineItem(last: true, child: Text('14 Nov, 73.2 kg')),
                const SizedBox(
                  height: 280,
                  child: EmptyState(title: 'Nothing yet', message: 'Add your first tracker to start a thread.', actionLabel: 'Add tracker'),
                ),
                const Skeleton(width: 80),
                const SkeletonRow(),
                const SizedBox(height: 60, child: LoadingView()),
                RollingNumber(42, style: const TextStyle(fontSize: 24)),
                LachesisNavBar(index: 0, onSelect: (_) {}),
                SizedBox(height: navBarBottomPaddingForTest),
              ],
            ),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 600));
      expect(t.takeException(), isNull);
    });
  }

  for (final scale in <double>[1, 2]) {
    testWidgets('bar tooltip: tap selects, tap outside clears, x$scale', (WidgetTester t) async {
      phone(t);
      await t.pumpWidget(host(
        Scaffold(body: Column(children: <Widget>[MiniBars(values: const <num>[1, 4, 2, 5], labelOf: (i) => 'Day $i', valueOf: (i) => '${<int>[1, 4, 2, 5][i]} cups', first: 'a', last: 'b'), const Spacer(), const Text('outside')])),
        textScale: scale,
      ));
      await t.pump(const Duration(seconds: 2));
      final Rect r = t.getRect(find.byType(ChartTouch));
      await t.tapAt(Offset(r.left + r.width * .625, r.center.dy));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('Day 2'), findsOneWidget);
      expect(find.text('2 cups'), findsOneWidget);
      await t.tap(find.text('outside'));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('Day 2'), findsNothing);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('bar tooltip follows the finger along the bars without lifting it', (WidgetTester t) async {
    phone(t);
    await t.pumpWidget(host(Scaffold(body: ListView(children: <Widget>[MiniBars(values: const <num>[1, 4, 2, 5], labelOf: (i) => 'Day $i', valueOf: (i) => '$i cups')]))));
    await t.pump(const Duration(seconds: 2));
    final Rect r = t.getRect(find.byType(ChartTouch));
    final g = await t.startGesture(Offset(r.left + r.width * .125, r.center.dy));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('Day 0'), findsOneWidget); // shows on touch, before the finger lifts
    for (final x in <double>[.3, .5, .625]) {
      await g.moveTo(Offset(r.left + r.width * x, r.center.dy));
      await t.pump(const Duration(milliseconds: 50));
    }
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Day 2'), findsOneWidget);
    expect(find.text('Day 0'), findsNothing);
    await g.up();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Day 2'), findsOneWidget); // stays after the finger lifts
    expect(t.takeException(), isNull);
  });

  testWidgets('smoke: sheets, dialog, menu, snackbar, pickers, form scaffold at text 2.0', (WidgetTester t) async {
    phone(t, height: 900);
    late BuildContext ctx;
    await t.pumpWidget(
      host(
        textScale: 2,
        Builder(
          builder: (BuildContext c) {
            ctx = c;
            return const Scaffold(body: Center(child: Text('home')));
          },
        ),
      ),
    );
    Future<void> open(Future<Object?> f) async {
      await t.pump();
      await t.pump(const Duration(milliseconds: 700));
      expect(t.takeException(), isNull);
      Navigator.of(ctx, rootNavigator: true).pop();
      await t.pumpAndSettle();
      await f;
    }

    await open(showLachesisSheet<void>(context: ctx, title: 'A sheet title', builder: (_) => const Text('body')));
    await open(
      showLachesisDialog<void>(
        context: ctx,
        title: 'Delete it?',
        message: 'This cannot be undone.',
        actions: (c) => <Widget>[AppButton(label: 'Cancel', type: AppButtonType.text, onPressed: () {})],
      ),
    );
    await open(
      showLachesisMenu<int>(
        context: ctx,
        anchorContext: ctx,
        entries: const <LachesisMenuEntry<int>>[
          LachesisMenuEntry<int>(value: 1, label: 'Edit', icon: Icons.edit_rounded),
          LachesisMenuEntry<int>(value: 2, label: 'Delete', icon: Icons.delete_rounded, danger: true),
        ],
      ),
    );
    await open(
      showDatePickerSheet(
        ctx,
        today: DateTime(2026, 11, 28),
        initial: DateTime(2026, 11, 26),
        last: DateTime(2026, 11, 28),
        note: 'Future dates are off.',
      ),
    );
    await open(showIconColorPicker(context: ctx, icon: 'water_drop', color: 'blue'));
    showLachesisSnackBar(ctx, 'Entry deleted', actionLabel: 'Undo', onAction: () {});
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('Undo'), findsOneWidget);
    expect(t.takeException(), isNull);
    dismissLachesisSnackBar();
    await t.pumpAndSettle();
    // Kuber's snackbar: at the top, a close button, and the future says it was not undone.
    final undone = showLachesisSnackBar(ctx, 'Entry deleted', actionLabel: 'Undo', onAction: () {});
    await t.pump(const Duration(milliseconds: 600));
    expect(t.getTopLeft(find.text('Entry deleted')).dy, lessThan(200));
    await t.tap(find.byIcon(Icons.close_rounded).last);
    await t.pumpAndSettle();
    expect(find.text('Entry deleted'), findsNothing);
    expect(await undone, isFalse);
  });

  testWidgets('date picker returns the tapped day', (WidgetTester t) async {
    phone(t, height: 900);
    late BuildContext ctx;
    await t.pumpWidget(
      host(
        Builder(
          builder: (BuildContext c) {
            ctx = c;
            return const Scaffold();
          },
        ),
      ),
    );
    DateTime? got;
    final Future<DateTime?> f = showDatePickerSheet(
      ctx,
      today: DateTime(2026, 11, 28),
      initial: DateTime(2026, 11, 26),
    ).then((DateTime? d) => got = d);
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Tuesday 17 November 2026'));
    await t.pump();
    await t.tap(find.text('Tue 17 Nov'));
    await t.pumpAndSettle();
    await f;
    expect(got, DateTime(2026, 11, 17));
  });
}

const double navBarBottomPaddingForTest = 110;
