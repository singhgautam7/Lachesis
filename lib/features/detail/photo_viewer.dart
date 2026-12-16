import 'package:flutter/material.dart';

import '../../core/model/photo.dart';
import '../../core/theme/colors.dart';
import '../../shared/widgets/widgets.dart';
import 'detail_common.dart';

/// Opens [photos] full screen at [at]: swipe between them, pinch to zoom, Hero from the thumbnail.
void openPhotos(BuildContext context, List<Photo> photos, Photo at) {
  Navigator.of(context).push(PageRouteBuilder<void>(
    opaque: false,
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (_, a, _) => FadeTransition(opacity: a, child: _Viewer(photos: photos, start: photos.indexOf(at).clamp(0, photos.length - 1))),
  ));
}

class _Viewer extends StatefulWidget {
  const _Viewer({required this.photos, required this.start});
  final List<Photo> photos;
  final int start;

  @override
  State<_Viewer> createState() => _ViewerState();
}

class _ViewerState extends State<_Viewer> {
  late final _page = PageController(initialPage: widget.start);
  bool _zoomed = false;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scheme;
    final w = MediaQuery.sizeOf(context).width;
    return Material(
      color: c.scrim.withValues(alpha: 0.92),
      child: Stack(children: [
        PageView.builder(
          controller: _page,
          physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
          itemCount: widget.photos.length,
          itemBuilder: (_, i) => InteractiveViewer(
            maxScale: 5,
            onInteractionUpdate: (d) {
              final z = d.scale > 1.01;
              if (z != _zoomed) setState(() => _zoomed = z);
            },
            child: Center(child: Hero(tag: 'photo-${widget.photos[i].id}', child: PhotoImage(widget.photos[i], size: w, full: true, fit: BoxFit.contain))),
          ),
        ),
        Positioned(
          top: MediaQuery.paddingOf(context).top + 8,
          right: 12,
          child: AppIconButton(icon: Icons.close_rounded, semanticLabel: 'Close', onPressed: () => Navigator.of(context).pop()),
        ),
      ]),
    );
  }
}
