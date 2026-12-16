import 'package:bangumi_log/core/version.dart';
import 'package:bangumi_log/data/models/release_models.dart';
import 'package:bangumi_log/state/update_provider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppVersion 解析', () {
    test('常见写法都能解析', () {
      expect(AppVersion.tryParse('1.2.3').toString(), '1.2.3');
      expect(AppVersion.tryParse('v1.2.3').toString(), '1.2.3');
      expect(AppVersion.tryParse('V2.0.0').toString(), '2.0.0');
      expect(AppVersion.tryParse('1.2').toString(), '1.2.0');
      expect(AppVersion.tryParse('3').toString(), '3.0.0');
      expect(AppVersion.tryParse('1.2.3+4').toString(), '1.2.3+4');
      expect(AppVersion.tryParse(' 1.2.3 ').toString(), '1.2.3');
    });

    test('预发布后缀按正式版比较', () {
      final version = AppVersion.tryParse('v1.3.0-beta.1');
      expect(version?.shortText, '1.3.0');
      expect(AppVersion.isPrerelease('v1.3.0-beta.1'), isTrue);
      expect(AppVersion.isPrerelease('v1.3.0'), isFalse);
      expect(AppVersion.isPrerelease('v1.3.0+5'), isFalse);
    });

    test('非法输入返回 null', () {
      expect(AppVersion.tryParse(null), isNull);
      expect(AppVersion.tryParse(''), isNull);
      expect(AppVersion.tryParse('abc'), isNull);
      expect(AppVersion.tryParse('1.x.3'), isNull);
      expect(AppVersion.tryParse('v'), isNull);
    });

    test('比较顺序正确', () {
      final a = AppVersion.tryParse('1.2.3')!;
      final b = AppVersion.tryParse('1.10.0')!;
      final c = AppVersion.tryParse('2.0.0')!;
      expect(b > a, isTrue, reason: '次版本号按数字比较而非字符串');
      expect(c > b, isTrue);
      expect(a < b, isTrue);
      expect(a >= AppVersion.tryParse('1.2.3')!, isTrue);
      expect(a == AppVersion.tryParse('v1.2.3')!, isTrue);
      expect(AppVersion.tryParse('1.2.3+2')! > a, isTrue);
    });
  });

  group('ReleaseInfo 解析', () {
    Map<String, dynamic> sample({
      String tag = 'v1.4.0',
      bool prerelease = false,
      bool draft = false,
      List<Map<String, dynamic>>? assets,
    }) {
      return {
        'tag_name': tag,
        'name': '番迹 1.4.0',
        'body': '## 更新内容\n\n- 新增在线更新\n- 修复若干问题',
        'html_url': 'https://github.com/by-yitong/fanji/releases/tag/$tag',
        'published_at': '2026-12-17T06:00:00Z',
        'prerelease': prerelease,
        'draft': draft,
        'assets': assets ??
            [
              {
                'name': 'fanji-arm64-v8a.apk',
                'browser_download_url':
                    'https://github.com/by-yitong/fanji/releases/download/$tag/fanji-arm64-v8a.apk',
                'size': 22216704,
                'content_type': 'application/vnd.android.package-archive',
              },
              {
                'name': 'fanji-armeabi-v7a.apk',
                'browser_download_url':
                    'https://github.com/by-yitong/fanji/releases/download/$tag/fanji-armeabi-v7a.apk',
                'size': 19800000,
              },
            ],
      };
    }

    test('字段解析完整', () {
      final release = ReleaseInfo.fromJson(sample())!;
      expect(release.tagName, 'v1.4.0');
      expect(release.version?.shortText, '1.4.0');
      expect(release.displayTitle, '番迹 1.4.0');
      expect(release.body.contains('新增在线更新'), isTrue);
      expect(release.dateText, isNotEmpty);
      expect(release.prerelease, isFalse);
      expect(release.apkAssets.length, 2);
    });

    test('缺少 tag 返回 null', () {
      expect(ReleaseInfo.fromJson({'name': 'x'}), isNull);
      expect(ReleaseInfo.fromJson({'tag_name': ''}), isNull);
    });

    test('名称为空时用 tag 作为标题', () {
      final json = sample()..['name'] = '  ';
      expect(ReleaseInfo.fromJson(json)!.displayTitle, 'v1.4.0');
    });

    test('按 ABI 选择安装包', () {
      final release = ReleaseInfo.fromJson(sample())!;
      expect(
        release.pickApk(['arm64-v8a'])?.name,
        'fanji-arm64-v8a.apk',
      );
      expect(
        release.pickApk(['armeabi-v7a'])?.name,
        'fanji-armeabi-v7a.apk',
      );
      // 设备 ABI 都不匹配时退回第一个 APK
      expect(release.pickApk(['x86_64'])?.name, 'fanji-arm64-v8a.apk');
    });

    test('没有匹配 ABI 时优先选通用包', () {
      final json = sample(
        assets: [
          {
            'name': 'fanji-x86_64.apk',
            'browser_download_url': 'https://example.com/a.apk',
            'size': 100,
          },
          {
            'name': 'fanji-universal.apk',
            'browser_download_url': 'https://example.com/b.apk',
            'size': 200,
          },
        ],
      );
      final release = ReleaseInfo.fromJson(json)!;
      expect(release.pickApk(['arm64-v8a'])?.name, 'fanji-universal.apk');
    });

    test('没有 APK 时返回 null', () {
      final json = sample(
        assets: [
          {
            'name': 'notes.txt',
            'browser_download_url': 'https://example.com/n.txt',
            'size': 10,
          },
        ],
      );
      expect(ReleaseInfo.fromJson(json)!.pickApk(['arm64-v8a']), isNull);
    });

    test('附件大小文本可读', () {
      const asset = ReleaseAsset(
        name: 'a.apk',
        downloadUrl: 'https://example.com/a.apk',
        size: 22216704,
      );
      expect(asset.sizeText, '21.2 MB');
      expect(asset.isApk, isTrue);
    });
  });

  group('UpdateState', () {
    test('进度与文案', () {
      const state = UpdateState(
        phase: UpdatePhase.downloading,
        downloaded: 11108352,
        total: 22216704,
        speed: 2097152,
      );
      expect(state.progress, closeTo(0.5, 0.01));
      expect(state.progressText, '50%');
      expect(state.speedText, '2.0 MB/s');
      expect(state.sizeText, '10.6 MB / 21.2 MB');
    });

    test('总大小未知时进度为 null', () {
      const state = UpdateState(
        phase: UpdatePhase.downloading,
        downloaded: 1024,
        total: -1,
      );
      expect(state.progress, isNull);
      expect(state.progressText, '1.0 KB');
    });

    test('忽略标记只在同一 tag 上生效', () {
      const release = ReleaseInfo(
        tagName: 'v1.4.0',
        name: '',
        body: '',
        htmlUrl: '',
        assets: [],
      );
      const ignored = UpdateState(
        phase: UpdatePhase.available,
        release: release,
        ignoredTag: 'v1.4.0',
      );
      expect(ignored.isIgnored, isTrue);
      expect(ignored.hasUpdate, isFalse);

      const notIgnored = UpdateState(
        phase: UpdatePhase.available,
        release: release,
        ignoredTag: 'v1.3.0',
      );
      expect(notIgnored.isIgnored, isFalse);
      expect(notIgnored.hasUpdate, isTrue);
    });

    test('copyWith 能清空 release 与 filePath', () {
      const state = UpdateState(
        phase: UpdatePhase.ready,
        filePath: '/tmp/a.apk',
        error: 'boom',
      );
      final next = state.copyWith(
        phase: UpdatePhase.idle,
        clearRelease: true,
        clearFilePath: true,
        clearError: true,
      );
      expect(next.release, isNull);
      expect(next.filePath, isNull);
      expect(next.error, isNull);
      expect(next.phase, UpdatePhase.idle);
    });
  });
}
