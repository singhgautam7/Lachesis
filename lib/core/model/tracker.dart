import 'package:isar_community/isar.dart';

import 'config.dart';
import 'enums.dart';

part 'tracker.g.dart';

@collection
class Tracker {
  Id id = Isar.autoIncrement;

  late String name;

  @Enumerated(EnumType.name)
  late TrackerKind kind;

  String category = 'Life';

  /// Key in `kTrackerIcons` (core/utils/icon_mapper.dart).
  String icon = 'straighten';

  /// Key in the tile pairs: red orange green blue purple teal pink amber.
  String color = 'blue';

  bool isLocked = false;
  bool isPinned = false;
  int sortOrder = 0;
  int pinOrder = 0;

  String configJson = '';

  /// Only go up, so a field number or alias is never reused.
  int nextFieldNo = 1;
  int nextAlias = 0;

  /// Alias of the built-in entry date operand. Set when first needed.
  String? dateAlias;

  int schemaVersion = 1;
  DateTime createdAt = DateTime.now();

  @Index()
  DateTime? archivedAt;

  DateTime? anniversarySeenAt;

  @Index()
  bool isSample = false;

  TrackerConfig? _config;

  @ignore
  TrackerConfig get config => _config ??= TrackerConfig.decode(configJson);
  set config(TrackerConfig c) {
    _config = c;
    configJson = c.encode();
  }
}
