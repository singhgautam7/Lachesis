import 'package:isar_community/isar.dart';

import 'config.dart';
import 'enums.dart';

part 'field.g.dart';

@collection
class Field {
  Id id = Isar.autoIncrement;

  @Index(composite: [CompositeIndex('fieldNo')], unique: true)
  late int trackerId;

  /// The stable id. Entry values are keyed by it. Never reused.
  late int fieldNo;

  late String label;
  int order = 0;

  @Enumerated(EnumType.name)
  late FieldType type;

  /// Base unit: a unit id from core/units, or free text. Values are stored in it.
  String? unit;

  /// Only when the user overrides what this field shows.
  String? displayUnit;

  bool isRequired = false;

  /// `a`..`zz`. Null for types that cannot be used in a formula.
  String? alias;

  String configJson = '';

  /// Calculated fields only. Source text with aliases.
  String? formula;

  @Enumerated(EnumType.name)
  FieldRole? role;

  DateTime? archivedAt;

  FieldConfig? _config;

  @ignore
  FieldConfig get config => _config ??= FieldConfig.decode(configJson);
  set config(FieldConfig c) {
    _config = c;
    configJson = c.encode();
  }
}
