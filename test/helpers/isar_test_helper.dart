import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:lachesis/core/database/isar_service.dart';

bool _ready = false;

/// Opens a temporary database. Close it with [closeTestIsar] in tearDown.
Future<Isar> openTestIsar() async {
  if (!_ready) {
    await Isar.initializeIsarCore(download: true);
    _ready = true;
  }
  final dir = Directory.systemTemp.createTempSync('lachesis_test_').path;
  return Isar.open(kIsarSchemas,
      directory: dir, name: 'test_${DateTime.now().microsecondsSinceEpoch}', inspector: false);
}

Future<void> closeTestIsar(Isar isar) async {
  final dir = isar.directory;
  await isar.close();
  if (dir != null && Directory(dir).existsSync()) Directory(dir).deleteSync(recursive: true);
}

/// Widget tests: waits for writes started in the fake-async zone (from Kuber).
Future<void> drainIsarWrites(WidgetTester t, Isar isar) async {
  var done = false;
  await t.runAsync(() async {
    isar.writeTxn(() async {}).then((_) => done = true);
  });
  for (var i = 0; i < 500 && !done; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pump();
  }
  expect(done, isTrue, reason: 'an Isar write started in the test never finished');
}
