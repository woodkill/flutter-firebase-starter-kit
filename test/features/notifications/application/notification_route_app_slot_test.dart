// 알림 탭 허용 목록에 앱이 경로를 더하는 자리 — 합치기 · 판정 · 배선을 본다.
//
// 킷 시험은 사용자 파일을 고치지 않는다 — 합치는 함수와 판정 함수에 경로를 넘겨
// 「경로를 더한 앱」 을 만든다. 킷 판 사용자 목록은 비어 있어 값 단언만으로는
// 킷 파일이 사용자 목록을 읽지 않게 끊겨도 드러나지 않으므로, 배선은 킷 파일
// 소스 가드(TVY-WIRE-01)로 본다.
import 'package:flutter_starter_kit/core/router/app_routes.dart';
import 'package:flutter_starter_kit/features/notifications/application/notification_route.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/source_text.dart';

/// 킷 허용 목록 파일 경로.
const _kitFilePath =
    'lib/features/notifications/application/notification_route.dart';

/// 경로를 더한 앱의 예시 경로.
const _appRoute = '/notices';

void main() {
  group('알림 허용 목록 자리 (TVY)', () {
    test('TVY-MERGE-01: 앱 경로 하나를 주면 킷 기본 5개 + 그 경로다', () {
      expect(
        buildNotificationRoutableRoutes(appRoutes: const <String>{_appRoute}),
        <String>{...kKitNotificationRoutes, _appRoute},
      );
    });

    test('TVY-MERGE-02: 킷 기본과 겹치는 경로를 줘도 던지지 않고 한 번만 담는다', () {
      expect(
        buildNotificationRoutableRoutes(
          appRoutes: const <String>{AppRoutes.settings},
        ),
        kKitNotificationRoutes,
      );
    });

    test('TVY-MERGE-03: 합친 목록과 허용 목록은 고칠 수 없는 Set 이다', () {
      final Set<String> merged = buildNotificationRoutableRoutes(
        appRoutes: const <String>{_appRoute},
      );
      expect(() => merged.add('/x'), throwsUnsupportedError);
      expect(
        () => kNotificationRoutableRoutes.add('/x'),
        throwsUnsupportedError,
      );
    });

    test('TVY-RESOLVE-01: 더한 경로는 그대로 · 더하지 않은 경로 · query · 외부 URL 은 홈', () {
      final Set<String> allowed = buildNotificationRoutableRoutes(
        appRoutes: const <String>{_appRoute},
      );
      for (final (Object? raw, String expected) in <(Object?, String)>[
        (_appRoute, _appRoute),
        ('/settings', '/settings'),
        ('/other', '/'),
        ('$_appRoute?x=1', '/'),
        ('https://evil$_appRoute', '/'),
        (null, '/'),
      ]) {
        expect(
          resolveNotificationRouteWithin(raw, allowed: allowed),
          expected,
          reason: '$raw',
        );
      }
    });

    test('TVY-WIRE-01: 킷 파일이 사용자 목록을 합치는 함수에 넘기고 판정이 합친 목록을 쓴다', () {
      final String code = stripBlockComments(
        stripSlashComments(readTrackedFile(_kitFilePath)),
      );
      expect(
        RegExp(r'\bappNotificationRoutes\b').allMatches(code).length,
        1,
        reason: '킷 파일 코드에서 사용자 목록을 읽는 자리는 합치는 한 줄뿐이다',
      );
      expect(
        RegExp(
          r'kNotificationRoutableRoutes\s*=\s*buildNotificationRoutableRoutes\(\s*'
          r'appRoutes:\s*appNotificationRoutes\s*,?\s*\)',
        ).allMatches(code).length,
        1,
        reason: '허용 목록은 사용자 목록을 합치는 함수의 결과다',
      );
      expect(
        RegExp(
          r'resolveNotificationRouteWithin\(\s*raw\s*,\s*'
          r'allowed:\s*kNotificationRoutableRoutes\s*,?\s*\)',
        ).allMatches(code).length,
        1,
        reason: 'resolveNotificationRoute 는 합친 허용 목록으로 판정한다',
      );
    });
  });
}
