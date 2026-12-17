import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/data/entry_repository.dart';
import '../../core/data/providers.dart';
import '../../core/model/entry.dart';
import '../../core/model/photo.dart';
import '../../core/services/settings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/day.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/insets.dart';
import '../../shared/widgets/widgets.dart';
import '../../core/model/field.dart';
import '../../core/utils/entry_note.dart';
import 'detail_common.dart';
import '../help/guides.dart';
import 'entry_filter.dart';
import 'locked_view.dart';

typedef _Row = ({String? month, Entry? entry, String title, String sub, int photos, bool note});

/// Every entry, newest first, grouped by month, 50 at a time (design 22).
class EntriesScreen extends ConsumerStatefulWidget {
  const EntriesScreen({required this.trackerId, this.initial = EntryFilter.empty, super.key});
  final int trackerId;
  final EntryFilter initial;

  @override
  ConsumerState<EntriesScreen> createState() => _EntriesScreenState();
}

class _EntriesScreenState extends ConsumerState<EntriesScreen> {
  List<_Row> _rows = const [];
  late EntryFilter _filter = widget.initial;
  Set<int>? _matchIds; // entry ids that pass the filter, null when none is set
  int _pages = 1, _total = 0, _shown = 0;
  bool _done = false, _busy = false, _again = false, _photos = false;
  StreamSubscription<void>? _sub;

  int get _id => widget.trackerId;

  @override
  void initState() {
    super.initState();
    _sub = ref.read(entryRepositoryProvider).changes(_id).listen((_) => _load());
    _load();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  /// Loads pages 0.._pages (one more when [more]), then makes every row's text once.
  Future<void> _load({bool more = false}) async {
    if (_busy) {
      if (!more) _again = true; // a change while loading (a new filter, an edit) loads again when this one ends
      return;
    }
    if (!ref.read(trackerUnlockedProvider(_id))) return;
    _busy = true;
    try {
      final repo = ref.read(entryRepositoryProvider);
      final n = more ? _pages + 1 : _pages;
      var all = <Entry>[];
      var done = false;
      final filtering = !_filter.isEmpty;
      // ponytail: a filter loads every entry into memory. Move it to an Isar query if trackers grow past ~10k entries.
      for (var p = 0; filtering || p < n; p++) {
        final pg = await repo.page(_id, p);
        all.addAll(pg);
        if (pg.length < EntryRepository.pageSize) {
          done = true;
          break;
        }
      }
      final fields = await ref.read(fieldsProvider(_id).future);
      final photos = await ref.read(photosForTrackerProvider(_id).future);
      final photoCount = <int, int>{};
      for (final ph in photos) {
        photoCount[ph.entryId] = (photoCount[ph.entryId] ?? 0) + 1;
      }
      if (filtering) {
        final ids = photoCount.keys.toSet();
        all = [for (final e in all) if (_filter.matches(e, fields, ids)) e];
        done = true;
      }
      final calc = await ref.read(calculatedProvider(_id).future);
      final total = await repo.count(_id);
      if (!mounted) return;
      final sys = ref.read(unitSystemProvider);
      final today = dayOf(DateTime.now());
      final fmt = DateFormat('MMMM');
      final fmtY = DateFormat('MMMM yyyy');
      final rows = <_Row>[];
      int? lastMonth;
      for (final e in all) {
        final m = e.day ~/ 100;
        if (m != lastMonth) {
          lastMonth = m;
          rows.add((month: (m ~/ 100 == today ~/ 10000 ? fmt : fmtY).format(dateOfDay(e.day)), entry: null, title: '', sub: '', photos: 0, note: false));
        }
        var sub = entryLine(fields, e, calc, sys);
        if (e.amount != null) sub = '+${e.amount}';
        if (sub.isEmpty) sub = e.note ?? '';
        rows.add((month: null, entry: e, title: '${formatDay(e.day, weekday: true, year: m ~/ 100 != today ~/ 10000)} · ${formatTime(e.timestamp)}', sub: sub, photos: photoCount[e.id] ?? 0, note: hasNote(fields, e)));
      }
      setState(() {
        _rows = rows;
        _pages = n;
        _done = done;
        _total = total;
        _shown = all.length;
        _matchIds = filtering ? {for (final e in all) e.id} : null;
      });
    } finally {
      _busy = false;
      if (_again && mounted) {
        _again = false;
        _load();
      }
    }
  }

  Future<void> _openFilter() async {
    final f = await context.push<EntryFilter>('/tracker/$_id/entries/filter', extra: _filter);
    if (f != null && mounted) _setFilter(f);
  }

  void _setFilter(EntryFilter f) {
    _filter = f;
    _pages = 1;
    _done = false;
    _load();
  }

  /// One removable chip per active criterion.
  List<Widget> _chips(List<Field> fields) {
    Widget chip(String label, EntryFilter next) => LachesisChip(label: label, selected: true, showCheck: false, trailing: Icon(Icons.close_rounded, size: 16, color: context.scheme.onSecondaryContainer), onTap: () => _setFilter(next));
    final f = _filter;
    return [
      if (f.query.trim().isNotEmpty) chip('"${f.query.trim()}"', f.copyWith(query: '')),
      if (f.fromDay != null) chip('From ${formatDay(f.fromDay!)}', f.copyWith(fromDay: null)),
      if (f.toDay != null) chip('To ${formatDay(f.toDay!)}', f.copyWith(toDay: null)),
      if (f.withPhotos) chip('With photos', f.copyWith(withPhotos: false)),
      if (f.withNote) chip('With a note', f.copyWith(withNote: false)),
      for (final fl in fields)
        for (final id in f.options[fl.fieldNo] ?? const <String>{})
          for (final o in fl.config.options)
            if (o.id == id) chip(o.label, f.copyWith(options: {for (final e in f.options.entries) e.key: e.key == fl.fieldNo ? ({...e.value}..remove(id)) : e.value})),
    ];
  }

  Future<void> _delete(Entry e) async {
    final repo = ref.read(entryRepositoryProvider);
    final gone = await repo.delete(e.id);
    if (!mounted) return;
    undoBar(context, 'Entry deleted', restore: () => repo.restore(gone), purge: () => repo.purge(gone));
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(trackerProvider(_id)).valueOrNull;
    final locked = lockedFor(ref, _id);
    ref.listen(trackerUnlockedProvider(_id), (_, open) {
      if (open) _load();
    });
    final c = context.scheme;
    final fields = ref.watch(fieldsProvider(_id)).valueOrNull ?? const <Field>[];
    final allPhotos = locked != null ? const <Photo>[] : ref.watch(photosForTrackerProvider(_id)).valueOrNull ?? const <Photo>[];
    final photos = _matchIds == null ? allPhotos : [for (final p in allPhotos) if (_matchIds!.contains(p.entryId)) p];
    final filtered = !_filter.isEmpty;
    final inset = systemNavBarInset(context);
    return Scaffold(
      backgroundColor: c.surface,
      body: LachesisScaffold(
        header: LachesisHeader(
          title: locked != null ? '' : 'Entries',
          subtitle: locked != null || t == null ? null : '${t.name} · ${filtered ? '$_shown of $_total' : _total}',
          actions: locked != null ? const [] : [AppIconButton(icon: Icons.tune_rounded, semanticLabel: 'Filter', badge: _filter.count, onPressed: _openFilter), const OverflowButton(help: entriesGuide)],
          onBack: () => Navigator.of(context).maybePop(),
        ),
        body: locked ??
            NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (!_done && !_photos && n.metrics.extentAfter < 600) _load(more: true);
                return false;
              },
              child: CustomScrollView(
                slivers: [
                  LachesisScaffold.sliverGap(),
                  if (filtered)
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: LachesisSpace.tapTarget,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: LachesisSpace.screenMargin),
                          children: [for (final w in _chips(fields)) Padding(padding: const EdgeInsets.only(right: LachesisSpace.sm), child: Center(child: w))],
                        ),
                      ),
                    ),
                  if (photos.isNotEmpty)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 0, LachesisSpace.screenMargin, LachesisSpace.lg),
                      sliver: SliverToBoxAdapter(child: SegmentedToggle<bool>(options: const [(false, 'List'), (true, 'Photos')], selected: _photos, onChanged: (v) => setState(() => _photos = v))),
                    ),
                  if (_photos)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 0, LachesisSpace.screenMargin, inset + 24),
                      sliver: SliverGrid.builder(
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 6, crossAxisSpacing: 6),
                        itemCount: photos.length,
                        itemBuilder: (_, i) => GestureDetector(
                          onTap: () => context.push('/tracker/$_id/entry/${photos[i].entryId}'),
                          child: ClipRRect(borderRadius: LachesisShape.mediumR, child: PhotoImage(photos[i], size: 120)),
                        ),
                      ),
                    )
                  else if (_rows.isEmpty && _done)
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: 320,
                        child: filtered
                            ? EmptyState(title: 'No matches', message: 'Nothing fits these filters.', actionLabel: 'Clear filters', onAction: () => _setFilter(EntryFilter.empty))
                            : const EmptyState(title: 'No entries yet', message: 'Entries you log show up here.'),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 0, LachesisSpace.screenMargin, inset + 24),
                      sliver: SliverList.builder(
                        itemCount: _rows.length,
                        itemBuilder: (_, i) {
                          final r = _rows[i];
                          if (r.entry == null) return Padding(padding: const EdgeInsets.only(top: LachesisSpace.sm), child: SectionHeader(label: r.month!));
                          final e = r.entry!;
                          return Padding(
                            key: ValueKey(e.id),
                            padding: const EdgeInsets.only(top: LachesisSpace.sm),
                            child: Dismissible(
                              key: ValueKey('d${e.id}'),
                              direction: DismissDirection.endToStart,
                              background: DecoratedBox(
                                decoration: BoxDecoration(color: c.errorContainer, borderRadius: LachesisShape.cardR),
                                child: Align(alignment: Alignment.centerRight, child: Padding(padding: const EdgeInsets.only(right: 20), child: Icon(Icons.delete_rounded, color: c.onErrorContainer))),
                              ),
                              onDismissed: (_) {
                                setState(() => _rows = [for (final x in _rows) if (x.entry?.id != e.id) x]);
                                _delete(e);
                              },
                              child: Builder(
                                builder: (ctx) => LachesisCard(
                                  padding: EdgeInsets.zero,
                                  onTap: () => context.push('/tracker/$_id/entry/${e.id}'),
                                  onLongPress: () async {
                                    final v = await showLachesisMenu<String>(context: ctx, anchorContext: ctx, entries: const [LachesisMenuEntry(value: 'delete', label: 'Delete', icon: Icons.delete_rounded, danger: true)]);
                                    if (v == 'delete' && mounted) {
                                      setState(() => _rows = [for (final x in _rows) if (x.entry?.id != e.id) x]);
                                      _delete(e);
                                    }
                                  },
                                  child: LachesisRow(title: r.title, subtitle: r.sub.isEmpty ? null : r.sub, trailing: entryMarks(context, photos: r.photos, note: r.note), chevron: true),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
      ),
    );
  }
}
