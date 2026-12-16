import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/insets.dart';
import '../../shared/widgets/widgets.dart';

/// Screen 31: three worked examples of a calculated field.
class FormulaGuideScreen extends StatelessWidget {
  const FormulaGuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final sub = LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant);
    final below = systemNavBarInset(context) + 16;
    return Scaffold(
      backgroundColor: c.surface,
      body: LachesisScaffold(
        header: LachesisHeader(title: 'Calculated fields', onBack: () => Navigator.of(context).maybePop()),
        body: Column(children: [
          Expanded(
            child: Stack(children: [ListView(
              padding: const EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 0, LachesisSpace.screenMargin, 24),
              children: [
                LachesisScaffold.gap(),
                Text('A calculated field works out a value from the other fields in the same entry, or from earlier entries. Each number or date field gets a letter.', style: LachesisType.body.copyWith(color: c.onSurfaceVariant, fontSize: 15)),
                const SizedBox(height: LachesisSpace.sectionGap),
                const SectionHeader(label: '1 · BMI'),
                LachesisCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
                    Text.rich(TextSpan(style: sub, children: [
                      const TextSpan(text: 'Weight is '),
                      _al(context, 'a', 0),
                      const TextSpan(text: ' in kg, height is '),
                      _al(context, 'b', 1),
                      const TextSpan(text: ' in cm. BMI is weight over height in metres, squared.'),
                    ])),
                    _Code([_fn(context, 'round'), const TextSpan(text: '('), _al(context, 'a', 0), const TextSpan(text: ' / ('), _al(context, 'b', 1), const TextSpan(text: '/100)^2, 1)')]),
                    Wrap(spacing: 16, runSpacing: 4, children: [
                      Text('a = 72.4', style: _tab(c)),
                      Text('b = 176', style: _tab(c)),
                      Text('= 23.4', style: _tab(c).copyWith(color: c.onSurface, fontWeight: FontWeight.w700)),
                    ]),
                  ]),
                ),
                const SizedBox(height: LachesisSpace.sectionGap),
                const SectionHeader(label: '2 · Weekly weight change'),
                LachesisCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
                    Text.rich(TextSpan(style: sub, children: [const TextSpan(text: 'If you weigh in once a week, '), _fn(context, 'delta'), const TextSpan(text: ' gives the change since the last entry.')])),
                    _Code([_fn(context, 'delta'), const TextSpan(text: '('), _al(context, 'a', 0), const TextSpan(text: ')')]),
                    LachesisGroup(children: [
                      for (final r in const [('28 Nov', '72.4', '−0.5'), ('21 Nov', '72.9', '−0.2'), ('14 Nov', '73.1', '−0.5')])
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          child: Row(children: [
                            Expanded(child: Text(r.$1, style: _tab(c))),
                            SizedBox(width: 60, child: Text(r.$2, textAlign: TextAlign.right, style: _tab(c))),
                            SizedBox(width: 60, child: Text(r.$3, textAlign: TextAlign.right, style: _tab(c).copyWith(color: c.primary, fontWeight: FontWeight.w700))),
                          ]),
                        ),
                    ]),
                  ]),
                ),
                const SizedBox(height: LachesisSpace.sectionGap),
                const SectionHeader(label: '3 · Days between haircuts'),
                LachesisCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
                    _Code([_fn(context, 'days_between'), const TextSpan(text: '('), _al(context, 'd', 3), const TextSpan(text: ', '), _fn(context, 'prev'), const TextSpan(text: '('), _al(context, 'd', 3), const TextSpan(text: '))')]),
                    Text('The gap Lachesis uses to predict the next one.', style: LachesisType.caption.copyWith(color: c.onSurfaceVariant)),
                  ]),
                ),
              ],
            ),
              const Positioned(left: 0, right: 0, bottom: 0, height: LachesisFormScaffold.fade, child: BottomFade()),
            ]),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 0, LachesisSpace.screenMargin, below),
            child: AppButton(
              label: 'Try it on Body measurements',
              fullWidth: true,
              onPressed: () => GoRouter.maybeOf(context)?.push('/new'),
            ),
          ),
        ]),
      ),
    );
  }

  TextStyle _tab(ColorScheme c) => LachesisType.caption.copyWith(color: c.onSurfaceVariant, fontFeatures: const [FontFeature.tabularFigures()]);

  InlineSpan _al(BuildContext context, String l, int i) {
    final col = context.colors;
    return TextSpan(text: l, style: LachesisType.mono(size: 14, w: 600).copyWith(color: col.aliasColors[i], backgroundColor: col.aliasFill(i)));
  }

  InlineSpan _fn(BuildContext context, String s) => TextSpan(text: s, style: LachesisType.mono(size: 14, w: 600).copyWith(color: Theme.of(context).colorScheme.primary));
}

class _Code extends StatelessWidget {
  const _Code(this.spans);
  final List<InlineSpan> spans;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: c.surfaceContainerHigh, borderRadius: LachesisShape.mediumR),
      child: Text.rich(TextSpan(style: LachesisType.mono(size: 14, w: 500).copyWith(color: c.onSurface), children: spans)),
    );
  }
}
