import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/calculated.dart';
import '../../core/data/drafts.dart';
import '../../core/data/tracker_repository.dart';
import '../../core/formula/formula.dart';
import '../../core/model/config.dart';
import '../../core/model/enums.dart';
import '../../core/model/field.dart';
import '../../core/model/tracker.dart';
import '../../core/services/preset_service.dart';
import '../../core/utils/day.dart';

/// One field row of the form being built. [fieldNo] is set for a field that already exists.
class DraftField {
  const DraftField({required this.uid, required this.d, this.fieldNo, this.alias, this.archived = false, this.fresh = false});
  final int uid;
  final FieldDraft d;
  final int? fieldNo;
  final String? alias;
  final bool archived;
  final bool fresh;

  DraftField copy({FieldDraft? d, bool? archived, bool? fresh}) =>
      DraftField(uid: uid, d: d ?? this.d, fieldNo: fieldNo, alias: alias, archived: archived ?? this.archived, fresh: fresh ?? this.fresh);
}

class BuilderState {
  const BuilderState({
    this.loaded = false,
    this.trackerId,
    this.step = 0,
    this.name = '',
    this.category = 'Life',
    this.icon = 'straighten',
    this.color = 'blue',
    this.locked = false,
    this.kind,
    this.config = const TrackerConfig(),
    this.fields = const [],
    this.nextUid = 0,
    this.nextAlias = 0,
    this.dateAlias,
    this.primaryKey,
    this.dirty = false,
  });
  final bool loaded;
  final int? trackerId;
  final int step;
  final String name, category, icon, color;
  final bool locked;
  final TrackerKind? kind;
  final TrackerConfig config;
  final List<DraftField> fields;
  final int nextUid, nextAlias;
  final String? dateAlias, primaryKey;
  final bool dirty;

  bool get editing => trackerId != null;

  BuilderState copy({
    int? step,
    String? name,
    String? category,
    String? icon,
    String? color,
    bool? locked,
    TrackerKind? kind,
    TrackerConfig? config,
    List<DraftField>? fields,
    int? nextUid,
    String? primaryKey,
    bool? dirty,
  }) =>
      BuilderState(
        loaded: loaded,
        trackerId: trackerId,
        step: step ?? this.step,
        name: name ?? this.name,
        category: category ?? this.category,
        icon: icon ?? this.icon,
        color: color ?? this.color,
        locked: locked ?? this.locked,
        kind: kind ?? this.kind,
        config: config ?? this.config,
        fields: fields ?? this.fields,
        nextUid: nextUid ?? this.nextUid,
        nextAlias: nextAlias,
        dateAlias: dateAlias,
        primaryKey: primaryKey ?? this.primaryKey,
        dirty: dirty ?? this.dirty,
      );

  /// Alias of every operand field: kept for existing fields, given in list order to new ones.
  /// ponytail: in a new tracker, reordering changes letters; formulas are re-checked on create.
  Map<int, String> get aliases {
    final out = <int, String>{};
    var n = nextAlias;
    for (final f in fields) {
      if (!f.d.type.isOperand) continue;
      if (f.alias != null) {
        out[f.uid] = f.alias!;
      } else if (!f.archived) {
        out[f.uid] = aliasFor(n++);
      }
    }
    return out;
  }

  /// Alias a field added now would get.
  String get nextNewAlias => aliasFor(nextAlias + fields.where((f) => f.d.type.isOperand && f.alias == null && !f.archived).length);

  /// Operands for the formula checker, built from the rows.
  List<FormulaOperand> operands() {
    final al = aliases;
    final rows = [
      for (final f in fields)
        if (al[f.uid] != null)
          Field()
            ..trackerId = trackerId ?? 0
            ..fieldNo = f.fieldNo ?? f.uid
            ..label = f.d.label
            ..type = f.d.type
            ..alias = al[f.uid]
            ..formula = f.d.formula
            ..archivedAt = f.archived ? DateTime(2000) : null
            ..config = f.d.config,
    ];
    return operandsOf(rows, dateAlias: dateAlias);
  }

  /// First formula that does not check, as a message.
  String? formulaProblem() {
    final ops = operands();
    final al = aliases;
    for (final f in fields) {
      if (f.archived || f.d.type != FieldType.calculated) continue;
      final r = analyzeFormula(f.d.formula ?? '', ops, selfAlias: al[f.uid], selfLabel: f.d.label);
      if (!r.isValid) return '${f.d.label} has a formula problem';
    }
    return null;
  }
}

/// What a new field of this kind starts with.
List<FieldDraft> kindFields(TrackerKind k) => switch (k) {
      TrackerKind.countdown => const [
          FieldDraft(label: 'Checklist', type: FieldType.checklist),
          FieldDraft(label: 'Photos', type: FieldType.photo, config: FieldConfig(maxPhotos: 10)),
        ],
      TrackerKind.collection => const [
          FieldDraft(label: 'Title', type: FieldType.text, isRequired: true, role: FieldRole.title),
          FieldDraft(label: 'Rating', type: FieldType.rating, role: FieldRole.rating),
        ],
      TrackerKind.expiry => const [
          FieldDraft(label: 'Name', type: FieldType.text, isRequired: true, role: FieldRole.title),
          FieldDraft(label: 'Expires on', type: FieldType.dateTime, isRequired: true, role: FieldRole.expiry, config: FieldConfig(allowFuture: true)),
        ],
      _ => const [],
    };

final builderProvider = NotifierProvider.autoDispose.family<BuilderNotifier, BuilderState, int>(BuilderNotifier.new);

/// The one holder of the draft. Rows read one [DraftField] each, so a change to one row
/// rebuilds that row only.
class BuilderNotifier extends AutoDisposeFamilyNotifier<BuilderState, int> {
  Map<int, Field> _orig = {};
  bool _viaPreset = false;

  @override
  BuilderState build(int arg) => BuilderState(loaded: arg < 0);

  void init(Tracker t, List<Field> fields) {
    _orig = {for (final f in fields) f.fieldNo: f};
    state = BuilderState(
      loaded: true,
      trackerId: t.id,
      step: 2,
      name: t.name,
      category: t.category,
      icon: t.icon,
      color: t.color,
      locked: t.isLocked,
      kind: t.kind,
      config: t.config,
      nextAlias: t.nextAlias,
      dateAlias: t.dateAlias,
      nextUid: fields.length,
      fields: [
        for (var i = 0; i < fields.length; i++)
          DraftField(
            uid: i,
            fieldNo: fields[i].fieldNo,
            alias: fields[i].alias,
            archived: fields[i].archivedAt != null,
            d: FieldDraft(
              key: 'u$i',
              label: fields[i].label,
              type: fields[i].type,
              unit: fields[i].unit,
              displayUnit: fields[i].displayUnit,
              isRequired: fields[i].isRequired,
              config: fields[i].config,
              formula: fields[i].formula,
              role: fields[i].role,
            ),
          ),
      ],
    );
  }

  void usePreset(Preset p) {
    final d = p.draft;
    _viaPreset = true;
    var i = 0;
    state = BuilderState(
      loaded: true,
      step: 2,
      name: d.name,
      category: d.category,
      icon: d.icon,
      color: d.color,
      locked: d.isLocked,
      kind: d.kind,
      config: d.config,
      primaryKey: d.primaryKey,
      dirty: true,
      fields: [
        for (final f in d.fields) DraftField(uid: i++, d: f),
      ],
      nextUid: d.fields.length,
    );
  }

  /// From scratch. What a preset filled in does not come along.
  void goKind() {
    if (_viaPreset) state = const BuilderState(loaded: true);
    _viaPreset = false;
    state = state.copy(step: 1);
  }

  /// One step back. The form returns to where it came from.
  void back() => state = state.copy(step: state.step == 2 && !_viaPreset ? 1 : 0);

  void pickKind(TrackerKind k) {
    // Back and forward again with the same kind keeps the form as it was.
    if (k == state.kind) {
      state = state.copy(step: 2);
      return;
    }
    var cfg = const TrackerConfig();
    final today = dayOf(DateTime.now());
    if (k == TrackerKind.milestone || k == TrackerKind.abstinence) cfg = cfg.patch({'startDay': today});
    var i = 0;
    state = state.copy(
      step: 2,
      kind: k,
      config: cfg,
      dirty: true,
      fields: [for (final f in kindFields(k)) DraftField(uid: i++, d: f)],
      nextUid: i,
    );
  }

  void setBasics({String? name, String? category, String? icon, String? color, bool? locked}) =>
      state = state.copy(name: name, category: category, icon: icon, color: color, locked: locked, dirty: true);

  void setConfig(TrackerConfig c) => state = state.copy(config: c, dirty: true);

  void addField(FieldDraft d) {
    final uid = state.nextUid;
    state = state.copy(
      fields: [...state.fields, DraftField(uid: uid, d: _keyed(d, uid), fresh: true)],
      nextUid: uid + 1,
      dirty: true,
    );
  }

  FieldDraft _keyed(FieldDraft d, int uid) => FieldDraft(
        key: 'u$uid',
        label: d.label,
        type: d.type,
        unit: d.unit,
        displayUnit: d.displayUnit,
        isRequired: d.isRequired,
        config: d.config,
        formula: d.formula,
        role: d.role,
      );

  void replaceField(int uid, FieldDraft d) => state = state.copy(
        fields: [for (final f in state.fields) f.uid == uid ? f.copy(d: _keyed(d, uid), fresh: false) : f],
        dirty: true,
      );

  /// Existing fields are archived, new ones just go.
  void removeField(int uid) => state = state.copy(
        fields: [
          for (final f in state.fields)
            if (f.uid != uid)
              f
            else if (f.fieldNo != null)
              f.copy(archived: true, fresh: false),
        ],
        dirty: true,
      );

  void restoreField(int uid) => state = state.copy(
        fields: [for (final f in state.fields) f.uid == uid ? f.copy(archived: false, fresh: true) : f],
        dirty: true,
      );

  /// [from] and [to] index the active (not archived) rows.
  void move(int from, int to) {
    final act = [for (final f in state.fields) if (!f.archived) f];
    final arch = [for (final f in state.fields) if (f.archived) f];
    act.insert(to, act.removeAt(from));
    state = state.copy(fields: [...act, ...arch], dirty: true);
  }

  String? validate() {
    if (state.name.trim().isEmpty) return 'Give it a name';
    if (state.kind == TrackerKind.countdown && state.config.targetDay == null) return 'Pick a target date';
    return state.formulaProblem();
  }

  Future<Tracker> create(TrackerRepository repo) {
    final s = state;
    final live = [for (final f in s.fields) if (!f.archived) f];
    String? primary = s.primaryKey;
    if (s.kind == TrackerKind.log && (primary == null || !live.any((f) => f.d.key == primary))) {
      primary = live.where((f) => f.d.type == FieldType.number).firstOrNull?.d.key;
    }
    return repo.create(TrackerDraft(
      name: s.name.trim(),
      kind: s.kind!,
      category: s.category,
      icon: s.icon,
      color: s.color,
      isLocked: s.locked,
      config: s.config,
      primaryKey: primary,
      fields: [for (final f in live) f.d],
    ));
  }

  /// Applies the edits. A blocked change throws [FormEvolutionError] before anything else is written.
  Future<void> saveEdit(TrackerRepository repo) async {
    final s = state;
    final id = s.trackerId!;
    for (final f in s.fields) {
      final o = f.fieldNo == null ? null : _orig[f.fieldNo!];
      if (o == null || f.archived) continue;
      final d = f.d;
      if (o.label == d.label && o.type == d.type && o.unit == d.unit && o.displayUnit == d.displayUnit &&
          o.isRequired == d.isRequired && o.formula == d.formula && o.role == d.role && o.configJson == d.config.encode()) {
        continue;
      }
      await repo.updateField(Field()
        ..id = o.id
        ..trackerId = id
        ..fieldNo = o.fieldNo
        ..label = d.label.trim()
        ..order = o.order
        ..type = d.type
        ..unit = d.unit
        ..displayUnit = d.displayUnit
        ..isRequired = d.isRequired
        ..alias = o.alias
        ..config = d.config
        ..formula = d.formula
        ..role = d.role
        ..archivedAt = o.archivedAt);
    }
    final order = <int>[];
    for (final f in s.fields) {
      if (f.fieldNo != null) {
        final wasArchived = _orig[f.fieldNo!]?.archivedAt != null;
        if (f.archived && !wasArchived) await repo.archiveField(id, f.fieldNo!);
        if (!f.archived && wasArchived) await repo.restoreField(id, f.fieldNo!);
      } else if (!f.archived) {
        order.add((await repo.addField(id, f.d)).fieldNo);
        continue;
      }
      if (f.fieldNo != null && !f.archived) order.add(f.fieldNo!);
    }
    await repo.reorderFields(id, order);
    await repo.rename(id, s.name);
    await repo.setLooks(id, icon: s.icon, color: s.color, category: s.category);
    await repo.setLocked(id, s.locked);
    await repo.saveConfig(id, s.config);
  }
}
