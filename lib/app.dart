import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/l10n/app_title.dart';
import 'core/providers/locale_provider.dart';
import 'core/providers/theme_provider.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_system_bars.dart';
import 'core/theme/app_theme.dart';
import 'features/app_block/presentation/app_block_overlay.dart';
import 'features/app_block/presentation/app_block_slot.dart';
import 'features/auth/presentation/_widgets/session_ending_overlay.dart';
import 'features/notifications/application/notification_settings_notifier.dart';
import 'features/notifications/application/notification_tap_handler.dart';
import 'l10n/generated/app_localizations.dart';
import 'shared/widgets/legacy_material_bridge.dart';

/// 앱의 루트 위젯.
///
/// [MaterialApp.router]를 구성하고, [ThemeNotifier]로 테마 모드를,
/// [LocaleNotifier]로 앱 로케일을, [GoRouter]로 라우팅을 관리한다.
/// `builder` 에 [SessionEndingOverlay] 를 한 번 두어, 로그아웃 · 회원탈퇴
/// 마무리 동안 어느 화면 · 다이얼로그 위에서든 진행 오버레이가 덮이게 한다.
///
/// 그 바깥에 [AppBlockOverlay] 를 두어, 앱이 돌려준 막는 화면이 진행 오버레이를
/// 포함한 모든 화면 위에 덮이게 한다(킷 판은 막지 않는다).
class App extends ConsumerWidget {
  /// 앱의 루트 위젯을 생성한다.
  const App({this.appBlockScreenBuilder, super.key});

  /// 막는 화면 함수 — null 이면 사용자 파일의 `buildAppBlockScreen` 이다(`App`
  /// 을 그리는 킷 시험은 「없음」 함수를 넘긴다).
  final AppBlockScreenBuilder? appBlockScreenBuilder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // ThemeNotifier 가 AsyncNotifier 로 전환됨에 따라 AsyncValue<ThemeMode>
    // 를 반환한다. SharedPreferences 복원 전(loading) 또는 실패(error)
    // 시에는 ThemeMode.system 으로 fallback 한다.
    //
    // loading 과 error 를 `orElse` 한 팔로 합치면 error 가 텔레메트리 없이
    // 삼켜진다 (사용자 저장 테마가 영구히 무시되는데 로그도 남지 않는다).
    // error arm 을 분리해 최소한 관측 가능하게 둔다.
    final themeMode = ref
        .watch(themeProvider)
        .when(
          data: (mode) => mode,
          loading: () => ThemeMode.system,
          error: (e, st) {
            if (kDebugMode) {
              debugPrint('theme resolve failed: $e\n$st');
            }
            return ThemeMode.system;
          },
        );
    final locale = ref.watch(localeProvider);
    final router = ref.watch(appRouterProvider);
    // Phase 17 D-32 — 앱 시작 동기화 · keepAlive notifier 활성화(재빌드 0).
    // listen 은 값이 바뀌어도 App 을 다시 그리지 않는다 — 알림 notifier 가
    // 앱 시작 때 OS 권한 · opt-in 을 읽고 토큰 문서를 맞추게 깨우기만 한다.
    ref.listen<AsyncValue<bool>>(notificationSettingsProvider, (_, _) {});
    // Phase 17 D-01 · D-04 — 알림 수신 표시 · 탭 경로 핸들러 활성화(재빌드 0).
    ref.listen(notificationTapHandlerProvider, (previous, next) {});
    // Phase 17.5 D-06 — 테마 seed = 브랜드 원색 — config `brandColor`(결과
    // 페이지 · 메일 · 알림 색과 같은 값). 비었거나 형식이 틀리면
    // `AppTheme.seedColor` 로 동작한다.
    final Color seed = AppTheme.brandColor;

    return MaterialApp.router(
      // 앱 제목은 OS 최근 앱 화면(task description) · 접근성에 나온다 — 앱
      // 언어의 ARB `appTitle` 이고, config 이름이 flavor 접미사로 끝나면 같은
      // 접미사를 붙인다. `onGenerateTitle` 은 BuildContext 를 주므로 l10n
      // 접근이 가능하다. 홈 AppBar 와 같은 함수를 쓴다.
      onGenerateTitle: (context) =>
          resolveAppTitle(AppLocalizations.of(context)),
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(seedColor: seed),
      darkTheme: AppTheme.dark(seedColor: seed),
      // iOS 13 이상 · Android 14(API 34) 이상에서 OS 의 대비 설정을 높이면
      // 같은 시드의 대비 1.0 팔레트를 쓴다.
      // 대비 값은 SDK 문서의 -1.0 ~ 1.0 꼴 그대로 소수로 적는다.
      // ignore: prefer_int_literals
      highContrastTheme: AppTheme.light(seedColor: seed, contrastLevel: 1.0),
      // 다크도 같은 까닭으로 대비 값을 소수로 적는다.
      // ignore: prefer_int_literals
      highContrastDarkTheme: AppTheme.dark(seedColor: seed, contrastLevel: 1.0),
      themeMode: themeMode,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
      // quick 261011-e6c — Navigator 위에 진행 오버레이를 한 번만 얹는다.
      // 진행 중이 아닐 때는 child 를 같은 크기 제약으로 그대로 그린다.
      // 그 바깥을 내비게이션 바 기본 값 영역이 감싸 스플래시가 바꾼 값을 되돌린다.
      // 막는 화면 덮개는 진행 오버레이 바깥이라 막는 화면이 늘 맨 위다.
      builder: (context, child) => LegacyMaterialBridge(
        child: AppSystemBarsRegion(
          child: AppBlockOverlay(
            screenBuilder: appBlockScreenBuilder,
            child: SessionEndingOverlay(
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
  }
}
