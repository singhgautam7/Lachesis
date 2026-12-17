import 'package:flutter/material.dart';

import '../../core/theme/colors.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';

/// Small photo and note icons for an entry row. Null when there is neither.
Widget? entryMarks(BuildContext context, {required int photos, required bool note}) {
  if (photos == 0 && !note) return null;
  final c = context.scheme;
  return Row(mainAxisSize: MainAxisSize.min, spacing: LachesisSpace.sm, children: [
    if (photos > 0)
      Semantics(
        label: photos == 1 ? '1 photo' : '$photos photos',
        excludeSemantics: true,
        child: Row(mainAxisSize: MainAxisSize.min, spacing: 2, children: [
          Icon(Icons.photo_outlined, size: 16, color: c.onSurfaceVariant),
          if (photos > 1) Text('$photos', style: LachesisType.small.copyWith(color: c.onSurfaceVariant, fontFeatures: const [FontFeature.tabularFigures()])),
        ]),
      ),
    if (note) Semantics(label: 'Has a note', excludeSemantics: true, child: Icon(Icons.notes_rounded, size: 16, color: c.onSurfaceVariant)),
  ]);
}
