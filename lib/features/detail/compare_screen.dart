import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/model/enums.dart';
import '../../core/model/photo.dart';
import '../../core/services/settings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/day.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/widgets.dart';
import '../help/guides.dart';
import 'detail_common.dart';
import 'locked_view.dart';

/// Two photos of the same field, as a slider or side by side. [a] and [b] are photo ids.
class CompareScreen extends ConsumerStatefulWidget {
  const CompareScreen({required this.trackerId, this.fieldNo, this.a, this.b, super.key});
  final int trackerId;
  final int? fieldNo;
  final int? a;
  final int? b;

  @override
  ConsumerState<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends ConsumerState<CompareScreen> {
  int? _a, _b;
  bool _slider = true;
  final _pos = ValueNotifier<double>(0.5);

  @override
  void dispose() {
    _pos.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.trackerId;
    final c = context.scheme;
    final locked = lockedFor(ref, id);
    final d = locked != null ? null : detailOf(ref, id);
    Widget body = const SizedBox();
    if (d != null) {
      final field = d.field(widget.fieldNo ?? -1) ?? d.fields.where((f) => f.type == FieldType.photo && f.config.inCompare).firstOrNull;
      final dayOfEntry = {for (final e in d.entries) e.id: e.day};
      final photos = [for (final p in d.photos.reversed) if (p.fieldNo == field?.fieldNo && dayOfEntry.containsKey(p.entryId)) p];
      if (photos.length < 2) {
        body = const EmptyState(title: 'Two photos needed', message: 'Add a photo to this field on two different days.');
      } else {
        Photo pick(int? want, Photo fallback) => photos.firstWhere((p) => p.id == want, orElse: () => fallback);
        final a = pick(_a ?? widget.a, photos.first);
        final b = pick(_b ?? widget.b, photos.last);
        final da = dayOfEntry[a.entryId]!, db = dayOfEntry[b.entryId]!;
        final primary = d.field(d.tracker.config.primary ?? -1);
        String val(Photo p) {
          final e = d.entries.firstWhere((x) => x.id == p.entryId);
          return primary == null ? '' : formatFieldValue(primary, e.value(primary.fieldNo), ref.read(unitSystemProvider));
        }

        Future<void> choose(bool first) async {
          final r = await showLachesisSheet<Photo>(
            context: context,
            title: first ? 'Before' : 'After',
            builder: (sc) => LachesisGroup(children: [
              for (final p in photos) LachesisRow(key: ValueKey(p.id), title: formatDay(dayOfEntry[p.entryId]!, weekday: true), onTap: () => Navigator.of(sc).pop(p)),
            ]),
          );
          if (r != null) setState(() => first ? _a = r.id : _b = r.id);
        }

        body = ListView(
          padding: const EdgeInsets.symmetric(horizontal: LachesisSpace.screenMargin),
          children: [
            LachesisScaffold.gap(),
            Row(children: [
              Expanded(child: PickerField(label: 'Before', value: formatDay(da), onTap: () => choose(true))),
              const SizedBox(width: LachesisSpace.sm),
              Expanded(child: PickerField(label: 'After', value: formatDay(db), onTap: () => choose(false))),
            ]),
            const SizedBox(height: LachesisSpace.md),
            SegmentedToggle<bool>(options: const [(true, 'Slider'), (false, 'Side by side')], selected: _slider, onChanged: (v) => setState(() => _slider = v)),
            const SizedBox(height: LachesisSpace.md),
            AspectRatio(
              aspectRatio: 3 / 4,
              child: ClipRRect(
                borderRadius: LachesisShape.largeR,
                child: _slider
                    ? LayoutBuilder(
                        builder: (_, box) => GestureDetector(
                          onHorizontalDragUpdate: (u) => _pos.value = (_pos.value + u.delta.dx / box.maxWidth).clamp(0.0, 1.0),
                          child: ValueListenableBuilder<double>(
                            valueListenable: _pos,
                            builder: (_, p, _) => Stack(children: [
                              Positioned.fill(child: PhotoImage(b, size: 360, full: true)),
                              Positioned.fill(child: ClipRect(clipper: _Before(p), child: PhotoImage(a, size: 360, full: true))),
                              Positioned(left: box.maxWidth * p - 1, top: 0, bottom: 0, width: 2, child: ColoredBox(color: c.surface)),
                              Positioned(
                                left: box.maxWidth * p - 20,
                                top: box.maxHeight / 2 - 20,
                                child: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(color: c.surface, shape: BoxShape.circle, border: Border.all(color: c.outlineVariant)),
                                  child: Icon(Icons.swap_horiz_rounded, size: 20, color: c.onSurface),
                                ),
                              ),
                            ]),
                          ),
                        ),
                      )
                    : Row(children: [
                        Expanded(child: PhotoImage(a, size: 180, full: true)),
                        const SizedBox(width: 2),
                        Expanded(child: PhotoImage(b, size: 180, full: true)),
                      ]),
              ),
            ),
            const SizedBox(height: LachesisSpace.md),
            DefaultTextStyle(
              style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant, fontFeatures: tabular),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(val(a)), Text(countText(daysBetweenDays(da, db).abs(), 'day')), Text(val(b))]),
            ),
          ],
        );
      }
    }
    return Scaffold(
      backgroundColor: c.surface,
      body: LachesisScaffold(header: LachesisHeader(title: locked != null ? '' : 'Compare', actions: locked != null ? const [] : const [OverflowButton(help: compareGuide)], onBack: () => Navigator.of(context).maybePop()), body: locked ?? body),
    );
  }
}

/// Shows the left [part] of the photo on top, so the one below shows on the right.
class _Before extends CustomClipper<Rect> {
  const _Before(this.part);
  final double part;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width * part, size.height);

  @override
  bool shouldReclip(_Before old) => old.part != part;
}
