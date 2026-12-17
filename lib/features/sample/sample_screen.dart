import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/sample_data_service.dart';
import '../../core/services/service_providers.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/insets.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/widgets.dart';
import '../help/guides.dart';
import '../settings/photo_storage_screen.dart';

/// Sample data that is on the phone right now. Zero trackers means not loaded.
final sampleCountsProvider = FutureProvider.autoDispose<SampleCounts>(
  (ref) => ref.read(sampleDataServiceProvider).counts(),
);

/// Load or remove the example trackers.
class SampleScreen extends ConsumerStatefulWidget {
  const SampleScreen({super.key});

  @override
  ConsumerState<SampleScreen> createState() => _SampleScreenState();
}

class _SampleScreenState extends ConsumerState<SampleScreen> {
  double? _progress;
  String _doing = '';
  bool _removing = false;

  static const _preview = [
    ('monitor_weight', 'green', 'Body measurements', '13 weeks, with photos'),
    ('content_cut', 'purple', 'Haircut', '8 visits'),
    ('smoking_rooms', 'red', 'Cigarettes', '90 days'),
    ('favorite', 'pink', 'Relationship', 'Milestones since 2022'),
  ];

  Future<void> _load() async {
    setState(() {
      _progress = 0;
      _doing = '';
    });
    var ok = false;
    try {
      await ref.read(sampleDataServiceProvider).load(onProgress: (p, name) {
        if (!mounted) return;
        setState(() {
          _progress = p;
          _doing = name;
        });
      });
      ok = true;
    } catch (_) {
      if (mounted) showLachesisSnackBar(context, "Couldn't load the sample data. Nothing was changed.", isError: true);
    }
    ref.invalidate(sampleCountsProvider);
    ref.invalidate(photoStatsProvider);
    if (!mounted) return;
    setState(() => _progress = null);
    // Straight to the filled-in app, not to the Remove button.
    if (ok) GoRouter.maybeOf(context)?.go('/');
  }

  Future<void> _remove(SampleCounts have) async {
    final ok = await showLachesisSheet<bool>(
      context: context,
      title: 'Remove sample data?',
      builder: (sheet) {
        final c = sheet.scheme;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This deletes only the ${countText(have.trackers, 'sample tracker')}, their ${countText(have.entries, 'entry', 'entries')} and ${countText(have.photos, 'photo')}. '
              'Your own trackers, entries and photos stay exactly as they are.',
              style: LachesisType.body.copyWith(color: c.onSurfaceVariant),
            ),
            const SizedBox(height: LachesisSpace.xl),
            AppButton(label: 'Remove sample data', type: AppButtonType.danger, filled: true, fullWidth: true, onPressed: () => Navigator.of(sheet).pop(true)),
            const SizedBox(height: LachesisSpace.sm),
            AppButton(label: 'Keep it', type: AppButtonType.outline, fullWidth: true, onPressed: () => Navigator.of(sheet).pop(false)),
          ],
        );
      },
    );
    if (ok != true || !mounted) return;
    setState(() => _removing = true);
    SampleRemoved? r;
    try {
      r = await ref.read(sampleDataServiceProvider).remove();
    } catch (_) {
      if (mounted) showLachesisSnackBar(context, "Couldn't remove the sample data. Try again.", isError: true);
    }
    ref.invalidate(sampleCountsProvider);
    ref.invalidate(photoStatsProvider);
    if (!mounted) return;
    setState(() => _removing = false);
    if (r != null && r.kept > 0) {
      showLachesisSnackBar(context, '${countText(r.kept, 'sample tracker')} kept because you added your own entries.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scheme;
    final counts = ref.watch(sampleCountsProvider).valueOrNull;
    final loaded = counts != null && counts.trackers > 0;
    final busy = _progress != null || _removing;
    final inset = systemNavBarInset(context);

    return LachesisScaffold(
      header: LachesisHeader(title: 'Sample data', actions: const [OverflowButton(help: sampleGuide)], onBack: () => context.pop()),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 0, LachesisSpace.screenMargin, LachesisSpace.stickyClearance),
            children: [
              LachesisScaffold.gap(),
              if (counts == null)
                const Skeleton(height: 72, radius: LachesisShape.card)
              else if (loaded) ...[
                LachesisCard(
                  child: Row(
                    children: [
                      Icon(Icons.science_rounded, size: 24, color: c.tertiary),
                      const SizedBox(width: LachesisSpace.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Sample data is loaded', style: LachesisType.title.copyWith(color: c.onSurface)),
                            Text(
                              '${countText(counts.trackers, 'tracker')} · ${countText(counts.entries, 'entry', 'entries')} · ${countText(counts.photos, 'photo')}',
                              style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: LachesisSpace.lg),
                Text(
                  'Sample trackers are marked with a flask on their cards. Your own trackers and entries are never touched.',
                  style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant),
                ),
              ] else ...[
                Text(
                  'Load a few months of example entries to see charts, predictions and the calendar filled in.',
                  style: LachesisType.body.copyWith(color: c.onSurfaceVariant),
                ),
                const SizedBox(height: LachesisSpace.lg),
                LachesisGroup(children: [
                  for (final p in _preview) LachesisRow(tile: (icon: p.$1, color: p.$2), title: p.$3, subtitle: p.$4),
                  const LachesisRow(title: 'And more', subtitle: 'Water, sleep, passport, books, a trip'),
                ]),
              ],
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0, 0.25],
                  colors: [c.surface.withValues(alpha: 0), c.surface],
                ),
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(LachesisSpace.screenMargin, LachesisSpace.xl, LachesisSpace.screenMargin, inset + LachesisSpace.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_progress != null) ...[
                      LachesisProgress(percent: (_progress! * 100).clamp(0, 100), semanticLabel: 'Loading sample data'),
                      const SizedBox(height: LachesisSpace.xs),
                      Text(_doing.isEmpty ? 'Getting ready' : 'Building $_doing', style: LachesisType.caption.copyWith(color: c.onSurfaceVariant)),
                      const SizedBox(height: LachesisSpace.md),
                    ],
                    AppButton(
                      label: loaded ? 'Remove sample data' : 'Load sample data',
                      type: loaded ? AppButtonType.danger : AppButtonType.primary,
                      filled: loaded,
                      fullWidth: true,
                      isLoading: busy,
                      onPressed: busy || counts == null ? null : (loaded ? () => _remove(counts) : _load),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
