import 'package:isar_community/isar.dart';

import '../data/calculated.dart';
import '../data/revisions.dart';
import '../formula/formula.dart';
import '../model/config.dart';
import '../model/entry.dart';
import '../model/enums.dart';
import '../model/field.dart';
import '../model/photo.dart';
import '../model/tracker.dart';
import '../units/units.dart';
import '../utils/day.dart';

/// Quotes one cell (RFC 4180). [text] cells that a spreadsheet could read as a
/// formula (start with = + - @, a tab or a carriage return) get a leading
/// apostrophe. Numbers are not text and are never prefixed.
String csvCell(String s, {bool text = false}) {
  var v = s;
  if (text && v.isNotEmpty && '=+-@\t\r'.contains(v[0])) v = "'$v";
  if (v.contains(RegExp('[",\r\n]'))) v = '"${v.replaceAll('"', '""')}"';
  return v;
}

String csvRow(Iterable<String> cells) => cells.join(',');

String _plain(double v, int? decimals) {
  if (!v.isFinite) return '';
  if (decimals != null) return v.toStringAsFixed(decimals);
  final s = v.toStringAsFixed(6);
  return s.contains('.') ? s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '') : s;
}

String _iso(DateTime d) => isoOfDay(dayOf(d));

String _hm(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Exports one tracker. Archived fields are left out. Calculated columns are
/// recomputed here (results are never stored). A locked tracker needs to be open.
class CsvService {
  CsvService(this.isar, this.gate);
  final Isar isar;
  final LockGate gate;

  Future<String> build(int trackerId, UnitSystem system) async {
    if (!gate.canRead(trackerId)) throw StateError('Unlock the tracker to export it');
    final t = await isar.trackers.get(trackerId);
    if (t == null) throw StateError('No tracker $trackerId');
    final all = await isar.fields.filter().trackerIdEqualTo(trackerId).sortByOrder().findAll();
    final fields = [for (final f in all) if (f.archivedAt == null) f];
    final entries = await isar.entrys.filter().trackerIdEqualTo(trackerId).sortByTimestamp().findAll();
    final photos = await isar.photos.filter().trackerIdEqualTo(trackerId).findAll();
    final photoCount = <(int, int), int>{};
    for (final p in photos) {
      final k = (p.entryId, p.fieldNo);
      photoCount[k] = (photoCount[k] ?? 0) + 1;
    }
    final calc = evaluateCalculated(all, entries, DateTime.now(), dateAlias: t.dateAlias);
    final operands = {for (final o in operandsOf(all, dateAlias: t.dateAlias)) o.alias: o};

    final head = <String>['Date', 'Time'];
    if (t.kind == TrackerKind.counter) head.add('Amount');
    if (t.kind == TrackerKind.abstinence) head.add('Type');
    for (final f in fields) {
      head.add(csvCell(_header(f, system, operands), text: true));
    }
    head.add('Note');

    final lines = <String>[csvRow(head)];
    for (var i = 0; i < entries.length; i++) {
      final e = entries[i];
      final row = <String>[_iso(e.timestamp), _hm(e.timestamp)];
      if (t.kind == TrackerKind.counter) row.add('${e.amount ?? ''}');
      if (t.kind == TrackerKind.abstinence) row.add(e.isNote ? 'Note' : 'Slip');
      for (final f in fields) {
        row.add(_value(f, e, i, calc, photoCount, system, operands));
      }
      row.add(csvCell(e.note ?? '', text: true));
      lines.add(csvRow(row));
    }
    return '${lines.join('\r\n')}\r\n';
  }

  String _header(Field f, UnitSystem s, Map<String, FormulaOperand> ops) {
    String? u;
    switch (f.type) {
      case FieldType.number || FieldType.slider || FieldType.counter:
        u = shownUnit(f, s);
      case FieldType.duration:
        u = 'min';
      case FieldType.calculated:
        final t = ops[f.alias]?.type;
        u = t == FormulaType.duration ? 'min' : (t == FormulaType.date ? null : f.unit);
      default:
        u = null;
    }
    return u == null || u.isEmpty ? f.label : '${f.label} ($u)';
  }

  String _value(Field f, Entry e, int i, CalculatedColumns calc, Map<(int, int), int> photoCount, UnitSystem s,
      Map<String, FormulaOperand> ops) {
    final c = f.config;
    final v = e.value(f.fieldNo);
    switch (f.type) {
      case FieldType.calculated:
        final x = calc.columns[f.fieldNo]?[i];
        if (x == null || !x.isFinite) return '';
        final t = ops[f.alias]?.type;
        if (t == FormulaType.duration) return _plain(x / 60, 1);
        if (t == FormulaType.date) return _iso(DateTime.fromMillisecondsSinceEpoch(x.round()));
        return _plain(x, c.decimals);
      case FieldType.photo:
        final n = photoCount[(e.id, f.fieldNo)];
        return n == null ? '' : '$n';
      default:
    }
    if (v == null || v.isEmpty) return '';
    switch (f.type) {
      case FieldType.number || FieldType.slider || FieldType.counter:
        return v.num == null ? '' : _plain(toShown(f, v.num!, s), c.decimals);
      case FieldType.rating:
        return v.num == null ? '' : _plain(v.num!, 0);
      case FieldType.yesNo:
        return v.num == null ? '' : (v.num != 0 ? 'Yes' : 'No');
      case FieldType.duration:
        return v.num == null ? '' : _plain(v.num! / 60, 1);
      case FieldType.dateTime:
        if (v.num == null) return '';
        final d = DateTime.fromMillisecondsSinceEpoch(v.num!.round());
        return c.withTime ? '${_iso(d)} ${_hm(d)}' : _iso(d);
      case FieldType.text || FieldType.longNote:
        return csvCell(v.text ?? '', text: true);
      case FieldType.singleSelect:
        return csvCell(_label(c.options, v.text), text: true);
      case FieldType.multiSelect:
        return csvCell([for (final id in v.list ?? const <String>[]) _label(c.options, id)].join('; '), text: true);
      case FieldType.checklist:
        return csvCell(
            [
              for (final l in v.list ?? const <String>[])
                () {
                  final p = l.split('|');
                  return p.length >= 2 ? '${p[1]}${p.length > 2 && p[2] == '1' ? ' (done)' : ''}' : l;
                }(),
            ].join('; '),
            text: true);
      case FieldType.photo || FieldType.calculated:
        return '';
    }
  }

  String _label(List<SelectOption> o, String? id) {
    for (final x in o) {
      if (x.id == id) return x.label;
    }
    return id ?? '';
  }
}
