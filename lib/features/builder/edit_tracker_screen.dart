import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/providers.dart';
import '../../core/data/tracker_repository.dart';
import '../../core/motion/motion.dart';
import '../../shared/widgets/widgets.dart';
import '../help/guides.dart';
import 'builder_state.dart';
import 'new_tracker_screen.dart';
import 'tracker_form.dart';

/// The same form as New tracker, on a tracker that exists. Archived fields can be restored.
class EditTrackerScreen extends ConsumerStatefulWidget {
  const EditTrackerScreen({required this.trackerId, super.key});
  final int trackerId;

  @override
  ConsumerState<EditTrackerScreen> createState() => _EditTrackerScreenState();
}

class _EditTrackerScreenState extends ConsumerState<EditTrackerScreen> {
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = ref.read(trackerRepositoryProvider);
    final t = await repo.get(widget.trackerId);
    final fields = await repo.fields(widget.trackerId, includeArchived: true);
    if (!mounted || t == null) return;
    ref.read(builderProvider(widget.trackerId).notifier).init(t, fields);
  }

  Future<void> _exit() async {
    final s = ref.read(builderProvider(widget.trackerId));
    if (!s.dirty || await confirmDiscard(context)) {
      if (mounted) Navigator.of(context).pop();
    }
  }

  Future<void> _save() async {
    final n = ref.read(builderProvider(widget.trackerId).notifier);
    final err = n.validate();
    if (err != null) {
      setState(() => _error = err);
      LachesisHaptics.reject();
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await n.saveEdit(ref.read(trackerRepositoryProvider));
    } on FormEvolutionError catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
        LachesisHaptics.reject();
      }
      return;
    }
    LachesisHaptics.confirm();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.trackerId;
    final loaded = ref.watch(builderProvider(id).select((s) => s.loaded));
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) {
        if (!did) _exit();
      },
      child: loaded
          ? LachesisFormScaffold(
              title: 'Edit tracker',
              onClose: _exit,
              headerActions: [OverflowButton(help: kindGuides[ref.watch(builderProvider(id).select((s) => s.kind))])],
              submitLabel: 'Save',
              isLoading: _busy,
              onSubmit: _busy ? null : _save,
              children: [
                ...trackerFormChildren(id),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(_error!, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.error)),
                  ),
              ],
            )
          : const Scaffold(body: LoadingView()),
    );
  }
}
