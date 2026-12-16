import 'package:sqflite_common/sqlite_api.dart';

import '../models/local_models.dart';
import 'db_factory.dart';

/// 本地 SQLite 存储
class AppDatabase {
  AppDatabase._(this._db);

  final Database _db;

  static const String _fileName = 'bangumi_log.db';
  static const int _version = 1;

  static Future<AppDatabase> open() async {
    final path = await resolveDatabasePath(_fileName);
    final db = await appDatabaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: _version,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          await _createSchema(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          // 预留迁移
        },
      ),
    );
    return AppDatabase._(db);
  }

  static Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE records (
        subject_id INTEGER PRIMARY KEY,
        subject_type INTEGER NOT NULL DEFAULT 2,
        name TEXT NOT NULL DEFAULT '',
        name_cn TEXT NOT NULL DEFAULT '',
        cover_url TEXT,
        summary TEXT NOT NULL DEFAULT '',
        air_date TEXT,
        platform TEXT,
        total_episodes INTEGER NOT NULL DEFAULT 0,
        score REAL NOT NULL DEFAULT 0,
        rank INTEGER NOT NULL DEFAULT 0,
        tags TEXT NOT NULL DEFAULT '[]',
        status INTEGER NOT NULL DEFAULT 3,
        my_rate INTEGER NOT NULL DEFAULT 0,
        my_comment TEXT NOT NULL DEFAULT '',
        my_tags TEXT NOT NULL DEFAULT '[]',
        private INTEGER NOT NULL DEFAULT 0,
        watched_episodes INTEGER NOT NULL DEFAULT 0,
        last_watched_at INTEGER,
        added_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        sync_state INTEGER NOT NULL DEFAULT 1,
        remote_updated_at INTEGER,
        is_sample INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE episodes (
        id INTEGER PRIMARY KEY,
        subject_id INTEGER NOT NULL,
        type INTEGER NOT NULL DEFAULT 0,
        sort REAL NOT NULL DEFAULT 0,
        ep REAL,
        name TEXT NOT NULL DEFAULT '',
        name_cn TEXT NOT NULL DEFAULT '',
        airdate TEXT,
        duration_seconds INTEGER NOT NULL DEFAULT 0,
        watched INTEGER NOT NULL DEFAULT 0,
        watched_at INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE watch_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        subject_id INTEGER NOT NULL,
        episode_id INTEGER NOT NULL DEFAULT 0,
        watched_at INTEGER NOT NULL,
        action INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_episodes_subject ON episodes(subject_id)',
    );
    await db.execute(
      'CREATE INDEX idx_logs_time ON watch_logs(watched_at)',
    );
    await db.execute(
      'CREATE INDEX idx_logs_subject ON watch_logs(subject_id)',
    );
  }

  Future<void> close() => _db.close();

  // ------------------------- 记录 -------------------------

  Future<List<WatchRecord>> allRecords() async {
    final rows = await _db.query(
      'records',
      orderBy: 'updated_at DESC',
    );
    return rows.map(WatchRecord.fromRow).toList();
  }

  Future<WatchRecord?> getRecord(int subjectId) async {
    final rows = await _db.query(
      'records',
      where: 'subject_id = ?',
      whereArgs: [subjectId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return WatchRecord.fromRow(rows.first);
  }

  Future<void> upsertRecord(WatchRecord record) async {
    await _db.insert(
      'records',
      record.toRow(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> upsertRecords(List<WatchRecord> records) async {
    if (records.isEmpty) return;
    await _db.transaction((txn) async {
      final batch = txn.batch();
      for (final r in records) {
        batch.insert(
          'records',
          r.toRow(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> deleteRecord(int subjectId) async {
    await _db.transaction((txn) async {
      await txn.delete('records', where: 'subject_id = ?', whereArgs: [subjectId]);
      await txn.delete('episodes', where: 'subject_id = ?', whereArgs: [subjectId]);
      await txn.delete('watch_logs', where: 'subject_id = ?', whereArgs: [subjectId]);
    });
  }

  // ------------------------- 章节 -------------------------

  Future<List<EpisodeRecord>> episodesOf(int subjectId) async {
    final rows = await _db.query(
      'episodes',
      where: 'subject_id = ?',
      whereArgs: [subjectId],
      orderBy: 'type ASC, sort ASC',
    );
    return rows.map(EpisodeRecord.fromRow).toList();
  }

  Future<int> watchedEpisodeCount(int subjectId) async {
    final rows = await _db.rawQuery(
      'SELECT COUNT(*) AS c FROM episodes WHERE subject_id = ? AND watched = 1 AND type = 0',
      [subjectId],
    );
    return (rows.first['c'] as num?)?.toInt() ?? 0;
  }

  /// 写入章节（保留本地已观看状态）
  Future<void> mergeEpisodes(
    int subjectId,
    List<EpisodeRecord> episodes,
  ) async {
    final existing = await episodesOf(subjectId);
    final watchedMap = {for (final e in existing) e.id: e};
    await _db.transaction((txn) async {
      final batch = txn.batch();
      for (final e in episodes) {
        final old = watchedMap[e.id];
        final merged = old == null
            ? e
            : e.copyWith(
                watched: old.watched,
                watchedAt: old.watchedAt,
              );
        batch.insert(
          'episodes',
          merged.toRow(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  /// 用远端数据整体替换章节（同步拉取时使用）
  Future<void> replaceEpisodes(
    int subjectId,
    List<EpisodeRecord> episodes,
  ) async {
    await _db.transaction((txn) async {
      await txn.delete('episodes', where: 'subject_id = ?', whereArgs: [subjectId]);
      final batch = txn.batch();
      for (final e in episodes) {
        batch.insert(
          'episodes',
          e.toRow(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> setEpisodeWatched(
    int episodeId,
    bool watched, {
    DateTime? at,
  }) async {
    await _db.update(
      'episodes',
      {
        'watched': watched ? 1 : 0,
        'watched_at': watched ? (at ?? DateTime.now()).millisecondsSinceEpoch : null,
      },
      where: 'id = ?',
      whereArgs: [episodeId],
    );
  }

  Future<void> setEpisodesWatched(
    List<int> episodeIds,
    bool watched, {
    DateTime? at,
  }) async {
    if (episodeIds.isEmpty) return;
    final ts = (at ?? DateTime.now()).millisecondsSinceEpoch;
    await _db.transaction((txn) async {
      final batch = txn.batch();
      for (final id in episodeIds) {
        batch.update(
          'episodes',
          {'watched': watched ? 1 : 0, 'watched_at': watched ? ts : null},
          where: 'id = ?',
          whereArgs: [id],
        );
      }
      await batch.commit(noResult: true);
    });
  }

  // ------------------------- 观看流水 -------------------------

  Future<void> insertLog(WatchLog log) async {
    final row = log.toRow()..remove('id');
    await _db.insert('watch_logs', row);
  }

  Future<void> insertLogs(List<WatchLog> logs) async {
    if (logs.isEmpty) return;
    await _db.transaction((txn) async {
      final batch = txn.batch();
      for (final log in logs) {
        final row = log.toRow()..remove('id');
        batch.insert('watch_logs', row);
      }
      await batch.commit(noResult: true);
    });
  }

  Future<List<WatchLog>> allLogs() async {
    final rows = await _db.query(
      'watch_logs',
      orderBy: 'watched_at DESC',
    );
    return rows.map(WatchLog.fromRow).toList();
  }

  Future<List<WatchLog>> logsSince(DateTime since) async {
    final rows = await _db.query(
      'watch_logs',
      where: 'watched_at >= ?',
      whereArgs: [since.millisecondsSinceEpoch],
      orderBy: 'watched_at DESC',
    );
    return rows.map(WatchLog.fromRow).toList();
  }

  // ------------------------- 维护 -------------------------

  Future<void> clearAll() async {
    await _db.transaction((txn) async {
      await txn.delete('records');
      await txn.delete('episodes');
      await txn.delete('watch_logs');
    });
  }

  Future<int> countRecords() async {
    final rows = await _db.rawQuery('SELECT COUNT(*) AS c FROM records');
    return (rows.first['c'] as num?)?.toInt() ?? 0;
  }

  /// 导出为 JSON 友好的 Map
  Future<Map<String, Object?>> exportJson() async {
    final records = await _db.query('records');
    final episodes = await _db.query('episodes');
    final logs = await _db.query('watch_logs');
    return {
      'version': _version,
      'exported_at': DateTime.now().toIso8601String(),
      'records': records,
      'episodes': episodes,
      'watch_logs': logs,
    };
  }

  /// 从导出数据恢复
  Future<void> importJson(Map<String, dynamic> data) async {
    final records = (data['records'] as List?) ?? const [];
    final episodes = (data['episodes'] as List?) ?? const [];
    final logs = (data['watch_logs'] as List?) ?? const [];
    await _db.transaction((txn) async {
      await txn.delete('records');
      await txn.delete('episodes');
      await txn.delete('watch_logs');
      for (final raw in records.whereType<Map>()) {
        await txn.insert(
          'records',
          raw.map((k, v) => MapEntry(k.toString(), v)),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      for (final raw in episodes.whereType<Map>()) {
        await txn.insert(
          'episodes',
          raw.map((k, v) => MapEntry(k.toString(), v)),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      for (final raw in logs.whereType<Map>()) {
        final row = raw.map((k, v) => MapEntry(k.toString(), v));
        row.remove('id');
        await txn.insert('watch_logs', row);
      }
    });
  }
}
