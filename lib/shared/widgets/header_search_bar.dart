part of 'lachesis_header.dart';

/// A search field that is a screen's sticky header: a bar under the title at
/// rest, the same floating pill as the header once it reaches the top. A
/// sliver, inside a [LachesisScaffold]. [child] is the bare field; it keeps
/// its element (and focus) through the morph.
class HeaderSearchBar extends StatelessWidget {
  const HeaderSearchBar({required this.child, super.key});

  final Widget child;

  /// The field's height at rest.
  static const double restHeight = 48;

  @override
  Widget build(BuildContext context) {
    final _HeaderScope scope = _HeaderScope.maybeOf(context)!;
    return SliverPersistentHeader(
      pinned: true,
      delegate: _SearchBarDelegate(extent: scope.statusBar + HeaderSpec.top + restHeight + LachesisSpace.md, child: child),
    );
  }
}

class _SearchBarDelegate extends SliverPersistentHeaderDelegate {
  const _SearchBarDelegate({required this.extent, required this.child});

  final double extent;
  final Widget child;

  @override
  double get minExtent => extent;
  @override
  double get maxExtent => extent;
  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => _SearchPill(under: shrinkOffset, child: child);
  @override
  bool shouldRebuild(_SearchBarDelegate old) => extent != old.extent || child != old.child;
}

class _SearchPill extends StatefulWidget {
  const _SearchPill({required this.under, required this.child});

  final double under;
  final Widget child;

  @override
  State<_SearchPill> createState() => _SearchPillState();
}

class _SearchPillState extends State<_SearchPill> with SingleTickerProviderStateMixin {
  late final AnimationController _p = AnimationController.unbounded(vsync: this, value: _pill ? 1 : 0);
  late bool _pill = widget.under >= LachesisMotion.headerAt;

  @override
  void didUpdateWidget(_SearchPill old) {
    super.didUpdateWidget(old);
    final bool pill = _pill ? widget.under > 1 : widget.under >= LachesisMotion.headerAt;
    if (pill == _pill) return;
    _pill = pill;
    final double to = pill ? 1 : 0;
    switch (LachesisMotion.levelOf(context)) {
      case MotionLevel.expressive:
        _p.springTo(to, pill ? LachesisMotion.springDefault : LachesisMotion.springStandard);
      case MotionLevel.subtle:
        _p.animateTo(to, duration: LachesisMotion.fxFast, curve: LachesisMotion.curveEffects);
      case MotionLevel.off:
        _p.value = to;
    }
  }

  @override
  void dispose() {
    _p.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    final double sb = MediaQuery.paddingOf(context).top;
    return Stack(
      children: <Widget>[
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: sb + 16,
          child: IgnorePointer(
            child: FadeTransition(
              opacity: _ClampedAnimation(_p),
              child: HeaderScrim(statusBar: sb),
            ),
          ),
        ),
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _p,
            child: widget.child,
            builder: (BuildContext _, Widget? child) {
              final double p = _p.value;
              final double q = p.clamp(0.0, 1.0);
              final double side = LachesisSpace.screenMargin + (HeaderSpec.margin - LachesisSpace.screenMargin) * p;
              final double height = HeaderSearchBar.restHeight + (HeaderSpec.pillHeight - HeaderSearchBar.restHeight) * q;
              return Padding(
                padding: EdgeInsets.fromLTRB(side, sb + HeaderSpec.top, side, 0),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Container(
                    height: height,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Color.lerp(c.surfaceContainerHigh, c.surfaceContainer, q),
                      borderRadius: BorderRadius.circular(height / 2),
                    ),
                    foregroundDecoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(height / 2),
                      border: Border.all(color: c.outlineVariant.withValues(alpha: c.outlineVariant.a * q)),
                    ),
                    child: child,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
