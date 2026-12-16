import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/providers.dart';
import '../../core/model/tracker.dart';
import '../../core/services/native_bridge.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/insets.dart';
import '../../shared/widgets/widgets.dart';
import '../help/guides.dart';
import 'widget_preview.dart';

/// What each kind is for, under its name in the gallery.
const _blurbs = {
  'counter': 'Add one without opening the app',
  'since': 'Days since the last time, and when it is due',
  'countdown': 'Days left until a date',
  'latest': 'The newest value and its trend',
  'due': 'The next things across all trackers',
};

/// The tracker a widget shows until you choose one: the first that fits and is not locked.
Tracker? _firstFor(String kind, List<Tracker> all) {
  final fits = kWidgetKinds.firstWhere((k) => k.$1 == kind).$3;
  return all.where((t) => fits.contains(t.kind) && !t.isLocked).firstOrNull;
}

String _configJson(String kind, int? tracker, String style, bool thread) =>
    jsonEncode({'kind': kind, 'trackerId': kind == 'due' ? null : tracker, 'style': style, 'thread': thread});

Future<void> _pin(BuildContext context, String kind, String json) async {
  if (!await NativeBridge.pinWidget(kind, json) && context.mounted) {
    showLachesisSnackBar(
      context,
      'Your launcher did not take it. Add it from the home screen widget list instead.',
      isError: true,
    );
  }
}

/// Kuber's widget gallery: every widget with your own numbers in it. Plus places it, the card
/// opens its options.
class WidgetsScreen extends ConsumerWidget {
  const WidgetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(trackersProvider).valueOrNull ?? const <Tracker>[];
    final c = Theme.of(context).colorScheme;
    return LachesisScaffold(
      header: LachesisHeader(
        title: 'Widgets',
        onBack: () => Navigator.of(context).maybePop(),
        actions: const [OverflowButton(help: widgetsGuide)],
      ),
      body: ListView.separated(
        padding: EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 0, LachesisSpace.screenMargin, systemNavBarInset(context) + LachesisSpace.xl),
        itemCount: kWidgetKinds.length + 1,
        separatorBuilder: (_, i) => SizedBox(height: i == 0 ? 0 : LachesisSpace.lg),
        itemBuilder: (context, i) {
          if (i == 0) return LachesisScaffold.gap();
          final (kind, label, _) = kWidgetKinds[i - 1];
          final tracker = _firstFor(kind, all);
          final ready = kind == 'due' || tracker != null;
          void open() => context.push('/widgets/$kind');
          return LachesisCard(
            padding: const EdgeInsets.all(LachesisSpace.md),
            onTap: open,
            child: Column(
              children: [
                _Wall(child: WidgetPreview(kind: kind, trackerId: tracker?.id, style: 'surface', thread: true, wide: true)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(LachesisSpace.xs, LachesisSpace.md, 0, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(label, style: LachesisType.title.copyWith(color: c.onSurface)),
                            Text(
                              ready ? _blurbs[kind]! : 'Needs a tracker that fits',
                              style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: LachesisSpace.md),
                      AppIconButton(
                        icon: Icons.add_rounded,
                        kind: AppIconButtonKind.tonal,
                        semanticLabel: 'Add $label to home screen',
                        onPressed: ready ? () => _pin(context, kind, _configJson(kind, tracker?.id, 'surface', true)) : null,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// The backdrop of a preview: a soft wallpaper in the theme's colours.
class _Wall extends StatelessWidget {
  const _Wall({required this.child, this.height});

  final Widget child;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      height: height,
      width: double.infinity,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(LachesisSpace.lg),
      decoration: BoxDecoration(
        borderRadius: LachesisShape.largeR,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c.primaryContainer, c.surfaceContainerHighest],
        ),
      ),
      // A picture of a widget of fixed size, so large text must not grow it.
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: RepaintBoundary(child: FittedBox(fit: BoxFit.scaleDown, child: child)),
      ),
    );
  }
}

/// The options of one [kind]. Without [widgetId] it pins a new widget. With one (the launcher
/// opened it, in a second engine) Save stores the options and the bridge finishes.
class WidgetConfigurator extends ConsumerStatefulWidget {
  const WidgetConfigurator({
    this.widgetId,
    this.kind = 'since',
    this.trackerId,
    this.style = 'surface',
    this.thread = true,
    super.key,
  });

  final int? widgetId;
  final String kind, style;
  final int? trackerId;
  final bool thread;

  @override
  ConsumerState<WidgetConfigurator> createState() => _WidgetConfiguratorState();
}

class _WidgetConfiguratorState extends ConsumerState<WidgetConfigurator> {
  String get _kind => widget.kind;
  late int? _tracker = widget.trackerId;
  late String _style = widget.style;
  late bool _thread = widget.thread;
  bool _wide = true;
  bool get _placed => widget.widgetId != null;

  String _json(int? tracker) => _configJson(_kind, tracker, _style, _thread);

  Future<void> _close() async {
    if (_placed) {
      await NativeBridge.finishWidgetConfig(false);
    } else if (mounted) {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _submit(int? tracker) async {
    if (_placed) {
      await NativeBridge.saveWidgetConfig(widget.widgetId!, _json(tracker));
      await NativeBridge.finishWidgetConfig(true);
    } else {
      await _pin(context, _kind, _json(tracker));
    }
  }

  Future<void> _pickTracker(List<Tracker> options) async {
    final id = await showLachesisSheet<int>(
      context: context,
      title: 'Tracker',
      builder: (sheet) => LachesisGroup(
        children: [
          for (final t in options)
            LachesisRow(
              tile: (icon: t.icon, color: t.color),
              title: t.isLocked ? 'Locked tracker' : t.name,
              leading: t.isLocked
                  ? const Icon(Icons.lock_rounded, size: 20)
                  : null,
              trailing: t.id == _tracker
                  ? Icon(
                      Icons.check_rounded,
                      color: Theme.of(context).colorScheme.primary,
                    )
                  : null,
              onTap: () => Navigator.of(sheet).pop(t.id),
            ),
        ],
      ),
    );
    if (id != null) setState(() => _tracker = id);
  }

  @override
  Widget build(BuildContext context) {
    final kinds = kWidgetKinds.firstWhere((k) => k.$1 == _kind).$3;
    final all = ref.watch(trackersProvider).valueOrNull ?? const <Tracker>[];
    final options = [
      for (final t in all)
        if (kinds.contains(t.kind)) t,
    ];
    final chosen = options.where((t) => t.id == _tracker).firstOrNull ?? _firstFor(_kind, all);
    final needsTracker = _kind != 'due';
    final bottom = systemNavBarInset(context) + LachesisSpace.lg;
    return PopScope(
      canPop: !_placed,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: LachesisScaffold(
        header: LachesisHeader(
          title: kWidgetKinds.firstWhere((k) => k.$1 == _kind).$2,
          onBack: _close,
          backIcon: _placed ? Icons.close_rounded : Icons.arrow_back_rounded,
          backLabel: _placed ? 'Close' : 'Back',
          actions: const [OverflowButton(help: widgetsGuide)],
        ),
        body: Stack(
          children: [
            CustomScrollView(
              slivers: [
                LachesisScaffold.sliverGap(),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: LachesisSpace.screenMargin,
                  ),
                  sliver: SliverList.list(
                    children: [
                      _Wall(
                        height: 232,
                        child: WidgetPreview(kind: _kind, trackerId: chosen?.id, style: _style, thread: _thread, wide: _wide),
                      ),
                      if (needsTracker) ...[
                        const SizedBox(height: LachesisSpace.xl),
                        PickerField(
                          label: 'Tracker',
                          value: chosen == null
                              ? null
                              : (chosen.isLocked
                                    ? 'Locked tracker'
                                    : chosen.name),
                          placeholder: options.isEmpty
                              ? 'No tracker fits this widget'
                              : 'Pick a tracker',
                          enabled: options.isNotEmpty,
                          trailing: const Icon(Icons.expand_more_rounded),
                          onTap: () => _pickTracker(options),
                        ),
                      ],
                      const SizedBox(height: LachesisSpace.xl),
                      const SectionHeader(label: 'Preview size'),
                      _Pick<bool>(
                        options: const [
                          (false, 'Small 2×2'),
                          (true, 'Wide 4×2'),
                        ],
                        selected: _wide,
                        onChanged: (v) => setState(() => _wide = v),
                      ),
                      const SizedBox(height: LachesisSpace.xl),
                      const SectionHeader(label: 'Style'),
                      _Pick<String>(
                        options: const [
                          ('surface', 'Surface'),
                          ('accent', 'Accent'),
                          ('clear', 'Clear'),
                        ],
                        selected: _style,
                        onChanged: (v) => setState(() => _style = v),
                      ),
                      if (_kind == 'since' || _kind == 'counter') ...[
                        const SizedBox(height: LachesisSpace.xl),
                        LachesisGroup(
                          children: [
                            SwitchRow(
                              title: 'Show the progress line',
                              subtitle: 'On the wide size, under the number',
                              value: _thread,
                              onChanged: (v) => setState(() => _thread = v),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: LachesisSpace.stickyClearance),
                    ],
                  ),
                ),
              ],
            ),
            Positioned(left: 0, right: 0, bottom: 0, height: bottom + 88, child: const BottomFade(solidFrom: 0.45)),
            Positioned(
              left: LachesisSpace.screenMargin,
              right: LachesisSpace.screenMargin,
              bottom: bottom,
              child: AppButton(
                label: _placed ? 'Save' : 'Add to home screen',
                fullWidth: true,
                onPressed: needsTracker && chosen == null ? null : () => _submit(chosen?.id),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A single choice: the segmented pills, or wrapped chips when large text would not fit them in a row.
class _Pick<T> extends StatelessWidget {
  const _Pick({
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.textScalerOf(context).scale(14) <= 18) {
      return SegmentedToggle<T>(
        options: options,
        selected: selected,
        onChanged: onChanged,
      );
    }
    return _Clamped(
      child: Wrap(
        spacing: LachesisSpace.sm,
        runSpacing: LachesisSpace.sm,
        children: [
          for (final o in options)
            LachesisChip(
              label: o.$2,
              selected: o.$1 == selected,
              onTap: () => onChanged(o.$1),
            ),
        ],
      ),
    );
  }
}

/// Chips at the largest text size would be wider than the screen: cap their scaling.
class _Clamped extends StatelessWidget {
  const _Clamped({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      MediaQuery.withClampedTextScaling(maxScaleFactor: 1.4, child: child);
}
