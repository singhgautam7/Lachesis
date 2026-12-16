import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/model/config.dart';
import '../../../core/model/entry.dart';
import '../../../core/model/enums.dart';
import '../../../core/model/photo.dart';
import '../../../core/theme/colors.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/theme/typography.dart';
import '../../../core/utils/insets.dart';
import '../../../shared/widgets/widgets.dart';
import '../detail_common.dart';

/// Items as a list or a grid, filtered by status (design 20).
class CollectionView extends ConsumerStatefulWidget {
  const CollectionView({required this.trackerId, super.key});
  final int trackerId;

  @override
  ConsumerState<CollectionView> createState() => _CollectionViewState();
}

class _CollectionViewState extends ConsumerState<CollectionView> {
  String? _status; // option id, null is All
  bool _grid = false;

  @override
  Widget build(BuildContext context) {
    final id = widget.trackerId;
    final d = detailOf(ref, id);
    if (d == null) return const SizedBox();
    final c = context.scheme;
    final statusF = d.role(FieldRole.status);
    final ratingF = d.role(FieldRole.rating);
    final coverF = d.role(FieldRole.cover);
    final subF = d.role(FieldRole.subtitle);
    final opts = statusF?.config.options.where((o) => !o.archived).toList() ?? const [];
    final counts = <String, int>{};
    for (final e in d.entries) {
      final s = statusF == null ? null : e.value(statusF.fieldNo)?.text;
      if (s != null) counts[s] = (counts[s] ?? 0) + 1;
    }
    final covers = <int, Photo>{
      if (coverF != null) for (final p in d.photos) if (p.fieldNo == coverF.fieldNo) p.entryId: p,
    };
    double rate(Entry e) => ratingF == null ? 0 : (e.value(ratingF.fieldNo)?.num ?? 0);
    final list = [for (final e in d.entries) if (_status == null || (statusF != null && e.value(statusF.fieldNo)?.text == _status)) e];
    switch (d.tracker.config.sort) {
      case 'title':
        list.sort((a, b) => titleOf(d.fields, a).toLowerCase().compareTo(titleOf(d.fields, b).toLowerCase()));
      case 'rating':
        list.sort((a, b) => rate(b).compareTo(rate(a)));
      case 'status':
        int at(Entry e) => statusF == null ? -1 : opts.indexWhere((o) => o.id == e.value(statusF.fieldNo)?.text);
        list.sort((a, b) => at(a).compareTo(at(b)));
      default:
        list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    }
    final rated = [for (final e in d.entries) if (rate(e) > 0) rate(e)];
    final avg = rated.isEmpty ? null : rated.reduce((a, b) => a + b) / rated.length;
    final titles = [for (final e in list) titleOf(d.fields, e)];
    String statusLabel(Entry e) {
      final s = statusF == null ? null : e.value(statusF.fieldNo)?.text;
      for (final o in statusF?.config.options ?? const <SelectOption>[]) {
        if (o.id == s) return o.label;
      }
      return '';
    }

    void open(Entry e) => context.push('/tracker/$id/entry/${e.id}');
    Widget cover(Entry e, double w, double h) => ClipRRect(
          borderRadius: LachesisShape.smallR,
          child: SizedBox(width: w, height: h, child: covers[e.id] == null ? ColoredBox(color: c.surfaceContainerHigh, child: Icon(Icons.image_outlined, color: c.onSurfaceVariant)) : PhotoImage(covers[e.id]!, size: w)),
        );
    final bottom = systemNavBarInset(context) + 24;
    return CustomScrollView(
      slivers: [
        LachesisScaffold.sliverGap(),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: LachesisSpace.screenMargin),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (opts.isNotEmpty)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  child: Row(children: [
                    LachesisChip(label: 'All', count: d.entries.length, selected: _status == null, onTap: () => setState(() => _status = null)),
                    // An archived status stays while items still have it.
                    for (final o in statusF!.config.options.where((o) => !o.archived || counts.containsKey(o.id)))
                      Padding(padding: const EdgeInsets.only(left: LachesisSpace.sm), child: LachesisChip(label: o.label, count: counts[o.id] ?? 0, selected: _status == o.id, onTap: () => setState(() => _status = o.id))),
                  ]),
                ),
              const SizedBox(height: LachesisSpace.md),
              Row(children: [
                Expanded(child: StatsRow([('Items', '${d.entries.length}'), if (avg != null) ('Avg rating', avg.toStringAsFixed(1))])),
                const SizedBox(width: LachesisSpace.sm),
                AppIconButton(icon: _grid ? Icons.view_list_rounded : Icons.grid_view_rounded, semanticLabel: _grid ? 'Show list' : 'Show grid', onPressed: () => setState(() => _grid = !_grid)),
              ]),
              const SizedBox(height: LachesisSpace.md),
            ]),
          ),
        ),
        if (list.isEmpty)
          SliverToBoxAdapter(
            child: SizedBox(
              height: 280,
              child: d.entries.isEmpty
                  ? EmptyState(title: 'Nothing here', message: 'Items you add show up here.', actionLabel: 'Add item', onAction: () => context.push('/tracker/$id/log'))
                  : const EmptyState(title: 'Nothing here', message: 'No items with this status.'),
            ),
          )
        else if (_grid)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 0, LachesisSpace.screenMargin, bottom),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 12, crossAxisSpacing: 8, childAspectRatio: 0.52),
              itemCount: list.length,
              itemBuilder: (_, i) => GestureDetector(
                onTap: () => open(list[i]),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: LayoutBuilder(builder: (_, b) => cover(list[i], b.maxWidth, b.maxHeight))),
                  const SizedBox(height: 4),
                  Text(titles[i], maxLines: 2, overflow: TextOverflow.ellipsis, style: LachesisType.caption.copyWith(color: c.onSurface, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          )
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 0, LachesisSpace.screenMargin, bottom),
            sliver: SliverList.separated(
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: LachesisSpace.sm),
              itemBuilder: (_, i) {
                final e = list[i];
                final st = statusLabel(e);
                final sub = subF == null ? null : e.value(subF.fieldNo)?.text;
                return LachesisCard(
                  key: ValueKey(e.id),
                  padding: const EdgeInsets.all(LachesisSpace.md),
                  onTap: () => open(e),
                  child: Row(children: [
                    cover(e, 44, 64),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(titles[i].isEmpty ? 'Untitled' : titles[i], maxLines: 1, overflow: TextOverflow.ellipsis, style: LachesisType.title.copyWith(color: c.onSurface)),
                        if (sub != null && sub.isNotEmpty) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: LachesisType.caption.copyWith(color: c.onSurfaceVariant)),
                        const SizedBox(height: 4),
                        Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                          if (st.isNotEmpty) StatusPill(st, fill: c.secondaryContainer, color: c.onSecondaryContainer),
                          if (rate(e) > 0) StarRating(value: rate(e).round(), size: 16),
                        ]),
                      ]),
                    ),
                  ]),
                );
              },
            ),
          ),
      ],
    );
  }
}
