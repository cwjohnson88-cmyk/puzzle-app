import 'package:drift/drift.dart';

@DataClassName('GameRow')
class Games extends Table {
  TextColumn get id => text()();
  DateTimeColumn get firstPlayedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('ProgressRow')
class Progress extends Table {
  TextColumn get gameId => text()();
  TextColumn get tier => text()();
  IntColumn get levelIndex => integer()();

  /// locked | unlocked | completed | skipped
  TextColumn get status => text()();
  IntColumn get stars => integer().withDefault(const Constant(0))();
  IntColumn get bestMs => integer().nullable()();

  /// The generator version this row's best time belongs to. §3.3 forbids
  /// comparing times across versions, so the version travels with the time.
  IntColumn get generatorVersion => integer()();

  @override
  Set<Column> get primaryKey => {gameId, tier, levelIndex};
}

@DataClassName('RunRow')
class Runs extends Table {
  TextColumn get id => text()();
  TextColumn get gameId => text()();
  TextColumn get tier => text()();
  IntColumn get levelIndex => integer()();
  IntColumn get elapsedMs => integer()();
  IntColumn get mistakes => integer()();
  IntColumn get hintsUsed => integer()();
  BoolColumn get skipped => boolean()();
  DateTimeColumn get completedAt => dateTime()();
  IntColumn get generatorVersion => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// In-progress sessions for all seven games, ladder and free-play alike, so
/// resume, autosave and crash recovery are one code path (§6).
@DataClassName('SessionRow')
class Sessions extends Table {
  TextColumn get id => text()();
  TextColumn get gameId => text()();
  TextColumn get tier => text().nullable()();
  IntColumn get levelIndex => integer().nullable()();
  IntColumn get seed => integer().nullable()();
  IntColumn get generatorVersion => integer()();
  IntColumn get elapsedMs => integer()();
  IntColumn get mistakes => integer()();
  IntColumn get hintsUsed => integer()();
  TextColumn get boardStateJson => text()();
  TextColumn get label => text().nullable()();
  TextColumn get thumbnailPath => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();

  /// §6 asks for a unique index on game_id for modules that do not support
  /// concurrent sessions. A plain unique index on game_id cannot express
  /// "except jigsaw", and the exempt set is not known at schema-creation time,
  /// so the shell writes gameId here for exclusive modules and the session id
  /// for concurrent ones. The uniqueness is then enforced by SQLite either way.
  TextColumn get concurrencyKey => text()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
        {concurrencyKey},
      ];
}

/// Jigsaw's image-specific fields, keyed to the session. The shell never reads
/// this table; it only cascades deletes.
@DataClassName('JigsawMetaRow')
class JigsawMeta extends Table {
  TextColumn get sessionId => text()();
  TextColumn get imagePath => text()();
  IntColumn get pieceCount => integer()();
  IntColumn get rows => integer()();
  IntColumn get cols => integer()();
  IntColumn get piecesPlaced => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {sessionId};
}

@DataClassName('SettingRow')
class SettingsRows extends Table {
  @override
  String get tableName => 'settings';

  TextColumn get key => text()();
  TextColumn get valueJson => text()();

  @override
  Set<Column> get primaryKey => {key};
}
