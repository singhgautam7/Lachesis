import 'package:flutter_test/flutter_test.dart';
import 'package:lachesis/core/model/config.dart';
import 'package:lachesis/core/model/entry.dart';
import 'package:lachesis/core/model/enums.dart';
import 'package:lachesis/core/model/field.dart';
import 'package:lachesis/features/detail/entry_filter.dart';

Field field(
  int no,
  FieldType t, {
  List<SelectOption> options = const [],
  bool archived = false,
}) {
  final f = Field()
    ..trackerId = 1
    ..fieldNo = no
    ..label = 'f$no'
    ..type = t;
  if (options.isNotEmpty) f.config = FieldConfig(options: options);
  if (archived) f.archivedAt = DateTime(2026);
  return f;
}

Entry entry(
  int id,
  int day, {
  String? note,
  List<EntryValue> values = const [],
}) => Entry()
  ..id = id
  ..trackerId = 1
  ..day = day
  ..timestamp = DateTime(2026)
  ..note = note
  ..values = values;

void main() {
  final fields = [
    field(1, FieldType.text),
    field(
      2,
      FieldType.singleSelect,
      options: const [
        SelectOption(id: 'a', label: 'Trip'),
        SelectOption(id: 'b', label: 'Dinner'),
      ],
    ),
    field(
      3,
      FieldType.multiSelect,
      options: const [
        SelectOption(id: 'x', label: 'Fun'),
        SelectOption(id: 'y', label: 'Sad'),
      ],
    ),
    field(4, FieldType.longNote),
    field(5, FieldType.text, archived: true),
  ];
  final e = entry(
    1,
    20260310,
    note: 'Rainy walk',
    values: [
      EntryValue(fieldNo: 1, text: 'Paris'),
      EntryValue(fieldNo: 2, text: 'a'),
      EntryValue(fieldNo: 3, list: ['x', 'y']),
      EntryValue(fieldNo: 5, text: 'hidden'),
    ],
  );
  bool m(EntryFilter f, [Entry? en, Set<int> photos = const {}]) =>
      f.matches(en ?? e, fields, photos);

  test('empty matches all', () {
    expect(EntryFilter.empty.isEmpty, isTrue);
    expect(m(EntryFilter.empty), isTrue);
  });
  test('query on note, text and select label, case-insensitive', () {
    expect(m(const EntryFilter(query: 'RAINY')), isTrue);
    expect(m(const EntryFilter(query: 'paris')), isTrue);
    expect(m(const EntryFilter(query: 'trip')), isTrue);
    expect(m(const EntryFilter(query: 'nothing')), isFalse);
  });
  test(
    'archived field is ignored',
    () => expect(m(const EntryFilter(query: 'hidden')), isFalse),
  );
  test('date bounds are inclusive', () {
    expect(m(const EntryFilter(fromDay: 20260310, toDay: 20260310)), isTrue);
    expect(m(const EntryFilter(fromDay: 20260311)), isFalse);
    expect(m(const EntryFilter(toDay: 20260309)), isFalse);
  });
  test('photos and notes', () {
    expect(m(const EntryFilter(withPhotos: true)), isFalse);
    expect(m(const EntryFilter(withPhotos: true), null, {1}), isTrue);
    expect(m(const EntryFilter(withNote: true)), isTrue);
    expect(m(const EntryFilter(withNote: true), entry(2, 20260310)), isFalse);
    expect(
      m(
        const EntryFilter(withNote: true),
        entry(3, 20260310, values: [EntryValue(fieldNo: 4, text: 'long')]),
      ),
      isTrue,
    );
  });
  test('options: or in a field, and across fields', () {
    expect(
      m(
        const EntryFilter(
          options: {
            2: {'a', 'b'},
          },
        ),
      ),
      isTrue,
    );
    expect(
      m(
        const EntryFilter(
          options: {
            2: {'b'},
          },
        ),
      ),
      isFalse,
    );
    expect(
      m(
        const EntryFilter(
          options: {
            2: {'a'},
            3: {'y'},
          },
        ),
      ),
      isTrue,
    );
    expect(
      m(
        const EntryFilter(
          options: {
            2: {'a'},
            3: {'nope'},
          },
        ),
      ),
      isFalse,
    );
  });
  test(
    'count',
    () => expect(
      const EntryFilter(
        query: 'a',
        fromDay: 1,
        withNote: true,
        options: {
          2: {'a', 'b'},
        },
      ).count,
      5,
    ),
  );
}
