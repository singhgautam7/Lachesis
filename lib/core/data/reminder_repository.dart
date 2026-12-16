import 'package:isar_community/isar.dart';

import '../model/reminder.dart';
import 'revisions.dart';

/// The only code path that inserts a reminder, and it is called only from the
/// reminder sheet or the switch on an expiry item (CLAUDE.md rule 19). Delete
/// and restore of a tracker move existing rows and create none.
class ReminderRepository {
  ReminderRepository(this.isar, this.revisions, this.onWrite);
  final Isar isar;
  final Revisions revisions;
  final void Function() onWrite;

  Future<List<Reminder>> forTracker(int trackerId) =>
      isar.reminders.filter().trackerIdEqualTo(trackerId).sortByMinuteOfDay().findAll();

  Future<List<Reminder>> forEntry(int entryId) => isar.reminders.filter().entryIdEqualTo(entryId).findAll();

  Stream<void> watchTracker(int trackerId) =>
      isar.reminders.filter().trackerIdEqualTo(trackerId).watchLazy(fireImmediately: true);

  Future<int> count() => isar.reminders.count();

  /// New row, or an update when [r] has an id.
  Future<Reminder> save(Reminder r) async {
    await isar.writeTxn(() => isar.reminders.put(r));
    onWrite();
    return r;
  }

  Future<void> setEnabled(int id, bool enabled) async {
    await isar.writeTxn(() async {
      final r = await isar.reminders.get(id);
      if (r == null) return;
      r.isEnabled = enabled;
      await isar.reminders.put(r);
    });
    onWrite();
  }

  Future<void> delete(int id) async {
    await isar.writeTxn(() => isar.reminders.delete(id));
    onWrite();
  }
}
