import 'package:isar_community/isar.dart';

part 'photo.g.dart';

/// Files live in `<documents>/photos/<trackerId>/`.
@collection
class Photo {
  Id id = Isar.autoIncrement;

  @Index()
  late int entryId;

  @Index(composite: [CompositeIndex('fieldNo')])
  late int trackerId;
  late int fieldNo;

  late String fileName;
  late String thumbName;
  int width = 0;
  int height = 0;
  int bytes = 0;
  int originalBytes = 0;
  bool isCompressed = true;
  DateTime createdAt = DateTime.now();

  @Index()
  bool isSample = false;
}
