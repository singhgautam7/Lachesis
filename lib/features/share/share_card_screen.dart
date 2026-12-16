import 'dart:io';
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
import '../../shared/widgets/widgets.dart';
import '../detail/detail_common.dart' show tabular;
import '../detail/locked_view.dart';
import '../lock/lock_host.dart';

const _styles = [(0, 'Thread'), (1, 'Ink'), (2, 'Brass'), (3, 'Paper')];

/// A card to share: four styles, values can be hidden, rendered to a PNG in the temp folder (design 26).
class ShareCardScreen extends ConsumerStatefulWidget {
  const ShareCardScreen({required this.trackerId, super.key});
  final int trackerId;

  @override
  ConsumerState<ShareCardScreen> createState() => _ShareCardScreenState();
}

class _ShareCardScreenState extends ConsumerState<ShareCardScreen> {
  int _style = 0;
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
    final dur = LachesisMotion.of(context, const Duration(milliseconds: 900));
    final inset = MediaQuery.paddingOf(context).bottom;
    Widget chip(String l, bool on, ValueChanged<bool> set) => LachesisChip(label: l, selected: on, onTap: () => setState(() => set(!on)));
    final sub = [
      if (s?.unit != null) s!.unit!,
      if (_name && t != null) t.name else if (s?.label != null) s!.label!,
    ].join(' · ');
    return Scaffold(
      backgroundColor: c.surface,
      body: LachesisScaffold(
        header: LachesisHeader(title: locked != null ? '' : 'Share', backIcon: Icons.close_rounded, backLabel: 'Close', onBack: () => Navigator.of(context).maybePop()),
        body: locked ??
            Stack(children: [
              ListView(
                padding: EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 0, LachesisSpace.screenMargin, inset + 96),
                children: [
                  LachesisScaffold.gap(),
                  Center(
                    child: s == null || t == null
                        ? const SizedBox(width: 300, height: 375)
                        : RepaintBoundary(
                            key: _key,
                            child: TweenAnimationBuilder<double>(
                              key: ValueKey(_style),
                              tween: Tween(begin: dur == Duration.zero ? 1 : 0, end: 1),
                              duration: dur,
                              curve: Curves.easeInOutCubic,
                              builder: (_, p, _) => _Card(
                                style: _style,
                                p: p,
                                big: _values ? (s.bigValue ?? '–') : '••••',
                                sub: sub.isEmpty ? t.kind.label : sub,
                                foot: _dates ? (s.subText ?? s.change ?? '') : '',
                                app: _app,
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(height: LachesisSpace.xl),
                  const SectionHeader(label: 'Style'),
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
  const _Card({required this.style, required this.p, required this.big, required this.sub, required this.foot, required this.app});
  final int style;
  final double p;
  final String big, sub, foot;
  final bool app;

  @override
  Widget build(BuildContext context) {
    final c = context.scheme;
    final (bg, fg, acc, line) = switch (style) {
      1 => (c.primary, c.onPrimary, c.tertiaryContainer, c.onPrimary),
      2 => (c.tertiaryContainer, c.onTertiaryContainer, c.primary, c.tertiary),
      3 => (c.surface, c.onSurface, c.tertiary, c.primary),
      _ => (c.primaryContainer, c.onPrimaryContainer, c.tertiary, c.primary),
    };
    final num = Opacity(
      opacity: ((p - 0.5) * 2).clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(0, 16 * (1 - ((p - 0.5) * 2).clamp(0.0, 1.0))),
        child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(big, maxLines: 1, style: LachesisType.hero(72).copyWith(fontWeight: FontWeight.w800, color: fg, fontFeatures: tabular, letterSpacing: -2))),
      ),
    );
    return Container(
      width: 300,
      height: 375,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(24), border: style == 3 ? Border.all(color: c.outlineVariant) : null),
      child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(height: 20, child: app ? Text('Lachesis', style: LachesisType.titleSmall.copyWith(color: fg)) : null),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          num,
          Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: LachesisType.headerTitle.copyWith(color: fg)),
        ]),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 244, height: 24, child: CustomPaint(painter: _ThreadPainter(p, line, acc))),
          const SizedBox(height: 8),
          SizedBox(height: 18, child: Text(foot, maxLines: 1, overflow: TextOverflow.ellipsis, style: LachesisType.caption.copyWith(color: fg.withValues(alpha: 0.8), fontWeight: FontWeight.w500))),
        ]),
      ]),
    );
  }
}

class _ThreadPainter extends CustomPainter {
  _ThreadPainter(this.p, this.line, this.acc);
  final double p;
  final Color line, acc;

  @override
  void paint(Canvas canvas, Size size) {
    final draw = (p / 0.7).clamp(0.0, 1.0);
    final paint = Paint()
      ..color = line
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(4, 12), Offset(4 + 236 * draw, 12), paint);
    for (var i = 0; i < 5; i++) {
      final x = 30 + i * 40.0;
      final pop = ((draw * 244 - x) / 20).clamp(0.0, 1.0);
      if (pop > 0) canvas.drawCircle(Offset(x, 12), 5 * pop, paint);
    }
    final end = ((p - 0.6) / 0.3).clamp(0.0, 1.0);
    if (end > 0) canvas.drawCircle(const Offset(232, 12), 9 * end, Paint()..color = acc);
  }

  @override
  bool shouldRepaint(_ThreadPainter o) => o.p != p || o.line != line || o.acc != acc;
}
