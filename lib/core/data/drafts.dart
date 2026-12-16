import '../model/config.dart';
import '../model/enums.dart';

/// A field before it has a number. [key] only links things inside a preset
/// (the primary field, role); real numbers and aliases are given on creation.
class FieldDraft {
  const FieldDraft({
    this.key,
    required this.label,
    required this.type,
    this.unit,
    this.displayUnit,
    this.isRequired = false,
    this.config = const FieldConfig(),
    this.formula,
    this.role,
  });
  final String? key;
  final String label;
  final FieldType type;
  final String? unit;
  final String? displayUnit;
  final bool isRequired;
  final FieldConfig config;
  final String? formula;
  final FieldRole? role;

  FieldDraft copyWith({String? label, FieldType? type, String? unit, bool? isRequired, FieldConfig? config, String? formula}) =>
      FieldDraft(
        key: key,
        label: label ?? this.label,
        type: type ?? this.type,
        unit: unit ?? this.unit,
        displayUnit: displayUnit,
        isRequired: isRequired ?? this.isRequired,
        config: config ?? this.config,
        formula: formula ?? this.formula,
        role: role,
      );
}

/// What the create flow and presets hand to `TrackerRepository.create`.
class TrackerDraft {
  const TrackerDraft({
    required this.name,
    required this.kind,
    this.category = 'Life',
    this.icon = 'straighten',
    this.color = 'blue',
    this.isLocked = false,
    this.config = const TrackerConfig(),
    this.primaryKey,
    this.fields = const [],
    this.isSample = false,
  });
  final String name;
  final TrackerKind kind;
  final String category, icon, color;
  final bool isLocked;
  final TrackerConfig config;

  /// [FieldDraft.key] of the log's primary field. Resolved to a fieldNo on creation.
  final String? primaryKey;
  final List<FieldDraft> fields;
  final bool isSample;

  TrackerDraft copyWith({
    String? name,
    String? category,
    String? icon,
    String? color,
    bool? isLocked,
    TrackerConfig? config,
    List<FieldDraft>? fields,
    bool? isSample,
  }) =>
      TrackerDraft(
        name: name ?? this.name,
        kind: kind,
        category: category ?? this.category,
        icon: icon ?? this.icon,
        color: color ?? this.color,
        isLocked: isLocked ?? this.isLocked,
        config: config ?? this.config,
        primaryKey: primaryKey,
        fields: fields ?? this.fields,
        isSample: isSample ?? this.isSample,
      );
}
