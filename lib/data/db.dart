import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import '../domain/set_type.dart';

part 'db.g.dart';

/// Stores a `List<String>` as JSON text.
class StringListConverter extends TypeConverter<List<String>, String> {
  const StringListConverter();

  @override
  List<String> fromSql(String fromDb) =>
      (jsonDecode(fromDb) as List).cast<String>();

  @override
  String toSql(List<String> value) => jsonEncode(value);
}

/// Stores a calendar date as `yyyy-MM-dd` text, read back as local midnight.
/// Plan dates are calendar days, not instants, so a timezone change must not
/// move them.
class DateOnlyConverter extends TypeConverter<DateTime, String> {
  const DateOnlyConverter();

  @override
  DateTime fromSql(String fromDb) {
    final p = fromDb.split('-').map(int.parse).toList();
    return DateTime(p[0], p[1], p[2]);
  }

  @override
  String toSql(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}

class Exercises extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get category => text()();
  TextColumn get equipment => text().nullable()();
  TextColumn get level => text().nullable()();
  TextColumn get primaryMuscles => text().map(const StringListConverter())();
  TextColumn get secondaryMuscles => text().map(const StringListConverter())();
  TextColumn get instructions => text().map(const StringListConverter())();

  /// Each entry is prefixed with `asset:` or `file:`.
  TextColumn get images => text().map(const StringListConverter())();
  TextColumn get setType => textEnum<SetType>()();
  BoolColumn get isCustom => boolean()();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();

  /// The owner's own note ("rings at strap hole 12"), shown during workouts.
  /// Added in schema 5.
  TextColumn get note => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class Routines extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  IntColumn get timesPerWeek => integer().withDefault(const Constant(1))();
  IntColumn get sortOrder => integer()();
}

class RoutineExercises extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get routineId =>
      integer().references(Routines, #id, onDelete: KeyAction.cascade)();
  TextColumn get exerciseId => text().references(Exercises, #id)();
  IntColumn get position => integer()();
  IntColumn get targetSets => integer()();
  IntColumn get targetReps => integer().nullable()();
  RealColumn get targetWeightKg => real().nullable()();
  IntColumn get targetSeconds => integer().nullable()();
  IntColumn get restSeconds => integer()();

  /// Per-line override of the exercise's set type (reps or seconds); null
  /// means use the exercise's own type. Added in schema 3.
  TextColumn get setType => textEnum<SetType>().nullable()();
}

/// A routine line that links another routine, expanded when a workout
/// starts. Shares its `position` ordering with [RoutineExercises]. Added in
/// schema 4.
class RoutineBlocks extends Table {
  IntColumn get id => integer().autoIncrement()();
  @ReferenceName('blocks')
  IntColumn get routineId =>
      integer().references(Routines, #id, onDelete: KeyAction.cascade)();
  IntColumn get position => integer()();
  @ReferenceName('usedAsBlock')
  IntColumn get blockRoutineId =>
      integer().references(Routines, #id, onDelete: KeyAction.cascade)();

  @override
  List<Set<Column>> get uniqueKeys => [
    {routineId, blockRoutineId},
  ];
}

class Workouts extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get routineId => integer().nullable().references(
    Routines,
    #id,
    onDelete: KeyAction.setNull,
  )();

  /// Snapshot of the routine name at the time of the workout.
  TextColumn get routineName => text().nullable()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get finishedAt => dateTime().nullable()();
  TextColumn get note => text().nullable()();
}

@TableIndex(name: 'workout_sets_workout', columns: {#workoutId})
@TableIndex(name: 'workout_sets_exercise', columns: {#exerciseId})
class WorkoutSets extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get workoutId =>
      integer().references(Workouts, #id, onDelete: KeyAction.cascade)();
  TextColumn get exerciseId => text().references(Exercises, #id)();
  IntColumn get exerciseOrder => integer()();
  IntColumn get setIndex => integer()();
  TextColumn get setType => textEnum<SetType>()();
  RealColumn get weightKg => real().nullable()();
  IntColumn get reps => integer().nullable()();
  IntColumn get seconds => integer().nullable()();
  BoolColumn get isWarmup => boolean().withDefault(const Constant(false))();
  DateTimeColumn get completedAt => dateTime()();

  /// Rate of perceived exertion (6-10, halves allowed). Added in schema 2.
  RealColumn get rpe => real().nullable()();
}

class MeasurementTypes extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();

  /// 'kg' or 'cm'.
  TextColumn get unit => text()();
  BoolColumn get isBodyWeight => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer()();
  BoolColumn get active => boolean().withDefault(const Constant(true))();
}

class Measurements extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get typeId => integer().references(
    MeasurementTypes,
    #id,
    onDelete: KeyAction.cascade,
  )();
  RealColumn get value => real()();
  DateTimeColumn get takenAt => dateTime()();
}

class ProgressPhotos extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get takenAt => dateTime()();

  /// 'front', 'side' or 'back'.
  TextColumn get pose => text()();
  TextColumn get relativePath => text()();
  TextColumn get note => text().nullable()();
}

class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// A weekly pattern, effective from a local-midnight date.
class PlanVersions extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get effectiveFrom => text().map(const DateOnlyConverter())();
}

class PlanVersionDays extends Table {
  IntColumn get versionId =>
      integer().references(PlanVersions, #id, onDelete: KeyAction.cascade)();

  /// DateTime.monday (1) .. DateTime.sunday (7).
  IntColumn get weekday => integer()();
  BoolColumn get planned => boolean()();
  IntColumn get routineId => integer().nullable().references(
    Routines,
    #id,
    onDelete: KeyAction.setNull,
  )();

  @override
  Set<Column> get primaryKey => {versionId, weekday};
}

/// Per-date change to the weekly pattern (local-midnight key).
@DataClassName('DayOverrideRow')
class DayOverrides extends Table {
  TextColumn get date => text().map(const DateOnlyConverter())();

  /// 'skip' or 'planned'.
  TextColumn get kind => text()();
  IntColumn get routineId => integer().nullable().references(
    Routines,
    #id,
    onDelete: KeyAction.setNull,
  )();
  BoolColumn get freeSkip => boolean().withDefault(const Constant(false))();
  BoolColumn get moved => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {date};
}

@DriftDatabase(
  tables: [
    Exercises,
    Routines,
    RoutineExercises,
    RoutineBlocks,
    Workouts,
    WorkoutSets,
    MeasurementTypes,
    Measurements,
    ProgressPhotos,
    Settings,
    PlanVersions,
    PlanVersionDays,
    DayOverrides,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  AppDatabase.forTesting() : super(NativeDatabase.memory());

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      // Stepwise: each block upgrades one version, so a v6 step is
      // appended below as `if (from < 6) {...}`.
      if (from < 2) {
        await m.addColumn(workoutSets, workoutSets.rpe);
      }
      if (from < 3) {
        await m.addColumn(routineExercises, routineExercises.setType);
      }
      if (from < 4) {
        await m.createTable(routineBlocks);
      }
      if (from < 5) {
        await m.addColumn(exercises, exercises.note);
      }
    },
    onCreate: (m) async {
      await m.createAll();
      const defaults = [
        ('Body weight', 'kg', true),
        ('Waist', 'cm', false),
        ('Chest', 'cm', false),
        ('Hips', 'cm', false),
        ('Arms', 'cm', false),
        ('Thighs', 'cm', false),
      ];
      for (var i = 0; i < defaults.length; i++) {
        final (name, unit, isBodyWeight) = defaults[i];
        await into(measurementTypes).insert(
          MeasurementTypesCompanion.insert(
            name: name,
            unit: unit,
            isBodyWeight: Value(isBodyWeight),
            sortOrder: i,
          ),
        );
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
