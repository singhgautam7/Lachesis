import '../../core/model/entry.dart';
import '../../core/model/enums.dart';
import '../../core/model/field.dart';

/// What the Entries page shows. Pure: no Isar, no widgets.
class EntryFilter {
  const EntryFilter({
    this.query = '',
    this.fromDay,
    this.toDay,
    this.withPhotos = false,
    this.withNote = false,
    this.options = const {},
  });

  final String query;

  /// `yyyymmdd`, both inclusive.
  final int? fromDay, toDay;
  final bool withPhotos, withNote;

  /// Chosen option ids per select field. Any of them in one field, all fields together.
  final Map<int, Set<String>> options;

  static const empty = EntryFilter();

  EntryFilter copyWith({
    String? query,
    Object? fromDay = _keep,
    Object? toDay = _keep,
    bool? withPhotos,
    bool? withNote,
    Map<int, Set<String>>? options,
  }) => EntryFilter(
    query: query ?? this.query,
    fromDay: identical(fromDay, _keep) ? this.fromDay : fromDay as int?,
    toDay: identical(toDay, _keep) ? this.toDay : toDay as int?,
    withPhotos: withPhotos ?? this.withPhotos,
    withNote: withNote ?? this.withNote,
    options: options ?? this.options,
  );

  static const Object _keep = Object();

  bool get isEmpty => count == 0;

  /// Active criteria, for the badge: each option counts.
  int get count =>
      (query.trim().isEmpty ? 0 : 1) +
      (fromDay == null ? 0 : 1) +
      (toDay == null ? 0 : 1) +
      (withPhotos ? 1 : 0) +
      (withNote ? 1 : 0) +
      options.values.fold(0, (n, s) => n + s.length);

  bool matches(Entry e, List<Field> fields, Set<int> entryIdsWithPhotos) {
    if (fromDay != null && e.day < fromDay!) return false;
    if (toDay != null && e.day > toDay!) return false;
    if (withPhotos && !entryIdsWithPhotos.contains(e.id)) return false;
    final live = [
      for (final f in fields)
        if (f.archivedAt == null) f,
    ];
    if (withNote && !_hasNote(e, live)) return false;
    for (final MapEntry(key: no, value: ids) in options.entries) {
      if (ids.isEmpty) continue;
      if (live.every((f) => f.fieldNo != no)) continue;
      final v = e.value(no);
      final have = <String>{if (v?.text != null) v!.text!, ...?v?.list};
      if (have.intersection(ids).isEmpty) return false;
    }
    final q = query.trim().toLowerCase();
    return q.isEmpty || _haystack(e, live).any((s) => s.toLowerCase().contains(q));
  }

  static bool _hasNote(Entry e, List<Field> live) =>
      (e.note ?? '').isNotEmpty ||
      live.any(
        (f) =>
            f.type == FieldType.longNote &&
            (e.value(f.fieldNo)?.text ?? '').isNotEmpty,
      );

  static Iterable<String> _haystack(Entry e, List<Field> live) sync* {
    if (e.note != null) yield e.note!;
    for (final f in live) {
      final v = e.value(f.fieldNo);
      if (v == null) continue;
      switch (f.type) {
        case FieldType.text || FieldType.longNote:
          if (v.text != null) yield v.text!;
        case FieldType.singleSelect || FieldType.multiSelect:
          for (final id in [if (v.text != null) v.text!, ...?v.list]) {
            for (final o in f.config.options) {
              if (o.id == id) yield o.label;
            }
          }
        default:
      }
    }
  }
}
