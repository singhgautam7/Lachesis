import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/app_theme.dart';

/// The look shared by [LachesisField] and [PickerField]: a 12 sp tracked title
/// above, a 56 dp box (radius 16, `surfaceContainerHigh`) with a 2 dp ring
/// (primary on focus, error on error), then the error or help line.
class _FieldFrame extends StatelessWidget {
  const _FieldFrame({
    required this.label,
    required this.focused,
    required this.errorText,
    required this.helpText,
    required this.child,
    this.enabled = true,
  });

  final String? label;
  final bool focused;
  final String? errorText;
  final String? helpText;
  final Widget child;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    final bool err = errorText != null;
    final bool off = LachesisMotion.levelOf(context) == MotionLevel.off;
    final Color ring = err ? c.error : (focused ? c.primary : c.primary.withValues(alpha: 0));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (label != null) ...<Widget>[
          Text(label!.toUpperCase(), style: LachesisType.label.copyWith(color: err ? c.error : c.onSurfaceVariant)),
          const SizedBox(height: LachesisSpace.sm),
        ],
        Opacity(
          opacity: enabled ? 1 : 0.5,
          child: TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: ring),
            duration: off ? Duration.zero : LachesisMotion.fxFast,
            curve: LachesisMotion.curveEffects,
            builder: (BuildContext _, Color? ringColor, Widget? child) => Container(
              constraints: const BoxConstraints(minHeight: 56),
              decoration: BoxDecoration(color: c.surfaceContainerHigh, borderRadius: LachesisShape.largeR),
              foregroundDecoration: BoxDecoration(
                borderRadius: LachesisShape.largeR,
                border: Border.all(color: ringColor!, width: 2),
              ),
              child: child,
            ),
            child: child,
          ),
        ),
        if (err)
          _Note(icon: Icons.error_rounded, text: errorText!, color: c.error)
        else if (helpText != null)
          _Note(icon: Icons.info_outline_rounded, text: helpText!, color: c.onSurfaceVariant),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text, required this.color});

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text, style: LachesisType.caption.copyWith(color: color)),
        ),
      ],
    ),
  );
}

/// A text field: title above, box r16, optional leading icon, [unit] and
/// [trailing] inside on the right, then the error or help line. [mono] sets
/// JetBrains Mono for formulas.
class LachesisField extends StatefulWidget {
  const LachesisField({
    this.controller,
    this.label,
    this.hint,
    this.unit,
    this.trailing,
    this.leadingIcon,
    this.errorText,
    this.helpText,
    this.keyboardType,
    this.inputFormatters,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.sentences,
    this.onChanged,
    this.onSubmitted,
    this.focusNode,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.autofocus = false,
    this.enabled = true,
    this.readOnly = false,
    this.mono = false,
    super.key,
  });

  final TextEditingController? controller;
  final String? label;
  final String? hint;
  final String? unit;
  final Widget? trailing;
  final IconData? leadingIcon;
  final String? errorText;
  final String? helpText;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FocusNode? focusNode;
  final int? maxLines;
  final int? minLines;
  final int? maxLength;
  final bool autofocus;
  final bool enabled;
  final bool readOnly;
  final bool mono;

  @override
  State<LachesisField> createState() => _LachesisFieldState();
}

class _LachesisFieldState extends State<LachesisField> {
  FocusNode? _own;
  bool _focused = false;

  FocusNode get _node => widget.focusNode ?? (_own ??= FocusNode());

  void _listen() {
    if (_node.hasFocus != _focused) setState(() => _focused = _node.hasFocus);
  }

  @override
  void initState() {
    super.initState();
    _node.addListener(_listen);
  }

  @override
  void didUpdateWidget(LachesisField old) {
    super.didUpdateWidget(old);
    if (old.focusNode != widget.focusNode) {
      (old.focusNode ?? _own)?.removeListener(_listen);
      _node.addListener(_listen);
    }
  }

  @override
  void dispose() {
    _node.removeListener(_listen);
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    final TextStyle base = widget.mono ? LachesisType.mono(size: 15) : LachesisType.body;
    return _FieldFrame(
      label: widget.label,
      focused: _focused,
      errorText: widget.errorText,
      helpText: widget.helpText,
      enabled: widget.enabled,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: LachesisSpace.lg),
        child: Row(
          children: <Widget>[
            if (widget.leadingIcon != null) ...<Widget>[
              Icon(widget.leadingIcon, size: 20, color: c.onSurfaceVariant),
              const SizedBox(width: LachesisSpace.md),
            ],
            Expanded(
              child: Semantics(
                label: widget.label,
                child: TextField(
                  // Room for the message under the field, above a sticky button.
                  scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 72),
                  controller: widget.controller,
                  focusNode: _node,
                  enabled: widget.enabled,
                  readOnly: widget.readOnly,
                  autofocus: widget.autofocus,
                  keyboardType: widget.keyboardType,
                  inputFormatters: widget.inputFormatters,
                  textInputAction: widget.textInputAction,
                  textCapitalization: widget.textCapitalization,
                  maxLines: widget.maxLines,
                  minLines: widget.minLines,
                  maxLength: widget.maxLength,
                  onChanged: widget.onChanged,
                  onSubmitted: widget.onSubmitted,
                  cursorColor: c.primary,
                  style: base.copyWith(color: c.onSurface),
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    filled: false,
                    counterText: '',
                    contentPadding: const EdgeInsets.symmetric(vertical: 16),
                    hintText: widget.hint,
                    hintStyle: base.copyWith(color: c.onSurfaceVariant),
                  ),
                ),
              ),
            ),
            if (widget.unit != null) ...<Widget>[
              const SizedBox(width: LachesisSpace.sm),
              Text(widget.unit!, style: LachesisType.body.copyWith(color: c.onSurfaceVariant)),
            ],
            if (widget.trailing != null) ...<Widget>[const SizedBox(width: LachesisSpace.sm), widget.trailing!],
          ],
        ),
      ),
    );
  }
}

/// A tappable row with the same look as [LachesisField]: opens a sheet or
/// dialog. Shows [value], or [placeholder] when null.
class PickerField extends StatelessWidget {
  const PickerField({
    required this.onTap,
    this.label,
    this.value,
    this.placeholder,
    this.icon,
    this.trailing,
    this.errorText,
    this.helpText,
    this.enabled = true,
    super.key,
  });

  final VoidCallback? onTap;
  final String? label;
  final String? value;
  final String? placeholder;
  final IconData? icon;

  /// Replaces the default chevron.
  final Widget? trailing;
  final String? errorText;
  final String? helpText;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    final bool empty = value == null || value!.isEmpty;
    // At a large font scale the value needs the room more than the icon does.
    final bool large = MediaQuery.textScalerOf(context).scale(10) > 15;
    final Widget text = Text(
      empty ? (placeholder ?? '') : value!,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: LachesisType.body.copyWith(color: empty ? c.onSurfaceVariant : c.onSurface),
    );
    return _FieldFrame(
      label: label,
      focused: false,
      errorText: errorText,
      helpText: helpText,
      enabled: enabled,
      child: Semantics(
        button: true,
        enabled: enabled && onTap != null,
        label: label == null ? null : '$label, ${empty ? (placeholder ?? 'not set') : value}',
        excludeSemantics: label != null,
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: LachesisShape.largeR,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: large ? LachesisSpace.md : LachesisSpace.lg),
              child: Row(
                children: <Widget>[
                  if (icon != null && !large) ...<Widget>[Icon(icon, size: 20, color: c.onSurfaceVariant), const SizedBox(width: LachesisSpace.md)],
                  Expanded(
                    child: large ? FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: text) : text,
                  ),
                  if (!large) const SizedBox(width: LachesisSpace.sm),
                  trailing ?? Icon(Icons.expand_more_rounded, size: 20, color: c.onSurfaceVariant),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
