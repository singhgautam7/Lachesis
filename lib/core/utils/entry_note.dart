import '../model/entry.dart';
import '../model/enums.dart';
import '../model/field.dart';

/// Whether an entry has a note: its own, or a long note value.
bool hasNote(List<Field> fields, Entry e) => (e.note ?? '').isNotEmpty || fields.any((f) => f.archivedAt == null && f.type == FieldType.longNote && (e.value(f.fieldNo)?.text ?? '').isNotEmpty);
