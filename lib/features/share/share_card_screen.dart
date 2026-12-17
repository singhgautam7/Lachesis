import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/data/providers.dart';
import '../../core/services/service_providers.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/day.dart';
import '../../shared/widgets/widgets.dart';
import '../detail/detail_common.dart' show tabular;
import '../detail/locked_view.dart';
import '../help/guides.dart';
import '../lock/lock_host.dart';

const _styles = [(0, 'Soft'), (1, 'Ink'), (2, 'Brass'), (3, 'Paper')];

enum _Art { thread, waves, reel, sunrise, days, trend }

/// Days art: 7 rows, oldest first, today last.
const _weeks = 14;

/// A card to share: six designs in four colours, values can be hidden, rendered to a PNG in the temp folder (design 26).
class ShareCardScreen extends ConsumerStatefulWidget {
  const ShareCardScreen({required this.trackerId, super.key});
  final int trackerId;

  @override
  ConsumerState<ShareCardScreen> createState() => _ShareCardScreenState();
}

class _ShareCardScreenState extends ConsumerState<ShareCardScreen> {
  int _style = 0;
  _Art _art = _Art.thread;
  bool _values = true, _dates = true, _name = false, _app = true;
  final _key = GlobalKey();

  Future<File?> _render() async {
    final b = _key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (b == null) return null;
    final img = await b.toImage(pixelRatio: 3);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    if (bytes == null) return null;
    final dir = await getTemporaryDirectory();
    return File('${dir.path}/lachesis-share.png').writeAsBytes(bytes.buffer.asUint8List());
  }

  Future<void> _share(bool save) async {
    final f = await _render();
    if (f == null || !mounted) return;
    if (save) {
      final ok = await holdLock(() => ref.read(saveFileServiceProvider).saveFile(f, 'Lachesis.png', mimeType: 'image/png'));
      if (ok && mounted) showLachesisSnackBar(context, 'Image saved');
    } else {
      await holdLock(() => SharePlus.instance.share(ShareParams(files: [XFile(f.path)])));
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.trackerId;
    final c = context.scheme;
    final t = ref.watch(trackerProvider(id)).valueOrNull;
    final locked = lockedFor(ref, id);
    final s = locked != null ? null : ref.watch(trackerSummaryProvider(id)).valueOrNull;
    final today = dayOf(DateTime.now());
    final logged = s == null ? const <int>{} : {...?ref.watch(entriesInRangeProvider((id, addDays(today, 1 - _weeks * 7), today))).valueOrNull?.map((e) => e.day)};
    // The two that draw the tracker's own data need some to draw.
    final arts = [
      for (final a in _Art.values)
        if (switch (a) { _Art.days => logged.length > 2, _Art.trend => (s?.spark.length ?? 0) > 2, _ => true }) a,
    ];
    final dur = LachesisMotion.of(context, const Duration(milliseconds: 900));
    final inset = MediaQuery.paddingOf(context).bottom;
    Widget chip(String l, bool on, ValueChanged<bool> set) => LachesisChip(label: l, selected: on, onTap: () => setState(() => set(!on)));
    final sub = [
      if (s?.unit != null) s!.unit!,
      if (_name && t != null) t.name else if (s?.label != null) s!.label!,
    ].join(' · ');
    Widget card(_Art art, double p, {bool thumb = false}) => _Card(
          art: art,
          style: _style,
          p: p,
          big: _values ? (s!.bigValue ?? '–') : '••••',
          sub: sub.isEmpty ? t!.kind.label : sub,
          foot: _dates && _values ? (s!.subText ?? s.change ?? '') : '', // it holds values too: "-0.2 since 9 Dec"
          app: _app,
          days: art == _Art.days ? [for (var i = 1 - _weeks * 7; i <= 0; i++) logged.contains(addDays(today, i))] : const [],
          spark: art == _Art.trend ? s!.spark : const [],
          thumb: thumb,
        );
    return Scaffold(
      backgroundColor: c.surface,
      body: LachesisScaffold(
        header: LachesisHeader(title: locked != null ? '' : 'Share', backIcon: Icons.close_rounded, backLabel: 'Close', actions: locked != null ? const [] : const [OverflowButton(help: shareGuide)], onBack: () => Navigator.of(context).maybePop()),
        body: locked ??
            Stack(children: [
              ListView(
                padding: EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 0, LachesisSpace.screenMargin, inset + 112),
                children: [
                  LachesisScaffold.gap(),
                  Center(
                    child: s == null || t == null
                        ? const SizedBox(width: 300, height: 375)
                        : RepaintBoundary(
                            key: _key,
                            child: TweenAnimationBuilder<double>(
                              key: ValueKey((_art, _style)),
                              tween: Tween(begin: dur == Duration.zero ? 1 : 0, end: 1),
                              duration: dur,
                              curve: Curves.easeInOutCubic,
                              builder: (_, p, _) => card(_art, p),
                            ),
                          ),
                  ),
                  const SizedBox(height: LachesisSpace.xl),
                  const SectionHeader(label: 'Design'),
                  const SizedBox(height: LachesisSpace.sm),
                  SizedBox(
                    height: 100,
                    child: s == null || t == null
                        ? null
                        : SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            clipBehavior: Clip.none,
                            child: Row(spacing: LachesisSpace.sm, children: [
                              for (final a in arts)
                                LachesisCard(
                                  padding: const EdgeInsets.all(4), // keeps the outline visible on a primary card
                                  selected: a == _art,
                                  semanticLabel: '${a.name[0].toUpperCase()}${a.name.substring(1)}',
                                  onTap: () => setState(() => _art = a),
                                  child: ExcludeSemantics(child: SizedBox(width: 72, height: 90, child: FittedBox(child: card(a, 1, thumb: true)))),
                                ),
                            ]),
                          ),
                  ),
                  const SizedBox(height: LachesisSpace.xl),
                  const SectionHeader(label: 'Colour'),
                  const SizedBox(height: LachesisSpace.sm),
                  SegmentedToggle<int>(options: _styles, selected: _style, onChanged: (v) => setState(() => _style = v)),
                  const SizedBox(height: LachesisSpace.xl),
                  const SectionHeader(label: 'Show'),
                  const SizedBox(height: LachesisSpace.sm),
                  Wrap(spacing: LachesisSpace.sm, runSpacing: LachesisChip.runSpacing, children: [
                    chip('Values', _values, (v) => _values = v),
                    chip('Dates', _dates, (v) => _dates = v),
                    chip('Name', _name, (v) => _name = v),
                    chip('App name', _app, (v) => _app = v),
                  ]),
                ],
              ),
              Positioned(left: 0, right: 0, bottom: 0, height: inset + 104, child: const BottomFade(solidFrom: 0.25)),
              Positioned(
                left: LachesisSpace.screenMargin,
                right: LachesisSpace.screenMargin,
                bottom: inset + 16,
                child: Row(children: [
                  Expanded(child: AppButton(label: 'Save image', icon: Icons.download_rounded, type: AppButtonType.tonal, fullWidth: true, onPressed: s == null ? null : () => _share(true))),
                  const SizedBox(width: LachesisSpace.sm),
                  Expanded(child: AppButton(label: 'Share', icon: Icons.ios_share_rounded, fullWidth: true, onPressed: s == null ? null : () => _share(false))),
                ]),
              ),
            ]),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.art,
    required this.style,
    required this.p,
    required this.big,
    required this.sub,
    required this.foot,
    required this.app,
    required this.days,
    required this.spark,
    required this.thumb,
  });
  final _Art art;
  final int style;
  final double p;
  final String big, sub, foot;
  final bool app, thumb;
  final List<bool> days;
  final List<double> spark;

  @override
  Widget build(BuildContext context) {
    final c = context.scheme;
    final (bg, fg, acc, line) = switch (style) {
      1 => (c.primary, c.onPrimary, c.tertiaryContainer, c.onPrimary),
      2 => (c.tertiaryContainer, c.onTertiaryContainer, c.primary, c.tertiary),
      3 => (c.surface, c.onSurface, c.tertiary, c.primary),
      _ => (c.primaryContainer, c.onPrimaryContainer, c.tertiary, c.primary),
    };
    final show = ((p - 0.5) * 2).clamp(0.0, 1.0);
    final name = SizedBox(height: 20, child: app ? Text('Lachesis', style: LachesisType.titleSmall.copyWith(color: fg)) : null);
    final value = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Opacity(
        opacity: show,
        child: Transform.translate(
          offset: Offset(0, 16 * (1 - show)),
          child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(big, maxLines: 1, style: LachesisType.hero(72).copyWith(fontWeight: FontWeight.w800, color: fg, fontFeatures: tabular, letterSpacing: -2))),
        ),
      ),
      Text(sub, maxLines: art == _Art.thread ? 2 : 1, overflow: TextOverflow.ellipsis, style: LachesisType.headerTitle.copyWith(color: fg)),
    ]);
    final note = SizedBox(height: 18, child: Text(foot, maxLines: 1, overflow: TextOverflow.ellipsis, style: LachesisType.caption.copyWith(color: fg.withValues(alpha: 0.8), fontWeight: FontWeight.w500)));
    return Container(
      width: 300,
      height: 375,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(thumb ? 48 : 24), border: style == 3 && !thumb ? Border.all(color: c.outlineVariant) : null),
      child: CustomPaint(
        painter: _ArtPainter(art, p, line, acc, bg, days, spark),
        child: Padding(
          padding: const EdgeInsets.all(28),
          // The picture has a fixed size, so its text does too.
          child: MediaQuery.withNoTextScaling(
            child: art == _Art.thread
                ? Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.start, children: [name, value, note])
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [name, const SizedBox(height: 12), value, const SizedBox(height: 4), note]),
          ),
        ),
      ),
    );
  }
}

/// The drawing behind the text of a 300 x 375 card. Every design but the thread keeps to the part below y = 215.
class _ArtPainter extends CustomPainter {
  _ArtPainter(this.art, this.p, this.line, this.acc, this.bg, this.days, this.spark);
  final _Art art;
  final double p;
  final Color line, acc, bg;
  final List<bool> days;
  final List<double> spark;

  @override
  void paint(Canvas canvas, Size size) {
    final draw = (p / 0.7).clamp(0.0, 1.0), end = ((p - 0.6) / 0.3).clamp(0.0, 1.0);
    final fill = Paint()..color = line;
    final mark = Paint()..color = acc;
    Paint stroke(double w, [double alpha = 1]) => Paint()
      ..color = line.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    switch (art) {
      case _Art.thread:
        canvas.drawLine(const Offset(32, 309), Offset(32 + 236 * draw, 309), stroke(3));
        for (var i = 0; i < 5; i++) {
          final x = 30 + i * 40.0;
          final pop = ((draw * 244 - x) / 20).clamp(0.0, 1.0);
          if (pop > 0) canvas.drawCircle(Offset(28 + x, 309), 5 * pop, fill);
        }
        if (end > 0) canvas.drawCircle(const Offset(260, 309), 9 * end, mark);
      case _Art.waves:
        canvas.drawCircle(Offset(226, 290 - 34 * end), 20, mark);
        for (final (i, alpha) in const [0.35, 0.6, 1.0].indexed) {
          final top = 262 + i * 34 + 120 * (1 - draw);
          final path = Path()..moveTo(0, 375);
          for (var x = 0.0; x <= 300; x += 4) {
            path.lineTo(x, top + 11 * math.sin(x / 300 * math.pi * (3 - i * 0.5) + i * 1.9 + draw * 2));
          }
          // Mixed with the card, not see-through, so the sun sets behind it.
          canvas.drawPath(path..lineTo(300, 375)..close(), Paint()..color = Color.lerp(bg, line, alpha)!);
        }
      case _Art.reel:
        const at = Offset(216, 322);
        canvas.drawCircle(at, 92, Paint()..color = line.withValues(alpha: 0.14));
        for (final (r, w) in const [(78.0, 5.0), (62.0, 5.0), (46.0, 5.0)]) {
          canvas.drawArc(Rect.fromCircle(center: at, radius: r), -math.pi / 2, math.pi * 2 * draw, false, stroke(w, 0.3 + (78 - r) / 80));
        }
        canvas.drawCircle(at, 15 * end, mark);
        // The tape, pulled out to the left along the floor, with its marks.
        final x = 216 - 244 * draw;
        canvas.drawRect(Rect.fromLTRB(x, 336, 138, 360).intersect(const Rect.fromLTRB(0, 336, 138, 360)), fill);
        for (var i = 0; i < 11; i++) {
          final tx = 128 - i * 12.0;
          if (tx > x) canvas.drawLine(Offset(tx, 337), Offset(tx, i % 5 == 0 ? 350 : 344), Paint()..color = bg..strokeWidth = 2);
        }
      case _Art.sunrise:
        const at = Offset(150, 375);
        for (var i = 4; i > 0; i--) {
          final grow = ((draw * 1.6) - i * 0.15).clamp(0.0, 1.0);
          canvas.drawCircle(at, (44 + i * 27) * grow, Paint()..color = Color.lerp(bg, line, 0.75 - i * 0.14)!);
        }
        canvas.drawCircle(at, 46 * end, mark);
      case _Art.days:
        const step = 244 / _weeks;
        for (final (i, on) in days.indexed) {
          final pop = (draw * 1.4 - i / days.length).clamp(0.0, 0.4) / 0.4;
          final last = on && !days.skip(i + 1).contains(true);
          final o = Offset(28 + (i ~/ 7 + 0.5) * step, 228 + (i % 7 + 0.5) * step);
          canvas.drawRRect(
            RRect.fromRectAndRadius(Rect.fromCircle(center: o, radius: 6.5 * pop), const Radius.circular(4)),
            last ? mark : (Paint()..color = line.withValues(alpha: on ? 1 : 0.18)),
          );
        }
      case _Art.trend:
        if (spark.length < 2) return;
        final lo = spark.reduce(math.min), hi = spark.reduce(math.max);
        Offset at(int i) => Offset(264 * i / (spark.length - 1), hi == lo ? 290 : 336 - 96 * (spark[i] - lo) / (hi - lo));
        final path = Path()..moveTo(0, at(0).dy);
        for (var i = 1; i < spark.length; i++) {
          final a = at(i - 1), b = at(i), m = (a.dx + b.dx) / 2;
          path.cubicTo(m, a.dy, m, b.dy, b.dx, b.dy);
        }
        canvas.save();
        canvas.clipRect(Rect.fromLTRB(0, 0, 300 * draw, 375));
        canvas.drawPath(Path.from(path)..lineTo(300, at(spark.length - 1).dy)..lineTo(300, 375)..lineTo(0, 375)..close(), Paint()..color = line.withValues(alpha: 0.2));
        canvas.drawPath(path, stroke(4));
        canvas.restore();
        if (end > 0) canvas.drawCircle(at(spark.length - 1), 9 * end, mark);
    }
  }

  @override
  bool shouldRepaint(_ArtPainter o) => o.art != art || o.p != p || o.line != line || o.acc != acc || o.bg != bg || o.days != days || o.spark != spark;
}
