import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../crashlytics/crashlytics_service.dart';

part 'theme_provider.g.dart';

/// 앱 테마 모드를 관리하는 [AsyncNotifier].
///
/// [SharedPreferences]로 사용자 선호를 영속화한다. [build]는
/// 저장된 [ThemeMode] 인덱스를 비동기로 복원한 뒤에만 resolve 하며,
/// 복원 I/O 가 실패하거나 인덱스가 유효하지 않으면 [ThemeMode.system]
/// 으로 fallback 한 뒤 디버그 로그를 남긴다.
///
/// fire-and-forget 패턴을 제거하여 에러 경로가 [AsyncValue.error] 로
/// 노출 가능하도록 한다. UI 단(`App` / `_ThemeToggleSection`) 은
/// `.value ?? ThemeMode.system` 또는 `.maybeWhen` 패턴으로 해석한다.
@Riverpod(keepAlive: true)
class ThemeNotifier extends _$ThemeNotifier {
  static const _key = 'theme_mode';

  @override
  Future<ThemeMode> build() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final index = prefs.getInt(_key);
      if (index == null || index < 0 || index >= ThemeMode.values.length) {
        return ThemeMode.system;
      }
      return ThemeMode.values[index];
    } on Object catch (e, st) {
      // Error 계열(플랫폼 채널 디코딩 TypeError 등) 도 Crashlytics 로 보낸다.
      // WR-05: debugPrint 는 release 에서 제거되지 않으므로 kDebugMode 로 가둔다.
      if (kDebugMode) {
        debugPrint('theme_load failed: $e\n$st');
      }
      // WR-04: async gap 이후의 ref.read 는 dispose 된 컨테이너에서
      // StateError 를 던져 원래 진단하려던 e 를 대체한다. recordError 자체의
      // 실패는 CrashlyticsService 래퍼가 흡수한다 (WR-01).
      if (!ref.mounted) return ThemeMode.system;
      await ref
          .read(crashlyticsServiceProvider)
          .recordError(e, st, reason: 'theme_load');
      return ThemeMode.system;
    }
  }

  /// 테마 모드를 변경하고 [SharedPreferences]에 영속화한다.
  ///
  /// lossy persistence: UI 는 즉시 [AsyncData] 로 갱신되며, 디스크 쓰기
  /// 실패 시에도 화면 테마는 유지되고 [CrashlyticsService.recordError] 로
  /// stg/prod 환경에 비치명 에러를 기록한다 (dev flavor 는 wrapper 가 자동
  /// no-op).
  ///
  /// 진입 즉시 [future] 를 await 하여 [build] 완료를 보장한다 — 이는 첫
  /// 프레임에서 사용자가 테마를 토글했을 때 뒤늦게 resolve 되는 [build]
  /// 결과가 사용자 선택을 덮어쓰는 race 를 방지한다 (코드 리뷰 MD-01).
  /// [build] 가 실패하여 state 가 [AsyncError] 인 경우에도 사용자 선택을
  /// 적용해 복구 경로를 유지하기 위해 실패를 삼킨다 ([Error] 계열 포함 —
  /// 플랫폼 채널 디코딩 [TypeError] 등이 `on Exception` 을 통과해 UI 단에서
  /// 조용히 사라지던 경로를 막는다).
  Future<void> setThemeMode(ThemeMode mode) async {
    // build() 완료 대기 — 첫 프레임 race 회피 (코드 리뷰 MD-01).
    // build() 가 AsyncError 상태여도 아래 optimistic update 로 복구한다.
    try {
      await future;
    } on Object {
      // build() 실패 경로 — 아래 optimistic update 만으로 복구
    }
    state = AsyncData(mode);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_key, mode.index);
    } on Object catch (e, st) {
      // WR-05: release logcat 출력 방지.
      if (kDebugMode) {
        debugPrint('theme_save failed: $e\n$st');
      }
      // WR-04: async gap 이후 ref.read 가드.
      if (!ref.mounted) return;
      await ref
          .read(crashlyticsServiceProvider)
          .recordError(e, st, reason: 'theme_save');
    }
  }
}
