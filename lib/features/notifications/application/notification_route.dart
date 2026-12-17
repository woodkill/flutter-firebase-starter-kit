import '../../../core/router/app_routes.dart';
import 'app_notification_routes.dart';

/// 알림 채널 id (Phase 17 D-01 · UI-SPEC §(O)).
///
/// Android manifest 의 `default_notification_channel_id` 와 같은 값이다 —
/// 백그라운드 · 종료 상태 FCM 알림과 포그라운드 로컬 알림이 한 채널로 모여
/// 같은 모양으로 보인다. 바꾸면 manifest meta-data 도 함께 바꿔야 한다.
const String kNotificationChannelId = 'general';

/// 알림 탭으로 열 수 있는 킷 기본 화면 경로다 — 앱은 이 목록을 뺄 수 없다.
///
/// 흐름 진입 전용 화면(스플래시 · 온보딩 · 로그인 · 가입 · 이메일 로그인 ·
/// 비밀번호 찾기 · 이메일 인증 · 탈퇴 진행)은 앞 단계 상태 없이 열면 안 되므로
/// 넣지 않는다 — 알림 payload 는 서버(콘솔 운영자)가 보낸 값이라 앱 탐색을
/// 결정하는 신뢰 경계다(open redirect 방어).
const Set<String> kKitNotificationRoutes = <String>{
  AppRoutes.home,
  AppRoutes.settings,
  AppRoutes.account,
  AppRoutes.termsService,
  AppRoutes.termsPrivacy,
};

/// 알림 탭으로 열 수 있는 화면 경로 허용 목록이다 — 킷 기본 + 앱이 더한 경로.
///
/// [kKitNotificationRoutes] 에 사용자 파일 `app_notification_routes.dart` 의
/// [appNotificationRoutes] 를 합친다. 앱이 더하는 새 화면은 홈(또는 앱 안
/// 부모) GoRoute 의 `routes` 안에 둔다 — 최상위에 두면 알림으로 열었을 때
/// 「뒤로」 가 없고 홈 리스너가 트리에서 빠지므로
/// `test/core/router/app_router_nesting_test.dart` 의 T-172-ROUTER-01 이
/// 고치는 법과 함께 실패한다(docs/guide.md 「홈 화면 바꾸기」 ④).
final Set<String> kNotificationRoutableRoutes = buildNotificationRoutableRoutes(
  appRoutes: appNotificationRoutes,
);

/// 킷 기본 경로와 [appRoutes] 를 합친 고칠 수 없는 허용 목록을 만든다.
///
/// 실행 때 합치므로 앱이 킷 기본과 같은 경로를 적어도 오류 없이 한 번만 담긴다.
Set<String> buildNotificationRoutableRoutes({required Set<String> appRoutes}) =>
    Set<String>.unmodifiable(<String>{...kKitNotificationRoutes, ...appRoutes});

/// 알림 payload 의 route 값을 이동할 경로로 판정한다.
///
/// [raw] 가 [kNotificationRoutableRoutes] 에 정확히 있는 문자열이면 그대로,
/// 그 밖(없음 · 문자열 아님 · 목록 밖 · 외부 URL)이면 홈([AppRoutes.home])을
/// 돌려준다.
String resolveNotificationRoute(Object? raw) =>
    resolveNotificationRouteWithin(raw, allowed: kNotificationRoutableRoutes);

/// [raw] 가 [allowed] 에 정확히 있는 문자열이면 그대로, 그 밖이면 홈을 돌려준다.
///
/// 문자열 정확 일치로만 비교한다 — query · 경로 변수 · 외부 URL 은 홈이다.
String resolveNotificationRouteWithin(
  Object? raw, {
  required Set<String> allowed,
}) => switch (raw) {
  final String route when allowed.contains(route) => route,
  _ => AppRoutes.home,
};
