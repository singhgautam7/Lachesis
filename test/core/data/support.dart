import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar_community/isar.dart';
import 'package:lachesis/core/data/drafts.dart';
import 'package:lachesis/core/data/entry_repository.dart';
import 'package:lachesis/core/data/photo_repository.dart';
import 'package:lachesis/core/data/providers.dart';
import 'package:lachesis/core/data/queries.dart';
import 'package:lachesis/core/data/tracker_repository.dart';
import 'package:lachesis/core/database/isar_service.dart';
import 'package:lachesis/core/model/config.dart';
import 'package:lachesis/core/model/enums.dart';
import 'package:lachesis/core/model/tracker.dart';
import 'package:lachesis/core/services/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/isar_test_helper.dart';

/// A real Isar, a temp documents folder and a container, per test.
class Env {
  Env._(this.isar, this.docs, this.container);
  final Isar isar;
  final Directory docs;
  final ProviderContainer container;

  static Future<Env> open() async {
    WidgetsFlutterBinding.ensureInitialized();
    Heavy.enabled = false;
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final isar = await openTestIsar();
    final docs = Directory.systemTemp.createTempSync('lachesis_docs_');
    PhotoPaths.documentsOverride = docs;
    final c = ProviderContainer(overrides: [
      isarProvider.overrideWithValue(isar),
      sharedPreferencesProvider.overrideWithValue(prefs),
    ]);
    return Env._(isar, docs, c);
  }

  Future<void> close() async {
    container.dispose();
    PhotoPaths.documentsOverride = null;
    await closeTestIsar(isar);
    if (docs.existsSync()) docs.deleteSync(recursive: true);
  }

  T read<T>(ProviderListenable<T> p) => container.read(p);
  TrackerRepository get trackers => container.read(trackerRepositoryProvider);
  EntryRepository get entries => container.read(entryRepositoryProvider);
}

const weightDraftFields = [
  FieldDraft(key: 'w', label: 'Weight', type: FieldType.number, unit: 'kg', isRequired: true, config: FieldConfig(decimals: 1, min: 1, max: 500, softWarnPct: 20)),
  FieldDraft(key: 'h', label: 'Height', type: FieldType.number, unit: 'cm'),
  FieldDraft(key: 'n', label: 'Mood', type: FieldType.singleSelect, config: FieldConfig(options: [SelectOption(id: 'ok', label: 'Okay')])),
  FieldDraft(key: 'bmi', label: 'BMI', type: FieldType.calculated, unit: 'kg/m²', formula: 'round(a / (b/100)^2, 1)', config: FieldConfig(decimals: 1)),
];

TrackerDraft logDraft({String name = 'Body', bool oneEntryPerDay = false, bool locked = false}) => TrackerDraft(
      name: name,
      kind: TrackerKind.log,
      primaryKey: 'w',
      isLocked: locked,
      config: TrackerConfig(oneEntryPerDay: oneEntryPerDay),
      fields: weightDraftFields,
    );

Tracker unusedTracker() => Tracker();
