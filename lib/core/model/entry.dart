import 'package:isar_community/isar.dart';

part 'entry.g.dart';

/// Storage per field type: data-model.md §1.
@embedded
class EntryValue {
  EntryValue({this.fieldNo = 0, this.num, this.text, this.list});

  int fieldNo;

  /// number, slider, rating, counter (base unit) · yes/no (1 or 0) ·
  /// duration (seconds) · date (epoch ms UTC).
  double? num;

  /// text, long note · single select (option id).
  String? text;

  /// multi select (option ids) · checklist (`id|label|1`).
  List<String>? list;

  @ignore
  bool get isEmpty => num == null && (text == null || text!.isEmpty) && (list == null || list!.isEmpty);
}

@collection
class Entry {
  Id id = Isar.autoIncrement;

  @Index(composite: [CompositeIndex('timestamp')])
  @Index(composite: [CompositeIndex('day')])
  late int trackerId;

  late DateTime timestamp;

  /// `yyyymmdd`, the local day when it was logged (core/utils/day.dart).
  @Index()
  late int day;

  List<EntryValue> values = [];

  /// Counters only.
  int? amount;

  /// A note that is not a mark (abstinence). Never resets a streak.
  bool isNote = false;

  String? note;
  int schemaVersion = 1;
  DateTime createdAt = DateTime.now();
  DateTime updatedAt = DateTime.now();

  @Index()
  bool isSample = false;

  EntryValue? value(int fieldNo) {
    for (final v in values) {
      if (v.fieldNo == fieldNo) return v;
    }
    return null;
  }
}
