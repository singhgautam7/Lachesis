import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/calculated.dart';
import '../../core/data/providers.dart';
import '../../core/model/entry.dart';
import '../../core/model/enums.dart';
import '../../core/model/field.dart';
import '../../core/model/photo.dart';
import '../../core/model/tracker.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/units/units.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/insets.dart';
import '../../shared/widgets/widgets.dart';

const tabular = <FontFeature>[FontFeature.tabularFigures()];

/// Everything a detail view reads, loaded once per change. Never built for a closed locked tracker.
class DetailData {
  const DetailData(this.tracker, this.fields, this.entries, this.calc, this.photos);
  final Tracker tracker;
  final List<Field> fields;

  /// Oldest first.
  final List<Entry> entries;
  final CalculatedColumns calc;
  final List<Photo> photos;
  Field? field(int no) {
    for (final f in fields) {
      if (f.fieldNo == no) return f;
    }
    return null;
  }

  Field? role(FieldRole r) {
    for (final f in fields) {
      if (f.role == r) return f;
    }
    return null;
  }

  Field? ofType(FieldType t) {
    for (final f in fields) {
      if (f.type == t) return f;
    }
    return null;
  }
}

/// Stays loading while the tracker is locked and closed: values are never requested.
final detailDataProvider = StreamProvider.autoDispose.family<DetailData, int>((ref, id) async* {
  final open = ref.watch(trackerUnlockedProvider(id));
  final t = ref.watch(trackerProvider(id)).valueOrNull;
  final fields = ref.watch(fieldsProvider(id)).valueOrNull;
  if (!open || t == null || fields == null) return;
  final calc = ref.watch(calculatedProvider(id)).valueOrNull ?? CalculatedColumns.empty;
  final photos = ref.watch(photosForTrackerProvider(id)).valueOrNull ?? const <Photo>[];
  final repo = ref.read(entryRepositoryProvider);
  Future<DetailData> load() async => DetailData(t, fields, await repo.all(id), calc, photos);
  yield await load();
  await for (final _ in repo.changes(id)) {
    yield await load();
  }
});

/// The loaded data, or null while it loads.
DetailData? detailOf(WidgetRef ref, int id) => ref.watch(detailDataProvider(id)).valueOrNull;

/// Value text of one entry for a row: the first [max] filled fields.
String entryLine(List<Field> fields, Entry e, CalculatedColumns calc, UnitSystem sys, {int max = 3, int? skip}) {
  final out = <String>[];
  for (final f in fields) {
    if (out.length >= max) break;
    if (f.fieldNo == skip || f.type == FieldType.photo || f.type == FieldType.longNote) continue;
    final EntryValue? v;
    if (f.type == FieldType.calculated) {
      final x = calc.at(f.fieldNo, e.id);
      v = x == null ? null : EntryValue(fieldNo: f.fieldNo, num: x);
    } else {
      v = e.value(f.fieldNo);
    }
    if (v == null || v.isEmpty) continue;
    out.add(formatFieldValue(f, v, sys));
  }
  return out.join(' · ');
}

/// What an item is called: the title field, else the first text, else its note.
String titleOf(List<Field> fields, Entry e) {
  for (final f in fields) {
    if (f.role == FieldRole.title) {
      final t = e.value(f.fieldNo)?.text;
      if (t != null && t.isNotEmpty) return t;
    }
  }
  for (final f in fields) {
    if (f.type == FieldType.text) {
      final t = e.value(f.fieldNo)?.text;
      if (t != null && t.isNotEmpty) return t;
    }
  }
  return e.note ?? '';
}

String entryTitle(Entry e, int today) => '${relativeDay(e.day, today)}, ${formatTime(e.timestamp)}';

/// Shows an Undo bar for something already deleted. [purge] runs when the bar goes without Undo.
Future<void> undoBar(BuildContext context, String text, {required Future<void> Function() restore, required Future<void> Function() purge}) async {
  var undone = false;
  await showLachesisSnackBar(context, text, actionLabel: 'Undo', onAction: () {
    undone = true;
    restore();
  });
  if (!undone) await purge();
}

/// A scrolling page under the header, with an optional sticky bar of buttons.
class DetailPage extends StatelessWidget {
  const DetailPage({required this.children, this.bottom, this.gap = 24, super.key});
  final List<Widget> children;
  final Widget? bottom;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final inset = systemNavBarInset(context);
    return Stack(children: [
      ListView(
        padding: EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 0, LachesisSpace.screenMargin, inset + (bottom == null ? 24 : 96)),
        children: [
          LachesisScaffold.gap(),
          for (final (i, c) in children.indexed) ...[if (i > 0) SizedBox(height: gap), c],
        ],
      ),
      if (bottom != null) ...[
        Positioned(left: 0, right: 0, bottom: 0, height: inset + 104, child: const BottomFade(solidFrom: 0.25)),
        Positioned(left: LachesisSpace.screenMargin, right: LachesisSpace.screenMargin, bottom: inset + 16, child: bottom!),
      ],
    ]);
  }
}

/// A section: header, then [child].
Widget sec(String label, Widget child, {String? action, VoidCallback? onAction, int? count}) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [SectionHeader(label: label, count: count, actionLabel: action, onAction: onAction), const SizedBox(height: LachesisSpace.sectionHeaderGap), child],
    );

/// Label over value, side by side, in one card.
class StatsRow extends StatelessWidget {
  const StatsRow(this.stats, {super.key});
  final List<(String, String)> stats;

  @override
  Widget build(BuildContext context) {
    final c = context.scheme;
    return LachesisCard(
      padding: const EdgeInsets.symmetric(horizontal: LachesisSpace.lg, vertical: LachesisSpace.md),
      child: Row(children: [
        for (final s in stats)
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: LachesisType.small.copyWith(color: c.onSurfaceVariant)),
              const SizedBox(height: 2),
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(s.$2, maxLines: 1, style: LachesisType.title.copyWith(color: c.onSurface, fontFeatures: tabular))),
            ]),
          ),
      ]),
    );
  }
}

/// A small pill of text: "Soon", "Expired", a status.
class StatusPill extends StatelessWidget {
  const StatusPill(this.text, {required this.fill, required this.color, super.key});
  final String text;
  final Color fill, color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: fill, borderRadius: LachesisShape.fullR),
        child: Text(text, style: LachesisType.small.copyWith(color: color, fontWeight: FontWeight.w600)),
      );
}

/// Bars that rise in once. [current] is the current mark (brass). [limit] draws a line, and values
/// over it turn error unless it is a goal.
class MiniBars extends StatelessWidget {
  const MiniBars({required this.values, required this.labelOf, required this.valueOf, this.limit, this.isGoal = false, this.current, this.first, this.last, this.height = 96, super.key});
  final List<num> values;
  final num? limit;
  final bool isGoal;
  final int? current;
  final String? first, last;
  final double height;

  /// The x and y text of bar [i] for the tooltip.
  final String Function(int i) labelOf, valueOf;

  @override
  Widget build(BuildContext context) {
    final c = context.scheme;
    var mx = limit ?? 1;
    for (final v in values) {
      if (v > mx) mx = v;
    }
    final n = values.length;
    return LachesisCard(
      child: Column(children: [
        ChartTouch(
          count: n,
          titleOf: labelOf,
          valueOf: valueOf,
          rectOf: (i, size) {
            final w = size.width / n;
            return Rect.fromLTWH(i * w, size.height * (1 - (values[i] / mx).clamp(0.02, 1.0)), w, size.height);
          },
          builder: (context, sel) => RepaintBoundary(
            child: ChartDrawIn(
              kind: ChartKind.bars,
              count: n,
              builder: (context, p) => SizedBox(
                height: height,
                child: Stack(children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    for (var i = 0; i < n; i++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 1.5),
                          child: FractionallySizedBox(
                            heightFactor: (values[i] / mx * p.item(i)).clamp(0.02, 1.0),
                            alignment: Alignment.bottomCenter,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: (i == current ? c.tertiary : (limit != null && !isGoal && values[i] > limit! ? c.error : c.primary)).withValues(alpha: sel == null || sel == i ? 1 : .38),
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ]),
                  if (limit != null) Align(alignment: Alignment(0, 1 - 2 * limit! / mx), child: Container(height: 1, color: c.outline)),
                ]),
              ),
            ),
          ),
        ),
        if (first != null || last != null) ...[
          const SizedBox(height: 6),
          Pair(first ?? '', last ?? ''),
        ],
      ]),
    );
  }
}

/// A photo at display size: the thumbnail, or the full file.
class PhotoImage extends ConsumerStatefulWidget {
  const PhotoImage(this.photo, {required this.size, this.full = false, this.fit = BoxFit.cover, super.key});
  final Photo photo;
  final double size;
  final bool full;
  final BoxFit fit;

  @override
  ConsumerState<PhotoImage> createState() => _PhotoImageState();
}

class _PhotoImageState extends ConsumerState<PhotoImage> {
  late Future<dynamic> _file = _load();

  Future<dynamic> _load() => widget.full ? ref.read(photoRepositoryProvider).file(widget.photo) : ref.read(photoRepositoryProvider).thumb(widget.photo);

  @override
  void didUpdateWidget(PhotoImage old) {
    super.didUpdateWidget(old);
    if (old.photo.id != widget.photo.id || old.full != widget.full) _file = _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scheme;
    final hole = ColoredBox(color: c.surfaceContainerHigh, child: Center(child: Icon(Icons.image_outlined, color: c.onSurfaceVariant)));
    return FutureBuilder<dynamic>(
      future: _file,
      builder: (context, s) => s.hasData
          ? Image.file(
              s.data,
              fit: widget.fit,
              cacheWidth: (widget.size * MediaQuery.devicePixelRatioOf(context)).round(),
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => hole,
            )
          : hole,
    );
  }
}

/// A row of photo thumbnails, newest first.
class PhotoStrip extends StatelessWidget {
  const PhotoStrip(this.photos, {required this.onTap, this.size = 88, super.key});
  final List<Photo> photos;
  final void Function(Photo) onTap;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: size,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          itemCount: photos.length,
          separatorBuilder: (_, _) => const SizedBox(width: LachesisSpace.sm),
          itemBuilder: (_, i) => GestureDetector(
            onTap: () => onTap(photos[i]),
            child: ClipRRect(
              borderRadius: LachesisShape.mediumR,
              child: SizedBox(width: size, height: size, child: Hero(tag: 'photo-${photos[i].id}', child: PhotoImage(photos[i], size: size))),
            ),
          ),
        ),
      );
}

/// Two texts on one line, one at each end. Both shrink with an ellipsis instead of overflowing.
class Pair extends StatelessWidget {
  const Pair(this.left, this.right, {this.leftStyle, this.rightStyle, super.key});
  final String left, right;
  final TextStyle? leftStyle, rightStyle;

  @override
  Widget build(BuildContext context) {
    final base = LachesisType.small.copyWith(color: context.scheme.onSurfaceVariant, fontFeatures: tabular);
    // A Wrap, so neither side is cut at half the width. The right one drops to its own line when both don't fit.
    return SizedBox(
      width: double.infinity,
      child: Wrap(alignment: WrapAlignment.spaceBetween, spacing: LachesisSpace.sm, children: [
        Text(left, maxLines: 1, overflow: TextOverflow.ellipsis, style: leftStyle ?? base),
        Text(right, maxLines: 1, overflow: TextOverflow.ellipsis, style: rightStyle ?? base),
      ]),
    );
  }
}

/// entryId -> photo count.
Map<int, int> photoCountsOf(List<Photo> photos) {
  final m = <int, int>{};
  for (final p in photos) {
    m[p.entryId] = (m[p.entryId] ?? 0) + 1;
  }
  return m;
}
