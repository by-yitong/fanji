import 'package:sqflite_common/sqlite_api.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

/// Web 端使用 SQLite WASM（数据存放在 IndexedDB）
DatabaseFactory get appDatabaseFactory => databaseFactoryFfiWeb;

Future<String> resolveDatabasePath(String fileName) async => fileName;
