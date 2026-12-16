import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/providers.dart';
import '../../core/model/tracker.dart';
import '../../core/services/native_bridge.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/insets.dart';
import '../../shared/widgets/widgets.dart';
import '../help/guides.dart';
import 'widget_preview.dart';

/// Add a widget: pick the options, watch the preview, pin it.
class WidgetsScreen extends StatelessWidget {
  const WidgetsScreen({super.key});

  @override
  Widget build(BuildContext context) => const WidgetConfigurator();
}

/// The one configurator. Without [widgetId] it pins a new widget. With one (the launcher opened
/// it, in a second engine) the kind is fixed, Save stores the options and the bridge finishes.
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
  late String _kind = widget.kind;
  late int? _tracker = widget.trackerId;
  late String _style = widget.style;
  late bool _thread = widget.thread;
  bool _wide = true;
  bool get _placed => widget.widgetId != null;

  String _json(int? tracker) => jsonEncode({
    'kind': _kind,
    'trackerId': _kind == 'due' ? null : tracker,
    'style': _style,
    'thread': _thread,
  });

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
    } else if (!await NativeBridge.pinWidget(_kind, _json(tracker)) && mounted) {
      showLachesisSnackBar(
        context,
        'Your launcher did not take it. Add it from the home screen widget list instead.',
        isError: true,
      );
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
    final s = Theme.of(context).colorScheme;
    final kinds = kWidgetKinds.firstWhere((k) => k.$1 == _kind).$3;
    final all = ref.watch(trackersProvider).valueOrNull ?? const <Tracker>[];
    final options = [
      for (final t in all)
        if (kinds.contains(t.kind)) t,
    ];
    final chosen = options.where((t) => t.id == _tracker).firstOrNull ?? options.where((t) => !t.isLocked).firstOrNull;
    final needsTracker = _kind != 'due';
    final bottom = systemNavBarInset(context) + LachesisSpace.lg;
    return PopScope(
      canPop: !_placed,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: LachesisScaffold(
        header: LachesisHeader(
          title: 'Widget',
          onBack: _close,
          backIcon: Icons.close_rounded,
          backLabel: 'Close',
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
                      Container(
                        height: 210,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(
                            LachesisShape.extraLarge,
                          ),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              s.surfaceContainerHighest,
                              s.surfaceContainerLow,
                            ],
                          ),
                        ),
                        child: RepaintBoundary(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: WidgetPreview(
                              kind: _kind,
                              trackerId: chosen?.id,
                              style: _style,
                              thread: _thread,
                              wide: _wide,
                            ),
                          ),
                        ),
                      ),
                      if (!_placed) ...[
                        const SizedBox(height: LachesisSpace.xl),
                        const SectionHeader(label: 'Type'),
                        _Clamped(
                          child: Wrap(
                            spacing: LachesisSpace.sm,
                            runSpacing: LachesisSpace.sm,
                            children: [
                              for (final k in kWidgetKinds)
                                LachesisChip(
                                  label: k.$2,
                                  selected: k.$1 == _kind,
                                  onTap: () => setState(() {
                                    _kind = k.$1;
                                    _tracker = null;
                                  }),
                                ),
                            ],
                          ),
                        ),
                      ],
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
                              title: 'Show the thread',
                              subtitle: 'A line under the number',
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
