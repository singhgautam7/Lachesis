import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/app_theme.dart';
import 'app_icon_button.dart';

part 'header_search_bar.dart';

/// Geometry of the pill header (Kuber v7.0.0-c). Thresholds and timings live
/// on `LachesisMotion` (`pillAt`, `headerAt`).
abstract final class HeaderSpec {
  /// Rest: 14 above the 48 dp row, 12 below it.
  static const double padTop = 14;
  static const double padBottom = LachesisSpace.md;
  static const double row = 48;

  /// The pill: 12 in from each side, 8 under the status bar, 56 tall, radius 28.
  static const double margin = 12;
  static const double top = 8;
  static const double pillHeight = 56;
  static const double radius = 28;

  /// The title is 22 at rest and 16 in the pill.
  static const double titleScale = 16 / 22;

  /// Narrower than this the pill drops its title (its semantics stay).
  static const double minTitle = 96;

  /// A side without a button gives the title this much more room.
  static const double noButtonShift = 8;
  static const double subtitleFadeEnd = 0.4;
  static const double titleDropEnd = 0.6;
}

/// The one header, inside a [LachesisScaffold]. Lead (back or close) button,
/// title with optional subtitle, up to four actions. It turns into a floating
/// pill once the page scrolls, and always holds the same widgets.
class LachesisHeader extends StatelessWidget {
  const LachesisHeader({
    required this.title,
    this.onBack,
    this.backIcon = Icons.arrow_back_rounded,
    this.backLabel = 'Back',
    this.actions = const <Widget>[],
    this.subtitle,
    this.pillTitle,
    super.key,
  });

  /// Empty on Home, where the greeting lives in the body.
  final String title;

  /// Null on a tab root. A form passes `Icons.close_rounded` as [backIcon].
  final VoidCallback? onBack;
  final IconData backIcon;
  final String backLabel;
  final List<Widget> actions;
  final String? subtitle;

  /// What the title says once the header is the pill (Home: "Home"). The two
  /// cross-fade. Null keeps [title].
  final String? pillTitle;

  (double, double) _lines(BuildContext context) {
    double h(TextStyle style) {
      final TextPainter tp = TextPainter(
        text: TextSpan(text: 'Ag', style: style),
        maxLines: 1,
        textScaler: MediaQuery.textScalerOf(context),
        textDirection: Directionality.of(context),
      )..layout();
      final double v = tp.height;
      tp.dispose();
      return v;
    }

    return (h(LachesisType.headerTitle), subtitle == null ? 0.0 : h(LachesisType.bodySmall));
  }

  /// Height of the header at rest below the status bar, measured so it holds
  /// at every text size.
  double restHeight(BuildContext context) {
    final (double t, double s) = _lines(context);
    return HeaderSpec.padTop + math.max(HeaderSpec.row, t + s) + HeaderSpec.padBottom;
  }

  @override
  Widget build(BuildContext context) {
    final _HeaderScope? scope = _HeaderScope.maybeOf(context);
    final bool hasBack = onBack != null;
    final (double, double) lines = _lines(context);
    final double rest = scope?.restHeight ?? restHeight(context);
    final Widget content = SizedBox(
      height: rest,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          hasBack ? LachesisSpace.lg : LachesisSpace.screenMargin,
          HeaderSpec.padTop,
          actions.isEmpty ? LachesisSpace.screenMargin : LachesisSpace.lg,
          HeaderSpec.padBottom,
        ),
        child: Row(
          children: <Widget>[
            if (hasBack) ...<Widget>[AppIconButton(icon: backIcon, onPressed: onBack, semanticLabel: backLabel), const SizedBox(width: 6)],
            Expanded(
              child: _TitleSlot(
                title: title,
                pillTitle: pillTitle,
                subtitle: subtitle,
                titleHeight: lines.$1,
                subtitleHeight: lines.$2,
                progress: scope?.progress ?? kAlwaysDismissedAnimation,
                pilled: scope?.pilled ?? ValueNotifier<bool>(false),
                leadShift: hasBack ? 0 : HeaderSpec.noButtonShift,
                trailShift: actions.isEmpty ? HeaderSpec.noButtonShift : 0,
                dropBelow: MediaQuery.textScalerOf(context).scale(1) >= 1.5 ? double.infinity : HeaderSpec.minTitle,
              ),
            ),
            ...actions,
          ],
        ),
      ),
    );
    if (scope == null) return content;
    return _FloatingSurface(scope: scope, child: content);
  }
}

class _HeaderScope extends InheritedWidget {
  const _HeaderScope({
    required this.progress,
    required this.restAlpha,
    required this.pillAlpha,
    required this.contentAlpha,
    required this.pilled,
    required this.level,
    required this.statusBar,
    required this.restHeight,
    required super.child,
  });

  /// 0 at rest, 1 in the pill. Unbounded: the spring may overshoot.
  final Animation<double> progress;

  /// Subtle: the two layers' alphas.
  final Animation<double> restAlpha;
  final Animation<double> pillAlpha;
  final Animation<double> contentAlpha;
  final ValueListenable<bool> pilled;
  final MotionLevel level;
  final double statusBar;
  final double restHeight;

  static _HeaderScope? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_HeaderScope>();

  @override
  bool updateShouldNotify(_HeaderScope old) => level != old.level || statusBar != old.statusBar || restHeight != old.restHeight;
}

/// Header plus scrollable body as one unit. The header floats over the body
/// and turns into the pill on scroll. The body starts with [gap] (or
/// [sliverGap]) so its first row sits under the header. Tab pages end their
/// scroll view with `navBarBottomPadding(context)`.
class LachesisScaffold extends StatefulWidget {
  const LachesisScaffold({required this.header, required this.body, super.key});

  final LachesisHeader header;
  final Widget body;

  /// The space the header takes: status bar plus the rest header.
  static double insetOf(BuildContext context) {
    final _HeaderScope? s = context.getInheritedWidgetOfExactType<_HeaderScope>();
    return s == null ? 0 : s.statusBar + s.restHeight;
  }

  /// The first child of the body's list.
  static Widget gap() => Builder(builder: (BuildContext c) => SizedBox(height: insetOf(c)));

  /// The first sliver of a `CustomScrollView`.
  static Widget sliverGap() => Builder(
    builder: (BuildContext c) => SliverToBoxAdapter(child: SizedBox(height: insetOf(c))),
  );

  @override
  State<LachesisScaffold> createState() => _LachesisScaffoldState();
}

class _LachesisScaffoldState extends State<LachesisScaffold> with TickerProviderStateMixin {
  late final AnimationController _p = AnimationController.unbounded(vsync: this);
  late final AnimationController _a0 = AnimationController(vsync: this, value: 1);
  late final AnimationController _a1 = AnimationController(vsync: this);
  late final AnimationController _shift = AnimationController.unbounded(vsync: this);
  late final AnimationController _scrim = AnimationController(vsync: this);
  final ProxyAnimation _contentAlpha = ProxyAnimation(kAlwaysCompleteAnimation);
  final ValueNotifier<bool> _pillN = ValueNotifier<bool>(false);

  bool _pill = false;
  double _pixels = 0;
  MotionLevel _level = MotionLevel.expressive;
  bool _first = true;

  @override
  void dispose() {
    for (final AnimationController c in <AnimationController>[_p, _a0, _a1, _shift, _scrim]) {
      c.dispose();
    }
    _pillN.dispose();
    super.dispose();
  }

  void _setPill(bool pill) {
    if (pill == _pill) return;
    _pill = pill;
    _pillN.value = pill;
    final double t = pill ? 1.0 : 0.0;
    switch (_level) {
      case MotionLevel.expressive:
        _p.springTo(t, pill ? LachesisMotion.springDefault : LachesisMotion.springStandard);
      case MotionLevel.subtle:
        _p.value = t;
        _a0.animateTo(1 - t, duration: pill ? LachesisMotion.fxInstant : LachesisMotion.fxFast, curve: LachesisMotion.curveEffects);
        _a1.animateTo(t, duration: pill ? LachesisMotion.fxFast : LachesisMotion.fxInstant, curve: LachesisMotion.curveEffects);
        _contentAlpha.parent = pill ? _a1 : _a0;
        if (pill) {
          _shift.value = 4;
          _shift.springTo(0, LachesisMotion.springSubtle);
        } else {
          _shift.value = 0;
        }
        _scrim.animateTo(t, duration: pill ? LachesisMotion.fxDefault : LachesisMotion.fxFast, curve: LachesisMotion.curveEffects);
      case MotionLevel.off:
        _p.value = t;
        _scrim.value = t;
    }
  }

  /// Jump every value to the exact state for the current offset.
  void _snap() {
    _pill = _pixels >= LachesisMotion.pillAt;
    _pillN.value = _pill;
    final double t = _pill ? 1.0 : 0.0;
    _p.value = t;
    _a0.value = 1 - t;
    _a1.value = t;
    _shift.value = 0;
    _contentAlpha.parent = _level == MotionLevel.subtle ? (_pill ? _a1 : _a0) : kAlwaysCompleteAnimation;
    _scrim.value = t;
  }

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical || n.depth != 0) return false;
    final double px = n.metrics.pixels - n.metrics.minScrollExtent;
    _pixels = px;
    if (!_pill && px >= LachesisMotion.pillAt) {
      _setPill(true);
    } else if (_pill && px <= LachesisMotion.headerAt) {
      _setPill(false);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final MotionLevel level = LachesisMotion.levelOf(context);
    final double sb = MediaQuery.paddingOf(context).top;
    final double restH = widget.header.restHeight(context);
    if (_first || level != _level) {
      _first = false;
      _level = level;
      _snap();
    }

    final Widget scrim = Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: sb + 16,
      child: IgnorePointer(
        child: FadeTransition(
          opacity: level == MotionLevel.expressive ? _ClampedAnimation(_p) : _scrim,
          child: HeaderScrim(statusBar: sb),
        ),
      ),
    );

    return _HeaderScope(
      progress: _p,
      restAlpha: _a0,
      pillAlpha: _a1,
      contentAlpha: _contentAlpha,
      pilled: _pillN,
      level: level,
      statusBar: sb,
      restHeight: restH,
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        body: Stack(
          children: <Widget>[
            NotificationListener<ScrollNotification>(
              onNotification: _onScroll,
              child: MediaQuery.removePadding(context: context, removeTop: true, child: widget.body),
            ),
            scrim,
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: RepaintBoundary(
                child: Semantics(
                  container: true,
                  explicitChildNodes: true,
                  child: SizedBox(height: sb + restH, child: widget.header),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fill and outline of the header: the full-width rest surface and the pill
/// are one rounded rect morphing between two sets of bounds.
class _SurfacePainter extends CustomPainter {
  _SurfacePainter({
    required this.progress,
    required this.restAlpha,
    required this.pillAlpha,
    required this.subtle,
    required this.restBottom,
    required this.pillTop,
    required this.pillBottom,
    required this.rest,
    required this.pill,
    required this.border,
  }) : super(repaint: Listenable.merge(<Listenable>[progress, restAlpha, pillAlpha]));

  final Animation<double> progress;
  final Animation<double> restAlpha;
  final Animation<double> pillAlpha;
  final bool subtle;
  final double restBottom, pillTop, pillBottom;
  final Color rest, pill, border;

  RRect rrectAt(Size size, double p) {
    final double pp = math.max(0.0, p);
    final double cq = p.clamp(0.0, 1.0);
    final double m = HeaderSpec.margin * pp;
    final double top = pillTop * pp;
    final double bottom = restBottom + (pillBottom - restBottom) * p;
    return RRect.fromLTRBR(m, top, size.width - m, math.max(top, bottom), Radius.circular(HeaderSpec.radius * cq));
  }

  void _paintAt(Canvas canvas, Size size, double p, double alpha) {
    if (alpha <= 0) return;
    final double cq = p.clamp(0.0, 1.0);
    final RRect r = rrectAt(size, p);
    final Color fill = Color.lerp(rest, pill, cq)!;
    canvas.drawRRect(r, Paint()..color = fill.withValues(alpha: fill.a * alpha));
    if (cq * alpha > 0) {
      canvas.drawRRect(
        r.deflate(0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = border.withValues(alpha: border.a * cq * alpha),
      );
    }
  }

  Size _lastSize = Size.zero;

  @override
  void paint(Canvas canvas, Size size) {
    _lastSize = size;
    if (subtle) {
      _paintAt(canvas, size, 0, restAlpha.value);
      _paintAt(canvas, size, 1, pillAlpha.value);
    } else {
      _paintAt(canvas, size, progress.value, 1);
    }
  }

  /// Only the drawn shape takes touches: beside the pill the body is reached.
  @override
  bool? hitTest(Offset position) => rrectAt(_lastSize, subtle ? 0 : progress.value).contains(position);

  @override
  bool shouldRepaint(_SurfacePainter old) =>
      old.rest != rest ||
      old.pill != pill ||
      old.border != border ||
      old.subtle != subtle ||
      old.restBottom != restBottom ||
      old.pillTop != pillTop ||
      old.pillBottom != pillBottom ||
      old.progress != progress;
}

class _FloatingSurface extends StatelessWidget {
  const _FloatingSurface({required this.scope, required this.child});

  final _HeaderScope scope;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    final double sb = scope.statusBar;
    return CustomPaint(
      painter: _SurfacePainter(
        progress: scope.progress,
        restAlpha: scope.restAlpha,
        pillAlpha: scope.pillAlpha,
        subtle: scope.level == MotionLevel.subtle,
        restBottom: sb + scope.restHeight,
        pillTop: sb + HeaderSpec.top,
        pillBottom: sb + HeaderSpec.top + HeaderSpec.pillHeight,
        rest: c.surface,
        pill: c.surfaceContainer,
        border: c.outlineVariant,
      ),
      child: Padding(
        padding: EdgeInsets.only(top: sb),
        child: FadeTransition(
          opacity: scope.contentAlpha,
          child: AnimatedBuilder(
            animation: scope.progress,
            child: child,
            // Buttons keep x; they move 2 dp up (y 14 to 12) into the pill.
            builder: (BuildContext _, Widget? ch) =>
                Transform.translate(offset: Offset(0, -2 * scope.progress.value.clamp(0.0, 1.0)), child: ch),
          ),
        ),
      ),
    );
  }
}

/// The title (and optional subtitle): 22 at rest, 16 in the pill; the
/// subtitle fades out first; a different pill title cross-fades in.
class _TitleSlot extends StatelessWidget {
  const _TitleSlot({
    required this.title,
    required this.pillTitle,
    required this.subtitle,
    required this.titleHeight,
    required this.subtitleHeight,
    required this.progress,
    required this.pilled,
    required this.leadShift,
    required this.trailShift,
    required this.dropBelow,
  });

  final String title;
  final String? pillTitle;
  final String? subtitle;
  final double titleHeight;
  final double subtitleHeight;
  final Animation<double> progress;
  final ValueListenable<bool> pilled;
  final double leadShift;
  final double trailShift;
  final double dropBelow;

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    final TextStyle style = LachesisType.headerTitle.copyWith(color: c.onSurface);
    Text text(String s) => Text(s, maxLines: 1, overflow: TextOverflow.ellipsis, style: style);
    final String? swap = pillTitle;

    return LayoutBuilder(
      builder: (BuildContext _, BoxConstraints box) => AnimatedBuilder(
        animation: progress,
        builder: (BuildContext _, Widget? _) {
          final double cq = progress.value.clamp(0.0, 1.0);
          final double s = 1 - (1 - HeaderSpec.titleScale) * cq;
          final double lead = leadShift * cq;
          final double visual = math.max(0.0, box.maxWidth - lead - trailShift * cq);
          final bool drop = visual < dropBelow;

          Widget titleLayer = swap == null
              ? text(title)
              : Stack(
                  children: <Widget>[
                    Opacity(opacity: (1 - cq / 0.5).clamp(0.0, 1.0), child: text(title)),
                    Opacity(opacity: ((cq - 0.5) / 0.5).clamp(0.0, 1.0), child: text(swap)),
                  ],
                );
          if (swap != null) {
            titleLayer = ExcludeSemantics(child: titleLayer);
            titleLayer = ValueListenableBuilder<bool>(
              valueListenable: pilled,
              child: titleLayer,
              builder: (BuildContext _, bool p, Widget? ch) => Semantics(header: true, label: p ? swap : title, child: ch),
            );
          } else {
            titleLayer = Semantics(header: true, child: titleLayer);
          }
          titleLayer = SizedBox(
            height: titleHeight,
            child: OverflowBox(alignment: AlignmentDirectional.centerStart, minWidth: 0, maxWidth: visual / s, child: titleLayer),
          );
          titleLayer = Transform(
            alignment: AlignmentDirectional.centerStart,
            transform: Matrix4.translationValues(lead, subtitleHeight / 2 * cq, 0)..scaleByDouble(s, s, 1, 1),
            child: titleLayer,
          );
          titleLayer = Opacity(
            opacity: drop ? (1 - cq / HeaderSpec.titleDropEnd).clamp(0.0, 1.0) : 1,
            alwaysIncludeSemantics: true,
            child: titleLayer,
          );

          return Align(
            alignment: AlignmentDirectional.centerStart,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (title.isNotEmpty || swap != null) titleLayer,
                if (subtitle != null)
                  Opacity(
                    opacity: (1 - cq / HeaderSpec.subtitleFadeEnd).clamp(0.0, 1.0),
                    alwaysIncludeSemantics: true,
                    child: Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant),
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

/// The status bar's fade, behind a pill.
class HeaderScrim extends StatelessWidget {
  const HeaderScrim({required this.statusBar, super.key});

  final double statusBar;

  @override
  Widget build(BuildContext context) {
    final Color surface = Theme.of(context).colorScheme.surface;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: <double>[0, statusBar * 0.5 / (statusBar + 16), 1],
          colors: <Color>[surface.withValues(alpha: 0.94), surface.withValues(alpha: 0.94), surface.withValues(alpha: 0)],
        ),
      ),
    );
  }
}

class _ClampedAnimation extends Animation<double> with AnimationWithParentMixin<double> {
  _ClampedAnimation(this.parent);

  @override
  final Animation<double> parent;

  @override
  double get value => parent.value.clamp(0.0, 1.0);
}
