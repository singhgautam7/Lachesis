import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/entry_repository.dart';
import '../../core/data/photo_repository.dart';
import '../../core/data/providers.dart';
import '../../core/domain/validation.dart';
import '../../core/model/entry.dart';
import '../../core/model/enums.dart';
import '../../core/model/field.dart';
import '../../core/model/photo.dart';
import '../../core/model/tracker.dart';
import '../../core/motion/motion.dart';
import '../../core/services/service_providers.dart';
import '../../core/services/settings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/day.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/widgets.dart';
import '../lock/lock_host.dart';
import 'entry_inputs.dart';

/// Log an entry, or edit one. Every kind uses this page: abstinence adds Slip or Note,
/// a countdown edits its single entry, a counter asks for an amount.
class EntryFormScreen extends ConsumerStatefulWidget {
  const EntryFormScreen({required this.trackerId, this.day, this.entryId, super.key});
  final int trackerId;
  final int? day;
  final int? entryId;

  @override
  ConsumerState<EntryFormScreen> createState() => _EntryFormState();
}

class _EntryFormState extends ConsumerState<EntryFormScreen> {
  bool _ready = false, _dirty = false, _saved = false, _busy = false;
  Tracker? _t;
  List<Field> _fields = const [];
  Entry? _entry, _last;
  String _photoDir = '';
  int _gen = 0;
  late final ValueNotifier<DateTime> _at = ValueNotifier(DateTime.now());
  final ValueNotifier<(String, int?)?> _dayError = ValueNotifier(null);
  final Map<int, EntryValue?> _vals = {};
  final Map<int, ValueNotifier<String?>> _err = {};
  final Map<int, List<StagedPhoto>> _staged = {};
  final Map<int, List<Photo>> _existing = {};
  final Set<int> _removed = {};
  final ValueNotifier<int> _photoTick = ValueNotifier(0);
  final _note = TextEditingController();
  final _amount = TextEditingController();
  bool _slip = true;

  Tracker get t => _t!;
  EntryRepository get _repo => ref.read(entryRepositoryProvider);
  bool get _oneADay => t.kind == TrackerKind.log && t.config.oneEntryPerDay;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    if (!_saved) PhotoRepository.discardStaged([for (final l in _staged.values) ...l]);
    for (final c in [_at, _dayError, _photoTick, _note, _amount, ..._err.values]) {
      c.dispose();
    }
    super.dispose();
  }

  ValueNotifier<String?> _errOf(int no) => _err.putIfAbsent(no, () => ValueNotifier(null));

  Future<void> _load() async {
    final tr = await ref.read(trackerRepositoryProvider).get(widget.trackerId);
    if (tr == null || !mounted) return;
    _t = tr;
    _fields = (await ref.read(trackerRepositoryProvider).fields(tr.id)).where((f) => f.type != FieldType.calculated).toList();
    _photoDir = (await PhotoPaths.dirFor(tr.id)).path;
    final today = dayOf(DateTime.now());
    final day = widget.day ?? today;
    Entry? e;
    if (tr.kind == TrackerKind.countdown) {
      e = await _repo.countdownEntry(tr.id);
    } else if (widget.entryId != null) {
      e = await _repo.get(widget.entryId!);
    } else if (_oneADay) {
      e = await _repo.onDayOf(tr.id, day);
    }
    _entry = e;
    _last = e == null ? await _repo.latest(tr.id) : null;
    if (e != null) {
      _at.value = e.timestamp.toLocal();
      for (final v in e.values) {
        _vals[v.fieldNo] = v;
      }
      _note.text = e.note ?? '';
      _slip = !e.isNote;
      if (e.amount != null) _amount.text = '${e.amount}';
      for (final p in await ref.read(photoRepositoryProvider).forEntry(e.id)) {
        (_existing[p.fieldNo] ??= []).add(p);
      }
    } else {
      final now = DateTime.now();
      _at.value = day == today ? now : DateTime(day ~/ 10000, day ~/ 100 % 100, day % 100, now.hour, now.minute);
      if (tr.kind == TrackerKind.counter) _amount.text = '${tr.config.step}';
      for (final f in _fields) {
        if (f.type == FieldType.number && f.config.fillFromLast) {
          final p = await _repo.previousValue(tr.id, f.fieldNo, before: now);
          if (p != null) _vals[f.fieldNo] = p;
        }
      }
    }
    if (mounted) setState(() => _ready = true);
  }

  void _sameAsLast() {
    final l = _last;
    if (l == null) return;
    setState(() {
      for (final f in _fields) {
        if (f.type == FieldType.photo) continue;
        final v = l.value(f.fieldNo);
        _vals[f.fieldNo] = v == null ? null : EntryValue(fieldNo: v.fieldNo, num: v.num, text: v.text, list: v.list == null ? null : [...v.list!]);
        _errOf(f.fieldNo).value = null;
      }
      _gen++;
      _dirty = true;
    });
  }

  void _touch([int? fieldNo]) {
    // Rebuilds once, so PopScope starts asking before the system back leaves.
    if (!_dirty) setState(() => _dirty = true);
    if (fieldNo != null) _errOf(fieldNo).value = null;
  }

  Future<void> _pickDate() async {
    final d = await showDatePickerSheet(context, title: 'Date of entry', initial: _at.value, last: DateTime.now(), note: 'Past dates are fine.');
    if (d == null) return;
    final c = _at.value;
    _at.value = DateTime(d.year, d.month, d.day, c.hour, c.minute);
    _touch();
    await _checkDay();
  }

  Future<void> _pickTime() async {
    final c = _at.value;
    final tm = await showTimePickerSheet(context, initial: TimeOfDay.fromDateTime(c));
    if (tm == null) return;
    _at.value = DateTime(c.year, c.month, c.day, tm.hour, tm.minute);
    _touch();
  }

  Future<void> _checkDay() async {
    if (!_oneADay) return;
    final clash = await _repo.onDayOf(t.id, dayOf(_at.value));
    if (!mounted) return;
    _dayError.value = clash != null && clash.id != _entry?.id ? ('This day already has an entry. Edit it instead.', clash.id) : null;
  }

  Future<void> _addPhotos(Field f, bool camera) async {
    final svc = ref.read(photoServiceProvider);
    final room = f.config.maxPhotos - _count(f);
    if (room <= 0) {
      _errOf(f.fieldNo).value = 'Up to ${f.config.maxPhotos} photo${f.config.maxPhotos == 1 ? '' : 's'}';
      return;
    }
    final got = camera
        ? [?await holdLock(() => svc.takePhoto(trackerId: t.id, fieldNo: f.fieldNo))]
        : await holdLock(() => svc.pickFromGallery(trackerId: t.id, fieldNo: f.fieldNo, limit: room));
    if (got.isEmpty || !mounted) return;
    (_staged[f.fieldNo] ??= []).addAll(got);
    _touch(f.fieldNo);
    _photoTick.value++;
  }

  int _count(Field f) => (_existing[f.fieldNo]?.where((p) => !_removed.contains(p.id)).length ?? 0) + (_staged[f.fieldNo]?.length ?? 0);

  Future<void> _close() async {
    if (!_dirty || await showConfirmDialog(context, title: 'Discard this entry?', message: 'What you entered will be lost.', confirmLabel: 'Discard')) {
      if (mounted) Navigator.of(context).pop();
    }
  }

  Future<void> _save() async {
    final sys = ref.read(unitSystemProvider);
    final abst = t.kind == TrackerKind.abstinence;
    final counter = t.kind == TrackerKind.counter;
    var bad = false;
    for (final f in _fields) {
      final e = validateValue(f, _vals[f.fieldNo], photoCount: _count(f), system: sys);
      _errOf(f.fieldNo).value = e;
      bad |= e != null;
    }
    final at = _at.value;
    final dayErr = t.kind == TrackerKind.countdown ? null : validateEntryDay(day: dayOf(at), today: dayOf(DateTime.now()), allowFuture: false);
    if (dayErr != null) {
      _dayError.value = (dayErr, null);
      bad = true;
    }
    if (_dayError.value != null) bad = true;
    int? amount;
    if (counter) {
      amount = int.tryParse(_amount.text.trim());
      if (amount == null || amount == 0) {
        showLachesisSnackBar(context, 'Enter an amount', isError: true);
        bad = true;
      }
    }
    if (bad) {
      LachesisHaptics.reject();
      return;
    }
    // Soft warning: far from the last value.
    for (final f in _fields) {
      final nv = _vals[f.fieldNo];
      if (nv == null) continue;
      final prev = await _repo.previousValue(t.id, f.fieldNo, before: at, exceptEntryId: _entry?.id);
      if (softWarning(f, nv, prev) && mounted) {
        String s(EntryValue v) => formatFieldValue(f, v, sys);
        final ok = await showLachesisDialog<bool>(
          context: context,
          title: 'Is that right?',
          message: '${s(nv)} is far from your last entry, ${s(prev!)}. Save anyway?',
          actions: (c) => [
            AppButton(label: 'Save anyway', type: AppButtonType.text, medium: true, onPressed: () => Navigator.pop(c, true)),
            AppButton(label: 'Fix it', medium: true, onPressed: () => Navigator.pop(c, false)),
          ],
        );
        if (ok != true) return;
      }
    }
    if (!mounted) return;
    setState(() => _busy = true);
    final repo = _repo; // Undo runs after this page is gone
    final note = _note.text.trim().isEmpty ? null : _note.text.trim();
    try {
      final Entry saved;
      if (abst && _entry == null) {
        saved = _slip ? await _repo.addSlip(t.id, at: at, note: note) : await _repo.addNote(t.id, note ?? '', at: at);
      } else {
        saved = await _repo.save(
          trackerId: t.id,
          entryId: _entry?.id,
          timestamp: t.kind == TrackerKind.countdown ? (_entry?.timestamp ?? at) : at,
          values: [for (final v in _vals.values) ?v],
          note: note,
          amount: counter ? amount : _entry?.amount,
          isNote: abst ? !_slip : false,
          newPhotos: [for (final l in _staged.values) ...l],
          removePhotoIds: _removed.toList(),
        );
      }
      _saved = true;
      LachesisHaptics.confirm();
      if (!mounted) return;
      final isNew = _entry == null;
      final id = saved.id;
      if (isNew && t.kind != TrackerKind.countdown) {
        showLachesisSnackBar(context, abst ? (_slip ? 'Slip logged' : 'Note saved') : 'Entry saved', actionLabel: 'Undo', onAction: () async {
          final d = await repo.delete(id);
          await repo.purge(d);
        });
      } else {
        showLachesisSnackBar(context, 'Entry saved');
      }
      Navigator.of(context).pop();
    } on DayTakenException catch (e) {
      LachesisHaptics.reject();
      if (mounted) {
        _dayError.value = ('This day already has an entry. Edit it instead.', e.existingEntryId);
        setState(() => _busy = false);
      }
    } catch (_) {
      LachesisHaptics.reject();
      if (mounted) {
        showLachesisSnackBar(context, 'Could not save. Nothing was lost, try again.', isError: true);
        setState(() => _busy = false);
      }
    }
  }

  void _editThat(int id) {
    final r = GoRouter.maybeOf(context);
    if (r != null) {
      r.pushReplacement('/tracker/${t.id}/log?entry=$id');
    } else {
      Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => EntryFormScreen(trackerId: t.id, entryId: id)));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const Scaffold(body: LoadingView());
    final unlocked = ref.watch(trackerUnlockedProvider(widget.trackerId));
    if (!unlocked) {
      return Scaffold(body: EmptyState(title: 'Locked', message: 'Open this tracker to add entries.', icon: Icons.lock_outline_rounded, actionLabel: 'Close', onAction: () => Navigator.of(context).pop()));
    }
    final sys = ref.watch(unitSystemProvider);
    final c = Theme.of(context).colorScheme;
    final kind = t.kind;
    final abst = kind == TrackerKind.abstinence;
    final label = switch (kind) {
      TrackerKind.abstinence => _entry != null ? 'Save' : (_slip ? 'Log slip' : 'Save note'),
      TrackerKind.momentLog => 'Log it',
      TrackerKind.milestone => 'Save moment',
      TrackerKind.counter => 'Log',
      TrackerKind.collection || TrackerKind.expiry => 'Save item',
      TrackerKind.countdown => 'Save',
      _ => 'Save entry',
    };
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (did, _) {
        if (!did) _close();
      },
      child: LachesisFormScaffold(
        title: t.name,
        subtitle: _entry != null && kind != TrackerKind.countdown ? 'Edit entry' : null,
        onClose: _close,
        submitLabel: label,
        isLoading: _busy,
        onSubmit: _busy ? null : _save,
        children: [
          if (_last != null && _entry == null && _fields.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: LachesisCard(
                padding: const EdgeInsets.all(12),
                onTap: _sameAsLast,
                child: Row(spacing: 12, children: [
                  Icon(Icons.history_rounded, color: c.primary, size: 20),
                  Expanded(child: Text('Same as last time', style: LachesisType.menu.copyWith(color: c.onSurface))),
                  Text(relativeDay(_last!.day, dayOf(DateTime.now())), style: LachesisType.caption.copyWith(color: c.onSurfaceVariant)),
                  Icon(Icons.chevron_right_rounded, color: c.onSurfaceVariant, size: 20),
                ]),
              ),
            ),
          if (abst && _entry == null)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: SegmentedToggle<bool>(options: const [(true, 'Slip'), (false, 'Note')], selected: _slip, onChanged: (v) => setState(() {
                _slip = v;
                _dirty = true;
              })),
            ),
          if (kind != TrackerKind.countdown)
            ValueListenableBuilder<DateTime>(
              valueListenable: _at,
              builder: (_, at, _) => ValueListenableBuilder<(String, int?)?>(
                valueListenable: _dayError,
                builder: (_, err, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
                    Expanded(flex: 13, child: PickerField(label: 'Date', icon: Icons.event_rounded, value: relativeDay(dayOf(at), dayOf(DateTime.now())), errorText: err?.$1, onTap: _pickDate)),
                    Expanded(flex: 10, child: PickerField(label: 'Time', icon: Icons.schedule_rounded, value: formatTime(at), onTap: _pickTime)),
                  ]),
                  if (err?.$2 != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: AppButton(label: 'Edit that entry', type: AppButtonType.text, medium: true, onPressed: () => _editThat(err!.$2!)),
                    ),
                ]),
              ),
            ),
          if (kind == TrackerKind.counter) ...[
            const SizedBox(height: 16),
            LachesisField(label: 'Amount', controller: _amount, keyboardType: TextInputType.number, onChanged: (_) => _touch()),
          ],
          for (final f in _fields) ...[
            const SizedBox(height: 16),
            KeyedSubtree(
              key: ValueKey('${f.fieldNo}/$_gen'),
              child: f.type == FieldType.photo
                  ? _PhotoField(field: f, dir: _photoDir, staged: _staged, existing: _existing, removed: _removed, tick: _photoTick, err: _errOf(f.fieldNo), onCamera: () => _addPhotos(f, true), onGallery: () => _addPhotos(f, false), onRemoved: () => _touch(f.fieldNo))
                  : ValueListenableBuilder<String?>(
                      valueListenable: _errOf(f.fieldNo),
                      builder: (_, e, _) => FieldInput(
                        field: f,
                        system: sys,
                        initial: _vals[f.fieldNo],
                        error: e,
                        onChanged: (v) {
                          _vals[f.fieldNo] = v;
                          _touch(f.fieldNo);
                        },
                      ),
                    ),
            ),
          ],
          const SizedBox(height: 16),
          LachesisField(
            label: abst && !_slip ? 'Note' : 'Note',
            controller: _note,
            hint: 'Add a note',
            maxLines: 5,
            minLines: 1,
            onChanged: (_) => _touch(),
          ),
        ],
      ),
    );
  }
}

class _PhotoField extends StatelessWidget {
  const _PhotoField({required this.field, required this.dir, required this.staged, required this.existing, required this.removed, required this.tick, required this.err, required this.onCamera, required this.onGallery, required this.onRemoved});
  final Field field;
  final String dir;
  final Map<int, List<StagedPhoto>> staged;
  final Map<int, List<Photo>> existing;
  final Set<int> removed;
  final ValueNotifier<int> tick;
  final ValueNotifier<String?> err;
  final VoidCallback onCamera, onGallery, onRemoved;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final double h = 120 + (MediaQuery.textScalerOf(context).scale(12) - 12).clamp(0.0, 40.0);
    Widget thumb(String name, VoidCallback onRemove) => Stack(children: [
          ClipRRect(
            borderRadius: LachesisShape.mediumR,
            child: Image.file(File('$dir/$name'), width: 96, height: h, fit: BoxFit.cover, cacheWidth: (96 * dpr).round(), errorBuilder: (_, _, _) => Container(width: 96, height: h, color: c.surfaceContainerHigh)),
          ),
          Positioned(top: 2, right: 2, child: AppIconButton(icon: Icons.close_rounded, size: 28, glyphSize: 16, targetSize: 40, semanticLabel: 'Remove photo', onPressed: onRemove)),
        ]);
    Widget add(IconData i, String l, VoidCallback f) => Pressable(
          onTap: f,
          child: Container(
            width: 96,
            height: h,
            decoration: BoxDecoration(borderRadius: LachesisShape.mediumR, border: Border.all(color: c.outline, width: 1.5)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, spacing: 6, children: [
              Icon(i, color: c.primary),
              Text(l, style: LachesisType.small.copyWith(color: c.primary, fontWeight: FontWeight.w600)),
            ]),
          ),
        );
    return ValueListenableBuilder<int>(
      valueListenable: tick,
      builder: (_, _, _) => ValueListenableBuilder<String?>(
        valueListenable: err,
        builder: (_, e, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(field.label.toUpperCase(), style: LachesisType.label.copyWith(color: e != null ? c.error : c.onSurfaceVariant)),
          const SizedBox(height: LachesisSpace.sm),
          SizedBox(
            height: h,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final p in existing[field.fieldNo] ?? const <Photo>[])
                if (!removed.contains(p.id))
                  Padding(padding: const EdgeInsets.only(right: 8), child: thumb(p.thumbName, () {
                    removed.add(p.id);
                    onRemoved();
                    tick.value++;
                  })),
              for (final s in staged[field.fieldNo] ?? const <StagedPhoto>[])
                Padding(padding: const EdgeInsets.only(right: 8), child: thumb(s.thumbName, () {
                  staged[field.fieldNo]!.remove(s);
                  PhotoRepository.discardStaged([s]);
                  onRemoved();
                  tick.value++;
                })),
              Padding(padding: const EdgeInsets.only(right: 8), child: add(Icons.add_a_photo_outlined, 'Camera', onCamera)),
              add(Icons.photo_library_outlined, 'Gallery', onGallery),
            ]),
          ),
          if (e != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(e, style: LachesisType.caption.copyWith(color: c.error))),
        ]),
      ),
    );
  }
}
