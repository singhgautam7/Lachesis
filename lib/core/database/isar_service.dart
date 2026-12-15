import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar_community/isar.dart';
import 'package:path_provider/path_provider.dart';

import '../model/entry.dart';
import '../model/field.dart';
import '../model/photo.dart';
import '../model/reminder.dart';
import '../model/tracker.dart';

final isarProvider = Provider<Isar>((ref) {
  throw UnimplementedError('Overridden in main()');
});

/// Every collection. Helper isolates and tests open the same list.
const kIsarSchemas = [TrackerSchema, FieldSchema, EntrySchema, PhotoSchema, ReminderSchema];

abstract final class IsarService {
  static Future<Isar> open() async {
    final open = Isar.getInstance();
    if (open != null) return open;
    final dir = await getApplicationDocumentsDirectory();
    return Isar.open(kIsarSchemas, directory: dir.path);
  }
}
