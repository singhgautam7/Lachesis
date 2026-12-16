import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'app_icon_button.dart';

/// The search pill: 48 dp, full radius, `surfaceContainerHigh`, a search glyph
/// (or [leading]) in a 48 dp slot, the field, and a clear button once there is
/// text. [bare] draws no pill of its own: a [HeaderSearchBar] does.
class SearchField extends StatelessWidget {
  const SearchField({
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.focusNode,
    this.autofocus = false,
    this.leading,
    this.trailing,
    this.bare = false,
    super.key,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String hint;
  final ValueChanged<String> onChanged;
  final bool autofocus;
  final Widget? leading;
  final Widget? trailing;
  final bool bare;

  static const double height = 48;

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    final TextStyle text = LachesisType.body;
    final double line = MediaQuery.textScalerOf(context).scale(16) * (text.height ?? 1.5);
    return Container(
      height: height,
      decoration: bare ? null : BoxDecoration(color: c.surfaceContainerHigh, borderRadius: LachesisShape.fullR),
      child: Row(
        children: <Widget>[
          leading ??
              SizedBox(
                width: LachesisSpace.tapTarget,
                height: LachesisSpace.tapTarget,
                child: Icon(Icons.search_rounded, size: 20, color: c.onSurfaceVariant),
              ),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              autofocus: autofocus,
              textAlignVertical: TextAlignVertical.center,
              textInputAction: TextInputAction.search,
              onChanged: onChanged,
              cursorColor: c.primary,
              style: text.copyWith(color: c.onSurface),
              decoration: InputDecoration(
                isCollapsed: true,
                contentPadding: EdgeInsets.symmetric(vertical: math.max(0, (height - line) / 2)),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                hintText: hint,
                hintStyle: text.copyWith(color: c.onSurfaceVariant),
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (BuildContext context, TextEditingValue v, Widget? _) => AnimatedSwitcher(
              duration: LachesisMotion.of(context, LachesisMotion.fxFast),
              transitionBuilder: (Widget child, Animation<double> a) => ScaleTransition(scale: a, child: child),
              child: v.text.isEmpty
                  ? SizedBox(width: trailing != null ? 0 : LachesisSpace.sm, key: const ValueKey<String>('none'))
                  : AppIconButton(
                      key: const ValueKey<String>('clear'),
                      icon: Icons.close_rounded,
                      kind: AppIconButtonKind.plain,
                      semanticLabel: 'Clear search',
                      onPressed: () {
                        controller.clear();
                        onChanged('');
                      },
                    ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
