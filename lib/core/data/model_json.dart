import '../model/entry.dart';
import '../model/enums.dart';
import '../model/field.dart';
import '../model/photo.dart';
import '../model/reminder.dart';
import '../model/tracker.dart';

/// One codec for backup (data-model.md §9). Ids are kept, so restore remaps nothing.

T _enum<T extends Enum>(List<T> values, Object? name, T fallback) =>
    values.asNameMap()[name] ?? fallback;

DateTime _dt(Object? ms) => DateTime.fromMillisecondsSinceEpoch((ms as num).toInt());

Map<String, dynamic> trackerToJson(Tracker t) => {
      'id': t.id,
      'name': t.name,
      'kind': t.kind.name,
      'category': t.category,
      'icon': t.icon,
      'color': t.color,
      'isLocked': t.isLocked,
      'isPinned': t.isPinned,
      'sortOrder': t.sortOrder,
      'pinOrder': t.pinOrder,
      'config': t.configJson,
      'nextFieldNo': t.nextFieldNo,
      'nextAlias': t.nextAlias,
      'dateAlias': t.dateAlias,
      'schemaVersion': t.schemaVersion,
      'createdAt': t.createdAt.millisecondsSinceEpoch,
      'archivedAt': t.archivedAt?.millisecondsSinceEpoch,
      'anniversarySeenAt': t.anniversarySeenAt?.millisecondsSinceEpoch,
      'isSample': t.isSample,
    };

Tracker trackerFromJson(Map<String, dynamic> j) => Tracker()
  ..id = j['id'] as int
  ..name = j['name'] as String
  ..kind = _enum(TrackerKind.values, j['kind'], TrackerKind.log)
  ..category = j['category'] as String? ?? 'Life'
  ..icon = j['icon'] as String? ?? 'straighten'
  ..color = j['color'] as String? ?? 'blue'
  ..isLocked = j['isLocked'] as bool? ?? false
  ..isPinned = j['isPinned'] as bool? ?? false
  ..sortOrder = j['sortOrder'] as int? ?? 0
  ..pinOrder = j['pinOrder'] as int? ?? 0
  ..configJson = j['config'] as String? ?? ''
  ..nextFieldNo = j['nextFieldNo'] as int? ?? 1
  ..nextAlias = j['nextAlias'] as int? ?? 0
  ..dateAlias = j['dateAlias'] as String?
  ..schemaVersion = j['schemaVersion'] as int? ?? 1
  ..createdAt = _dt(j['createdAt'])
  ..archivedAt = j['archivedAt'] == null ? null : _dt(j['archivedAt'])
  ..anniversarySeenAt = j['anniversarySeenAt'] == null ? null : _dt(j['anniversarySeenAt'])
  ..isSample = j['isSample'] as bool? ?? false;

Map<String, dynamic> fieldToJson(Field f) => {
      'id': f.id,
      'trackerId': f.trackerId,
      'fieldNo': f.fieldNo,
      'label': f.label,
      'order': f.order,
      'type': f.type.name,
      'unit': f.unit,
      'displayUnit': f.displayUnit,
      'isRequired': f.isRequired,
      'alias': f.alias,
      'config': f.configJson,
      'formula': f.formula,
      'role': f.role?.name,
      'archivedAt': f.archivedAt?.millisecondsSinceEpoch,
    };

Field fieldFromJson(Map<String, dynamic> j) => Field()
  ..id = j['id'] as int
  ..trackerId = j['trackerId'] as int
  ..fieldNo = j['fieldNo'] as int
  ..label = j['label'] as String
  ..order = j['order'] as int? ?? 0
  ..type = _enum(FieldType.values, j['type'], FieldType.text)
  ..unit = j['unit'] as String?
  ..displayUnit = j['displayUnit'] as String?
  ..isRequired = j['isRequired'] as bool? ?? false
  ..alias = j['alias'] as String?
  ..configJson = j['config'] as String? ?? ''
  ..formula = j['formula'] as String?
  ..role = FieldRole.values.asNameMap()[j['role']]
  ..archivedAt = j['archivedAt'] == null ? null : _dt(j['archivedAt']);

Map<String, dynamic> entryToJson(Entry e) => {
      'id': e.id,
      'trackerId': e.trackerId,
      'timestamp': e.timestamp.millisecondsSinceEpoch,
      'day': e.day,
      'values': [
        for (final v in e.values)
          {'f': v.fieldNo, 'n': v.num, 't': v.text, 'l': v.list},
      ],
      'amount': e.amount,
      'isNote': e.isNote,
      'note': e.note,
      'schemaVersion': e.schemaVersion,
      'createdAt': e.createdAt.millisecondsSinceEpoch,
      'updatedAt': e.updatedAt.millisecondsSinceEpoch,
      'isSample': e.isSample,
    };

Entry entryFromJson(Map<String, dynamic> j) => Entry()
  ..id = j['id'] as int
  ..trackerId = j['trackerId'] as int
  ..timestamp = _dt(j['timestamp'])
  ..day = j['day'] as int
  ..values = [
    for (final v in j['values'] as List? ?? const [])
      EntryValue(
        fieldNo: (v as Map)['f'] as int,
        num: (v['n'] as num?)?.toDouble(),
        text: v['t'] as String?,
        list: (v['l'] as List?)?.cast<String>(),
      ),
  ]
  ..amount = j['amount'] as int?
  ..isNote = j['isNote'] as bool? ?? false
  ..note = j['note'] as String?
  ..schemaVersion = j['schemaVersion'] as int? ?? 1
  ..createdAt = _dt(j['createdAt'])
  ..updatedAt = _dt(j['updatedAt'])
  ..isSample = j['isSample'] as bool? ?? false;

Map<String, dynamic> photoToJson(Photo p) => {
      'id': p.id,
      'entryId': p.entryId,
      'trackerId': p.trackerId,
      'fieldNo': p.fieldNo,
      'fileName': p.fileName,
      'thumbName': p.thumbName,
      'width': p.width,
      'height': p.height,
      'bytes': p.bytes,
      'originalBytes': p.originalBytes,
      'isCompressed': p.isCompressed,
      'createdAt': p.createdAt.millisecondsSinceEpoch,
      'isSample': p.isSample,
    };

Photo photoFromJson(Map<String, dynamic> j) => Photo()
  ..id = j['id'] as int
  ..entryId = j['entryId'] as int
  ..trackerId = j['trackerId'] as int
  ..fieldNo = j['fieldNo'] as int
  ..fileName = j['fileName'] as String
  ..thumbName = j['thumbName'] as String
  ..width = j['width'] as int? ?? 0
  ..height = j['height'] as int? ?? 0
  ..bytes = j['bytes'] as int? ?? 0
  ..originalBytes = j['originalBytes'] as int? ?? 0
  ..isCompressed = j['isCompressed'] as bool? ?? true
  ..createdAt = _dt(j['createdAt'])
  ..isSample = j['isSample'] as bool? ?? false;

Map<String, dynamic> reminderToJson(Reminder r) => {
      'id': r.id,
      'trackerId': r.trackerId,
      'entryId': r.entryId,
      'minuteOfDay': r.minuteOfDay,
      'repeat': r.repeat.name,
      'weekdayMask': r.weekdayMask,
      'interval': r.interval,
      'dayOfMonth': r.dayOfMonth,
      'date': r.date,
      'daysBefore': r.daysBefore,
      'message': r.message,
      'isEnabled': r.isEnabled,
      'createdAt': r.createdAt.millisecondsSinceEpoch,
    };

Reminder reminderFromJson(Map<String, dynamic> j) => Reminder()
  ..id = j['id'] as int
  ..trackerId = j['trackerId'] as int
  ..entryId = j['entryId'] as int?
  ..minuteOfDay = j['minuteOfDay'] as int? ?? 540
  ..repeat = _enum(ReminderRepeat.values, j['repeat'], ReminderRepeat.daily)
  ..weekdayMask = j['weekdayMask'] as int? ?? 0
  ..interval = j['interval'] as int? ?? 1
  ..dayOfMonth = j['dayOfMonth'] as int? ?? 1
  ..date = j['date'] as int?
  ..daysBefore = j['daysBefore'] as int? ?? 30
  ..message = j['message'] as String? ?? ''
  ..isEnabled = j['isEnabled'] as bool? ?? true
  ..createdAt = _dt(j['createdAt']);
