import 'package:flutter/material.dart';

/// Stub, replaced in wave 2.
class CompareScreen extends StatelessWidget {
  const CompareScreen({required this.trackerId, this.fieldNo, this.a, this.b, super.key});
  final int trackerId;
  final int? fieldNo;
  final int? a;
  final int? b;

  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: Text('CompareScreen')));
}
