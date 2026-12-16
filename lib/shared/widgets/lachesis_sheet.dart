import 'package:flutter/material.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/app_theme.dart';
import 'app_icon_button.dart';

/// The one sheet shell: drag handle, 28 dp top radius, scrollable body,
/// optional pinned actions. Colour is `surfaceContainerLow` with a 1 dp
/// `outlineVariant` top edge.
class LachesisSheet extends StatelessWidget {
  const LachesisSheet({
    required this.child,
    this.title,
    this.headerAction,
    this.actions,
    this.showClose = true,
    this.scrollable = true,
    this.expand = false,
    this.scrollController,
    super.key,
  });

  final Widget child;
  final String? title;

  /// Sits left of the close button.
  final Widget? headerAction;

  /// Pinned under the body, outside the scroll area.
  final Widget? actions;
  final bool showClose;
  final bool scrollable;

  /// A tall sheet whose body is the only thing that scrolls.
  final bool expand;
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    final Widget body = Padding(
      padding: const EdgeInsets.symmetric(horizontal: LachesisSpace.screenMargin),
      child: child,
    );
    final bool hasHeader = title != null;
    final Widget column = Column(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      children: <Widget>[
        const SizedBox(height: LachesisSpace.md),
        Container(
          width: 32,
          height: 4,
          decoration: BoxDecoration(color: c.outline.withValues(alpha: 0.6), borderRadius: LachesisShape.fullR),
        ),
        const SizedBox(height: LachesisSpace.md),
        if (hasHeader)
          Padding(
            padding: const EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 0, LachesisSpace.lg, LachesisSpace.md),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(title!, style: LachesisType.headerTitle.copyWith(color: c.onSurface)),
                  ),
                ),
                ?headerAction,
                if (showClose)
                  AppIconButton(icon: Icons.close_rounded, onPressed: () => Navigator.of(context).pop(), semanticLabel: 'Close'),
              ],
            ),
          ),
        Flexible(
          fit: expand ? FlexFit.tight : FlexFit.loose,
          child: scrollable ? SingleChildScrollView(controller: scrollController, child: body) : body,
        ),
        if (actions != null) ...<Widget>[
          const SizedBox(height: LachesisSpace.md),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: LachesisSpace.screenMargin),
            child: actions,
          ),
        ],
        SizedBox(height: LachesisSpace.xl + MediaQuery.paddingOf(context).bottom),
      ],
    );

    final double h = MediaQuery.sizeOf(context).height;
    return Container(
      constraints: expand ? BoxConstraints(minHeight: h * 0.9, maxHeight: h * 0.9) : BoxConstraints(maxHeight: h * 0.9),
      decoration: BoxDecoration(
        color: c.surfaceContainerLow,
        borderRadius: LachesisShape.sheetR,
        border: Border(top: BorderSide(color: c.outlineVariant)),
      ),
      clipBehavior: Clip.antiAlias,
      child: column,
    );
  }
}

/// Opens [builder] in the shared sheet shell on the root navigator, so it
/// covers the nav. The slide starts once the first frame is built (held), so
/// a heavy first frame never pops the sheet.
Future<T?> showLachesisSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  String? title,
  Widget? headerAction,
  Widget? actions,
  bool showClose = true,
  bool expand = false,
  bool scrollable = true,
}) {
  final NavigatorState nav = Navigator.of(context, rootNavigator: true);
  // Otherwise the field gets its focus back on close and the keyboard covers the page.
  FocusManager.instance.primaryFocus?.unfocus();
  return nav.push(
    _HeldSheetRoute<T>(
      capturedThemes: InheritedTheme.capture(from: context, to: nav.context),
      barrierLabel: MaterialLocalizations.of(context).scrimLabel,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface.withValues(alpha: 0),
      modalBarrierColor: Theme.of(context).colorScheme.scrim.withValues(alpha: 0.32),
      sheetAnimationStyle: sheetStyle(context),
      builder: (BuildContext context) => RepaintBoundary(
        child: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
          child: LachesisSheet(
            title: title,
            headerAction: headerAction,
            actions: actions,
            showClose: showClose,
            expand: expand,
            scrollable: scrollable,
            child: Builder(builder: builder),
          ),
        ),
      ),
    ),
  );
}

class _HeldSheetRoute<T> extends ModalBottomSheetRoute<T> {
  _HeldSheetRoute({
    required super.builder,
    required super.isScrollControlled,
    super.capturedThemes,
    super.barrierLabel,
    super.backgroundColor,
    super.modalBarrierColor,
    super.sheetAnimationStyle,
  });

  @override
  TickerFuture didPush() {
    final TickerFuture future = super.didPush();
    if (controller case final AnimationController c when c.isAnimating) {
      c.stop();
      WidgetsBinding.instance.endOfFrame.then((_) {
        if (isActive && !c.isAnimating && c.value == 0 && c.status == AnimationStatus.forward) c.forward();
      });
    }
    return future;
  }
}
