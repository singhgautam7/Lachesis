import 'package:flutter/material.dart';

/// Remembers where the finger last went down inside [builder]'s widget, so a theme change can
/// start its ripple from the control that was tapped.
class RippleTap extends StatefulWidget {
  const RippleTap({required this.builder, super.key});

  final Widget Function(Offset Function() lastDown) builder;

  @override
  State<RippleTap> createState() => _RippleTapState();
}

class _RippleTapState extends State<RippleTap> {
  Offset? _down;

  Offset _pos() {
    final box = context.findRenderObject() as RenderBox?;
    return _down ?? (box == null || !box.attached ? Offset.zero : box.localToGlobal(box.size.center(Offset.zero)));
  }

  @override
  Widget build(BuildContext context) =>
      Listener(onPointerDown: (e) => _down = e.position, child: widget.builder(_pos));
}
