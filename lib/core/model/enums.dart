/// Stored by name. Never rename a value without a migration.
enum TrackerKind {
  log('Log'),
  momentLog('Moment log'),
  milestone('Milestone'),
  counter('Counter'),
  abstinence('Abstinence'),
  countdown('Countdown'),
  collection('Collection'),
  expiry('Expiry');

  const TrackerKind(this.label);
  final String label;
}

enum FieldType {
  number('Number'),
  text('Text'),
  longNote('Long note'),
  photo('Photo'),
  yesNo('Yes / no'),
  rating('Rating'),
  singleSelect('Single select'),
  multiSelect('Multi select'),
  duration('Duration'),
  dateTime('Date and time'),
  counter('Counter'),
  slider('Slider'),
  checklist('Checklist'),
  calculated('Calculated');

  const FieldType(this.label);
  final String label;

  /// Gets an alias letter and can be used in a formula.
  bool get isOperand => switch (this) {
        number || slider || rating || counter || duration || dateTime || yesNo || calculated => true,
        _ => false,
      };
}

/// What a field means to collection and expiry screens.
enum FieldRole { title, subtitle, cover, status, rating, sum, expiry, start }

enum ReminderRepeat {
  daily('Daily'),
  weekdays('Weekdays'),
  weekly('Weekly'),
  everyNDays('Every N days'),
  monthly('Monthly'),
  once('Once'),
  daysBefore('Days before');

  const ReminderRepeat(this.label);
  final String label;
}

enum TargetIs { limit, goal }

enum Anniversary {
  yearly('Yearly'),
  every100('Every 100 days'),
  every1000('Every 1,000 days'),
  monthly('Monthly');

  const Anniversary(this.label);
  final String label;
}
