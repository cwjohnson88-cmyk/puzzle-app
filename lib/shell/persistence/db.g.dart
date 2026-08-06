// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'db.dart';

// ignore_for_file: type=lint
class $GamesTable extends Games with TableInfo<$GamesTable, GameRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $GamesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _firstPlayedAtMeta = const VerificationMeta(
    'firstPlayedAt',
  );
  @override
  late final GeneratedColumn<DateTime> firstPlayedAt =
      GeneratedColumn<DateTime>(
        'first_played_at',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      );
  @override
  List<GeneratedColumn> get $columns => [id, firstPlayedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'games';
  @override
  VerificationContext validateIntegrity(
    Insertable<GameRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('first_played_at')) {
      context.handle(
        _firstPlayedAtMeta,
        firstPlayedAt.isAcceptableOrUnknown(
          data['first_played_at']!,
          _firstPlayedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_firstPlayedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  GameRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return GameRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      firstPlayedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}first_played_at'],
      )!,
    );
  }

  @override
  $GamesTable createAlias(String alias) {
    return $GamesTable(attachedDatabase, alias);
  }
}

class GameRow extends DataClass implements Insertable<GameRow> {
  final String id;
  final DateTime firstPlayedAt;
  const GameRow({required this.id, required this.firstPlayedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['first_played_at'] = Variable<DateTime>(firstPlayedAt);
    return map;
  }

  GamesCompanion toCompanion(bool nullToAbsent) {
    return GamesCompanion(id: Value(id), firstPlayedAt: Value(firstPlayedAt));
  }

  factory GameRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return GameRow(
      id: serializer.fromJson<String>(json['id']),
      firstPlayedAt: serializer.fromJson<DateTime>(json['firstPlayedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'firstPlayedAt': serializer.toJson<DateTime>(firstPlayedAt),
    };
  }

  GameRow copyWith({String? id, DateTime? firstPlayedAt}) => GameRow(
    id: id ?? this.id,
    firstPlayedAt: firstPlayedAt ?? this.firstPlayedAt,
  );
  GameRow copyWithCompanion(GamesCompanion data) {
    return GameRow(
      id: data.id.present ? data.id.value : this.id,
      firstPlayedAt: data.firstPlayedAt.present
          ? data.firstPlayedAt.value
          : this.firstPlayedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('GameRow(')
          ..write('id: $id, ')
          ..write('firstPlayedAt: $firstPlayedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, firstPlayedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GameRow &&
          other.id == this.id &&
          other.firstPlayedAt == this.firstPlayedAt);
}

class GamesCompanion extends UpdateCompanion<GameRow> {
  final Value<String> id;
  final Value<DateTime> firstPlayedAt;
  final Value<int> rowid;
  const GamesCompanion({
    this.id = const Value.absent(),
    this.firstPlayedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  GamesCompanion.insert({
    required String id,
    required DateTime firstPlayedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       firstPlayedAt = Value(firstPlayedAt);
  static Insertable<GameRow> custom({
    Expression<String>? id,
    Expression<DateTime>? firstPlayedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (firstPlayedAt != null) 'first_played_at': firstPlayedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  GamesCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? firstPlayedAt,
    Value<int>? rowid,
  }) {
    return GamesCompanion(
      id: id ?? this.id,
      firstPlayedAt: firstPlayedAt ?? this.firstPlayedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (firstPlayedAt.present) {
      map['first_played_at'] = Variable<DateTime>(firstPlayedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('GamesCompanion(')
          ..write('id: $id, ')
          ..write('firstPlayedAt: $firstPlayedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ProgressTable extends Progress
    with TableInfo<$ProgressTable, ProgressRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProgressTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _gameIdMeta = const VerificationMeta('gameId');
  @override
  late final GeneratedColumn<String> gameId = GeneratedColumn<String>(
    'game_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tierMeta = const VerificationMeta('tier');
  @override
  late final GeneratedColumn<String> tier = GeneratedColumn<String>(
    'tier',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _levelIndexMeta = const VerificationMeta(
    'levelIndex',
  );
  @override
  late final GeneratedColumn<int> levelIndex = GeneratedColumn<int>(
    'level_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _starsMeta = const VerificationMeta('stars');
  @override
  late final GeneratedColumn<int> stars = GeneratedColumn<int>(
    'stars',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _bestMsMeta = const VerificationMeta('bestMs');
  @override
  late final GeneratedColumn<int> bestMs = GeneratedColumn<int>(
    'best_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _generatorVersionMeta = const VerificationMeta(
    'generatorVersion',
  );
  @override
  late final GeneratedColumn<int> generatorVersion = GeneratedColumn<int>(
    'generator_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    gameId,
    tier,
    levelIndex,
    status,
    stars,
    bestMs,
    generatorVersion,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'progress';
  @override
  VerificationContext validateIntegrity(
    Insertable<ProgressRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('game_id')) {
      context.handle(
        _gameIdMeta,
        gameId.isAcceptableOrUnknown(data['game_id']!, _gameIdMeta),
      );
    } else if (isInserting) {
      context.missing(_gameIdMeta);
    }
    if (data.containsKey('tier')) {
      context.handle(
        _tierMeta,
        tier.isAcceptableOrUnknown(data['tier']!, _tierMeta),
      );
    } else if (isInserting) {
      context.missing(_tierMeta);
    }
    if (data.containsKey('level_index')) {
      context.handle(
        _levelIndexMeta,
        levelIndex.isAcceptableOrUnknown(data['level_index']!, _levelIndexMeta),
      );
    } else if (isInserting) {
      context.missing(_levelIndexMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('stars')) {
      context.handle(
        _starsMeta,
        stars.isAcceptableOrUnknown(data['stars']!, _starsMeta),
      );
    }
    if (data.containsKey('best_ms')) {
      context.handle(
        _bestMsMeta,
        bestMs.isAcceptableOrUnknown(data['best_ms']!, _bestMsMeta),
      );
    }
    if (data.containsKey('generator_version')) {
      context.handle(
        _generatorVersionMeta,
        generatorVersion.isAcceptableOrUnknown(
          data['generator_version']!,
          _generatorVersionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_generatorVersionMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {gameId, tier, levelIndex};
  @override
  ProgressRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ProgressRow(
      gameId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}game_id'],
      )!,
      tier: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tier'],
      )!,
      levelIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}level_index'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      stars: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}stars'],
      )!,
      bestMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}best_ms'],
      ),
      generatorVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}generator_version'],
      )!,
    );
  }

  @override
  $ProgressTable createAlias(String alias) {
    return $ProgressTable(attachedDatabase, alias);
  }
}

class ProgressRow extends DataClass implements Insertable<ProgressRow> {
  final String gameId;
  final String tier;
  final int levelIndex;

  /// locked | unlocked | completed | skipped
  final String status;
  final int stars;
  final int? bestMs;

  /// The generator version this row's best time belongs to. §3.3 forbids
  /// comparing times across versions, so the version travels with the time.
  final int generatorVersion;
  const ProgressRow({
    required this.gameId,
    required this.tier,
    required this.levelIndex,
    required this.status,
    required this.stars,
    this.bestMs,
    required this.generatorVersion,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['game_id'] = Variable<String>(gameId);
    map['tier'] = Variable<String>(tier);
    map['level_index'] = Variable<int>(levelIndex);
    map['status'] = Variable<String>(status);
    map['stars'] = Variable<int>(stars);
    if (!nullToAbsent || bestMs != null) {
      map['best_ms'] = Variable<int>(bestMs);
    }
    map['generator_version'] = Variable<int>(generatorVersion);
    return map;
  }

  ProgressCompanion toCompanion(bool nullToAbsent) {
    return ProgressCompanion(
      gameId: Value(gameId),
      tier: Value(tier),
      levelIndex: Value(levelIndex),
      status: Value(status),
      stars: Value(stars),
      bestMs: bestMs == null && nullToAbsent
          ? const Value.absent()
          : Value(bestMs),
      generatorVersion: Value(generatorVersion),
    );
  }

  factory ProgressRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ProgressRow(
      gameId: serializer.fromJson<String>(json['gameId']),
      tier: serializer.fromJson<String>(json['tier']),
      levelIndex: serializer.fromJson<int>(json['levelIndex']),
      status: serializer.fromJson<String>(json['status']),
      stars: serializer.fromJson<int>(json['stars']),
      bestMs: serializer.fromJson<int?>(json['bestMs']),
      generatorVersion: serializer.fromJson<int>(json['generatorVersion']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'gameId': serializer.toJson<String>(gameId),
      'tier': serializer.toJson<String>(tier),
      'levelIndex': serializer.toJson<int>(levelIndex),
      'status': serializer.toJson<String>(status),
      'stars': serializer.toJson<int>(stars),
      'bestMs': serializer.toJson<int?>(bestMs),
      'generatorVersion': serializer.toJson<int>(generatorVersion),
    };
  }

  ProgressRow copyWith({
    String? gameId,
    String? tier,
    int? levelIndex,
    String? status,
    int? stars,
    Value<int?> bestMs = const Value.absent(),
    int? generatorVersion,
  }) => ProgressRow(
    gameId: gameId ?? this.gameId,
    tier: tier ?? this.tier,
    levelIndex: levelIndex ?? this.levelIndex,
    status: status ?? this.status,
    stars: stars ?? this.stars,
    bestMs: bestMs.present ? bestMs.value : this.bestMs,
    generatorVersion: generatorVersion ?? this.generatorVersion,
  );
  ProgressRow copyWithCompanion(ProgressCompanion data) {
    return ProgressRow(
      gameId: data.gameId.present ? data.gameId.value : this.gameId,
      tier: data.tier.present ? data.tier.value : this.tier,
      levelIndex: data.levelIndex.present
          ? data.levelIndex.value
          : this.levelIndex,
      status: data.status.present ? data.status.value : this.status,
      stars: data.stars.present ? data.stars.value : this.stars,
      bestMs: data.bestMs.present ? data.bestMs.value : this.bestMs,
      generatorVersion: data.generatorVersion.present
          ? data.generatorVersion.value
          : this.generatorVersion,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ProgressRow(')
          ..write('gameId: $gameId, ')
          ..write('tier: $tier, ')
          ..write('levelIndex: $levelIndex, ')
          ..write('status: $status, ')
          ..write('stars: $stars, ')
          ..write('bestMs: $bestMs, ')
          ..write('generatorVersion: $generatorVersion')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    gameId,
    tier,
    levelIndex,
    status,
    stars,
    bestMs,
    generatorVersion,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ProgressRow &&
          other.gameId == this.gameId &&
          other.tier == this.tier &&
          other.levelIndex == this.levelIndex &&
          other.status == this.status &&
          other.stars == this.stars &&
          other.bestMs == this.bestMs &&
          other.generatorVersion == this.generatorVersion);
}

class ProgressCompanion extends UpdateCompanion<ProgressRow> {
  final Value<String> gameId;
  final Value<String> tier;
  final Value<int> levelIndex;
  final Value<String> status;
  final Value<int> stars;
  final Value<int?> bestMs;
  final Value<int> generatorVersion;
  final Value<int> rowid;
  const ProgressCompanion({
    this.gameId = const Value.absent(),
    this.tier = const Value.absent(),
    this.levelIndex = const Value.absent(),
    this.status = const Value.absent(),
    this.stars = const Value.absent(),
    this.bestMs = const Value.absent(),
    this.generatorVersion = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProgressCompanion.insert({
    required String gameId,
    required String tier,
    required int levelIndex,
    required String status,
    this.stars = const Value.absent(),
    this.bestMs = const Value.absent(),
    required int generatorVersion,
    this.rowid = const Value.absent(),
  }) : gameId = Value(gameId),
       tier = Value(tier),
       levelIndex = Value(levelIndex),
       status = Value(status),
       generatorVersion = Value(generatorVersion);
  static Insertable<ProgressRow> custom({
    Expression<String>? gameId,
    Expression<String>? tier,
    Expression<int>? levelIndex,
    Expression<String>? status,
    Expression<int>? stars,
    Expression<int>? bestMs,
    Expression<int>? generatorVersion,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (gameId != null) 'game_id': gameId,
      if (tier != null) 'tier': tier,
      if (levelIndex != null) 'level_index': levelIndex,
      if (status != null) 'status': status,
      if (stars != null) 'stars': stars,
      if (bestMs != null) 'best_ms': bestMs,
      if (generatorVersion != null) 'generator_version': generatorVersion,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProgressCompanion copyWith({
    Value<String>? gameId,
    Value<String>? tier,
    Value<int>? levelIndex,
    Value<String>? status,
    Value<int>? stars,
    Value<int?>? bestMs,
    Value<int>? generatorVersion,
    Value<int>? rowid,
  }) {
    return ProgressCompanion(
      gameId: gameId ?? this.gameId,
      tier: tier ?? this.tier,
      levelIndex: levelIndex ?? this.levelIndex,
      status: status ?? this.status,
      stars: stars ?? this.stars,
      bestMs: bestMs ?? this.bestMs,
      generatorVersion: generatorVersion ?? this.generatorVersion,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (gameId.present) {
      map['game_id'] = Variable<String>(gameId.value);
    }
    if (tier.present) {
      map['tier'] = Variable<String>(tier.value);
    }
    if (levelIndex.present) {
      map['level_index'] = Variable<int>(levelIndex.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (stars.present) {
      map['stars'] = Variable<int>(stars.value);
    }
    if (bestMs.present) {
      map['best_ms'] = Variable<int>(bestMs.value);
    }
    if (generatorVersion.present) {
      map['generator_version'] = Variable<int>(generatorVersion.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProgressCompanion(')
          ..write('gameId: $gameId, ')
          ..write('tier: $tier, ')
          ..write('levelIndex: $levelIndex, ')
          ..write('status: $status, ')
          ..write('stars: $stars, ')
          ..write('bestMs: $bestMs, ')
          ..write('generatorVersion: $generatorVersion, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RunsTable extends Runs with TableInfo<$RunsTable, RunRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RunsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _gameIdMeta = const VerificationMeta('gameId');
  @override
  late final GeneratedColumn<String> gameId = GeneratedColumn<String>(
    'game_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tierMeta = const VerificationMeta('tier');
  @override
  late final GeneratedColumn<String> tier = GeneratedColumn<String>(
    'tier',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _levelIndexMeta = const VerificationMeta(
    'levelIndex',
  );
  @override
  late final GeneratedColumn<int> levelIndex = GeneratedColumn<int>(
    'level_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _elapsedMsMeta = const VerificationMeta(
    'elapsedMs',
  );
  @override
  late final GeneratedColumn<int> elapsedMs = GeneratedColumn<int>(
    'elapsed_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _mistakesMeta = const VerificationMeta(
    'mistakes',
  );
  @override
  late final GeneratedColumn<int> mistakes = GeneratedColumn<int>(
    'mistakes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hintsUsedMeta = const VerificationMeta(
    'hintsUsed',
  );
  @override
  late final GeneratedColumn<int> hintsUsed = GeneratedColumn<int>(
    'hints_used',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _skippedMeta = const VerificationMeta(
    'skipped',
  );
  @override
  late final GeneratedColumn<bool> skipped = GeneratedColumn<bool>(
    'skipped',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("skipped" IN (0, 1))',
    ),
  );
  static const VerificationMeta _completedAtMeta = const VerificationMeta(
    'completedAt',
  );
  @override
  late final GeneratedColumn<DateTime> completedAt = GeneratedColumn<DateTime>(
    'completed_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _generatorVersionMeta = const VerificationMeta(
    'generatorVersion',
  );
  @override
  late final GeneratedColumn<int> generatorVersion = GeneratedColumn<int>(
    'generator_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    gameId,
    tier,
    levelIndex,
    elapsedMs,
    mistakes,
    hintsUsed,
    skipped,
    completedAt,
    generatorVersion,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'runs';
  @override
  VerificationContext validateIntegrity(
    Insertable<RunRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('game_id')) {
      context.handle(
        _gameIdMeta,
        gameId.isAcceptableOrUnknown(data['game_id']!, _gameIdMeta),
      );
    } else if (isInserting) {
      context.missing(_gameIdMeta);
    }
    if (data.containsKey('tier')) {
      context.handle(
        _tierMeta,
        tier.isAcceptableOrUnknown(data['tier']!, _tierMeta),
      );
    } else if (isInserting) {
      context.missing(_tierMeta);
    }
    if (data.containsKey('level_index')) {
      context.handle(
        _levelIndexMeta,
        levelIndex.isAcceptableOrUnknown(data['level_index']!, _levelIndexMeta),
      );
    } else if (isInserting) {
      context.missing(_levelIndexMeta);
    }
    if (data.containsKey('elapsed_ms')) {
      context.handle(
        _elapsedMsMeta,
        elapsedMs.isAcceptableOrUnknown(data['elapsed_ms']!, _elapsedMsMeta),
      );
    } else if (isInserting) {
      context.missing(_elapsedMsMeta);
    }
    if (data.containsKey('mistakes')) {
      context.handle(
        _mistakesMeta,
        mistakes.isAcceptableOrUnknown(data['mistakes']!, _mistakesMeta),
      );
    } else if (isInserting) {
      context.missing(_mistakesMeta);
    }
    if (data.containsKey('hints_used')) {
      context.handle(
        _hintsUsedMeta,
        hintsUsed.isAcceptableOrUnknown(data['hints_used']!, _hintsUsedMeta),
      );
    } else if (isInserting) {
      context.missing(_hintsUsedMeta);
    }
    if (data.containsKey('skipped')) {
      context.handle(
        _skippedMeta,
        skipped.isAcceptableOrUnknown(data['skipped']!, _skippedMeta),
      );
    } else if (isInserting) {
      context.missing(_skippedMeta);
    }
    if (data.containsKey('completed_at')) {
      context.handle(
        _completedAtMeta,
        completedAt.isAcceptableOrUnknown(
          data['completed_at']!,
          _completedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_completedAtMeta);
    }
    if (data.containsKey('generator_version')) {
      context.handle(
        _generatorVersionMeta,
        generatorVersion.isAcceptableOrUnknown(
          data['generator_version']!,
          _generatorVersionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_generatorVersionMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RunRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RunRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      gameId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}game_id'],
      )!,
      tier: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tier'],
      )!,
      levelIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}level_index'],
      )!,
      elapsedMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}elapsed_ms'],
      )!,
      mistakes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}mistakes'],
      )!,
      hintsUsed: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}hints_used'],
      )!,
      skipped: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}skipped'],
      )!,
      completedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}completed_at'],
      )!,
      generatorVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}generator_version'],
      )!,
    );
  }

  @override
  $RunsTable createAlias(String alias) {
    return $RunsTable(attachedDatabase, alias);
  }
}

class RunRow extends DataClass implements Insertable<RunRow> {
  final String id;
  final String gameId;
  final String tier;
  final int levelIndex;
  final int elapsedMs;
  final int mistakes;
  final int hintsUsed;
  final bool skipped;
  final DateTime completedAt;
  final int generatorVersion;
  const RunRow({
    required this.id,
    required this.gameId,
    required this.tier,
    required this.levelIndex,
    required this.elapsedMs,
    required this.mistakes,
    required this.hintsUsed,
    required this.skipped,
    required this.completedAt,
    required this.generatorVersion,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['game_id'] = Variable<String>(gameId);
    map['tier'] = Variable<String>(tier);
    map['level_index'] = Variable<int>(levelIndex);
    map['elapsed_ms'] = Variable<int>(elapsedMs);
    map['mistakes'] = Variable<int>(mistakes);
    map['hints_used'] = Variable<int>(hintsUsed);
    map['skipped'] = Variable<bool>(skipped);
    map['completed_at'] = Variable<DateTime>(completedAt);
    map['generator_version'] = Variable<int>(generatorVersion);
    return map;
  }

  RunsCompanion toCompanion(bool nullToAbsent) {
    return RunsCompanion(
      id: Value(id),
      gameId: Value(gameId),
      tier: Value(tier),
      levelIndex: Value(levelIndex),
      elapsedMs: Value(elapsedMs),
      mistakes: Value(mistakes),
      hintsUsed: Value(hintsUsed),
      skipped: Value(skipped),
      completedAt: Value(completedAt),
      generatorVersion: Value(generatorVersion),
    );
  }

  factory RunRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RunRow(
      id: serializer.fromJson<String>(json['id']),
      gameId: serializer.fromJson<String>(json['gameId']),
      tier: serializer.fromJson<String>(json['tier']),
      levelIndex: serializer.fromJson<int>(json['levelIndex']),
      elapsedMs: serializer.fromJson<int>(json['elapsedMs']),
      mistakes: serializer.fromJson<int>(json['mistakes']),
      hintsUsed: serializer.fromJson<int>(json['hintsUsed']),
      skipped: serializer.fromJson<bool>(json['skipped']),
      completedAt: serializer.fromJson<DateTime>(json['completedAt']),
      generatorVersion: serializer.fromJson<int>(json['generatorVersion']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'gameId': serializer.toJson<String>(gameId),
      'tier': serializer.toJson<String>(tier),
      'levelIndex': serializer.toJson<int>(levelIndex),
      'elapsedMs': serializer.toJson<int>(elapsedMs),
      'mistakes': serializer.toJson<int>(mistakes),
      'hintsUsed': serializer.toJson<int>(hintsUsed),
      'skipped': serializer.toJson<bool>(skipped),
      'completedAt': serializer.toJson<DateTime>(completedAt),
      'generatorVersion': serializer.toJson<int>(generatorVersion),
    };
  }

  RunRow copyWith({
    String? id,
    String? gameId,
    String? tier,
    int? levelIndex,
    int? elapsedMs,
    int? mistakes,
    int? hintsUsed,
    bool? skipped,
    DateTime? completedAt,
    int? generatorVersion,
  }) => RunRow(
    id: id ?? this.id,
    gameId: gameId ?? this.gameId,
    tier: tier ?? this.tier,
    levelIndex: levelIndex ?? this.levelIndex,
    elapsedMs: elapsedMs ?? this.elapsedMs,
    mistakes: mistakes ?? this.mistakes,
    hintsUsed: hintsUsed ?? this.hintsUsed,
    skipped: skipped ?? this.skipped,
    completedAt: completedAt ?? this.completedAt,
    generatorVersion: generatorVersion ?? this.generatorVersion,
  );
  RunRow copyWithCompanion(RunsCompanion data) {
    return RunRow(
      id: data.id.present ? data.id.value : this.id,
      gameId: data.gameId.present ? data.gameId.value : this.gameId,
      tier: data.tier.present ? data.tier.value : this.tier,
      levelIndex: data.levelIndex.present
          ? data.levelIndex.value
          : this.levelIndex,
      elapsedMs: data.elapsedMs.present ? data.elapsedMs.value : this.elapsedMs,
      mistakes: data.mistakes.present ? data.mistakes.value : this.mistakes,
      hintsUsed: data.hintsUsed.present ? data.hintsUsed.value : this.hintsUsed,
      skipped: data.skipped.present ? data.skipped.value : this.skipped,
      completedAt: data.completedAt.present
          ? data.completedAt.value
          : this.completedAt,
      generatorVersion: data.generatorVersion.present
          ? data.generatorVersion.value
          : this.generatorVersion,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RunRow(')
          ..write('id: $id, ')
          ..write('gameId: $gameId, ')
          ..write('tier: $tier, ')
          ..write('levelIndex: $levelIndex, ')
          ..write('elapsedMs: $elapsedMs, ')
          ..write('mistakes: $mistakes, ')
          ..write('hintsUsed: $hintsUsed, ')
          ..write('skipped: $skipped, ')
          ..write('completedAt: $completedAt, ')
          ..write('generatorVersion: $generatorVersion')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    gameId,
    tier,
    levelIndex,
    elapsedMs,
    mistakes,
    hintsUsed,
    skipped,
    completedAt,
    generatorVersion,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RunRow &&
          other.id == this.id &&
          other.gameId == this.gameId &&
          other.tier == this.tier &&
          other.levelIndex == this.levelIndex &&
          other.elapsedMs == this.elapsedMs &&
          other.mistakes == this.mistakes &&
          other.hintsUsed == this.hintsUsed &&
          other.skipped == this.skipped &&
          other.completedAt == this.completedAt &&
          other.generatorVersion == this.generatorVersion);
}

class RunsCompanion extends UpdateCompanion<RunRow> {
  final Value<String> id;
  final Value<String> gameId;
  final Value<String> tier;
  final Value<int> levelIndex;
  final Value<int> elapsedMs;
  final Value<int> mistakes;
  final Value<int> hintsUsed;
  final Value<bool> skipped;
  final Value<DateTime> completedAt;
  final Value<int> generatorVersion;
  final Value<int> rowid;
  const RunsCompanion({
    this.id = const Value.absent(),
    this.gameId = const Value.absent(),
    this.tier = const Value.absent(),
    this.levelIndex = const Value.absent(),
    this.elapsedMs = const Value.absent(),
    this.mistakes = const Value.absent(),
    this.hintsUsed = const Value.absent(),
    this.skipped = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.generatorVersion = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RunsCompanion.insert({
    required String id,
    required String gameId,
    required String tier,
    required int levelIndex,
    required int elapsedMs,
    required int mistakes,
    required int hintsUsed,
    required bool skipped,
    required DateTime completedAt,
    required int generatorVersion,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       gameId = Value(gameId),
       tier = Value(tier),
       levelIndex = Value(levelIndex),
       elapsedMs = Value(elapsedMs),
       mistakes = Value(mistakes),
       hintsUsed = Value(hintsUsed),
       skipped = Value(skipped),
       completedAt = Value(completedAt),
       generatorVersion = Value(generatorVersion);
  static Insertable<RunRow> custom({
    Expression<String>? id,
    Expression<String>? gameId,
    Expression<String>? tier,
    Expression<int>? levelIndex,
    Expression<int>? elapsedMs,
    Expression<int>? mistakes,
    Expression<int>? hintsUsed,
    Expression<bool>? skipped,
    Expression<DateTime>? completedAt,
    Expression<int>? generatorVersion,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (gameId != null) 'game_id': gameId,
      if (tier != null) 'tier': tier,
      if (levelIndex != null) 'level_index': levelIndex,
      if (elapsedMs != null) 'elapsed_ms': elapsedMs,
      if (mistakes != null) 'mistakes': mistakes,
      if (hintsUsed != null) 'hints_used': hintsUsed,
      if (skipped != null) 'skipped': skipped,
      if (completedAt != null) 'completed_at': completedAt,
      if (generatorVersion != null) 'generator_version': generatorVersion,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RunsCompanion copyWith({
    Value<String>? id,
    Value<String>? gameId,
    Value<String>? tier,
    Value<int>? levelIndex,
    Value<int>? elapsedMs,
    Value<int>? mistakes,
    Value<int>? hintsUsed,
    Value<bool>? skipped,
    Value<DateTime>? completedAt,
    Value<int>? generatorVersion,
    Value<int>? rowid,
  }) {
    return RunsCompanion(
      id: id ?? this.id,
      gameId: gameId ?? this.gameId,
      tier: tier ?? this.tier,
      levelIndex: levelIndex ?? this.levelIndex,
      elapsedMs: elapsedMs ?? this.elapsedMs,
      mistakes: mistakes ?? this.mistakes,
      hintsUsed: hintsUsed ?? this.hintsUsed,
      skipped: skipped ?? this.skipped,
      completedAt: completedAt ?? this.completedAt,
      generatorVersion: generatorVersion ?? this.generatorVersion,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (gameId.present) {
      map['game_id'] = Variable<String>(gameId.value);
    }
    if (tier.present) {
      map['tier'] = Variable<String>(tier.value);
    }
    if (levelIndex.present) {
      map['level_index'] = Variable<int>(levelIndex.value);
    }
    if (elapsedMs.present) {
      map['elapsed_ms'] = Variable<int>(elapsedMs.value);
    }
    if (mistakes.present) {
      map['mistakes'] = Variable<int>(mistakes.value);
    }
    if (hintsUsed.present) {
      map['hints_used'] = Variable<int>(hintsUsed.value);
    }
    if (skipped.present) {
      map['skipped'] = Variable<bool>(skipped.value);
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<DateTime>(completedAt.value);
    }
    if (generatorVersion.present) {
      map['generator_version'] = Variable<int>(generatorVersion.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RunsCompanion(')
          ..write('id: $id, ')
          ..write('gameId: $gameId, ')
          ..write('tier: $tier, ')
          ..write('levelIndex: $levelIndex, ')
          ..write('elapsedMs: $elapsedMs, ')
          ..write('mistakes: $mistakes, ')
          ..write('hintsUsed: $hintsUsed, ')
          ..write('skipped: $skipped, ')
          ..write('completedAt: $completedAt, ')
          ..write('generatorVersion: $generatorVersion, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SessionsTable extends Sessions
    with TableInfo<$SessionsTable, SessionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _gameIdMeta = const VerificationMeta('gameId');
  @override
  late final GeneratedColumn<String> gameId = GeneratedColumn<String>(
    'game_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tierMeta = const VerificationMeta('tier');
  @override
  late final GeneratedColumn<String> tier = GeneratedColumn<String>(
    'tier',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _levelIndexMeta = const VerificationMeta(
    'levelIndex',
  );
  @override
  late final GeneratedColumn<int> levelIndex = GeneratedColumn<int>(
    'level_index',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _seedMeta = const VerificationMeta('seed');
  @override
  late final GeneratedColumn<int> seed = GeneratedColumn<int>(
    'seed',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _generatorVersionMeta = const VerificationMeta(
    'generatorVersion',
  );
  @override
  late final GeneratedColumn<int> generatorVersion = GeneratedColumn<int>(
    'generator_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _elapsedMsMeta = const VerificationMeta(
    'elapsedMs',
  );
  @override
  late final GeneratedColumn<int> elapsedMs = GeneratedColumn<int>(
    'elapsed_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _mistakesMeta = const VerificationMeta(
    'mistakes',
  );
  @override
  late final GeneratedColumn<int> mistakes = GeneratedColumn<int>(
    'mistakes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hintsUsedMeta = const VerificationMeta(
    'hintsUsed',
  );
  @override
  late final GeneratedColumn<int> hintsUsed = GeneratedColumn<int>(
    'hints_used',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _boardStateJsonMeta = const VerificationMeta(
    'boardStateJson',
  );
  @override
  late final GeneratedColumn<String> boardStateJson = GeneratedColumn<String>(
    'board_state_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _labelMeta = const VerificationMeta('label');
  @override
  late final GeneratedColumn<String> label = GeneratedColumn<String>(
    'label',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _thumbnailPathMeta = const VerificationMeta(
    'thumbnailPath',
  );
  @override
  late final GeneratedColumn<String> thumbnailPath = GeneratedColumn<String>(
    'thumbnail_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _concurrencyKeyMeta = const VerificationMeta(
    'concurrencyKey',
  );
  @override
  late final GeneratedColumn<String> concurrencyKey = GeneratedColumn<String>(
    'concurrency_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    gameId,
    tier,
    levelIndex,
    seed,
    generatorVersion,
    elapsedMs,
    mistakes,
    hintsUsed,
    boardStateJson,
    label,
    thumbnailPath,
    updatedAt,
    concurrencyKey,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<SessionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('game_id')) {
      context.handle(
        _gameIdMeta,
        gameId.isAcceptableOrUnknown(data['game_id']!, _gameIdMeta),
      );
    } else if (isInserting) {
      context.missing(_gameIdMeta);
    }
    if (data.containsKey('tier')) {
      context.handle(
        _tierMeta,
        tier.isAcceptableOrUnknown(data['tier']!, _tierMeta),
      );
    }
    if (data.containsKey('level_index')) {
      context.handle(
        _levelIndexMeta,
        levelIndex.isAcceptableOrUnknown(data['level_index']!, _levelIndexMeta),
      );
    }
    if (data.containsKey('seed')) {
      context.handle(
        _seedMeta,
        seed.isAcceptableOrUnknown(data['seed']!, _seedMeta),
      );
    }
    if (data.containsKey('generator_version')) {
      context.handle(
        _generatorVersionMeta,
        generatorVersion.isAcceptableOrUnknown(
          data['generator_version']!,
          _generatorVersionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_generatorVersionMeta);
    }
    if (data.containsKey('elapsed_ms')) {
      context.handle(
        _elapsedMsMeta,
        elapsedMs.isAcceptableOrUnknown(data['elapsed_ms']!, _elapsedMsMeta),
      );
    } else if (isInserting) {
      context.missing(_elapsedMsMeta);
    }
    if (data.containsKey('mistakes')) {
      context.handle(
        _mistakesMeta,
        mistakes.isAcceptableOrUnknown(data['mistakes']!, _mistakesMeta),
      );
    } else if (isInserting) {
      context.missing(_mistakesMeta);
    }
    if (data.containsKey('hints_used')) {
      context.handle(
        _hintsUsedMeta,
        hintsUsed.isAcceptableOrUnknown(data['hints_used']!, _hintsUsedMeta),
      );
    } else if (isInserting) {
      context.missing(_hintsUsedMeta);
    }
    if (data.containsKey('board_state_json')) {
      context.handle(
        _boardStateJsonMeta,
        boardStateJson.isAcceptableOrUnknown(
          data['board_state_json']!,
          _boardStateJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_boardStateJsonMeta);
    }
    if (data.containsKey('label')) {
      context.handle(
        _labelMeta,
        label.isAcceptableOrUnknown(data['label']!, _labelMeta),
      );
    }
    if (data.containsKey('thumbnail_path')) {
      context.handle(
        _thumbnailPathMeta,
        thumbnailPath.isAcceptableOrUnknown(
          data['thumbnail_path']!,
          _thumbnailPathMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('concurrency_key')) {
      context.handle(
        _concurrencyKeyMeta,
        concurrencyKey.isAcceptableOrUnknown(
          data['concurrency_key']!,
          _concurrencyKeyMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_concurrencyKeyMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {concurrencyKey},
  ];
  @override
  SessionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SessionRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      gameId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}game_id'],
      )!,
      tier: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tier'],
      ),
      levelIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}level_index'],
      ),
      seed: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seed'],
      ),
      generatorVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}generator_version'],
      )!,
      elapsedMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}elapsed_ms'],
      )!,
      mistakes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}mistakes'],
      )!,
      hintsUsed: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}hints_used'],
      )!,
      boardStateJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}board_state_json'],
      )!,
      label: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}label'],
      ),
      thumbnailPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}thumbnail_path'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      concurrencyKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}concurrency_key'],
      )!,
    );
  }

  @override
  $SessionsTable createAlias(String alias) {
    return $SessionsTable(attachedDatabase, alias);
  }
}

class SessionRow extends DataClass implements Insertable<SessionRow> {
  final String id;
  final String gameId;
  final String? tier;
  final int? levelIndex;
  final int? seed;
  final int generatorVersion;
  final int elapsedMs;
  final int mistakes;
  final int hintsUsed;
  final String boardStateJson;
  final String? label;
  final String? thumbnailPath;
  final DateTime updatedAt;

  /// §6 asks for a unique index on game_id for modules that do not support
  /// concurrent sessions. A plain unique index on game_id cannot express
  /// "except jigsaw", and the exempt set is not known at schema-creation time,
  /// so the shell writes gameId here for exclusive modules and the session id
  /// for concurrent ones. The uniqueness is then enforced by SQLite either way.
  final String concurrencyKey;
  const SessionRow({
    required this.id,
    required this.gameId,
    this.tier,
    this.levelIndex,
    this.seed,
    required this.generatorVersion,
    required this.elapsedMs,
    required this.mistakes,
    required this.hintsUsed,
    required this.boardStateJson,
    this.label,
    this.thumbnailPath,
    required this.updatedAt,
    required this.concurrencyKey,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['game_id'] = Variable<String>(gameId);
    if (!nullToAbsent || tier != null) {
      map['tier'] = Variable<String>(tier);
    }
    if (!nullToAbsent || levelIndex != null) {
      map['level_index'] = Variable<int>(levelIndex);
    }
    if (!nullToAbsent || seed != null) {
      map['seed'] = Variable<int>(seed);
    }
    map['generator_version'] = Variable<int>(generatorVersion);
    map['elapsed_ms'] = Variable<int>(elapsedMs);
    map['mistakes'] = Variable<int>(mistakes);
    map['hints_used'] = Variable<int>(hintsUsed);
    map['board_state_json'] = Variable<String>(boardStateJson);
    if (!nullToAbsent || label != null) {
      map['label'] = Variable<String>(label);
    }
    if (!nullToAbsent || thumbnailPath != null) {
      map['thumbnail_path'] = Variable<String>(thumbnailPath);
    }
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['concurrency_key'] = Variable<String>(concurrencyKey);
    return map;
  }

  SessionsCompanion toCompanion(bool nullToAbsent) {
    return SessionsCompanion(
      id: Value(id),
      gameId: Value(gameId),
      tier: tier == null && nullToAbsent ? const Value.absent() : Value(tier),
      levelIndex: levelIndex == null && nullToAbsent
          ? const Value.absent()
          : Value(levelIndex),
      seed: seed == null && nullToAbsent ? const Value.absent() : Value(seed),
      generatorVersion: Value(generatorVersion),
      elapsedMs: Value(elapsedMs),
      mistakes: Value(mistakes),
      hintsUsed: Value(hintsUsed),
      boardStateJson: Value(boardStateJson),
      label: label == null && nullToAbsent
          ? const Value.absent()
          : Value(label),
      thumbnailPath: thumbnailPath == null && nullToAbsent
          ? const Value.absent()
          : Value(thumbnailPath),
      updatedAt: Value(updatedAt),
      concurrencyKey: Value(concurrencyKey),
    );
  }

  factory SessionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SessionRow(
      id: serializer.fromJson<String>(json['id']),
      gameId: serializer.fromJson<String>(json['gameId']),
      tier: serializer.fromJson<String?>(json['tier']),
      levelIndex: serializer.fromJson<int?>(json['levelIndex']),
      seed: serializer.fromJson<int?>(json['seed']),
      generatorVersion: serializer.fromJson<int>(json['generatorVersion']),
      elapsedMs: serializer.fromJson<int>(json['elapsedMs']),
      mistakes: serializer.fromJson<int>(json['mistakes']),
      hintsUsed: serializer.fromJson<int>(json['hintsUsed']),
      boardStateJson: serializer.fromJson<String>(json['boardStateJson']),
      label: serializer.fromJson<String?>(json['label']),
      thumbnailPath: serializer.fromJson<String?>(json['thumbnailPath']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      concurrencyKey: serializer.fromJson<String>(json['concurrencyKey']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'gameId': serializer.toJson<String>(gameId),
      'tier': serializer.toJson<String?>(tier),
      'levelIndex': serializer.toJson<int?>(levelIndex),
      'seed': serializer.toJson<int?>(seed),
      'generatorVersion': serializer.toJson<int>(generatorVersion),
      'elapsedMs': serializer.toJson<int>(elapsedMs),
      'mistakes': serializer.toJson<int>(mistakes),
      'hintsUsed': serializer.toJson<int>(hintsUsed),
      'boardStateJson': serializer.toJson<String>(boardStateJson),
      'label': serializer.toJson<String?>(label),
      'thumbnailPath': serializer.toJson<String?>(thumbnailPath),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'concurrencyKey': serializer.toJson<String>(concurrencyKey),
    };
  }

  SessionRow copyWith({
    String? id,
    String? gameId,
    Value<String?> tier = const Value.absent(),
    Value<int?> levelIndex = const Value.absent(),
    Value<int?> seed = const Value.absent(),
    int? generatorVersion,
    int? elapsedMs,
    int? mistakes,
    int? hintsUsed,
    String? boardStateJson,
    Value<String?> label = const Value.absent(),
    Value<String?> thumbnailPath = const Value.absent(),
    DateTime? updatedAt,
    String? concurrencyKey,
  }) => SessionRow(
    id: id ?? this.id,
    gameId: gameId ?? this.gameId,
    tier: tier.present ? tier.value : this.tier,
    levelIndex: levelIndex.present ? levelIndex.value : this.levelIndex,
    seed: seed.present ? seed.value : this.seed,
    generatorVersion: generatorVersion ?? this.generatorVersion,
    elapsedMs: elapsedMs ?? this.elapsedMs,
    mistakes: mistakes ?? this.mistakes,
    hintsUsed: hintsUsed ?? this.hintsUsed,
    boardStateJson: boardStateJson ?? this.boardStateJson,
    label: label.present ? label.value : this.label,
    thumbnailPath: thumbnailPath.present
        ? thumbnailPath.value
        : this.thumbnailPath,
    updatedAt: updatedAt ?? this.updatedAt,
    concurrencyKey: concurrencyKey ?? this.concurrencyKey,
  );
  SessionRow copyWithCompanion(SessionsCompanion data) {
    return SessionRow(
      id: data.id.present ? data.id.value : this.id,
      gameId: data.gameId.present ? data.gameId.value : this.gameId,
      tier: data.tier.present ? data.tier.value : this.tier,
      levelIndex: data.levelIndex.present
          ? data.levelIndex.value
          : this.levelIndex,
      seed: data.seed.present ? data.seed.value : this.seed,
      generatorVersion: data.generatorVersion.present
          ? data.generatorVersion.value
          : this.generatorVersion,
      elapsedMs: data.elapsedMs.present ? data.elapsedMs.value : this.elapsedMs,
      mistakes: data.mistakes.present ? data.mistakes.value : this.mistakes,
      hintsUsed: data.hintsUsed.present ? data.hintsUsed.value : this.hintsUsed,
      boardStateJson: data.boardStateJson.present
          ? data.boardStateJson.value
          : this.boardStateJson,
      label: data.label.present ? data.label.value : this.label,
      thumbnailPath: data.thumbnailPath.present
          ? data.thumbnailPath.value
          : this.thumbnailPath,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      concurrencyKey: data.concurrencyKey.present
          ? data.concurrencyKey.value
          : this.concurrencyKey,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SessionRow(')
          ..write('id: $id, ')
          ..write('gameId: $gameId, ')
          ..write('tier: $tier, ')
          ..write('levelIndex: $levelIndex, ')
          ..write('seed: $seed, ')
          ..write('generatorVersion: $generatorVersion, ')
          ..write('elapsedMs: $elapsedMs, ')
          ..write('mistakes: $mistakes, ')
          ..write('hintsUsed: $hintsUsed, ')
          ..write('boardStateJson: $boardStateJson, ')
          ..write('label: $label, ')
          ..write('thumbnailPath: $thumbnailPath, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('concurrencyKey: $concurrencyKey')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    gameId,
    tier,
    levelIndex,
    seed,
    generatorVersion,
    elapsedMs,
    mistakes,
    hintsUsed,
    boardStateJson,
    label,
    thumbnailPath,
    updatedAt,
    concurrencyKey,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SessionRow &&
          other.id == this.id &&
          other.gameId == this.gameId &&
          other.tier == this.tier &&
          other.levelIndex == this.levelIndex &&
          other.seed == this.seed &&
          other.generatorVersion == this.generatorVersion &&
          other.elapsedMs == this.elapsedMs &&
          other.mistakes == this.mistakes &&
          other.hintsUsed == this.hintsUsed &&
          other.boardStateJson == this.boardStateJson &&
          other.label == this.label &&
          other.thumbnailPath == this.thumbnailPath &&
          other.updatedAt == this.updatedAt &&
          other.concurrencyKey == this.concurrencyKey);
}

class SessionsCompanion extends UpdateCompanion<SessionRow> {
  final Value<String> id;
  final Value<String> gameId;
  final Value<String?> tier;
  final Value<int?> levelIndex;
  final Value<int?> seed;
  final Value<int> generatorVersion;
  final Value<int> elapsedMs;
  final Value<int> mistakes;
  final Value<int> hintsUsed;
  final Value<String> boardStateJson;
  final Value<String?> label;
  final Value<String?> thumbnailPath;
  final Value<DateTime> updatedAt;
  final Value<String> concurrencyKey;
  final Value<int> rowid;
  const SessionsCompanion({
    this.id = const Value.absent(),
    this.gameId = const Value.absent(),
    this.tier = const Value.absent(),
    this.levelIndex = const Value.absent(),
    this.seed = const Value.absent(),
    this.generatorVersion = const Value.absent(),
    this.elapsedMs = const Value.absent(),
    this.mistakes = const Value.absent(),
    this.hintsUsed = const Value.absent(),
    this.boardStateJson = const Value.absent(),
    this.label = const Value.absent(),
    this.thumbnailPath = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.concurrencyKey = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SessionsCompanion.insert({
    required String id,
    required String gameId,
    this.tier = const Value.absent(),
    this.levelIndex = const Value.absent(),
    this.seed = const Value.absent(),
    required int generatorVersion,
    required int elapsedMs,
    required int mistakes,
    required int hintsUsed,
    required String boardStateJson,
    this.label = const Value.absent(),
    this.thumbnailPath = const Value.absent(),
    required DateTime updatedAt,
    required String concurrencyKey,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       gameId = Value(gameId),
       generatorVersion = Value(generatorVersion),
       elapsedMs = Value(elapsedMs),
       mistakes = Value(mistakes),
       hintsUsed = Value(hintsUsed),
       boardStateJson = Value(boardStateJson),
       updatedAt = Value(updatedAt),
       concurrencyKey = Value(concurrencyKey);
  static Insertable<SessionRow> custom({
    Expression<String>? id,
    Expression<String>? gameId,
    Expression<String>? tier,
    Expression<int>? levelIndex,
    Expression<int>? seed,
    Expression<int>? generatorVersion,
    Expression<int>? elapsedMs,
    Expression<int>? mistakes,
    Expression<int>? hintsUsed,
    Expression<String>? boardStateJson,
    Expression<String>? label,
    Expression<String>? thumbnailPath,
    Expression<DateTime>? updatedAt,
    Expression<String>? concurrencyKey,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (gameId != null) 'game_id': gameId,
      if (tier != null) 'tier': tier,
      if (levelIndex != null) 'level_index': levelIndex,
      if (seed != null) 'seed': seed,
      if (generatorVersion != null) 'generator_version': generatorVersion,
      if (elapsedMs != null) 'elapsed_ms': elapsedMs,
      if (mistakes != null) 'mistakes': mistakes,
      if (hintsUsed != null) 'hints_used': hintsUsed,
      if (boardStateJson != null) 'board_state_json': boardStateJson,
      if (label != null) 'label': label,
      if (thumbnailPath != null) 'thumbnail_path': thumbnailPath,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (concurrencyKey != null) 'concurrency_key': concurrencyKey,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SessionsCompanion copyWith({
    Value<String>? id,
    Value<String>? gameId,
    Value<String?>? tier,
    Value<int?>? levelIndex,
    Value<int?>? seed,
    Value<int>? generatorVersion,
    Value<int>? elapsedMs,
    Value<int>? mistakes,
    Value<int>? hintsUsed,
    Value<String>? boardStateJson,
    Value<String?>? label,
    Value<String?>? thumbnailPath,
    Value<DateTime>? updatedAt,
    Value<String>? concurrencyKey,
    Value<int>? rowid,
  }) {
    return SessionsCompanion(
      id: id ?? this.id,
      gameId: gameId ?? this.gameId,
      tier: tier ?? this.tier,
      levelIndex: levelIndex ?? this.levelIndex,
      seed: seed ?? this.seed,
      generatorVersion: generatorVersion ?? this.generatorVersion,
      elapsedMs: elapsedMs ?? this.elapsedMs,
      mistakes: mistakes ?? this.mistakes,
      hintsUsed: hintsUsed ?? this.hintsUsed,
      boardStateJson: boardStateJson ?? this.boardStateJson,
      label: label ?? this.label,
      thumbnailPath: thumbnailPath ?? this.thumbnailPath,
      updatedAt: updatedAt ?? this.updatedAt,
      concurrencyKey: concurrencyKey ?? this.concurrencyKey,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (gameId.present) {
      map['game_id'] = Variable<String>(gameId.value);
    }
    if (tier.present) {
      map['tier'] = Variable<String>(tier.value);
    }
    if (levelIndex.present) {
      map['level_index'] = Variable<int>(levelIndex.value);
    }
    if (seed.present) {
      map['seed'] = Variable<int>(seed.value);
    }
    if (generatorVersion.present) {
      map['generator_version'] = Variable<int>(generatorVersion.value);
    }
    if (elapsedMs.present) {
      map['elapsed_ms'] = Variable<int>(elapsedMs.value);
    }
    if (mistakes.present) {
      map['mistakes'] = Variable<int>(mistakes.value);
    }
    if (hintsUsed.present) {
      map['hints_used'] = Variable<int>(hintsUsed.value);
    }
    if (boardStateJson.present) {
      map['board_state_json'] = Variable<String>(boardStateJson.value);
    }
    if (label.present) {
      map['label'] = Variable<String>(label.value);
    }
    if (thumbnailPath.present) {
      map['thumbnail_path'] = Variable<String>(thumbnailPath.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (concurrencyKey.present) {
      map['concurrency_key'] = Variable<String>(concurrencyKey.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SessionsCompanion(')
          ..write('id: $id, ')
          ..write('gameId: $gameId, ')
          ..write('tier: $tier, ')
          ..write('levelIndex: $levelIndex, ')
          ..write('seed: $seed, ')
          ..write('generatorVersion: $generatorVersion, ')
          ..write('elapsedMs: $elapsedMs, ')
          ..write('mistakes: $mistakes, ')
          ..write('hintsUsed: $hintsUsed, ')
          ..write('boardStateJson: $boardStateJson, ')
          ..write('label: $label, ')
          ..write('thumbnailPath: $thumbnailPath, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('concurrencyKey: $concurrencyKey, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $JigsawMetaTable extends JigsawMeta
    with TableInfo<$JigsawMetaTable, JigsawMetaRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $JigsawMetaTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _imagePathMeta = const VerificationMeta(
    'imagePath',
  );
  @override
  late final GeneratedColumn<String> imagePath = GeneratedColumn<String>(
    'image_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pieceCountMeta = const VerificationMeta(
    'pieceCount',
  );
  @override
  late final GeneratedColumn<int> pieceCount = GeneratedColumn<int>(
    'piece_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rowsMeta = const VerificationMeta('rows');
  @override
  late final GeneratedColumn<int> rows = GeneratedColumn<int>(
    'rows',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _colsMeta = const VerificationMeta('cols');
  @override
  late final GeneratedColumn<int> cols = GeneratedColumn<int>(
    'cols',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _piecesPlacedMeta = const VerificationMeta(
    'piecesPlaced',
  );
  @override
  late final GeneratedColumn<int> piecesPlaced = GeneratedColumn<int>(
    'pieces_placed',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    sessionId,
    imagePath,
    pieceCount,
    rows,
    cols,
    piecesPlaced,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'jigsaw_meta';
  @override
  VerificationContext validateIntegrity(
    Insertable<JigsawMetaRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('image_path')) {
      context.handle(
        _imagePathMeta,
        imagePath.isAcceptableOrUnknown(data['image_path']!, _imagePathMeta),
      );
    } else if (isInserting) {
      context.missing(_imagePathMeta);
    }
    if (data.containsKey('piece_count')) {
      context.handle(
        _pieceCountMeta,
        pieceCount.isAcceptableOrUnknown(data['piece_count']!, _pieceCountMeta),
      );
    } else if (isInserting) {
      context.missing(_pieceCountMeta);
    }
    if (data.containsKey('rows')) {
      context.handle(
        _rowsMeta,
        rows.isAcceptableOrUnknown(data['rows']!, _rowsMeta),
      );
    } else if (isInserting) {
      context.missing(_rowsMeta);
    }
    if (data.containsKey('cols')) {
      context.handle(
        _colsMeta,
        cols.isAcceptableOrUnknown(data['cols']!, _colsMeta),
      );
    } else if (isInserting) {
      context.missing(_colsMeta);
    }
    if (data.containsKey('pieces_placed')) {
      context.handle(
        _piecesPlacedMeta,
        piecesPlaced.isAcceptableOrUnknown(
          data['pieces_placed']!,
          _piecesPlacedMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sessionId};
  @override
  JigsawMetaRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return JigsawMetaRow(
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}session_id'],
      )!,
      imagePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}image_path'],
      )!,
      pieceCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}piece_count'],
      )!,
      rows: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rows'],
      )!,
      cols: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}cols'],
      )!,
      piecesPlaced: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}pieces_placed'],
      )!,
    );
  }

  @override
  $JigsawMetaTable createAlias(String alias) {
    return $JigsawMetaTable(attachedDatabase, alias);
  }
}

class JigsawMetaRow extends DataClass implements Insertable<JigsawMetaRow> {
  final String sessionId;
  final String imagePath;
  final int pieceCount;
  final int rows;
  final int cols;
  final int piecesPlaced;
  const JigsawMetaRow({
    required this.sessionId,
    required this.imagePath,
    required this.pieceCount,
    required this.rows,
    required this.cols,
    required this.piecesPlaced,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['session_id'] = Variable<String>(sessionId);
    map['image_path'] = Variable<String>(imagePath);
    map['piece_count'] = Variable<int>(pieceCount);
    map['rows'] = Variable<int>(rows);
    map['cols'] = Variable<int>(cols);
    map['pieces_placed'] = Variable<int>(piecesPlaced);
    return map;
  }

  JigsawMetaCompanion toCompanion(bool nullToAbsent) {
    return JigsawMetaCompanion(
      sessionId: Value(sessionId),
      imagePath: Value(imagePath),
      pieceCount: Value(pieceCount),
      rows: Value(rows),
      cols: Value(cols),
      piecesPlaced: Value(piecesPlaced),
    );
  }

  factory JigsawMetaRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return JigsawMetaRow(
      sessionId: serializer.fromJson<String>(json['sessionId']),
      imagePath: serializer.fromJson<String>(json['imagePath']),
      pieceCount: serializer.fromJson<int>(json['pieceCount']),
      rows: serializer.fromJson<int>(json['rows']),
      cols: serializer.fromJson<int>(json['cols']),
      piecesPlaced: serializer.fromJson<int>(json['piecesPlaced']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sessionId': serializer.toJson<String>(sessionId),
      'imagePath': serializer.toJson<String>(imagePath),
      'pieceCount': serializer.toJson<int>(pieceCount),
      'rows': serializer.toJson<int>(rows),
      'cols': serializer.toJson<int>(cols),
      'piecesPlaced': serializer.toJson<int>(piecesPlaced),
    };
  }

  JigsawMetaRow copyWith({
    String? sessionId,
    String? imagePath,
    int? pieceCount,
    int? rows,
    int? cols,
    int? piecesPlaced,
  }) => JigsawMetaRow(
    sessionId: sessionId ?? this.sessionId,
    imagePath: imagePath ?? this.imagePath,
    pieceCount: pieceCount ?? this.pieceCount,
    rows: rows ?? this.rows,
    cols: cols ?? this.cols,
    piecesPlaced: piecesPlaced ?? this.piecesPlaced,
  );
  JigsawMetaRow copyWithCompanion(JigsawMetaCompanion data) {
    return JigsawMetaRow(
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      imagePath: data.imagePath.present ? data.imagePath.value : this.imagePath,
      pieceCount: data.pieceCount.present
          ? data.pieceCount.value
          : this.pieceCount,
      rows: data.rows.present ? data.rows.value : this.rows,
      cols: data.cols.present ? data.cols.value : this.cols,
      piecesPlaced: data.piecesPlaced.present
          ? data.piecesPlaced.value
          : this.piecesPlaced,
    );
  }

  @override
  String toString() {
    return (StringBuffer('JigsawMetaRow(')
          ..write('sessionId: $sessionId, ')
          ..write('imagePath: $imagePath, ')
          ..write('pieceCount: $pieceCount, ')
          ..write('rows: $rows, ')
          ..write('cols: $cols, ')
          ..write('piecesPlaced: $piecesPlaced')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(sessionId, imagePath, pieceCount, rows, cols, piecesPlaced);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is JigsawMetaRow &&
          other.sessionId == this.sessionId &&
          other.imagePath == this.imagePath &&
          other.pieceCount == this.pieceCount &&
          other.rows == this.rows &&
          other.cols == this.cols &&
          other.piecesPlaced == this.piecesPlaced);
}

class JigsawMetaCompanion extends UpdateCompanion<JigsawMetaRow> {
  final Value<String> sessionId;
  final Value<String> imagePath;
  final Value<int> pieceCount;
  final Value<int> rows;
  final Value<int> cols;
  final Value<int> piecesPlaced;
  final Value<int> rowid;
  const JigsawMetaCompanion({
    this.sessionId = const Value.absent(),
    this.imagePath = const Value.absent(),
    this.pieceCount = const Value.absent(),
    this.rows = const Value.absent(),
    this.cols = const Value.absent(),
    this.piecesPlaced = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  JigsawMetaCompanion.insert({
    required String sessionId,
    required String imagePath,
    required int pieceCount,
    required int rows,
    required int cols,
    this.piecesPlaced = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : sessionId = Value(sessionId),
       imagePath = Value(imagePath),
       pieceCount = Value(pieceCount),
       rows = Value(rows),
       cols = Value(cols);
  static Insertable<JigsawMetaRow> custom({
    Expression<String>? sessionId,
    Expression<String>? imagePath,
    Expression<int>? pieceCount,
    Expression<int>? rows,
    Expression<int>? cols,
    Expression<int>? piecesPlaced,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sessionId != null) 'session_id': sessionId,
      if (imagePath != null) 'image_path': imagePath,
      if (pieceCount != null) 'piece_count': pieceCount,
      if (rows != null) 'rows': rows,
      if (cols != null) 'cols': cols,
      if (piecesPlaced != null) 'pieces_placed': piecesPlaced,
      if (rowid != null) 'rowid': rowid,
    });
  }

  JigsawMetaCompanion copyWith({
    Value<String>? sessionId,
    Value<String>? imagePath,
    Value<int>? pieceCount,
    Value<int>? rows,
    Value<int>? cols,
    Value<int>? piecesPlaced,
    Value<int>? rowid,
  }) {
    return JigsawMetaCompanion(
      sessionId: sessionId ?? this.sessionId,
      imagePath: imagePath ?? this.imagePath,
      pieceCount: pieceCount ?? this.pieceCount,
      rows: rows ?? this.rows,
      cols: cols ?? this.cols,
      piecesPlaced: piecesPlaced ?? this.piecesPlaced,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (imagePath.present) {
      map['image_path'] = Variable<String>(imagePath.value);
    }
    if (pieceCount.present) {
      map['piece_count'] = Variable<int>(pieceCount.value);
    }
    if (rows.present) {
      map['rows'] = Variable<int>(rows.value);
    }
    if (cols.present) {
      map['cols'] = Variable<int>(cols.value);
    }
    if (piecesPlaced.present) {
      map['pieces_placed'] = Variable<int>(piecesPlaced.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('JigsawMetaCompanion(')
          ..write('sessionId: $sessionId, ')
          ..write('imagePath: $imagePath, ')
          ..write('pieceCount: $pieceCount, ')
          ..write('rows: $rows, ')
          ..write('cols: $cols, ')
          ..write('piecesPlaced: $piecesPlaced, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SettingsRowsTable extends SettingsRows
    with TableInfo<$SettingsRowsTable, SettingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SettingsRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueJsonMeta = const VerificationMeta(
    'valueJson',
  );
  @override
  late final GeneratedColumn<String> valueJson = GeneratedColumn<String>(
    'value_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, valueJson];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<SettingRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value_json')) {
      context.handle(
        _valueJsonMeta,
        valueJson.isAcceptableOrUnknown(data['value_json']!, _valueJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_valueJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  SettingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SettingRow(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      valueJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value_json'],
      )!,
    );
  }

  @override
  $SettingsRowsTable createAlias(String alias) {
    return $SettingsRowsTable(attachedDatabase, alias);
  }
}

class SettingRow extends DataClass implements Insertable<SettingRow> {
  final String key;
  final String valueJson;
  const SettingRow({required this.key, required this.valueJson});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value_json'] = Variable<String>(valueJson);
    return map;
  }

  SettingsRowsCompanion toCompanion(bool nullToAbsent) {
    return SettingsRowsCompanion(key: Value(key), valueJson: Value(valueJson));
  }

  factory SettingRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SettingRow(
      key: serializer.fromJson<String>(json['key']),
      valueJson: serializer.fromJson<String>(json['valueJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'valueJson': serializer.toJson<String>(valueJson),
    };
  }

  SettingRow copyWith({String? key, String? valueJson}) =>
      SettingRow(key: key ?? this.key, valueJson: valueJson ?? this.valueJson);
  SettingRow copyWithCompanion(SettingsRowsCompanion data) {
    return SettingRow(
      key: data.key.present ? data.key.value : this.key,
      valueJson: data.valueJson.present ? data.valueJson.value : this.valueJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SettingRow(')
          ..write('key: $key, ')
          ..write('valueJson: $valueJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, valueJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SettingRow &&
          other.key == this.key &&
          other.valueJson == this.valueJson);
}

class SettingsRowsCompanion extends UpdateCompanion<SettingRow> {
  final Value<String> key;
  final Value<String> valueJson;
  final Value<int> rowid;
  const SettingsRowsCompanion({
    this.key = const Value.absent(),
    this.valueJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SettingsRowsCompanion.insert({
    required String key,
    required String valueJson,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       valueJson = Value(valueJson);
  static Insertable<SettingRow> custom({
    Expression<String>? key,
    Expression<String>? valueJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (valueJson != null) 'value_json': valueJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SettingsRowsCompanion copyWith({
    Value<String>? key,
    Value<String>? valueJson,
    Value<int>? rowid,
  }) {
    return SettingsRowsCompanion(
      key: key ?? this.key,
      valueJson: valueJson ?? this.valueJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (valueJson.present) {
      map['value_json'] = Variable<String>(valueJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SettingsRowsCompanion(')
          ..write('key: $key, ')
          ..write('valueJson: $valueJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $GamesTable games = $GamesTable(this);
  late final $ProgressTable progress = $ProgressTable(this);
  late final $RunsTable runs = $RunsTable(this);
  late final $SessionsTable sessions = $SessionsTable(this);
  late final $JigsawMetaTable jigsawMeta = $JigsawMetaTable(this);
  late final $SettingsRowsTable settingsRows = $SettingsRowsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    games,
    progress,
    runs,
    sessions,
    jigsawMeta,
    settingsRows,
  ];
}

typedef $$GamesTableCreateCompanionBuilder =
    GamesCompanion Function({
      required String id,
      required DateTime firstPlayedAt,
      Value<int> rowid,
    });
typedef $$GamesTableUpdateCompanionBuilder =
    GamesCompanion Function({
      Value<String> id,
      Value<DateTime> firstPlayedAt,
      Value<int> rowid,
    });

class $$GamesTableFilterComposer extends Composer<_$AppDatabase, $GamesTable> {
  $$GamesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get firstPlayedAt => $composableBuilder(
    column: $table.firstPlayedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$GamesTableOrderingComposer
    extends Composer<_$AppDatabase, $GamesTable> {
  $$GamesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get firstPlayedAt => $composableBuilder(
    column: $table.firstPlayedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$GamesTableAnnotationComposer
    extends Composer<_$AppDatabase, $GamesTable> {
  $$GamesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get firstPlayedAt => $composableBuilder(
    column: $table.firstPlayedAt,
    builder: (column) => column,
  );
}

class $$GamesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $GamesTable,
          GameRow,
          $$GamesTableFilterComposer,
          $$GamesTableOrderingComposer,
          $$GamesTableAnnotationComposer,
          $$GamesTableCreateCompanionBuilder,
          $$GamesTableUpdateCompanionBuilder,
          (GameRow, BaseReferences<_$AppDatabase, $GamesTable, GameRow>),
          GameRow,
          PrefetchHooks Function()
        > {
  $$GamesTableTableManager(_$AppDatabase db, $GamesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$GamesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$GamesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$GamesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> firstPlayedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => GamesCompanion(
                id: id,
                firstPlayedAt: firstPlayedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required DateTime firstPlayedAt,
                Value<int> rowid = const Value.absent(),
              }) => GamesCompanion.insert(
                id: id,
                firstPlayedAt: firstPlayedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$GamesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $GamesTable,
      GameRow,
      $$GamesTableFilterComposer,
      $$GamesTableOrderingComposer,
      $$GamesTableAnnotationComposer,
      $$GamesTableCreateCompanionBuilder,
      $$GamesTableUpdateCompanionBuilder,
      (GameRow, BaseReferences<_$AppDatabase, $GamesTable, GameRow>),
      GameRow,
      PrefetchHooks Function()
    >;
typedef $$ProgressTableCreateCompanionBuilder =
    ProgressCompanion Function({
      required String gameId,
      required String tier,
      required int levelIndex,
      required String status,
      Value<int> stars,
      Value<int?> bestMs,
      required int generatorVersion,
      Value<int> rowid,
    });
typedef $$ProgressTableUpdateCompanionBuilder =
    ProgressCompanion Function({
      Value<String> gameId,
      Value<String> tier,
      Value<int> levelIndex,
      Value<String> status,
      Value<int> stars,
      Value<int?> bestMs,
      Value<int> generatorVersion,
      Value<int> rowid,
    });

class $$ProgressTableFilterComposer
    extends Composer<_$AppDatabase, $ProgressTable> {
  $$ProgressTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get gameId => $composableBuilder(
    column: $table.gameId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tier => $composableBuilder(
    column: $table.tier,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get levelIndex => $composableBuilder(
    column: $table.levelIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get stars => $composableBuilder(
    column: $table.stars,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bestMs => $composableBuilder(
    column: $table.bestMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get generatorVersion => $composableBuilder(
    column: $table.generatorVersion,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ProgressTableOrderingComposer
    extends Composer<_$AppDatabase, $ProgressTable> {
  $$ProgressTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get gameId => $composableBuilder(
    column: $table.gameId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tier => $composableBuilder(
    column: $table.tier,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get levelIndex => $composableBuilder(
    column: $table.levelIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get stars => $composableBuilder(
    column: $table.stars,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bestMs => $composableBuilder(
    column: $table.bestMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get generatorVersion => $composableBuilder(
    column: $table.generatorVersion,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ProgressTableAnnotationComposer
    extends Composer<_$AppDatabase, $ProgressTable> {
  $$ProgressTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get gameId =>
      $composableBuilder(column: $table.gameId, builder: (column) => column);

  GeneratedColumn<String> get tier =>
      $composableBuilder(column: $table.tier, builder: (column) => column);

  GeneratedColumn<int> get levelIndex => $composableBuilder(
    column: $table.levelIndex,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get stars =>
      $composableBuilder(column: $table.stars, builder: (column) => column);

  GeneratedColumn<int> get bestMs =>
      $composableBuilder(column: $table.bestMs, builder: (column) => column);

  GeneratedColumn<int> get generatorVersion => $composableBuilder(
    column: $table.generatorVersion,
    builder: (column) => column,
  );
}

class $$ProgressTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ProgressTable,
          ProgressRow,
          $$ProgressTableFilterComposer,
          $$ProgressTableOrderingComposer,
          $$ProgressTableAnnotationComposer,
          $$ProgressTableCreateCompanionBuilder,
          $$ProgressTableUpdateCompanionBuilder,
          (
            ProgressRow,
            BaseReferences<_$AppDatabase, $ProgressTable, ProgressRow>,
          ),
          ProgressRow,
          PrefetchHooks Function()
        > {
  $$ProgressTableTableManager(_$AppDatabase db, $ProgressTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProgressTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProgressTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProgressTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> gameId = const Value.absent(),
                Value<String> tier = const Value.absent(),
                Value<int> levelIndex = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> stars = const Value.absent(),
                Value<int?> bestMs = const Value.absent(),
                Value<int> generatorVersion = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProgressCompanion(
                gameId: gameId,
                tier: tier,
                levelIndex: levelIndex,
                status: status,
                stars: stars,
                bestMs: bestMs,
                generatorVersion: generatorVersion,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String gameId,
                required String tier,
                required int levelIndex,
                required String status,
                Value<int> stars = const Value.absent(),
                Value<int?> bestMs = const Value.absent(),
                required int generatorVersion,
                Value<int> rowid = const Value.absent(),
              }) => ProgressCompanion.insert(
                gameId: gameId,
                tier: tier,
                levelIndex: levelIndex,
                status: status,
                stars: stars,
                bestMs: bestMs,
                generatorVersion: generatorVersion,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ProgressTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ProgressTable,
      ProgressRow,
      $$ProgressTableFilterComposer,
      $$ProgressTableOrderingComposer,
      $$ProgressTableAnnotationComposer,
      $$ProgressTableCreateCompanionBuilder,
      $$ProgressTableUpdateCompanionBuilder,
      (ProgressRow, BaseReferences<_$AppDatabase, $ProgressTable, ProgressRow>),
      ProgressRow,
      PrefetchHooks Function()
    >;
typedef $$RunsTableCreateCompanionBuilder =
    RunsCompanion Function({
      required String id,
      required String gameId,
      required String tier,
      required int levelIndex,
      required int elapsedMs,
      required int mistakes,
      required int hintsUsed,
      required bool skipped,
      required DateTime completedAt,
      required int generatorVersion,
      Value<int> rowid,
    });
typedef $$RunsTableUpdateCompanionBuilder =
    RunsCompanion Function({
      Value<String> id,
      Value<String> gameId,
      Value<String> tier,
      Value<int> levelIndex,
      Value<int> elapsedMs,
      Value<int> mistakes,
      Value<int> hintsUsed,
      Value<bool> skipped,
      Value<DateTime> completedAt,
      Value<int> generatorVersion,
      Value<int> rowid,
    });

class $$RunsTableFilterComposer extends Composer<_$AppDatabase, $RunsTable> {
  $$RunsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get gameId => $composableBuilder(
    column: $table.gameId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tier => $composableBuilder(
    column: $table.tier,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get levelIndex => $composableBuilder(
    column: $table.levelIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get elapsedMs => $composableBuilder(
    column: $table.elapsedMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get mistakes => $composableBuilder(
    column: $table.mistakes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get hintsUsed => $composableBuilder(
    column: $table.hintsUsed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get skipped => $composableBuilder(
    column: $table.skipped,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get generatorVersion => $composableBuilder(
    column: $table.generatorVersion,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RunsTableOrderingComposer extends Composer<_$AppDatabase, $RunsTable> {
  $$RunsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get gameId => $composableBuilder(
    column: $table.gameId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tier => $composableBuilder(
    column: $table.tier,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get levelIndex => $composableBuilder(
    column: $table.levelIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get elapsedMs => $composableBuilder(
    column: $table.elapsedMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get mistakes => $composableBuilder(
    column: $table.mistakes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get hintsUsed => $composableBuilder(
    column: $table.hintsUsed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get skipped => $composableBuilder(
    column: $table.skipped,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get generatorVersion => $composableBuilder(
    column: $table.generatorVersion,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RunsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RunsTable> {
  $$RunsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get gameId =>
      $composableBuilder(column: $table.gameId, builder: (column) => column);

  GeneratedColumn<String> get tier =>
      $composableBuilder(column: $table.tier, builder: (column) => column);

  GeneratedColumn<int> get levelIndex => $composableBuilder(
    column: $table.levelIndex,
    builder: (column) => column,
  );

  GeneratedColumn<int> get elapsedMs =>
      $composableBuilder(column: $table.elapsedMs, builder: (column) => column);

  GeneratedColumn<int> get mistakes =>
      $composableBuilder(column: $table.mistakes, builder: (column) => column);

  GeneratedColumn<int> get hintsUsed =>
      $composableBuilder(column: $table.hintsUsed, builder: (column) => column);

  GeneratedColumn<bool> get skipped =>
      $composableBuilder(column: $table.skipped, builder: (column) => column);

  GeneratedColumn<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get generatorVersion => $composableBuilder(
    column: $table.generatorVersion,
    builder: (column) => column,
  );
}

class $$RunsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RunsTable,
          RunRow,
          $$RunsTableFilterComposer,
          $$RunsTableOrderingComposer,
          $$RunsTableAnnotationComposer,
          $$RunsTableCreateCompanionBuilder,
          $$RunsTableUpdateCompanionBuilder,
          (RunRow, BaseReferences<_$AppDatabase, $RunsTable, RunRow>),
          RunRow,
          PrefetchHooks Function()
        > {
  $$RunsTableTableManager(_$AppDatabase db, $RunsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RunsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RunsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RunsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> gameId = const Value.absent(),
                Value<String> tier = const Value.absent(),
                Value<int> levelIndex = const Value.absent(),
                Value<int> elapsedMs = const Value.absent(),
                Value<int> mistakes = const Value.absent(),
                Value<int> hintsUsed = const Value.absent(),
                Value<bool> skipped = const Value.absent(),
                Value<DateTime> completedAt = const Value.absent(),
                Value<int> generatorVersion = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RunsCompanion(
                id: id,
                gameId: gameId,
                tier: tier,
                levelIndex: levelIndex,
                elapsedMs: elapsedMs,
                mistakes: mistakes,
                hintsUsed: hintsUsed,
                skipped: skipped,
                completedAt: completedAt,
                generatorVersion: generatorVersion,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String gameId,
                required String tier,
                required int levelIndex,
                required int elapsedMs,
                required int mistakes,
                required int hintsUsed,
                required bool skipped,
                required DateTime completedAt,
                required int generatorVersion,
                Value<int> rowid = const Value.absent(),
              }) => RunsCompanion.insert(
                id: id,
                gameId: gameId,
                tier: tier,
                levelIndex: levelIndex,
                elapsedMs: elapsedMs,
                mistakes: mistakes,
                hintsUsed: hintsUsed,
                skipped: skipped,
                completedAt: completedAt,
                generatorVersion: generatorVersion,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RunsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RunsTable,
      RunRow,
      $$RunsTableFilterComposer,
      $$RunsTableOrderingComposer,
      $$RunsTableAnnotationComposer,
      $$RunsTableCreateCompanionBuilder,
      $$RunsTableUpdateCompanionBuilder,
      (RunRow, BaseReferences<_$AppDatabase, $RunsTable, RunRow>),
      RunRow,
      PrefetchHooks Function()
    >;
typedef $$SessionsTableCreateCompanionBuilder =
    SessionsCompanion Function({
      required String id,
      required String gameId,
      Value<String?> tier,
      Value<int?> levelIndex,
      Value<int?> seed,
      required int generatorVersion,
      required int elapsedMs,
      required int mistakes,
      required int hintsUsed,
      required String boardStateJson,
      Value<String?> label,
      Value<String?> thumbnailPath,
      required DateTime updatedAt,
      required String concurrencyKey,
      Value<int> rowid,
    });
typedef $$SessionsTableUpdateCompanionBuilder =
    SessionsCompanion Function({
      Value<String> id,
      Value<String> gameId,
      Value<String?> tier,
      Value<int?> levelIndex,
      Value<int?> seed,
      Value<int> generatorVersion,
      Value<int> elapsedMs,
      Value<int> mistakes,
      Value<int> hintsUsed,
      Value<String> boardStateJson,
      Value<String?> label,
      Value<String?> thumbnailPath,
      Value<DateTime> updatedAt,
      Value<String> concurrencyKey,
      Value<int> rowid,
    });

class $$SessionsTableFilterComposer
    extends Composer<_$AppDatabase, $SessionsTable> {
  $$SessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get gameId => $composableBuilder(
    column: $table.gameId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tier => $composableBuilder(
    column: $table.tier,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get levelIndex => $composableBuilder(
    column: $table.levelIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get seed => $composableBuilder(
    column: $table.seed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get generatorVersion => $composableBuilder(
    column: $table.generatorVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get elapsedMs => $composableBuilder(
    column: $table.elapsedMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get mistakes => $composableBuilder(
    column: $table.mistakes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get hintsUsed => $composableBuilder(
    column: $table.hintsUsed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get boardStateJson => $composableBuilder(
    column: $table.boardStateJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get thumbnailPath => $composableBuilder(
    column: $table.thumbnailPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get concurrencyKey => $composableBuilder(
    column: $table.concurrencyKey,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SessionsTableOrderingComposer
    extends Composer<_$AppDatabase, $SessionsTable> {
  $$SessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get gameId => $composableBuilder(
    column: $table.gameId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tier => $composableBuilder(
    column: $table.tier,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get levelIndex => $composableBuilder(
    column: $table.levelIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get seed => $composableBuilder(
    column: $table.seed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get generatorVersion => $composableBuilder(
    column: $table.generatorVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get elapsedMs => $composableBuilder(
    column: $table.elapsedMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get mistakes => $composableBuilder(
    column: $table.mistakes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get hintsUsed => $composableBuilder(
    column: $table.hintsUsed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get boardStateJson => $composableBuilder(
    column: $table.boardStateJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get thumbnailPath => $composableBuilder(
    column: $table.thumbnailPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get concurrencyKey => $composableBuilder(
    column: $table.concurrencyKey,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SessionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SessionsTable> {
  $$SessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get gameId =>
      $composableBuilder(column: $table.gameId, builder: (column) => column);

  GeneratedColumn<String> get tier =>
      $composableBuilder(column: $table.tier, builder: (column) => column);

  GeneratedColumn<int> get levelIndex => $composableBuilder(
    column: $table.levelIndex,
    builder: (column) => column,
  );

  GeneratedColumn<int> get seed =>
      $composableBuilder(column: $table.seed, builder: (column) => column);

  GeneratedColumn<int> get generatorVersion => $composableBuilder(
    column: $table.generatorVersion,
    builder: (column) => column,
  );

  GeneratedColumn<int> get elapsedMs =>
      $composableBuilder(column: $table.elapsedMs, builder: (column) => column);

  GeneratedColumn<int> get mistakes =>
      $composableBuilder(column: $table.mistakes, builder: (column) => column);

  GeneratedColumn<int> get hintsUsed =>
      $composableBuilder(column: $table.hintsUsed, builder: (column) => column);

  GeneratedColumn<String> get boardStateJson => $composableBuilder(
    column: $table.boardStateJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get label =>
      $composableBuilder(column: $table.label, builder: (column) => column);

  GeneratedColumn<String> get thumbnailPath => $composableBuilder(
    column: $table.thumbnailPath,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get concurrencyKey => $composableBuilder(
    column: $table.concurrencyKey,
    builder: (column) => column,
  );
}

class $$SessionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SessionsTable,
          SessionRow,
          $$SessionsTableFilterComposer,
          $$SessionsTableOrderingComposer,
          $$SessionsTableAnnotationComposer,
          $$SessionsTableCreateCompanionBuilder,
          $$SessionsTableUpdateCompanionBuilder,
          (
            SessionRow,
            BaseReferences<_$AppDatabase, $SessionsTable, SessionRow>,
          ),
          SessionRow,
          PrefetchHooks Function()
        > {
  $$SessionsTableTableManager(_$AppDatabase db, $SessionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> gameId = const Value.absent(),
                Value<String?> tier = const Value.absent(),
                Value<int?> levelIndex = const Value.absent(),
                Value<int?> seed = const Value.absent(),
                Value<int> generatorVersion = const Value.absent(),
                Value<int> elapsedMs = const Value.absent(),
                Value<int> mistakes = const Value.absent(),
                Value<int> hintsUsed = const Value.absent(),
                Value<String> boardStateJson = const Value.absent(),
                Value<String?> label = const Value.absent(),
                Value<String?> thumbnailPath = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<String> concurrencyKey = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SessionsCompanion(
                id: id,
                gameId: gameId,
                tier: tier,
                levelIndex: levelIndex,
                seed: seed,
                generatorVersion: generatorVersion,
                elapsedMs: elapsedMs,
                mistakes: mistakes,
                hintsUsed: hintsUsed,
                boardStateJson: boardStateJson,
                label: label,
                thumbnailPath: thumbnailPath,
                updatedAt: updatedAt,
                concurrencyKey: concurrencyKey,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String gameId,
                Value<String?> tier = const Value.absent(),
                Value<int?> levelIndex = const Value.absent(),
                Value<int?> seed = const Value.absent(),
                required int generatorVersion,
                required int elapsedMs,
                required int mistakes,
                required int hintsUsed,
                required String boardStateJson,
                Value<String?> label = const Value.absent(),
                Value<String?> thumbnailPath = const Value.absent(),
                required DateTime updatedAt,
                required String concurrencyKey,
                Value<int> rowid = const Value.absent(),
              }) => SessionsCompanion.insert(
                id: id,
                gameId: gameId,
                tier: tier,
                levelIndex: levelIndex,
                seed: seed,
                generatorVersion: generatorVersion,
                elapsedMs: elapsedMs,
                mistakes: mistakes,
                hintsUsed: hintsUsed,
                boardStateJson: boardStateJson,
                label: label,
                thumbnailPath: thumbnailPath,
                updatedAt: updatedAt,
                concurrencyKey: concurrencyKey,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SessionsTable,
      SessionRow,
      $$SessionsTableFilterComposer,
      $$SessionsTableOrderingComposer,
      $$SessionsTableAnnotationComposer,
      $$SessionsTableCreateCompanionBuilder,
      $$SessionsTableUpdateCompanionBuilder,
      (SessionRow, BaseReferences<_$AppDatabase, $SessionsTable, SessionRow>),
      SessionRow,
      PrefetchHooks Function()
    >;
typedef $$JigsawMetaTableCreateCompanionBuilder =
    JigsawMetaCompanion Function({
      required String sessionId,
      required String imagePath,
      required int pieceCount,
      required int rows,
      required int cols,
      Value<int> piecesPlaced,
      Value<int> rowid,
    });
typedef $$JigsawMetaTableUpdateCompanionBuilder =
    JigsawMetaCompanion Function({
      Value<String> sessionId,
      Value<String> imagePath,
      Value<int> pieceCount,
      Value<int> rows,
      Value<int> cols,
      Value<int> piecesPlaced,
      Value<int> rowid,
    });

class $$JigsawMetaTableFilterComposer
    extends Composer<_$AppDatabase, $JigsawMetaTable> {
  $$JigsawMetaTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get imagePath => $composableBuilder(
    column: $table.imagePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pieceCount => $composableBuilder(
    column: $table.pieceCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get rows => $composableBuilder(
    column: $table.rows,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get cols => $composableBuilder(
    column: $table.cols,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get piecesPlaced => $composableBuilder(
    column: $table.piecesPlaced,
    builder: (column) => ColumnFilters(column),
  );
}

class $$JigsawMetaTableOrderingComposer
    extends Composer<_$AppDatabase, $JigsawMetaTable> {
  $$JigsawMetaTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get imagePath => $composableBuilder(
    column: $table.imagePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pieceCount => $composableBuilder(
    column: $table.pieceCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get rows => $composableBuilder(
    column: $table.rows,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get cols => $composableBuilder(
    column: $table.cols,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get piecesPlaced => $composableBuilder(
    column: $table.piecesPlaced,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$JigsawMetaTableAnnotationComposer
    extends Composer<_$AppDatabase, $JigsawMetaTable> {
  $$JigsawMetaTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<String> get imagePath =>
      $composableBuilder(column: $table.imagePath, builder: (column) => column);

  GeneratedColumn<int> get pieceCount => $composableBuilder(
    column: $table.pieceCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get rows =>
      $composableBuilder(column: $table.rows, builder: (column) => column);

  GeneratedColumn<int> get cols =>
      $composableBuilder(column: $table.cols, builder: (column) => column);

  GeneratedColumn<int> get piecesPlaced => $composableBuilder(
    column: $table.piecesPlaced,
    builder: (column) => column,
  );
}

class $$JigsawMetaTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $JigsawMetaTable,
          JigsawMetaRow,
          $$JigsawMetaTableFilterComposer,
          $$JigsawMetaTableOrderingComposer,
          $$JigsawMetaTableAnnotationComposer,
          $$JigsawMetaTableCreateCompanionBuilder,
          $$JigsawMetaTableUpdateCompanionBuilder,
          (
            JigsawMetaRow,
            BaseReferences<_$AppDatabase, $JigsawMetaTable, JigsawMetaRow>,
          ),
          JigsawMetaRow,
          PrefetchHooks Function()
        > {
  $$JigsawMetaTableTableManager(_$AppDatabase db, $JigsawMetaTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$JigsawMetaTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$JigsawMetaTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$JigsawMetaTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> sessionId = const Value.absent(),
                Value<String> imagePath = const Value.absent(),
                Value<int> pieceCount = const Value.absent(),
                Value<int> rows = const Value.absent(),
                Value<int> cols = const Value.absent(),
                Value<int> piecesPlaced = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => JigsawMetaCompanion(
                sessionId: sessionId,
                imagePath: imagePath,
                pieceCount: pieceCount,
                rows: rows,
                cols: cols,
                piecesPlaced: piecesPlaced,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sessionId,
                required String imagePath,
                required int pieceCount,
                required int rows,
                required int cols,
                Value<int> piecesPlaced = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => JigsawMetaCompanion.insert(
                sessionId: sessionId,
                imagePath: imagePath,
                pieceCount: pieceCount,
                rows: rows,
                cols: cols,
                piecesPlaced: piecesPlaced,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$JigsawMetaTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $JigsawMetaTable,
      JigsawMetaRow,
      $$JigsawMetaTableFilterComposer,
      $$JigsawMetaTableOrderingComposer,
      $$JigsawMetaTableAnnotationComposer,
      $$JigsawMetaTableCreateCompanionBuilder,
      $$JigsawMetaTableUpdateCompanionBuilder,
      (
        JigsawMetaRow,
        BaseReferences<_$AppDatabase, $JigsawMetaTable, JigsawMetaRow>,
      ),
      JigsawMetaRow,
      PrefetchHooks Function()
    >;
typedef $$SettingsRowsTableCreateCompanionBuilder =
    SettingsRowsCompanion Function({
      required String key,
      required String valueJson,
      Value<int> rowid,
    });
typedef $$SettingsRowsTableUpdateCompanionBuilder =
    SettingsRowsCompanion Function({
      Value<String> key,
      Value<String> valueJson,
      Value<int> rowid,
    });

class $$SettingsRowsTableFilterComposer
    extends Composer<_$AppDatabase, $SettingsRowsTable> {
  $$SettingsRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get valueJson => $composableBuilder(
    column: $table.valueJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SettingsRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $SettingsRowsTable> {
  $$SettingsRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get valueJson => $composableBuilder(
    column: $table.valueJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SettingsRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SettingsRowsTable> {
  $$SettingsRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get valueJson =>
      $composableBuilder(column: $table.valueJson, builder: (column) => column);
}

class $$SettingsRowsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SettingsRowsTable,
          SettingRow,
          $$SettingsRowsTableFilterComposer,
          $$SettingsRowsTableOrderingComposer,
          $$SettingsRowsTableAnnotationComposer,
          $$SettingsRowsTableCreateCompanionBuilder,
          $$SettingsRowsTableUpdateCompanionBuilder,
          (
            SettingRow,
            BaseReferences<_$AppDatabase, $SettingsRowsTable, SettingRow>,
          ),
          SettingRow,
          PrefetchHooks Function()
        > {
  $$SettingsRowsTableTableManager(_$AppDatabase db, $SettingsRowsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SettingsRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SettingsRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SettingsRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> valueJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SettingsRowsCompanion(
                key: key,
                valueJson: valueJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                required String valueJson,
                Value<int> rowid = const Value.absent(),
              }) => SettingsRowsCompanion.insert(
                key: key,
                valueJson: valueJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SettingsRowsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SettingsRowsTable,
      SettingRow,
      $$SettingsRowsTableFilterComposer,
      $$SettingsRowsTableOrderingComposer,
      $$SettingsRowsTableAnnotationComposer,
      $$SettingsRowsTableCreateCompanionBuilder,
      $$SettingsRowsTableUpdateCompanionBuilder,
      (
        SettingRow,
        BaseReferences<_$AppDatabase, $SettingsRowsTable, SettingRow>,
      ),
      SettingRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$GamesTableTableManager get games =>
      $$GamesTableTableManager(_db, _db.games);
  $$ProgressTableTableManager get progress =>
      $$ProgressTableTableManager(_db, _db.progress);
  $$RunsTableTableManager get runs => $$RunsTableTableManager(_db, _db.runs);
  $$SessionsTableTableManager get sessions =>
      $$SessionsTableTableManager(_db, _db.sessions);
  $$JigsawMetaTableTableManager get jigsawMeta =>
      $$JigsawMetaTableTableManager(_db, _db.jigsawMeta);
  $$SettingsRowsTableTableManager get settingsRows =>
      $$SettingsRowsTableTableManager(_db, _db.settingsRows);
}
