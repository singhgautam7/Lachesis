import 'dart:convert';

import 'package:flutter/material.dart';

import '../../core/services/native_bridge.dart';
import '../../shared/widgets/widgets.dart';
import 'widgets_screen.dart';

/// Opened by the launcher for a placed widget, in its own Flutter engine.
class WidgetConfigScreen extends StatefulWidget {
  const WidgetConfigScreen({required this.widgetId, super.key});

  final int widgetId;

  @override
  State<WidgetConfigScreen> createState() => _WidgetConfigScreenState();
}

class _WidgetConfigScreenState extends State<WidgetConfigScreen> {
  late final Future<String?> _config = NativeBridge.widgetConfig(
    widget.widgetId,
  );

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: _config,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(body: LoadingView());
        }
        var o = <String, dynamic>{};
        try {
          o = jsonDecode(snap.data ?? '{}') as Map<String, dynamic>;
        } catch (_) {}
        return WidgetConfigurator(
          widgetId: widget.widgetId,
          kind: o['kind'] as String? ?? 'since',
          trackerId: (o['trackerId'] as num?)?.toInt(),
          style: o['style'] as String? ?? 'surface',
          thread: o['thread'] as bool? ?? true,
        );
      },
    );
  }
}
