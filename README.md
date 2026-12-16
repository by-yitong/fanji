# 番迹 · 追番记录 App

本地优先的追番记录应用：封面、简介、评分、章节等资料来自 [Bangumi 番组计划](https://bgm.tv)，观看进度与评价全部保存在本机 SQLite，可随时与 Bangumi 收藏双向同步。

## 功能

- **首次引导**：第一次打开时依次选择首页布局（大海报 / 标准 / 紧凑 / 列表）、主题模式与主题色，并可填入 Bangumi Access Token；整个过程可跳过，之后在「我的 → 重新查看新手引导」重看。
- **番剧**：按「在看 / 想看 / 看过 / 搁置 / 抛弃」筛选，封面海报 + 进度条，支持一键「看一集」、本地搜索、多种排序、四种布局切换，右上角「+」搜索并添加番剧。
- **周表**：按星期查看当天放送的番剧，标记已加入的条目，可一键加入；离线时使用上次缓存。
- **详情**：条目资料、章节网格（点击打勾、长按「看到这一集」）、进度环、我的评分 / 短评 / 标签 / 私密收藏、刷新资料、单条同步、跳转 Bangumi 网页。
- **统计**：条目数、已看集数、观看时长估算、连续观看天数、近 4 周热力图、收藏状态分布、我的评分分布。
- **在线更新**：从 GitHub Release 检查新版本，弹窗内预览 Markdown 更新说明，应用内下载并显示实时进度（百分比、速度、已下载/总量），下载完一键调起系统安装；可忽略某个版本。
- **我的**：Bangumi Access Token 登录、双向 / 仅上传 / 仅下载同步、启动自动同步、主题模式与主题色、首页布局切换、重新查看新手引导、JSON 备份导出与导入、清空数据（需输入确认词）、检查更新。

## 运行

需要 Flutter 3.50+（Dart 3.14+）。

```bash
flutter pub get

# Web 端首次需要生成 SQLite WASM 资源
dart run sqflite_common_ffi_web:setup

flutter run                 # 连接真机 / 模拟器
flutter build apk           # Android
flutter build ios           # iOS
flutter build web           # Web
```

## 同步到 Bangumi

1. 在 <https://next.bgm.tv/demo/access-token> 生成个人 Access Token。
2. 打开 App「我的 → 使用 Access Token 登录」，粘贴 Token（App 会调用 `GET /v0/me` 校验并展示账号信息）。
3. 点击「立即同步」。

同步规则：

- **上传**：对每条本地改动，调用 `POST /v0/users/-/collections/{subject_id}` 写入收藏状态、评分、短评、标签、私密；动画进度通过 `PATCH /v0/users/-/collections/{subject_id}/episodes` 逐集同步（Bangumi 不允许直接改动画条目的 `ep_status`）。
- **下载**：分页拉取 `GET /v0/users/{username}/collections`（动画与三次元），合并到本地；本地有未上传改动时保留本地版本。
- 章节观看状态会按条目拉取并覆盖本地，冲突时以「本地未同步改动优先」处理。

## 使用的 Bangumi 接口

| 用途 | 接口 |
| --- | --- |
| 搜索条目 | `POST /v0/search/subjects` |
| 条目详情 | `GET /v0/subjects/{id}` |
| 章节列表 | `GET /v0/episodes?subject_id=` |
| 当前用户 | `GET /v0/me` |
| 用户收藏 | `GET /v0/users/{username}/collections` |
| 写入收藏 | `POST /v0/users/-/collections/{subject_id}` |
| 章节进度 | `GET/PATCH /v0/users/-/collections/{subject_id}/episodes` |
| 每日放送（周表） | `GET /calendar`（旧版接口，v0 规范中无此接口） |
| 检查更新 | `GET https://api.github.com/repos/{owner}/{repo}/releases` |

请求均携带可识别的 User-Agent，写操作使用 `Authorization: Bearer <token>`。

## 项目结构

```
lib/
  main.dart                     入口：初始化数据库、SharedPreferences、ProviderScope
  core/
    constants.dart              收藏状态、条目类型、同步状态等枚举
    layout.dart                 首页布局枚举（大海报 / 标准 / 紧凑 / 列表）
    theme.dart                  Material 3 主题（浅色 / 深色 / 主题色）
  data/
    bangumi_api.dart            Bangumi API 客户端（Dio）
    db/app_database.dart        SQLite 表结构与数据访问
    db/db_factory*.dart         移动端 sqflite / Web WASM 条件导入
    models/                     Bangumi 模型与本地记录模型
    repository.dart             番剧仓库：本地优先 + 资料补全
    sync_service.dart           与 Bangumi 的双向同步
  state/providers.dart          Riverpod 状态：设置、番剧、搜索、周表、同步、统计
  state/update_provider.dart    在线更新状态机（检查 / 下载 / 安装 / 忽略版本）
  ui/
    shell.dart                  底部导航框架（番剧 / 周表 / 统计 / 我的）
    onboarding/                 首次启动引导
    library/ schedule/ discover/ detail/ stats/ settings/
    update/                     在线更新弹窗（Markdown 说明 + 下载进度）
    widgets/                    封面、徽标、卡片、布局预览、拾色器等通用组件
```

## 本地数据结构

- `records`：番剧记录（条目资料、收藏状态、我的评分 / 短评 / 标签、进度、同步状态）
- `episodes`：章节与观看状态
- `watch_logs`：观看流水（用于统计与连续天数）

## 发版流程（在线更新）

更新检查读取 GitHub 仓库 `by-yitong/fanji` 的 Releases，版本号取自 `pubspec.yaml` 的 `version`。

1. 改 `pubspec.yaml` 的版本号，例如 `version: 1.5.0+15`。
2. 构建：`flutter build apk --release --split-per-abi`。
3. 在 GitHub 仓库打 tag 并创建 Release（tag 形如 `v1.5.0`），把对应架构的 APK 作为附件上传。
4. Release 的正文写 Markdown 更新说明，App 更新弹窗会直接渲染它。

App 会按设备 ABI（`arm64-v8a` → `armeabi-v7a` → `x86_64`）自动挑选安装包；找不到对应架构时退回名称含 `universal` / `fat` 的通用包。正式版之外，预发布（tag 带 `-beta` 等后缀）默认不参与检查。

## 构建说明

- `android/gradle/wrapper/gradle-wrapper.properties` 与 `android/settings.gradle.kts`、`android/build.gradle.kts` 中的仓库地址使用了国内镜像（腾讯 / 阿里），以便在国内网络下拉取依赖；如在境外网络环境构建，可改回 `services.gradle.org` 与 `google()` / `mavenCentral()`。
- Release 构建目前使用 debug 签名，仅用于自行安装体验；正式发布前请在 `android/app/build.gradle.kts` 配置自己的签名。
- `web/sqlite3.wasm` 与 `web/sqflite_sw.js` 是 Web 端 SQLite 的运行时资源，已随仓库提交。

## 说明

- 调试用的示例数据使用负数条目 ID，不会同步到 Bangumi；预览构建时追加 `?demo=1` 载入。
- Web 版受浏览器跨域限制，搜索与同步功能建议在 Android / iOS 上使用；Web 版主要用于界面预览。
- 预览地址追加 `?demo=1` 会自动载入示例数据，`?tab=0..3` 可直达指定标签页，`?subject=<id>` 可直达条目详情，`?onboarding=1&step=0..4` 可直达引导页指定步骤。

## 许可证

[MIT](LICENSE)
