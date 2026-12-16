import 'package:flutter/material.dart';

/// Stub, replaced in wave 2.
class EntryFormScreen extends StatelessWidget {
  const EntryFormScreen({required this.trackerId, this.day, this.entryId, super.key});
  final int trackerId;
  final int? day;
  final int? entryId;

  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: Text('EntryFormScreen')));
}
