import 'package:isar_community/isar.dart';

import 'enums.dart';

part 'reminder.g.dart';

/// Created only by the user. Nothing else may insert one.
@collection
class Reminder {
  Id id = Isar.autoIncrement;

  @Index()
  late int trackerId;

  /// Set for an expiry item's own reminder.
  int? entryId;

  int minuteOfDay = 9 * 60;

  @Enumerated(EnumType.name)
  ReminderRepeat repeat = ReminderRepeat.daily;

  /// Bit 0 is Monday. weekly only.
  int weekdayMask = 0;

  /// everyNDays.
  int interval = 1;

  /// monthly. 31 means the last day in shorter months.
  int dayOfMonth = 1;

  /// `yyyymmdd`. once: the day. everyNDays: the first day. daysBefore: the target day.
  int? date;
  int daysBefore = 30;

  String message = '';
  bool isEnabled = true;
  DateTime createdAt = DateTime.now();
}
