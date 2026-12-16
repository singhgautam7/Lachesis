import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/motion/motion.dart';
import '../../core/services/settings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/units/units.dart';
import '../../shared/widgets/widgets.dart';
import '../settings/ripple_tap.dart';

/// First run: three intro pages, a page for name, units and theme, then how to start.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _page = PageController();
  final _name = TextEditingController();
  int _i = 0;

  static const _last = 4;

  @override
  void initState() {
    super.initState();
    _name.text = ref.read(settingsProvider).userName;
  }

  @override
  void dispose() {
    _page.dispose();
    _name.dispose();
    super.dispose();
  }

  void _go(int to) {
    if (to == _i + 1 && _i == 3) ref.read(settingsProvider.notifier).setUserName(_name.text.trim());
    FocusManager.instance.primaryFocus?.unfocus();
    final level = LachesisMotion.levelOf(context);
    if (level == MotionLevel.off) {
      _page.jumpToPage(to);
    } else {
      _page.animateToPage(to, duration: LachesisMotion.tabSlide, curve: LachesisMotion.decelerate);
    }
  }

  Future<void> _finish(String? then) async {
    final s = ref.read(settingsProvider.notifier);
    await s.setUserName(_name.text.trim());
    await s.setOnboarded(true);
    if (!mounted) return;
    context.go('/');
    if (then != null) context.push(then);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scheme;
    final bottom = MediaQuery.viewPaddingOf(context).bottom;
    final top = MediaQuery.viewPaddingOf(context).top;
    return Scaffold(
      backgroundColor: c.surface,
      body: Padding(
        padding: EdgeInsets.only(top: top),
        child: Column(
          children: [
            SizedBox(
              height: 56,
              child: Row(
                children: [
                  if (_i > 0 && _i < 3 || _i == 3 || _i == _last)
                    Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: AppIconButton(icon: Icons.arrow_back_rounded, semanticLabel: 'Back', onPressed: () => _go(_i - 1)),
                    ),
                  const Spacer(),
                  if (_i < 3)
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: AppButton(label: 'Skip', type: AppButtonType.text, medium: true, onPressed: () => _go(3)),
                    ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _page,
                onPageChanged: (v) => setState(() => _i = v),
                children: [
                  _Intro(
                    title: 'Measure what matters',
                    body: 'Weight, waist, progress photos. Every entry is a mark on a thread, and the marks show the shape.',
                    art: const _ThreadArt(knots: [0, 25, 50, 75, 100], labels: ['75.5', '74.6', '73.9', '73.1', '72.4']),
                  ),
                  _Intro(
                    title: 'And the moments between',
                    body: 'The last haircut, a first date, the day you stopped. Lachesis counts the days and learns the gaps.',
                    art: const _ThreadArt(knots: [5, 36, 70, 95], labels: ['24 d', '26 d', '23 d', 'in 3 d']),
                  ),
                  const _Intro(
                    title: 'Count it, or count down',
                    body: 'One tap for every glass or cigarette. Days until the trip, the exam, the passport renewal.',
                    art: _CountArt(),
                  ),
                  _YourWay(name: _name),
                  _Start(onPick: _finish),
                ],
              ),
            ),
            if (_i < _last)
              Padding(
                padding: EdgeInsets.fromLTRB(20, 16, 20, bottom + 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _Dots(count: 4, at: _i),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        if (_i > 0 && _i < 3) ...[
                          Expanded(child: AppButton(label: 'Back', type: AppButtonType.outline, fullWidth: true, onPressed: () => _go(_i - 1))),
                          const SizedBox(width: LachesisSpace.md),
                        ],
                        Expanded(child: AppButton(label: 'Next', fullWidth: true, onPressed: () => _go(_i + 1))),
                      ],
                    ),
                  ],
                ),
              )
            else
              SizedBox(height: bottom + 16),
          ],
        ),
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.at});

  final int count;
  final int at;

  @override
  Widget build(BuildContext context) {
    final c = context.scheme;
    return Semantics(
      label: 'Step ${at + 1} of $count',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: LachesisMotion.of(context, LachesisMotion.fxDefault),
              curve: LachesisMotion.curveEffects,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == at ? 20 : 8,
              height: 8,
              decoration: BoxDecoration(color: i == at ? c.primary : c.outlineVariant, borderRadius: LachesisShape.fullR),
            ),
        ],
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro({required this.title, required this.body, required this.art});

  final String title;
  final String body;
  final Widget art;

  @override
  Widget build(BuildContext context) {
    final c = context.scheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: LachesisSpace.screenMargin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(height: 300, child: Center(child: art)),
          const SizedBox(height: LachesisSpace.md),
          Text(title, style: LachesisType.pageTitle.copyWith(fontSize: 32, height: 40 / 32, color: c.onSurface)),
          const SizedBox(height: LachesisSpace.md),
          Text(body, style: LachesisType.body.copyWith(color: c.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class _ThreadArt extends StatelessWidget {
  const _ThreadArt({required this.knots, required this.labels});

  final List<double> knots;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final c = context.scheme;
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth - 24;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ThreadProgress(percent: knots.last, knots: knots.sublist(0, knots.length - 1)),
          const SizedBox(height: LachesisSpace.sm),
          SizedBox(
            height: 20,
            child: Stack(
              children: [
                for (var i = 0; i < knots.length; i++)
                  Positioned(
                    left: 12 + w * knots[i] / 100 - 24,
                    width: 48,
                    child: Text(
                      labels[i],
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      style: LachesisType.small.copyWith(
                        color: i == knots.length - 1 ? c.tertiary : c.onSurfaceVariant,
                        fontWeight: i == knots.length - 1 ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    });
  }
}

class _CountArt extends StatelessWidget {
  const _CountArt();

  @override
  Widget build(BuildContext context) {
    final c = context.scheme;
    Widget card(String label, Widget big, Widget? foot) => Expanded(
          child: LachesisCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label.toUpperCase(), style: LachesisType.label.copyWith(color: c.onSurfaceVariant)),
                const SizedBox(height: LachesisSpace.xs),
                big,
                if (foot != null) ...[const SizedBox(height: LachesisSpace.sm), foot],
              ],
            ),
          ),
        );
    final bigStyle = LachesisType.hero(36);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        card(
          'Water',
          Text.rich(TextSpan(children: [
            TextSpan(text: '5', style: bigStyle.copyWith(color: c.onSurface)),
            TextSpan(text: ' / 8', style: LachesisType.body.copyWith(color: c.onSurfaceVariant)),
          ])),
          AppIconButton(icon: Icons.add_rounded, glyphSize: 22, kind: AppIconButtonKind.filled, semanticLabel: 'Example', onPressed: () {}),
        ),
        const SizedBox(width: LachesisSpace.md),
        card(
          'Goa trip',
          Text('12', style: bigStyle.copyWith(color: c.onSurface)),
          Text('days to go', style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant)),
        ),
      ],
    );
  }
}

class _YourWay extends ConsumerWidget {
  const _YourWay({required this.name});

  final TextEditingController name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.scheme;
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: LachesisSpace.screenMargin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Make it yours', style: LachesisType.pageTitle.copyWith(color: c.onSurface)),
          const SizedBox(height: LachesisSpace.xs),
          Text('You can change all of this later in Settings.', style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant)),
          const SizedBox(height: LachesisSpace.xl),
          LachesisField(
            controller: name,
            label: 'Your name',
            hint: 'Optional',
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
          ),
          const SizedBox(height: LachesisSpace.xl),
          Text('UNITS', style: LachesisType.label.copyWith(color: c.onSurfaceVariant)),
          const SizedBox(height: LachesisSpace.sm),
          SegmentedToggle<UnitSystem>(
            options: const [(UnitSystem.metric, 'Metric · kg, cm'), (UnitSystem.imperial, 'Imperial · lb, in')],
            selected: s.unitSystem,
            onChanged: n.setUnitSystem,
          ),
          const SizedBox(height: LachesisSpace.xl),
          Text('THEME', style: LachesisType.label.copyWith(color: c.onSurfaceVariant)),
          const SizedBox(height: LachesisSpace.sm),
          RippleTap(
            builder: (pos) => SegmentedToggle<ThemeMode>(
              options: const [(ThemeMode.light, 'Light'), (ThemeMode.dark, 'Dark'), (ThemeMode.system, 'System')],
              selected: s.themeMode,
              onChanged: (m) => ThemeRipple.of(context).run(pos(), () => n.setThemeMode(m)),
            ),
          ),
          const SizedBox(height: LachesisSpace.xl),
        ],
      ),
    );
  }
}

class _Start extends StatelessWidget {
  const _Start({required this.onPick});

  final Future<void> Function(String? then) onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.scheme;
    const rows = [
      (Icons.auto_awesome_rounded, 'Start from a preset', '12 ready-made trackers: body, haircut, water…', '/new'),
      (Icons.science_rounded, 'Load sample data', 'Explore a filled-in app. Remove it in one tap.', '/sample'),
      (Icons.add_rounded, 'Start empty', 'Build your first tracker from scratch', null),
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: LachesisSpace.screenMargin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('How do you want to start?', style: LachesisType.pageTitle.copyWith(color: c.onSurface)),
          const SizedBox(height: LachesisSpace.xs),
          Text('Pick one. Nothing leaves this phone.', style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant)),
          const SizedBox(height: LachesisSpace.xl),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: 2),
            _StartRow(
              icon: rows[i].$1,
              title: rows[i].$2,
              sub: rows[i].$3,
              primary: i == 0,
              radius: BorderRadius.vertical(
                top: Radius.circular(i == 0 ? 20 : 6),
                bottom: Radius.circular(i == rows.length - 1 ? 20 : 6),
              ),
              onTap: () => onPick(i == 2 ? '/new' : rows[i].$4),
            ),
          ],
        ],
      ),
    );
  }
}

class _StartRow extends StatelessWidget {
  const _StartRow({
    required this.icon,
    required this.title,
    required this.sub,
    required this.primary,
    required this.radius,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String sub;
  final bool primary;
  final BorderRadius radius;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.scheme;
    final fg = primary ? c.onPrimary : c.onSurface;
    final sub2 = primary ? c.onPrimary : c.onSurfaceVariant;
    return Pressable(
      kind: PressKind.row,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 72),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(color: primary ? c.primary : c.surfaceContainer, borderRadius: radius),
        child: Row(
          children: [
            Icon(icon, size: 24, color: primary ? c.onPrimary : c.primary),
            const SizedBox(width: LachesisSpace.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: LachesisType.title.copyWith(color: fg)),
                  Text(sub, style: LachesisType.caption.copyWith(color: sub2)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 20, color: sub2),
          ],
        ),
      ),
    );
  }
}
