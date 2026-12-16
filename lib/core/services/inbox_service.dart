import '../data/entry_repository.dart';

/// Reads taps made on widgets and notifications (the native inbox) and writes
/// them as entries. Safe to run any number of times: a tap whose tracker and
/// timestamp already exist is skipped, and the ids are confirmed only after the
/// write has committed.
class InboxService {
  InboxService({required this.readInbox, required this.ackInbox, required this.entries});

  final Future<List<Map<String, Object?>>> Function() readInbox;
  final Future<void> Function(List<String> ids) ackInbox;
  final EntryRepository entries;

  /// Returns how many entries were written.
  Future<int> drain() async {
    final raw = await readInbox();
    if (raw.isEmpty) return 0;
    final taps = <InboxTap>[];
    final ids = <String>[];
    for (final m in raw) {
      try {
        final id = m['id'] as String;
        ids.add(id);
        taps.add(InboxTap(
          id: id,
          trackerId: (m['trackerId'] as num).toInt(),
          amount: (m['amount'] as num).toInt(),
          timeMs: (m['timeMs'] as num).toInt(),
          day: (m['day'] as num).toInt(),
        ));
      } catch (_) {
        // A row we cannot read is left unconfirmed, so a newer app can try again.
      }
    }
    final added = await entries.addInboxTaps(taps);
    if (ids.isNotEmpty) await ackInbox(ids);
    return added;
  }
}
