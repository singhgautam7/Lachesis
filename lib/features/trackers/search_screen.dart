import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/providers.dart';
import '../../core/model/entry.dart';
import '../../core/model/tracker.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/insets.dart';
import '../../shared/widgets/widgets.dart';
import '../help/guides.dart';

/// Search over tracker names and entry notes. The query is debounced.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _c = TextEditingController();
  Timer? _deb;
  String _q = '';

  @override
  void dispose() {
    _deb?.cancel();
    _c.dispose();
    super.dispose();
  }

  void _changed(String v) {
    _deb?.cancel();
    _deb = Timer(const Duration(milliseconds: 200), () {
      if (mounted) setState(() => _q = v.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final trackers = ref.watch(trackersProvider).valueOrNull ?? const <Tracker>[];
    final q = _q.toLowerCase();
    final hits = q.isEmpty ? const <Tracker>[] : [for (final t in trackers) if (t.name.toLowerCase().contains(q)) t];
    final notes = q.isEmpty ? const <Entry>[] : ref.watch(searchNotesProvider(_q)).valueOrNull ?? const <Entry>[];
    final counts = ref.watch(photoCountsProvider).valueOrNull ?? const <int, int>{};
    final byId = {for (final t in trackers) t.id: t};
    return Scaffold(
      backgroundColor: c.surface,
      body: LachesisScaffold(
        header: LachesisHeader(title: 'Search', onBack: () => Navigator.of(context).maybePop(), actions: const [OverflowButton(help: searchGuide)]),
        body: CustomScrollView(
          slivers: [
            LachesisScaffold.sliverGap(),
            HeaderSearchBar(child: SearchField(controller: _c, hint: 'Search trackers and notes', autofocus: true, bare: true, onChanged: _changed)),
            if (q.isNotEmpty && hits.isEmpty && notes.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(title: 'No trackers match "$_q"', message: 'Check the spelling, or make one with this name.', icon: Icons.search_off_rounded, actionLabel: 'Create it', onAction: () => context.push('/new')),
              )
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 8, LachesisSpace.screenMargin, systemNavBarInset(context) + 24),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    if (hits.isNotEmpty) ...[
                      SectionHeader(label: 'Trackers', count: hits.length),
                      LachesisGroup(children: [
                        for (final t in hits)
                          LachesisRow(
                            key: ValueKey('t${t.id}'),
                            tile: (icon: t.icon, color: t.color),
                            title: t.name,
                            subtitle: t.kind.label,
                            chevron: true,
                            onTap: () => context.push('/tracker/${t.id}'),
                          ),
                      ]),
                      const SizedBox(height: LachesisSpace.sectionGap),
                    ],
                    if (notes.isNotEmpty) ...[
                      SectionHeader(label: 'Entries', count: notes.length),
                      LachesisGroup(children: [
                        for (final e in notes)
                          LachesisRow(
                            key: ValueKey('e${e.id}'),
                            tile: byId[e.trackerId] == null ? null : (icon: byId[e.trackerId]!.icon, color: byId[e.trackerId]!.color),
                            title: byId[e.trackerId]?.name ?? 'Entry',
                            subtitle: '${formatDay(e.day, year: false)} · ${e.note ?? ''}',
                            trailing: entryMarks(context, photos: counts[e.id] ?? 0, note: (e.note ?? '').isNotEmpty),
                            onTap: () => context.push('/tracker/${e.trackerId}/entry/${e.id}'),
                          ),
                      ]),
                    ],
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
