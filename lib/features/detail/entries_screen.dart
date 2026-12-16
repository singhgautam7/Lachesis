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
import 'detail_common.dart';
import 'locked_view.dart';

typedef _Row = ({String? month, Entry? entry, String title, String sub});

/// Every entry, newest first, grouped by month, 50 at a time (design 22).
class EntriesScreen extends ConsumerStatefulWidget {
  const EntriesScreen({required this.trackerId, super.key});
  final int trackerId;

  @override
  ConsumerState<EntriesScreen> createState() => _EntriesScreenState();
}

class _EntriesScreenState extends ConsumerState<EntriesScreen> {
  List<_Row> _rows = const [];
  int _pages = 1, _total = 0;
  bool _done = false, _busy = false, _photos = false;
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
    if (_busy || !ref.read(trackerUnlockedProvider(_id))) return;
    _busy = true;
    try {
      final repo = ref.read(entryRepositoryProvider);
      final n = more ? _pages + 1 : _pages;
      final all = <Entry>[];
      var done = false;
      for (var p = 0; p < n; p++) {
        final pg = await repo.page(_id, p);
        all.addAll(pg);
        if (pg.length < EntryRepository.pageSize) {
          done = true;
          break;
        }
      }
      final fields = await ref.read(fieldsProvider(_id).future);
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
          rows.add((month: (m ~/ 100 == today ~/ 10000 ? fmt : fmtY).format(dateOfDay(e.day)), entry: null, title: '', sub: ''));
        }
        var sub = entryLine(fields, e, calc, sys);
        if (e.amount != null) sub = '+${e.amount}';
        if (sub.isEmpty) sub = e.note ?? '';
        rows.add((month: null, entry: e, title: '${formatDay(e.day, weekday: true, year: m ~/ 100 != today ~/ 10000)} · ${formatTime(e.timestamp)}', sub: sub));
      }
      setState(() {
        _rows = rows;
        _pages = n;
        _done = done;
        _total = total;
      });
    } finally {
      _busy = false;
    }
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
    final photos = locked != null ? const <Photo>[] : ref.watch(photosForTrackerProvider(_id)).valueOrNull ?? const <Photo>[];
    final inset = systemNavBarInset(context);
    return Scaffold(
      backgroundColor: c.surface,
      body: LachesisScaffold(
        header: LachesisHeader(
          title: locked != null ? '' : 'Entries',
          subtitle: locked != null || t == null ? null : '${t.name} · $_total',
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
                    const SliverToBoxAdapter(child: SizedBox(height: 320, child: EmptyState(title: 'No entries yet', message: 'Entries you log show up here.')))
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
                                  child: LachesisRow(title: r.title, subtitle: r.sub.isEmpty ? null : r.sub, chevron: true),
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
