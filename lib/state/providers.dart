import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Color;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import '../core/layout.dart';
import '../core/theme.dart';
import '../data/bangumi_api.dart';
import '../data/db/app_database.dart';
import '../data/models/bangumi_models.dart';
import '../data/models/local_models.dart';
import '../data/repository.dart';
import '../data/sync_service.dart';

/// 基础设施（由 main.dart 覆盖）
final sharedPrefsProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPrefsProvider 未初始化'),
);

final databaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError('databaseProvider 未初始化'),
);

final apiProvider = Provider<BangumiApi>((ref) {
  final api = BangumiApi();
  api.token = ref.watch(settingsProvider).token;
  return api;
});

final repositoryProvider = Provider<LibraryRepository>(
  (ref) => LibraryRepository(
    db: ref.watch(databaseProvider),
    api: ref.watch(apiProvider),
  ),
);

final syncServiceProvider = Provider<SyncService>(
  (ref) => SyncService(
    db: ref.watch(databaseProvider),
    api: ref.watch(apiProvider),
  ),
);

// ------------------------- 设置 -------------------------

class AppSettings {
  const AppSettings({
    this.themeMode = AppThemeMode.system,
    this.accent = AppAccent.sakura,
    this.token,
    this.username,
    this.nickname,
    this.avatar,
    this.autoSync = false,
    this.lastSyncAt,
    this.homeLayout = HomeLayout.standard,
    this.onboardingDone = false,
    this.customAccent,
    this.useDynamicColor = false,
  });

  final AppThemeMode themeMode;
  final AppAccent accent;

  /// 用户自选的主题色（优先于预设主题色）
  final Color? customAccent;

  /// 是否跟随系统 Material You 动态取色
  final bool useDynamicColor;

  /// 实际用于生成配色的种子色
  Color get seedColor => customAccent ?? accent.seed;
  final String? token;
  final String? username;
  final String? nickname;
  final String? avatar;
  final bool autoSync;
  final DateTime? lastSyncAt;
  final HomeLayout homeLayout;

  /// 是否已经看过首次启动引导
  final bool onboardingDone;

  bool get isLoggedIn => token != null && token!.isNotEmpty;

  AppSettings copyWith({
    AppThemeMode? themeMode,
    AppAccent? accent,
    String? token,
    bool clearToken = false,
    String? username,
    String? nickname,
    String? avatar,
    bool? autoSync,
    DateTime? lastSyncAt,
    HomeLayout? homeLayout,
    bool? onboardingDone,
    Color? customAccent,
    bool clearCustomAccent = false,
    bool? useDynamicColor,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      accent: accent ?? this.accent,
      token: clearToken ? null : (token ?? this.token),
      username: clearToken ? null : (username ?? this.username),
      nickname: clearToken ? null : (nickname ?? this.nickname),
      avatar: clearToken ? null : (avatar ?? this.avatar),
      autoSync: autoSync ?? this.autoSync,
      lastSyncAt: lastSyncAt ?? this.lastSyncAt,
      homeLayout: homeLayout ?? this.homeLayout,
      onboardingDone: onboardingDone ?? this.onboardingDone,
      customAccent: clearCustomAccent
          ? null
          : (customAccent ?? this.customAccent),
      useDynamicColor: useDynamicColor ?? this.useDynamicColor,
    );
  }
}

class SettingsController extends Notifier<AppSettings> {
  static const _kThemeMode = 'theme_mode';
  static const _kAccent = 'accent';
  static const _kToken = 'bgm_token';
  static const _kUsername = 'bgm_username';
  static const _kNickname = 'bgm_nickname';
  static const _kAvatar = 'bgm_avatar';
  static const _kAutoSync = 'auto_sync';
  static const _kLastSync = 'last_sync';
  static const _kGridColumns = 'grid_columns';
  static const _kHomeLayout = 'home_layout';
  static const _kOnboardingDone = 'onboarding_done';
  static const _kCustomAccent = 'custom_accent';
  static const _kUseDynamicColor = 'use_dynamic_color';

  @override
  AppSettings build() {
    final prefs = ref.watch(sharedPrefsProvider);
    final lastSync = prefs.getInt(_kLastSync);
    final layoutName = prefs.getString(_kHomeLayout);
    return AppSettings(
      themeMode: AppThemeMode.fromName(prefs.getString(_kThemeMode)),
      accent: AppAccent.values.firstWhere(
        (e) => e.name == prefs.getString(_kAccent),
        orElse: () => AppAccent.sakura,
      ),
      token: prefs.getString(_kToken),
      username: prefs.getString(_kUsername),
      nickname: prefs.getString(_kNickname),
      avatar: prefs.getString(_kAvatar),
      autoSync: prefs.getBool(_kAutoSync) ?? false,
      lastSyncAt: lastSync == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(lastSync),
      homeLayout: layoutName == null
          ? HomeLayout.fromColumns(prefs.getInt(_kGridColumns))
          : HomeLayout.fromName(layoutName),
      onboardingDone: prefs.getBool(_kOnboardingDone) ?? false,
      customAccent: prefs.getInt(_kCustomAccent) == null
          ? null
          : Color(prefs.getInt(_kCustomAccent)!),
      useDynamicColor: prefs.getBool(_kUseDynamicColor) ?? false,
    );
  }

  SharedPreferences get _prefs => ref.read(sharedPrefsProvider);

  Future<void> setThemeMode(AppThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    await _prefs.setString(_kThemeMode, mode.name);
  }

  /// 选择预设主题色（会清除自选颜色）
  Future<void> setAccent(AppAccent accent) async {
    state = state.copyWith(accent: accent, clearCustomAccent: true);
    await _prefs.setString(_kAccent, accent.name);
    await _prefs.remove(_kCustomAccent);
  }

  /// 使用自选颜色
  Future<void> setCustomAccent(Color color) async {
    state = state.copyWith(customAccent: color);
    await _prefs.setInt(_kCustomAccent, color.toARGB32());
  }

  /// 跟随系统动态取色
  Future<void> setUseDynamicColor(bool value) async {
    state = state.copyWith(useDynamicColor: value);
    await _prefs.setBool(_kUseDynamicColor, value);
  }

  Future<void> setHomeLayout(HomeLayout layout) async {
    state = state.copyWith(homeLayout: layout);
    await _prefs.setString(_kHomeLayout, layout.name);
  }

  Future<void> setAutoSync(bool value) async {
    state = state.copyWith(autoSync: value);
    await _prefs.setBool(_kAutoSync, value);
  }

  /// 引导结束（或跳过）
  Future<void> completeOnboarding() async {
    if (state.onboardingDone) return;
    state = state.copyWith(onboardingDone: true);
    await _prefs.setBool(_kOnboardingDone, true);
  }

  /// 重新查看引导
  Future<void> resetOnboarding() async {
    state = state.copyWith(onboardingDone: false);
    await _prefs.setBool(_kOnboardingDone, false);
  }

  Future<void> saveAccount(BgmUser user, String token) async {
    state = state.copyWith(
      token: token,
      username: user.username,
      nickname: user.nickname,
      avatar: user.avatar,
    );
    await _prefs.setString(_kToken, token);
    await _prefs.setString(_kUsername, user.username);
    await _prefs.setString(_kNickname, user.nickname);
    if (user.avatar != null) {
      await _prefs.setString(_kAvatar, user.avatar!);
    }
  }

  Future<void> logout() async {
    state = state.copyWith(clearToken: true);
    await _prefs.remove(_kToken);
    await _prefs.remove(_kUsername);
    await _prefs.remove(_kNickname);
    await _prefs.remove(_kAvatar);
  }

  Future<void> markSynced() async {
    final now = DateTime.now();
    state = state.copyWith(lastSyncAt: now);
    await _prefs.setInt(_kLastSync, now.millisecondsSinceEpoch);
  }
}

final settingsProvider =
    NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

// ------------------------- 番剧 -------------------------

class LibraryController extends AsyncNotifier<List<WatchRecord>> {
  @override
  Future<List<WatchRecord>> build() async {
    return ref.watch(repositoryProvider).loadRecords();
  }

  LibraryRepository get _repo => ref.read(repositoryProvider);

  Future<void> _reload() async {
    state = AsyncValue.data(await _repo.loadRecords());
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(_repo.loadRecords);
  }

  Future<WatchRecord?> addSubject(
    BgmSubject subject, {
    WatchStatus status = WatchStatus.doing,
  }) async {
    final record = await _repo.addFromSubject(subject, status: status);
    await _reload();
    return record;
  }

  Future<void> remove(int subjectId) async {
    await _repo.removeRecord(subjectId);
    await _reload();
  }

  Future<WatchRecord?> updateRecord(
    int subjectId, {
    WatchStatus? status,
    int? myRate,
    String? myComment,
    List<String>? myTags,
    bool? isPrivate,
  }) async {
    final record = await _repo.updateRecord(
      subjectId,
      status: status,
      myRate: myRate,
      myComment: myComment,
      myTags: myTags,
      isPrivate: isPrivate,
    );
    await _reload();
    return record;
  }

  Future<WatchRecord?> watchNext(int subjectId) async {
    final record = await _repo.watchNext(subjectId);
    await _reload();
    ref.invalidate(episodesProvider(subjectId));
    return record;
  }

  Future<WatchRecord?> setEpisodeWatched(
    int subjectId,
    int episodeId,
    bool watched,
  ) async {
    final record = await _repo.setEpisodeWatched(subjectId, episodeId, watched);
    await _reload();
    ref.invalidate(episodesProvider(subjectId));
    return record;
  }

  Future<WatchRecord?> watchUpTo(int subjectId, double sort) async {
    final record = await _repo.watchUpTo(subjectId, sort);
    await _reload();
    ref.invalidate(episodesProvider(subjectId));
    return record;
  }

  /// 直接把进度设为「已看到第 N 集」（N 为正篇序号，1 起）
  ///
  /// 大于 N 的章节取消已看标记，小于等于 N 的补上。
  Future<WatchRecord?> setProgressTo(int subjectId, int count) async {
    final record = await _repo.setProgressTo(subjectId, count);
    await _reload();
    ref.invalidate(episodesProvider(subjectId));
    return record;
  }

  Future<WatchRecord?> setAllWatched(int subjectId, bool watched) async {
    final record = await _repo.setAllWatched(subjectId, watched);
    await _reload();
    ref.invalidate(episodesProvider(subjectId));
    return record;
  }

  Future<void> ensureEpisodes(int subjectId, {bool force = false}) async {
    await _repo.ensureEpisodes(subjectId, force: force);
    ref.invalidate(episodesProvider(subjectId));
  }

  Future<WatchRecord?> refreshMetadata(int subjectId) async {
    final record = await _repo.refreshMetadata(subjectId);
    await _reload();
    ref.invalidate(episodesProvider(subjectId));
    return record;
  }

  Future<void> loadSampleData() async {
    await _repo.loadSampleData();
    await _reload();
    ref.invalidate(logsProvider);
  }

  Future<String> exportBackup() => _repo.exportBackup();

  Future<void> importBackup(String json) async {
    await _repo.importBackup(json);
    await _reload();
    ref.invalidate(logsProvider);
    ref.invalidate(episodesProvider);
  }

  Future<void> clearAll() async {
    await _repo.clearAll();
    await _reload();
    ref.invalidate(logsProvider);
    ref.invalidate(episodesProvider);
  }
}

final libraryProvider =
    AsyncNotifierProvider<LibraryController, List<WatchRecord>>(
  LibraryController.new,
);

/// 某条目的章节列表
final episodesProvider =
    FutureProvider.family<List<EpisodeRecord>, int>((ref, subjectId) async {
  return ref.watch(repositoryProvider).getEpisodes(subjectId);
});

/// 观看流水
final logsProvider = FutureProvider<List<WatchLog>>((ref) async {
  return ref.watch(repositoryProvider).loadLogs();
});

// ------------------------- 搜索 -------------------------

class SearchState {
  const SearchState({
    this.query = '',
    this.results = const [],
    this.isLoading = false,
    this.error,
    this.types = const [2],
    this.hasSearched = false,
  });

  final String query;
  final List<BgmSubject> results;
  final bool isLoading;
  final String? error;
  final List<int> types;
  final bool hasSearched;

  SearchState copyWith({
    String? query,
    List<BgmSubject>? results,
    bool? isLoading,
    String? error,
    bool clearError = false,
    List<int>? types,
    bool? hasSearched,
  }) {
    return SearchState(
      query: query ?? this.query,
      results: results ?? this.results,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      types: types ?? this.types,
      hasSearched: hasSearched ?? this.hasSearched,
    );
  }
}

class SearchController extends Notifier<SearchState> {
  @override
  SearchState build() => const SearchState();

  Future<void> search(String keyword, {List<int>? types}) async {
    final trimmed = keyword.trim();
    final useTypes = types ?? state.types;
    if (trimmed.isEmpty) {
      state = state.copyWith(
        query: '',
        results: const [],
        hasSearched: false,
        clearError: true,
      );
      return;
    }
    state = state.copyWith(
      query: trimmed,
      types: useTypes,
      isLoading: true,
      clearError: true,
    );
    try {
      final results = await ref
          .read(apiProvider)
          .searchSubjects(keyword: trimmed, types: useTypes);
      state = state.copyWith(
        results: results,
        isLoading: false,
        hasSearched: true,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        hasSearched: true,
        error: e.toString(),
      );
    }
  }

  void setTypes(List<int> types) {
    state = state.copyWith(types: types);
    if (state.query.isNotEmpty) {
      search(state.query, types: types);
    }
  }

  void clear() {
    state = const SearchState();
  }
}

final searchProvider =
    NotifierProvider<SearchController, SearchState>(SearchController.new);

// ------------------------- 周表 -------------------------

const String _kCalendarCache = 'calendar_cache';
const String _kCalendarCacheAt = 'calendar_cache_at';

/// 每日放送（周表），联网失败时回退到本地缓存
final calendarProvider = FutureProvider<List<CalendarDay>>((ref) async {
  final prefs = ref.watch(sharedPrefsProvider);
  final api = ref.watch(apiProvider);
  try {
    final days = await api.getCalendar();
    if (days.isNotEmpty) {
      await prefs.setString(
        _kCalendarCache,
        jsonEncode([for (final d in days) d.toCacheJson()]),
      );
      await prefs.setInt(
        _kCalendarCacheAt,
        DateTime.now().millisecondsSinceEpoch,
      );
    }
    return days;
  } catch (e) {
    final cached = prefs.getString(_kCalendarCache);
    if (cached != null) {
      try {
        final decoded = jsonDecode(cached);
        if (decoded is List) {
          final days = decoded
              .whereType<Map<String, dynamic>>()
              .map(CalendarDay.fromJson)
              .toList();
          if (days.isNotEmpty) return days;
        }
      } catch (_) {
        // 缓存损坏则忽略
      }
    }
    rethrow;
  }
});

// ------------------------- 同步 -------------------------

class SyncStatus {
  const SyncStatus({
    this.isSyncing = false,
    this.progress,
    this.lastResult,
    this.error,
  });

  final bool isSyncing;
  final SyncProgress? progress;
  final SyncResult? lastResult;
  final String? error;

  SyncStatus copyWith({
    bool? isSyncing,
    SyncProgress? progress,
    SyncResult? lastResult,
    String? error,
    bool clearError = false,
  }) {
    return SyncStatus(
      isSyncing: isSyncing ?? this.isSyncing,
      progress: progress ?? this.progress,
      lastResult: lastResult ?? this.lastResult,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class SyncController extends Notifier<SyncStatus> {
  @override
  SyncStatus build() => const SyncStatus();

  /// 用 Token 登录
  Future<bool> login(String token) async {
    final api = ref.read(apiProvider);
    api.token = token;
    try {
      final user = await api.getMe();
      await ref.read(settingsProvider.notifier).saveAccount(user, token.trim());
      return true;
    } catch (e) {
      api.token = ref.read(settingsProvider).token;
      state = state.copyWith(error: e.toString());
      return false;
    }
  }

  Future<void> logout() async {
    await ref.read(settingsProvider.notifier).logout();
    state = const SyncStatus();
  }

  Future<SyncResult?> syncAll() async {
    final settings = ref.read(settingsProvider);
    if (!settings.isLoggedIn || settings.username == null) {
      state = state.copyWith(error: '请先登录 Bangumi 账号');
      return null;
    }
    state = state.copyWith(isSyncing: true, clearError: true);
    try {
      final result = await ref.read(syncServiceProvider).syncAll(
            username: settings.username!,
            onProgress: (p) {
              state = state.copyWith(progress: p);
            },
          );
      await ref.read(settingsProvider.notifier).markSynced();
      await ref.read(libraryProvider.notifier).refresh();
      ref.invalidate(logsProvider);
      state = state.copyWith(isSyncing: false, lastResult: result);
      return result;
    } catch (e) {
      state = state.copyWith(isSyncing: false, error: e.toString());
      return null;
    }
  }

  Future<SyncResult?> pushOnly() async {
    final settings = ref.read(settingsProvider);
    if (!settings.isLoggedIn) {
      state = state.copyWith(error: '请先登录 Bangumi 账号');
      return null;
    }
    state = state.copyWith(isSyncing: true, clearError: true);
    try {
      final result = await ref.read(syncServiceProvider).push(
            onProgress: (p) => state = state.copyWith(progress: p),
          );
      await ref.read(settingsProvider.notifier).markSynced();
      await ref.read(libraryProvider.notifier).refresh();
      state = state.copyWith(isSyncing: false, lastResult: result);
      return result;
    } catch (e) {
      state = state.copyWith(isSyncing: false, error: e.toString());
      return null;
    }
  }

  Future<SyncResult?> pullOnly() async {
    final settings = ref.read(settingsProvider);
    if (!settings.isLoggedIn || settings.username == null) {
      state = state.copyWith(error: '请先登录 Bangumi 账号');
      return null;
    }
    state = state.copyWith(isSyncing: true, clearError: true);
    try {
      final result = await ref.read(syncServiceProvider).pull(
            username: settings.username!,
            onProgress: (p) => state = state.copyWith(progress: p),
          );
      await ref.read(settingsProvider.notifier).markSynced();
      await ref.read(libraryProvider.notifier).refresh();
      ref.invalidate(logsProvider);
      state = state.copyWith(isSyncing: false, lastResult: result);
      return result;
    } catch (e) {
      state = state.copyWith(isSyncing: false, error: e.toString());
      return null;
    }
  }
}

final syncProvider =
    NotifierProvider<SyncController, SyncStatus>(SyncController.new);

// ------------------------- 统计 -------------------------

class LibraryStats {
  const LibraryStats({
    required this.totalRecords,
    required this.totalWatchedEpisodes,
    required this.totalMinutes,
    required this.statusCount,
    required this.rateDistribution,
    required this.dailyCount,
    required this.streak,
    required this.thisWeekEpisodes,
    required this.thisMonthEpisodes,
  });

  final int totalRecords;
  final int totalWatchedEpisodes;
  final int totalMinutes;
  final Map<WatchStatus, int> statusCount;
  final Map<int, int> rateDistribution;

  /// 最近 28 天每天观看集数（key 为日期）
  final Map<DateTime, int> dailyCount;
  final int streak;
  final int thisWeekEpisodes;
  final int thisMonthEpisodes;

  static const LibraryStats empty = LibraryStats(
    totalRecords: 0,
    totalWatchedEpisodes: 0,
    totalMinutes: 0,
    statusCount: {},
    rateDistribution: {},
    dailyCount: {},
    streak: 0,
    thisWeekEpisodes: 0,
    thisMonthEpisodes: 0,
  );
}

final statsProvider = Provider<LibraryStats>((ref) {
  final records = ref.watch(libraryProvider).value ?? const [];
  final logs = ref.watch(logsProvider).value ?? const [];

  final statusCount = <WatchStatus, int>{};
  final rateDistribution = <int, int>{};
  var watched = 0;
  var minutes = 0;

  for (final r in records) {
    statusCount[r.status] = (statusCount[r.status] ?? 0) + 1;
    if (r.myRate > 0) {
      rateDistribution[r.myRate] = (rateDistribution[r.myRate] ?? 0) + 1;
    }
    watched += r.watchedEpisodes;
    minutes += r.watchedEpisodes * 24;
  }

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final daily = <DateTime, int>{};
  for (var i = 27; i >= 0; i--) {
    daily[today.subtract(Duration(days: i))] = 0;
  }

  var thisWeek = 0;
  var thisMonth = 0;
  final weekStart = today.subtract(Duration(days: today.weekday - 1));
  for (final log in logs) {
    if (!log.isWatch) continue;
    final day = DateTime(
      log.watchedAt.year,
      log.watchedAt.month,
      log.watchedAt.day,
    );
    if (daily.containsKey(day)) {
      daily[day] = daily[day]! + 1;
    }
    if (!day.isBefore(weekStart)) thisWeek++;
    if (day.year == now.year && day.month == now.month) thisMonth++;
  }

  // 连续观看天数
  var streak = 0;
  var cursor = today;
  while (true) {
    final count = daily[cursor] ?? 0;
    if (count > 0) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    } else {
      if (cursor == today) {
        cursor = cursor.subtract(const Duration(days: 1));
        final yesterdayCount = daily[cursor] ?? 0;
        if (yesterdayCount > 0) {
          streak++;
          cursor = cursor.subtract(const Duration(days: 1));
          continue;
        }
      }
      break;
    }
  }

  return LibraryStats(
    totalRecords: records.length,
    totalWatchedEpisodes: watched,
    totalMinutes: minutes,
    statusCount: statusCount,
    rateDistribution: rateDistribution,
    dailyCount: daily,
    streak: streak,
    thisWeekEpisodes: thisWeek,
    thisMonthEpisodes: thisMonth,
  );
});
