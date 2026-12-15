import 'dart:convert';

import 'enums.dart';

/// One typed class per owner with nullable keys, not a class per kind: most
/// kinds use one or two keys, and presets, backup and the DB share this codec.
/// Keys that are null or at their default are left out of the JSON.
class TrackerConfig {
  const TrackerConfig({
    this.oneEntryPerDay = false,
    this.primary,
    this.predict = true,
    this.startDay,
    this.targetDay,
    this.keepAsMilestone = true,
    this.anniversaries = const {Anniversary.yearly, Anniversary.every100, Anniversary.every1000},
    this.target,
    this.targetIs = TargetIs.limit,
    this.step = 1,
    this.unit,
    this.sort,
    this.soonDays = 120,
  });

  /// log
  final bool oneEntryPerDay;

  /// log: fieldNo on the card and hero.
  final int? primary;

  /// momentLog
  final bool predict;

  /// milestone, abstinence: yyyymmdd.
  final int? startDay;

  /// countdown: yyyymmdd.
  final int? targetDay;
  final bool keepAsMilestone;
  final Set<Anniversary> anniversaries;

  /// counter
  final int? target;
  final TargetIs targetIs;
  final int step;
  final String? unit;

  /// collection: newest | title | rating | status
  final String? sort;

  /// expiry
  final int soonDays;

  factory TrackerConfig.fromJson(Map<String, dynamic> j) => TrackerConfig(
        oneEntryPerDay: j['oneEntryPerDay'] as bool? ?? false,
        primary: (j['primary'] as num?)?.toInt(),
        predict: j['predict'] as bool? ?? true,
        startDay: (j['startDay'] as num?)?.toInt(),
        targetDay: (j['targetDay'] as num?)?.toInt(),
        keepAsMilestone: j['keepAsMilestone'] as bool? ?? true,
        anniversaries: j['anniversaries'] == null
            ? const {Anniversary.yearly, Anniversary.every100, Anniversary.every1000}
            : {
                for (final n in j['anniversaries'] as List)
                  ...Anniversary.values.where((a) => a.name == n),
              },
        target: (j['target'] as num?)?.toInt(),
        targetIs: TargetIs.values.asNameMap()[j['targetIs']] ?? TargetIs.limit,
        step: (j['step'] as num?)?.toInt() ?? 1,
        unit: j['unit'] as String?,
        sort: j['sort'] as String?,
        soonDays: (j['soonDays'] as num?)?.toInt() ?? 120,
      );

  factory TrackerConfig.decode(String s) =>
      TrackerConfig.fromJson(s.isEmpty ? const {} : jsonDecode(s) as Map<String, dynamic>);

  Map<String, dynamic> toJson() => {
        if (oneEntryPerDay) 'oneEntryPerDay': true,
        'primary': ?primary,
        if (!predict) 'predict': false,
        'startDay': ?startDay,
        'targetDay': ?targetDay,
        if (!keepAsMilestone) 'keepAsMilestone': false,
        'anniversaries': [for (final a in anniversaries) a.name],
        'target': ?target,
        'targetIs': targetIs.name,
        if (step != 1) 'step': step,
        'unit': ?unit,
        'sort': ?sort,
        if (soonDays != 120) 'soonDays': soonDays,
      };

  String encode() => jsonEncode(toJson());

  /// Copy with changed keys. Pass an explicit null to clear one:
  /// `config.patch({'target': null})`. Keys are the JSON keys.
  TrackerConfig patch(Map<String, dynamic> changes) =>
      TrackerConfig.fromJson({...toJson(), ...changes});
}

class SelectOption {
  const SelectOption({required this.id, required this.label, this.archived = false});
  final String id;
  final String label;
  final bool archived;

  factory SelectOption.fromJson(Map<String, dynamic> j) => SelectOption(
      id: j['id'] as String, label: j['label'] as String, archived: j['archived'] as bool? ?? false);
  Map<String, dynamic> toJson() => {'id': id, 'label': label, if (archived) 'archived': true};
}

/// Validation and display options of a field. Number limits are in the
/// field's base unit.
class FieldConfig {
  const FieldConfig({
    this.decimals,
    this.min,
    this.max,
    this.step,
    this.softWarnPct,
    this.fillFromLast = false,
    this.maxLength,
    this.masked = false,
    this.maxPhotos = 1,
    this.inCompare = true,
    this.stars = 5,
    this.options = const [],
    this.chartAsScale = false,
    this.allowFuture = false,
    this.withTime = false,
    this.signed = false,
    this.chart = true,
    this.onCard = false,
  });

  final int? decimals;
  final double? min;
  final double? max;
  final double? step;

  /// null: no soft warning.
  final double? softWarnPct;
  final bool fillFromLast;
  final int? maxLength;
  final bool masked;
  final int maxPhotos;
  final bool inCompare;
  final int stars;
  final List<SelectOption> options;
  final bool chartAsScale;
  final bool allowFuture;
  final bool withTime;
  final bool signed;
  final bool chart;
  final bool onCard;

  factory FieldConfig.fromJson(Map<String, dynamic> j) => FieldConfig(
        decimals: (j['decimals'] as num?)?.toInt(),
        min: (j['min'] as num?)?.toDouble(),
        max: (j['max'] as num?)?.toDouble(),
        step: (j['step'] as num?)?.toDouble(),
        softWarnPct: (j['softWarnPct'] as num?)?.toDouble(),
        fillFromLast: j['fillFromLast'] as bool? ?? false,
        maxLength: (j['maxLength'] as num?)?.toInt(),
        masked: j['masked'] as bool? ?? false,
        maxPhotos: (j['maxPhotos'] as num?)?.toInt() ?? 1,
        inCompare: j['inCompare'] as bool? ?? true,
        stars: (j['stars'] as num?)?.toInt() ?? 5,
        options: [
          for (final o in j['options'] as List? ?? const [])
            SelectOption.fromJson(o as Map<String, dynamic>),
        ],
        chartAsScale: j['chartAsScale'] as bool? ?? false,
        allowFuture: j['allowFuture'] as bool? ?? false,
        withTime: j['withTime'] as bool? ?? false,
        signed: j['signed'] as bool? ?? false,
        chart: j['chart'] as bool? ?? true,
        onCard: j['onCard'] as bool? ?? false,
      );

  factory FieldConfig.decode(String s) =>
      FieldConfig.fromJson(s.isEmpty ? const {} : jsonDecode(s) as Map<String, dynamic>);

  Map<String, dynamic> toJson() => {
        'decimals': ?decimals,
        'min': ?min,
        'max': ?max,
        'step': ?step,
        'softWarnPct': ?softWarnPct,
        if (fillFromLast) 'fillFromLast': true,
        'maxLength': ?maxLength,
        if (masked) 'masked': true,
        if (maxPhotos != 1) 'maxPhotos': maxPhotos,
        if (!inCompare) 'inCompare': false,
        if (stars != 5) 'stars': stars,
        if (options.isNotEmpty) 'options': [for (final o in options) o.toJson()],
        if (chartAsScale) 'chartAsScale': true,
        if (allowFuture) 'allowFuture': true,
        if (withTime) 'withTime': true,
        if (signed) 'signed': true,
        if (!chart) 'chart': false,
        if (onCard) 'onCard': true,
      };

  String encode() => jsonEncode(toJson());

  /// See [TrackerConfig.patch].
  FieldConfig patch(Map<String, dynamic> changes) =>
      FieldConfig.fromJson({...toJson(), ...changes});
}
