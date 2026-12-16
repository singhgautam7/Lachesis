import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/insets.dart';
import 'app_button.dart';
import 'lachesis_header.dart';

/// A form page (add, edit, create): a header with a close button, a scroll
/// area, and one sticky button row. The row sits under the scroll area in the
/// layout, never over a field. A 24 dp surface gradient fades the end of the
/// scroll area. Under the buttons: system bar inset plus 16 dp, or 16 dp while
/// the keyboard is open.
class LachesisFormScaffold extends StatelessWidget {
  const LachesisFormScaffold({
    required this.title,
    required this.onClose,
    required this.children,
    required this.submitLabel,
    required this.onSubmit,
    this.headerActions = const <Widget>[],
    this.subtitle,
    this.secondary,
    this.isLoading = false,
    this.submitIcon,
    this.controller,
    super.key,
  });

  final String title;
  final String? subtitle;
  final VoidCallback onClose;

  /// The form, top to bottom. Padded 20 on the sides.
  final List<Widget> children;
  final String submitLabel;

  /// Null disables the button (form not valid yet).
  final VoidCallback? onSubmit;
  final bool isLoading;
  final IconData? submitIcon;
  final List<Widget> headerActions;

  /// A second button beside submit (outline, equal width).
  final Widget? secondary;
  final ScrollController? controller;

  /// Fade at the end of the scroll area.
  static const double fade = 24;

  @override
  Widget build(BuildContext context) => LachesisScaffold(
    header: LachesisHeader(
      title: title,
      subtitle: subtitle,
      onBack: onClose,
      backIcon: Icons.close_rounded,
      backLabel: 'Close',
      actions: headerActions,
    ),
    body: LachesisFormBody(
      submitLabel: submitLabel,
      onSubmit: onSubmit,
      submitIcon: submitIcon,
      isLoading: isLoading,
      secondary: secondary,
      controller: controller,
      children: <Widget>[LachesisScaffold.gap(), ...children],
    ),
  );
}

/// The scroll area and sticky buttons of [LachesisFormScaffold], for a page that keeps its own
/// header while the form under it changes (the steps of New tracker).
class LachesisFormBody extends StatelessWidget {
  const LachesisFormBody({
    required this.children,
    required this.submitLabel,
    required this.onSubmit,
    this.secondary,
    this.isLoading = false,
    this.submitIcon,
    this.controller,
    super.key,
  });

  final List<Widget> children;
  final String submitLabel;
  final VoidCallback? onSubmit;
  final bool isLoading;
  final IconData? submitIcon;
  final Widget? secondary;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    const double fade = LachesisFormScaffold.fade;
    final bool keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final double below = keyboard ? LachesisSpace.lg : systemNavBarInset(context) + LachesisSpace.lg;
    return Column(
      children: <Widget>[
        Expanded(
          child: Stack(
            children: <Widget>[
              ListView(
                controller: controller,
                padding: const EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 0, LachesisSpace.screenMargin, fade + LachesisSpace.sm),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                children: children,
              ),
              const Positioned(left: 0, right: 0, bottom: 0, height: fade, child: BottomFade()),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 0, LachesisSpace.screenMargin, below),
          child: Row(
            spacing: LachesisSpace.md,
            children: <Widget>[
              if (secondary != null) Expanded(child: secondary!),
              Expanded(
                child: AppButton(label: submitLabel, icon: submitIcon, onPressed: onSubmit, isLoading: isLoading, fullWidth: true),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Content fades into the page under a sticky button. Solid from [solidFrom] (0 to 1) down.
class BottomFade extends StatelessWidget {
  const BottomFade({this.solidFrom = 1, super.key});

  final double solidFrom;

  @override
  Widget build(BuildContext context) {
    final Color surface = Theme.of(context).colorScheme.surface;
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: <double>[0, solidFrom],
            colors: <Color>[surface.withValues(alpha: 0), surface],
          ),
        ),
      ),
    );
  }
}
