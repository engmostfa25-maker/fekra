import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'connection/connection.dart';

part 'app_database.g.dart';

// 1. Events Table (Calendar, Classes, Study Sessions, Career Skills)
@DataClassName('FekraEventData')
class EventsTable extends Table {
  @override
  String get tableName => 'events';

  TextColumn get id => text()();
  TextColumn get userId => text().nullable()();
  TextColumn get title => text()();
  TextColumn get category => text()(); // 'appointment', 'class_lesson', 'study_session', 'career_skill', 'general'
  TextColumn get subjectName => text().nullable()();
  TextColumn get instructorOrPlace => text().nullable()();
  DateTimeColumn get startTime => dateTime()();
  DateTimeColumn get endTime => dateTime()();
  BoolColumn get isRecurring => boolean().withDefault(const Constant(false))();
  TextColumn get recurrenceRule => text().nullable()();
  IntColumn get reminderMinutesBefore => integer().withDefault(const Constant(30))();
  TextColumn get reminderType => text().withDefault(const Constant('voice_call'))(); // 'notification', 'voice_call'
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

// 2. Transactions Table (Income & Expenses)
@DataClassName('FekraTransactionData')
class TransactionsTable extends Table {
  @override
  String get tableName => 'transactions';

  TextColumn get id => text()();
  TextColumn get userId => text().nullable()();
  TextColumn get type => text()(); // 'income', 'expense'
  RealColumn get amount => real()();
  TextColumn get currency => text().withDefault(const Constant('EGP'))();
  TextColumn get category => text()();
  TextColumn get note => text().nullable()();
  DateTimeColumn get transactionDate => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

// 3. People Table (Financial Ledger)
@DataClassName('PersonData')
class PeopleTable extends Table {
  @override
  String get tableName => 'people';

  TextColumn get id => text()();
  TextColumn get userId => text().nullable()();
  TextColumn get fullName => text()();
  TextColumn get phone => text().nullable()();
  RealColumn get netBalance => real().withDefault(const Constant(0.0))();

  @override
  Set<Column> get primaryKey => {id};
}

// 4. Debt Records Table (Audit of lent / borrowed / repayment)
@DataClassName('DebtRecordData')
class DebtRecordsTable extends Table {
  @override
  String get tableName => 'debt_records';

  TextColumn get id => text()();
  TextColumn get userId => text().nullable()();
  TextColumn get personId => text().references(PeopleTable, #id)();
  TextColumn get direction => text()(); // 'lent_to_them', 'borrowed_from_them', 'repayment_received', 'repayment_paid'
  RealColumn get amount => real()();
  DateTimeColumn get dueDate => dateTime().nullable()();
  TextColumn get note => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

// 5. Voice & Text AI Logs Table (Audit & Debugging)
@DataClassName('VoiceLogData')
class VoiceLogsTable extends Table {
  @override
  String get tableName => 'voice_logs';

  TextColumn get id => text()();
  TextColumn get userId => text().nullable()();
  TextColumn get rawInput => text()();
  TextColumn get parsedJson => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('success'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

// 6. Skill Roadmaps Table (Career & Self-Learning Roadmaps)
@DataClassName('SkillRoadmapData')
class SkillRoadmapsTable extends Table {
  @override
  String get tableName => 'skill_roadmaps';

  TextColumn get id => text()();
  TextColumn get userId => text().nullable()();
  TextColumn get skillTitle => text()();
  TextColumn get currentLevel => text().withDefault(const Constant('beginner'))(); // 'beginner', 'intermediate', 'advanced'
  IntColumn get dailyMinutes => integer().withDefault(const Constant(60))();
  IntColumn get targetWeeks => integer().withDefault(const Constant(4))();
  TextColumn get preferredAnchor => text().withDefault(const Constant('evening'))(); // 'after_isha', 'morning', 'evening'
  RealColumn get progressPercent => real().withDefault(const Constant(0.0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

// 7. Skill Steps Table (Weekly Actions, Resources & Projects)
@DataClassName('SkillStepData')
class SkillStepsTable extends Table {
  @override
  String get tableName => 'skill_steps';

  TextColumn get id => text()();
  TextColumn get roadmapId => text().references(SkillRoadmapsTable, #id)();
  IntColumn get weekNumber => integer()();
  IntColumn get stepOrder => integer()();
  TextColumn get title => text()();
  TextColumn get description => text()();
  TextColumn get resourcePlatform => text().withDefault(const Constant('YouTube'))(); // 'YouTube', 'Maharah-Tech', 'Coursera', 'Docs'
  TextColumn get resourceSearchQuery => text()();
  TextColumn get customUrl => text().nullable()();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  TextColumn get scheduledEventId => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [
  EventsTable,
  TransactionsTable,
  PeopleTable,
  DebtRecordsTable,
  VoiceLogsTable,
  SkillRoadmapsTable,
  SkillStepsTable,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(openAppDatabaseConnection());

  AppDatabase.forTesting(QueryExecutor e) : super(e);

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.addColumn(eventsTable, eventsTable.reminderType);
          }
          if (from < 3) {
            await m.createTable(skillRoadmapsTable);
            await m.createTable(skillStepsTable);
          }
        },
      );

  // ---------------------------------------------------------------------------
  // Reactive Streams & Queries
  // ---------------------------------------------------------------------------

  Stream<List<SkillRoadmapData>> watchAllRoadmaps() {
    return (select(skillRoadmapsTable)..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).watch();
  }

  Stream<List<SkillStepData>> watchStepsForRoadmap(String roadmapId) {
    return (select(skillStepsTable)
          ..where((t) => t.roadmapId.equals(roadmapId))
          ..orderBy([(t) => OrderingTerm.asc(t.weekNumber), (t) => OrderingTerm.asc(t.stepOrder)]))
        .watch();
  }

  Future<List<SkillStepData>> getStepsForRoadmap(String roadmapId) {
    return (select(skillStepsTable)
          ..where((t) => t.roadmapId.equals(roadmapId))
          ..orderBy([(t) => OrderingTerm.asc(t.weekNumber), (t) => OrderingTerm.asc(t.stepOrder)]))
        .get();
  }

  Stream<List<FekraEventData>> watchAllEvents() {
    return (select(eventsTable)..orderBy([(t) => OrderingTerm.asc(t.startTime)])).watch();
  }

  Stream<List<FekraEventData>> watchStudentEvents() {
    return (select(eventsTable)
          ..where((t) => t.category.isIn(['class_lesson', 'study_session']))
          ..orderBy([(t) => OrderingTerm.asc(t.startTime)]))
        .watch();
  }

  Stream<List<FekraTransactionData>> watchRecentTransactions() {
    return (select(transactionsTable)..orderBy([(t) => OrderingTerm.desc(t.transactionDate)])).watch();
  }

  Stream<List<PersonData>> watchAllPeople() {
    return (select(peopleTable)..orderBy([(t) => OrderingTerm.asc(t.fullName)])).watch();
  }

  Stream<List<DebtRecordData>> watchDebtsForPerson(String personId) {
    return (select(debtRecordsTable)
          ..where((t) => t.personId.equals(personId))
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }

  /// Removes every local row (used by account deletion).
  Future<void> wipeAllData() async {
    await transaction(() async {
      for (final table in allTables) {
        await delete(table).go();
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Fuzzy Person Search Helper
  // ---------------------------------------------------------------------------
  Future<PersonData?> findPersonByNameFuzzy(String rawName) async {
    final normalized = rawName.trim().toLowerCase();
    final all = await select(peopleTable).get();
    for (final p in all) {
      final candidate = p.fullName.trim().toLowerCase();
      if (candidate == normalized || candidate.contains(normalized) || normalized.contains(candidate)) {
        return p;
      }
    }
    return null;
  }
}

// Global Provider for Drift AppDatabase
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(() => db.close());
  return db;
});
