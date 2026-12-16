import 'package:flutter/material.dart';

/// Stub, replaced in wave 2.
class EntryScreen extends StatelessWidget {
  const EntryScreen({required this.trackerId, required this.entryId, super.key});
  final int trackerId;
  final int entryId;

  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: Text('EntryScreen')));
}
