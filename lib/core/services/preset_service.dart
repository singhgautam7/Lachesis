import 'dart:convert';

import 'package:flutter/services.dart';

import '../data/drafts.dart';
import '../model/config.dart';
import '../model/enums.dart';

/// The 12 files in `assets/presets/`. Listed here so no asset manifest is read.
const kPresetIds = [
  'body_measurements',
  'haircut',
  'relationship',
  'cigarettes',
  'water',
  'sleep',
  'mood',
  'supplements',
  'car',
  'documents',
  'books',
  'countdown',
];

class Preset {
  const Preset({required this.id, required this.tagline, required this.draft});
  final String id, tagline;
  final TrackerDraft draft;
}

String _slug(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_').replaceAll(RegExp(r'^_|_$'), '');

/// Options may be `{id, label}` or a bare label.
Map<String, dynamic> _fieldConfig(Map<String, dynamic>? c) {
  final j = {...?c};
  if (j['options'] is List) {
    j['options'] = [
      for (final o in j['options'] as List)
        o is String ? {'id': _slug(o), 'label': o} : o,
    ];
  }
  return j;
}

FieldDraft parseFieldDraft(Map<String, dynamic> j) => FieldDraft(
      key: j['key'] as String?,
      label: j['label'] as String,
      type: FieldType.values.asNameMap()[j['type']] ?? (throw FormatException('Unknown field type ${j['type']}')),
      unit: j['unit'] as String?,
      displayUnit: j['displayUnit'] as String?,
      isRequired: j['required'] as bool? ?? false,
      config: FieldConfig.fromJson(_fieldConfig(j['config'] as Map<String, dynamic>?)),
      formula: j['formula'] as String?,
      role: FieldRole.values.asNameMap()[j['role']],
    );

/// One parser for presets and sample data (presets.md). `primary` in the
/// config is a field key here, and becomes a fieldNo on creation.
TrackerDraft parseTrackerDraft(Map<String, dynamic> j, {bool isSample = false}) {
  final cfg = {...(j['config'] as Map<String, dynamic>? ?? const {})};
  final primaryKey = cfg.remove('primary') as String?;
  return TrackerDraft(
    name: j['name'] as String,
    kind: TrackerKind.values.asNameMap()[j['kind']] ?? (throw FormatException('Unknown kind ${j['kind']}')),
    category: j['category'] as String? ?? 'Life',
    icon: j['icon'] as String? ?? 'straighten',
    color: j['color'] as String? ?? 'blue',
    isLocked: j['locked'] as bool? ?? false,
    config: TrackerConfig.fromJson(cfg),
    primaryKey: primaryKey,
    fields: [for (final f in j['fields'] as List? ?? const []) parseFieldDraft(f as Map<String, dynamic>)],
    isSample: isSample,
  );
}

Preset parsePreset(String json) {
  final j = jsonDecode(json) as Map<String, dynamic>;
  return Preset(id: j['id'] as String, tagline: j['tagline'] as String? ?? '', draft: parseTrackerDraft(j));
}

class PresetService {
  PresetService([AssetBundle? bundle]) : _bundle = bundle ?? rootBundle;
  final AssetBundle _bundle;

  Future<Preset> load(String id) async => parsePreset(await _bundle.loadString('assets/presets/$id.json'));

  Future<List<Preset>> loadAll() async => [for (final id in kPresetIds) await load(id)];
}
