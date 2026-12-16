import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/providers.dart';
import '../../core/model/enums.dart';
import '../../core/motion/motion.dart';
import '../../core/services/preset_service.dart';
import '../../core/services/service_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/insets.dart';
import '../../shared/widgets/widgets.dart';
import '../help/guides.dart';
import 'builder_state.dart';
import 'field_editor.dart';
import 'tracker_form.dart';

final presetsProvider = FutureProvider.autoDispose<List<Preset>>((ref) => ref.read(presetServiceProvider).loadAll());

Future<bool> confirmDiscard(BuildContext context) =>
    showConfirmDialog(context, title: 'Discard changes?', message: 'What you changed on this tracker will be lost.', confirmLabel: 'Discard');

/// Presets, kind and form as three steps of one route. System back goes one step back.
class NewTrackerScreen extends ConsumerStatefulWidget {
  const NewTrackerScreen({super.key});

  @override
  ConsumerState<NewTrackerScreen> createState() => _NewTrackerScreenState();
}

class _NewTrackerScreenState extends ConsumerState<NewTrackerScreen> {
  static const _id = -1;
  int _prev = 0;
  bool _busy = false;

  BuilderNotifier get _n => ref.read(builderProvider(_id).notifier);

  Future<void> _exit() async {
    final s = ref.read(builderProvider(_id));
    if (!s.dirty || await confirmDiscard(context)) {
      if (mounted) Navigator.of(context).pop();
    }
  }

  Future<void> _back() async {
    if (ref.read(builderProvider(_id)).step == 0) {
      await _exit();
    } else {
      _n.back();
    }
  }

  Future<void> _create() async {
    final err = _n.validate();
    if (err != null) {
      showLachesisSnackBar(context, err, isError: true);
      LachesisHaptics.reject();
      return;
    }
    setState(() => _busy = true);
    final t = await _n.create(ref.read(trackerRepositoryProvider));
    LachesisHaptics.confirm();
    if (!mounted) return;
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.pushReplacement('/tracker/${t.id}');
    } else {
      Navigator.of(context).pop(t.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final step = ref.watch(builderProvider(_id).select((s) => s.step));
    final forward = step >= _prev;
    _prev = step;
    final kind = ref.watch(builderProvider(_id).select((s) => s.kind));
    final level = LachesisMotion.levelOf(context);
    final back = AppButton(label: 'Back', type: AppButtonType.outline, fullWidth: true, onPressed: _busy ? null : _back);
    final Widget page = switch (step) {
      0 => _PresetsStep(key: const ValueKey(0), onBlank: _n.goKind),
      1 => _KindStep(key: const ValueKey(1), initial: kind, back: back, onNext: _n.pickKind),
      _ => LachesisFormBody(
          key: const ValueKey(2),
          submitLabel: 'Create tracker',
          isLoading: _busy,
          onSubmit: _busy ? null : _create,
          secondary: back,
          children: trackerFormChildren(_id),
        ),
    };
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) {
        if (!did) _back();
      },
      child: LachesisScaffold(
        header: LachesisHeader(
          title: 'New tracker',
          onBack: step == 0 ? _exit : _back,
          backIcon: step == 0 ? Icons.close_rounded : Icons.arrow_back_rounded,
          backLabel: step == 0 ? 'Close' : 'Back',
          actions: [OverflowButton(help: step == 2 ? kindGuides[kind] : newTrackerGuide)],
        ),
        // The header and the steps stay where they are. Only what is under them changes.
        body: Column(children: [
          LachesisScaffold.gap(),
          Padding(padding: const EdgeInsets.symmetric(horizontal: LachesisSpace.screenMargin), child: _Steps(step)),
          Expanded(
            child: NotificationListener<ScrollNotification>(
              onNotification: (_) => true,
              child: ClipRect(
                child: AnimatedSwitcher(
                  duration: level == MotionLevel.off ? Duration.zero : LachesisMotion.tabSlide,
                  switchInCurve: const Interval(0.3, 1, curve: LachesisMotion.decelerate),
                  switchOutCurve: const Interval(0.65, 1),
                  transitionBuilder: (child, anim) {
                    final incoming = child.key == ValueKey(step);
                    final dx = level == MotionLevel.expressive ? 0.12 : 0.0;
                    final offset = Tween<Offset>(begin: Offset(incoming == forward ? dx : -dx, 0), end: Offset.zero).animate(anim);
                    return FadeTransition(opacity: anim, child: SlideTransition(position: offset, child: child));
                  },
                  child: page,
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Where you are: three bars that fill as the steps go by.
class _Steps extends StatelessWidget {
  const _Steps(this.active);
  final int active;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Step ${active + 1} of 3',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(spacing: 6, children: [
        for (final (i, s) in ['Start from', 'Kind', 'Fields'].indexed)
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 6, children: [
              AnimatedContainer(
                duration: LachesisMotion.of(context, LachesisMotion.fxDefault),
                height: 4,
                decoration: BoxDecoration(color: i <= active ? c.primary : c.surfaceContainerHighest, borderRadius: LachesisShape.fullR),
              ),
              Text('${i + 1} · $s', maxLines: 1, overflow: TextOverflow.ellipsis, style: LachesisType.label.copyWith(letterSpacing: 0, color: i == active ? c.onSurface : c.onSurfaceVariant)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _PresetsStep extends ConsumerWidget {
  const _PresetsStep({required this.onBlank, super.key});
  final VoidCallback onBlank;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Theme.of(context).colorScheme;
    final presets = ref.watch(presetsProvider).valueOrNull ?? const <Preset>[];
    return ListView(
        padding: EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 0, LachesisSpace.screenMargin, systemNavBarInset(context) + 24),
        children: [
          LachesisCard(
            onTap: onBlank,
            child: Row(spacing: 16, children: [
              Container(width: 40, height: 40, decoration: BoxDecoration(color: c.primary, borderRadius: LachesisShape.mediumR), child: Icon(Icons.add_rounded, color: c.onPrimary)),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Start from scratch', style: LachesisType.title.copyWith(color: c.onSurface)),
                  Text('Pick a kind, then add your own fields', style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant)),
                ]),
              ),
              Icon(Icons.chevron_right_rounded, color: c.onSurfaceVariant),
            ]),
          ),
          const SizedBox(height: LachesisSpace.sectionGap),
          SectionHeader(label: 'Presets', count: presets.length),
          CardPairs(
            children: [
              for (final p in presets)
                LachesisCard(
                  padding: const EdgeInsets.all(14),
                  onTap: () => _preview(context, ref, p),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    TrackerTile(icon: p.draft.icon, color: p.draft.color),
                    const SizedBox(height: 12),
                    Text(p.draft.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: LachesisType.titleSmall.copyWith(color: c.onSurface)),
                    Text(p.draft.kind.label, style: LachesisType.small.copyWith(color: c.onSurfaceVariant)),
                  ]),
                ),
            ],
          ),
        ],
      );
  }

  Future<void> _preview(BuildContext context, WidgetRef ref, Preset p) async {
    final use = await showLachesisSheet<bool>(
      context: context,
      builder: (ctx) {
        final c = Theme.of(ctx).colorScheme;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(spacing: 16, children: [
            TrackerTile(icon: p.draft.icon, color: p.draft.color, size: 48),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.draft.name, style: LachesisType.headerTitle.copyWith(color: c.onSurface)),
                Text(p.tagline, style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant)),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          SectionHeader(label: 'Fields', count: p.draft.fields.length),
          LachesisGroup(children: [
            for (final f in p.draft.fields)
              LachesisRow(
                title: f.label,
                subtitle: f.type == FieldType.calculated ? '${f.type.label} · ${f.formula ?? ''}' : fieldSubtitle(f),
                leading: Icon(typeIcon(f.type), color: c.onSurfaceVariant, size: 20),
              ),
          ]),
          const SizedBox(height: 12),
          Text('You can rename, add or remove fields on the next step.', style: LachesisType.caption.copyWith(color: c.onSurfaceVariant)),
          const SizedBox(height: 16),
          AppButton(label: 'Use this preset', fullWidth: true, onPressed: () => Navigator.pop(ctx, true)),
        ]);
      },
    );
    if (use == true) ref.read(builderProvider(-1).notifier).usePreset(p);
  }
}

const _kindBlurb = <TrackerKind, (String, String)>{
  TrackerKind.log: ('Measure numbers and photos over time', 'Body measurements, sleep'),
  TrackerKind.momentLog: ('Days since the last time, and when it is due', 'Haircut, nail cutting'),
  TrackerKind.milestone: ('A start date and the moments after it', 'Relationship, new job'),
  TrackerKind.counter: ('One tap per time, with an optional daily limit', 'Cigarettes, water'),
  TrackerKind.abstinence: ('Days without it, best streak, slips', 'No alcohol, no sugar'),
  TrackerKind.countdown: ('Days until a date. Becomes a milestone after', 'Trip, exam'),
  TrackerKind.collection: ('Items with rating, status and notes', 'Books, films'),
  TrackerKind.expiry: ('Dates things run out, and what is next', 'Passport, medicines'),
};

class _KindStep extends StatefulWidget {
  const _KindStep({required this.initial, required this.back, required this.onNext, super.key});
  final TrackerKind? initial;
  final Widget back;
  final ValueChanged<TrackerKind> onNext;
  @override
  State<_KindStep> createState() => _KindStepState();
}

class _KindStepState extends State<_KindStep> {
  late TrackerKind _sel = widget.initial ?? TrackerKind.log;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final level = LachesisMotion.levelOf(context);
    final kinds = TrackerKind.values;
    return LachesisFormBody(
      secondary: widget.back,
      submitLabel: 'Next',
      onSubmit: () => widget.onNext(_sel),
      children: [
        Column(spacing: 2, children: [
          for (final (i, k) in kinds.indexed)
            Pressable(
              onTap: () {
                LachesisHaptics.tick();
                setState(() => _sel = k);
              },
              kind: PressKind.row,
              child: AnimatedContainer(
                duration: level == MotionLevel.off ? Duration.zero : LachesisMotion.fxFast,
                constraints: const BoxConstraints(minHeight: 72),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: k == _sel ? c.secondaryContainer : c.surfaceContainer,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(i == 0 ? 20 : 6),
                    bottom: Radius.circular(i == kinds.length - 1 ? 20 : 6),
                  ),
                ),
                child: Row(spacing: 16, children: [
                  Icon(k == _sel ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: k == _sel ? c.primary : c.outline),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(k.label, style: LachesisType.title.copyWith(color: k == _sel ? c.onSecondaryContainer : c.onSurface)),
                      Text(_kindBlurb[k]!.$1, style: LachesisType.caption.copyWith(color: k == _sel ? c.onSecondaryContainer : c.onSurfaceVariant)),
                      Text(_kindBlurb[k]!.$2, style: LachesisType.small.copyWith(color: k == _sel ? c.onSecondaryContainer : c.onSurfaceVariant)),
                    ]),
                  ),
                ]),
              ),
            ),
        ]),
      ],
    );
  }
}
