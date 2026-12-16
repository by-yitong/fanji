import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common/sqlite_api.dart';

/// 移动端 / 桌面端使用 sqflite 原生实现
DatabaseFactory get appDatabaseFactory => sqflite.databaseFactory;

Future<String> resolveDatabasePath(String fileName) async {
  final dir = await sqflite.getDatabasesPath();
  return p.join(dir, fileName);
}
