// Phase 17.1 Plan 17.1-06 Task 2 — 계정 기능이 계정 정보 화면으로 옮겨 가
//   (D-02 · D-22) 아래 이력의 SS1~SS14 · 16.7 · 16.8 · fp6 · T-17-PHOTO-09
//   그룹은 account_screen_test.dart 로 이전했다. 이 파일에는 T-17-NOTIF-12 와
//   게스트 그룹(T-171-SETTINGS)만 남는다 — 설정 고유 단언(AppBar 제목 · 말단
//   스크롤 · 3버튼 내비 hit-test · heading)은 plan 09 T-171-SETTINGS-17 이 최종
//   설정 화면에서 다시 잠근다.
// Phase 17.1 Plan 17.1-09 Task 1 — 설정 「내 계정」 사본을 지우고(copy → move
//   완료 · D-02) 정식 · 게스트를 한 목록(계정 행 · 일반 · 알림 · 개발자)으로
//   합쳤다. T-171-SETTINGS-11~13(정식 구성 · 계정 행 push · 같은 목록의 알림
//   분기) · T-171-SETTINGS-17(옛 SS1 AppBar 제목 · SS8 360dp 말단 스크롤 · SS10
//   3버튼 내비 hit-test + SafeArea geometry · SS11 heading 계약을 최종 설정
//   화면에서 다시 잠금 — 말단 행 = 목록의 마지막 행(`_findLastRow`) · 킷
//   하네스에서는 데모 행) · T-17-NOTIF-12
//   의 위치 단언을 「알림 섹션이 일반 섹션 아래 · 개발자 위」 로 고쳤다(옛 단언 =
//   계정 연결 아래 · Danger zone 위 — 두 섹션은 계정 화면으로 옮겨 갔다).
// Phase 17.1 Plan 17.1-09 Task 2 — T-171-SETTINGS-14(정식 ko 280 a11y guideline
//   3종) · 15(정식 · 게스트 × ko/en/ja 280×800 넘침 0 · 행 값 maxLines 없음) ·
//   16(계정 화면 경로를 push/go 하는 presentation 파일 = 설정 화면 1개 · D-03).
// T-171-SETTINGS-19 — 앱 고유 묶음 자리: 정식은 알림 섹션 뒤 · 게스트는 「일반」 뒤 ·
//   「개발자」 앞 · release 의 말단 행 = 앱 묶음의 마지막 행 · 행 없는 묶음은
//   heading · 간격 없음.
//
// Phase 16 Plan 16-06 Task 6.2 — SettingsScreen widget test (SS1~SS4).
// Phase 16 Plan 16-11 Task 2 — AccountLinkingSection 삽입 + 회귀 가드 (SS5~SS9).
// Phase 16 Plan 16-16 Task 1 — 3버튼 내비(48dp) inset 회귀 가드 (SS10).
// Phase 16.7 Plan 16.7-05 Task 2 — 내 계정 2행(가입 수단 · 연결된 계정) SS4 재작성
//   + 16.7-S01~S06.
// Phase 16.7 Plan 16.7-11 Task 1 — R1 제목/값 분리(ListTile title/subtitle) 로
//   SS4 · 16.7-S01~S06 재작성.
// Phase 16.8 Plan 16.8-01 Task 1 — 연결된 계정 semantics 가 provider 별 노드
//   (UI-SPEC §Semantics (16.8))로 바뀌어 16.7-S01 · S03 · S04 재작성 + S02 보강.
// Phase 16.8 Plan 16.8-04 Task 1 — 연결된 계정 해제 16.8-S01~S11 (semantics
//   구조 · 3조건 fixture · 탭 → 다이얼로그 → outcome SnackBar · reauth 라우팅 ·
//   CT 분기 · ja 280 SnackBar). 탭 → outcome 케이스는 GoRouter harness
//   (`_pumpSettingsScreenWithRouter`)로 pump 한다 — reauthRequired arm 이
//   `GoRouter.of(context)` 를 그 arm 안에서 해석하기 때문이다.
//
// 검증:
// - SS1 render 정상: AppBar title "Settings" + 계정 section + Danger
//   zone section + 회원탈퇴 ListTile.
// - SS2 Danger zone destructive color: 회원탈퇴 ListTile title color ==
//   Theme.colorScheme.error.
// - SS3 tap → dialog: 회원탈퇴 tap 시 WithdrawalConfirmationDialog 노출.
// - SS4 빈 provider fallback: providerIds==[] · 기록 null 시 가입 수단 행 값 "-" ·
//   연결된 계정 행 값 "None" — 각 행 제목은 따로 한 줄 (Phase 16.7 R1 재작성).
// - SS5 AccountLinkingSection 노출: settingsAccountLinkingSection heading +
//   AccountLinkingSection 위젯 (계정 section 다음, Danger zone 전).
// - SS6 회귀 0: 계정 section (이메일 · 가입 수단 · 연결된 계정 3행) + Danger zone
//   모두 노출.
// - SS7 배치 순서: 계정 section → AccountLinkingSection → DangerZoneSection.
// - SS8 viewport: 360dp ListView scroll — Danger zone (말단) ensureVisible.
// - SS9 모든 소셜 linked: AccountLinkingSection 미노출 + Danger zone 회귀 0.
// - SS10 3버튼 내비(48dp) system inset: ListView 를 끝까지 스크롤해도 회원탈퇴
//   ListTile 이 hit-test 가능하고, 그 bottom 이 `화면 높이 - inset` 이하에
//   머무른다 (G-16-A6-1 회귀 가드 — `3674ec3` 의 SafeArea 를 지킨다).
// - SS11 section heading role·색: "My Account" / "Danger zone" heading 이
//   Theme.textTheme 의 label 계열 role 과 동일 metric 이고 색은 각각
//   onSurfaceVariant / error (UI-REVIEW Top 3 #2·#3).
// - SS12 Danger zone explainer role + chevron 색: explainer 가 body 계열
//   role metric, trailing chevron 이 accent, leading icon·title 은 error 불변.
// - SS13 Danger zone Semantics: 회원탈퇴 ListTile 이 button + 결합 라벨 노출.
// - SS14 계정 연결 heading role·색: "Link an account" heading 이 label 계열
//   role metric + onSurfaceVariant.
// - 16.7-S01 3행 제목/값 semantics — 이메일 · 가입 수단 ListTile 병합 label =
//   '제목\n값' (D-02 R1 · D-09) · 연결된 계정은 제목만 + 해제 버튼 노드
//   (16.8 D-12).
// - 16.7-S02 연결 0개 — 연결 행 값 「None」 · WidgetSpan 0 · 병합 label
//   '제목\n없음' (D-03 · 16.8 UI-SPEC E1 empty).
// - 16.7-S03 기록 null — 가입 수단 값 「-」 · 연결 = 보유 전부 고정 순서 ·
//   전부 일반 텍스트 노드(버튼 0) (D-11 · D-05 · 16.8 D-05).
// - 16.7-S04 연결 행 semantics 무오염 — 보이지 않는 문자 6종 0 (제목 label +
//   해제 버튼 노드 label).
// - 16.7-S05 R1 계약 — 제목 bodySmall + onSurfaceVariant · 값 titleMedium ·
//   행별 maxLines/overflow · ListTile SDK 기본(세 줄 · tile 스타일 · dense ·
//   padding 미지정).
// - 16.7-S06 280dp viewport overflow 0.
// - 16.8-S01 semantics 구조 — ListTile label = 제목만 · 해제 버튼마다 button +
//   tap 노드 · 보이지 않는 문자 · 공백 전용 label 노드 0 (D-12).
// - 16.8-S02 덮어쓰기(D-03 · D-22) — 자격증명 1개면 일반 텍스트 · 탭 no-op.
// - 16.8-S03 가입 수단 기록 null(D-05 로딩 · 읽기 실패 fallback) — 버튼 0 ·
//   같은 보유에 기록이 오면 버튼 6.
// - 16.8-S04 미지 provider 혼재(D-11) · 16.8-S05 1개 · 자격증명 2 — 쉼표 없음.
// - 16.8-S06 취소 no-op · 16.8-S07 success SnackBar · 16.8-S08 실패 outcome 4
//   문구 · 16.8-S09 reauthRequired → /login + 재인증 표시 · 16.8-S10 CT 분기 ·
//   16.8-S11 ja 280 SnackBar overflow 0 (E3).
// Phase 16.10 Plan 16.10-08 Task 1 — 해제 「해제」 가 provider 측 끊기 → 킷
//   해제로 바뀌어(D-09 · D-11) 확인을 누르는 16.8-S07~S11 은
//   `_pumpSettingsScreenWithRouter` 의 끊기 step(기본 = google.com · kakao
//   Done fake) · dummy 실행 의존 override 로 픽스처만 갱신(기대값 불변).
// - SU1 신원 불일치 → settingsUnlinkFailedIdentityMismatch SnackBar · 연결 유지.
// - SU2 끊기 실패(ServiceUnavailable) → settingsUnlinkFailedDisconnect SnackBar.
// 16.10 review IN-03 (iteration 3) — 끊기 Done 뒤 킷 해제 일시 · 미분류 실패는
//   부분 상태 문구. 16.8-S08(NoInternet · Unknown) · 16.8-S11 기대 문구를
//   settingsUnlinkFailedAfterDisconnect 로 갱신 · 16.8-S08b 이메일/비밀번호는
//   16.8 §N 문구 그대로 · SU3 Kakao 서버 행 Done 뒤 일시 오류.
// 16.10 review IN-04 (iteration 3) — SU4 끊기 provider_config
//   (ProviderMisconfigured) → settingsUnlinkFailedProviderConfig SnackBar · 연결 유지.
//
// Phase 17 Plan 17-15 Task 1 — 알림 섹션(Q3-A)이 계정 연결 아래 · Danger zone
//   위에 들어가 두 pump harness 가 `notificationSettingsProvider` 를 꺼짐
//   (AsyncData(false))으로 고정한다. T-17-NOTIF-12 — 고정 override 로 섹션이
//   꺼짐 렌더 · 배치 순서 · Danger zone 탭 경로(ensureVisible 뒤) 회귀 0.
// Phase 17 Plan 17-17 Task 1 — 프로필 사진 행(Q2-A)이 「내 계정」 첫 행으로
//   들어가 두 pump harness 가 `linkedProvidersStreamProvider(uid)` 를 data(업로드
//   사진 없음)로 고정한다. T-17-PHOTO-09 — 사진 행 위치 · 값 · 밀린 Danger zone
//   탭 경로(scrollUntilVisible 뒤) 회귀 0.
//
// 동일 패턴 audit (G-16-A6-1 missing 2번째 항목 — 2026-09-07 실행):
//
// 재실행 명령 (bash · zsh 공통 — 17.1 review WR-02 에서 형태 변경):
//   for f in $(git ls-files 'lib/**/*_screen.dart'); do \
//     if grep -qE 'ListView|SingleChildScrollView|CustomScrollView|GridView' "$f" \
//     && ! grep -q 'SafeArea' "$f" && ! grep -q 'paddingOf(context).bottom' "$f" \
//     && ! grep -q 'AuthScaffold' "$f"; then echo "UNGUARDED: $f"; fi; done; echo AUDIT_DONE
//
// zsh 함정: 옛 형태 `SCREENS=$(…); for f in $SCREENS` 는 zsh 가 `$SCREENS` 를
// 단어 분리하지 않아 순회가 1회만 돈다 — 목록 전체가 한 단어가 되어 grep 이
// 그 이름의 파일을 못 찾고(No such file) 조건이 거짓이 되므로 `UNGUARDED` 0 +
// `AUDIT_DONE` 의 거짓 0건이 나온다. `$(…)` 를 for 목록에 직접 쓰면 zsh 도
// 따옴표 없는 명령 치환 결과를 IFS 로 나눠 bash 와 같이 14회 순회한다
// (2026-10-04 실측 · 경로에 공백이 없다는 전제).
//
// 결과: 2026-09-07 실행 당시 `UNGUARDED:` 0건 (AUDIT_DONE). 2026-10-04 재실행
// 시 `not_found/presentation/not_found_screen.dart` 1건(17.1 D-18 로 404 본문이
// 라우터 파일에서 화면 파일로 승격되며 audit 범위에 새로 들어옴) → `SafeArea`
// 로 해소(17.1 review WR-02) · 해소 뒤 bash · zsh 모두 0건. 스크롤 말단에
// 상호작용 요소를 두는 화면 중 하단 system inset 미반영 화면은 없다.
// 아래 표 = 2026-10-04 재실행 기준 14 화면(`git ls-files` 결과와 1:1). 09-07
// 이후 생긴 4 화면(email_login 16.1-01 · withdrawal_disconnect 16.10-07 ·
// home 17.1-03 · account 17.1-06) 행을 더하고 삭제된 `signup_screen.dart`
// 행을 대체 파일로 고쳤다(17.1 review IN-10).
//
// | 화면 파일 | 스크롤 보유 | 하단 inset 반영 방식 | 판정 |
// |---|---|---|---|
// | `settings/presentation/settings_screen.dart` | ListView | `SafeArea` 직접 (`3674ec3`) | GUARDED — 본 SS10 이 회귀 잠금 |
// | `terms/presentation/terms_detail_screen.dart` | SingleChildScrollView | `SafeArea` 직접 | GUARDED |
// | `onboarding/presentation/onboarding_screen.dart` | SingleChildScrollView | `SafeArea` 직접 | GUARDED |
// | `home/presentation/environment_info_screen.dart` → 현 `demo/presentation/demo_screen.dart` (17.1 에서 이동 · 같은 inset 가산 방식 유지) | ListView | ListView padding 에 `MediaQuery.paddingOf(context).bottom` 가산 | GUARDED — 대체 방식 (동일 결함 없음) |
// | `auth/presentation/login_screen.dart` | 화면 파일에는 없음 | `AuthScaffold` 위임 (`auth_scaffold.dart:36` `body: SafeArea(child: SingleChildScrollView)`) | GUARDED — 위임 (오탐 아님) |
// | `auth/presentation/email_login_screen.dart` | 화면 파일에는 없음 | `AuthScaffold` 위임 | GUARDED — 위임 |
// | `auth/presentation/email_signup_screen.dart` (16.1-02 에서 옛 `signup_screen.dart` 삭제 · 대체) | 화면 파일에는 없음 | `AuthScaffold` 위임 | GUARDED — 위임 |
// | `auth/presentation/forgot_password_screen.dart` | 화면 파일에는 없음 | `AuthScaffold` 위임 | GUARDED — 위임 |
// | `auth/presentation/verify_email_screen.dart` | 화면 파일에는 없음 | `AuthScaffold` 위임 | GUARDED — 위임 |
// | `splash/presentation/splash_screen.dart` | 없음 (스크롤 없음) | `SafeArea` 직접 | 해당 없음 |
// | `not_found/presentation/not_found_screen.dart` | SingleChildScrollView | `SafeArea` 직접 (17.1 review WR-02) | GUARDED — not_found_screen_test T-171-NOTFOUND-07 이 회귀 잠금 |
// | `home/presentation/home_screen.dart` | 없음 (스크롤 없음) | — | 해당 없음 |
// | `settings/presentation/account_screen.dart` | ListView | `SafeArea` 직접 (`account_screen.dart:94`) | GUARDED |
// | `settings/presentation/withdrawal_disconnect_screen.dart` | ListView | `SafeArea` 직접 (`withdrawal_disconnect_screen.dart:184`) | GUARDED |
//
// 시트 2종(`account_linking_sheet.dart` / `login_prompt_sheet.dart`) 도 각각
// `SafeArea` 를 직접 적용한다 (audit 명령의 `*_screen.dart` 범위 밖이므로 별도 확인).
// → (Phase 16 Plan 16-16 당시 · 2026-09-07) 신규 누락(UNGUARDED) 0건이므로 그
// task 는 `lib/**/*_screen.dart` 를 수정하지 않았다.

import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_starter_kit/core/auth/auth_strategies_registry.dart';
import 'package:flutter_starter_kit/core/auth/auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/apple_auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/facebook_auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/google_auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/kakao_auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/line_auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/naver_auth_strategy.dart';
import 'package:flutter_starter_kit/core/l10n/locale_display_names.dart';
import 'package:flutter_starter_kit/core/providers/firebase_providers.dart';
import 'package:flutter_starter_kit/core/providers/locale_provider.dart';
import 'package:flutter_starter_kit/core/providers/theme_provider.dart';
import 'package:flutter_starter_kit/core/router/app_routes.dart';
import 'package:flutter_starter_kit/core/theme/app_theme.dart';
import 'package:flutter_starter_kit/features/auth/data/auth_repository.dart';
import 'package:flutter_starter_kit/features/auth/domain/user.dart';
import 'package:flutter_starter_kit/features/notifications/application/notification_settings_notifier.dart';
import 'package:flutter_starter_kit/features/settings/presentation/_widgets/account_linking_section.dart';
import 'package:flutter_starter_kit/features/settings/presentation/_widgets/danger_zone_section.dart';
import 'package:flutter_starter_kit/features/settings/presentation/_widgets/notifications_section.dart';
import 'package:flutter_starter_kit/features/settings/presentation/_widgets/profile_photo_tile.dart';
import 'package:flutter_starter_kit/features/settings/presentation/app_settings_slot.dart';
import 'package:flutter_starter_kit/features/settings/presentation/settings_screen.dart';
import 'package:flutter_starter_kit/l10n/generated/app_localizations.dart';
import 'package:flutter_starter_kit/shared/widgets/keep_hangul_words_text.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/keep_hangul_words_finder.dart';
import '../../../helpers/source_text.dart';

class _MockFbUser extends Mock implements fb.User {}

/// 활성 소셜 Strategy 6종 전부.
const List<AuthStrategy> _allStrategies = <AuthStrategy>[
  GoogleAuthStrategy(),
  AppleAuthStrategy(),
  FacebookAuthStrategy(),
  KakaoAuthStrategy(),
  NaverAuthStrategy(),
  LineAuthStrategy(),
];

/// 테스트용 User factory.
User _testUser({
  List<String> providerIds = const <String>['password'],
  String? email = 'me@example.com',
  String? signUpProviderId,
  String? displayName,
}) {
  return User(
    uid: 'uid-1',
    email: email,
    emailVerified: true,
    displayName: displayName,
    createdAt: DateTime.utc(2026),
    providerIds: providerIds,
    signUpProviderId: signUpProviderId,
  );
}

/// 사진 출처 stream fixture — 업로드 사진 없음 (Phase 17 T-17-PHOTO-09).
///
/// 화면은 `currentUserProvider` override 로 사용자를 고정하므로 이 record 는
/// 사진 행의 출처 읽기 상태(data)만 결정한다.
const UserProviderRecord _kNoPhotoRecord = (
  linkedProviderIds: <String>[],
  signUpProviderId: null,
  customPhotoUrl: null,
);

/// 자리 시험(T-171-SETTINGS-18)이 넘기는 개발용 행의 key.
const ValueKey<String> _kAdopterRowKey = ValueKey<String>(
  'adopter-developer-row',
);

/// 자리 시험(T-171-SETTINGS-18)이 `developerRows` 로 넘기는 개발용 행 1개.
const List<Widget> _kAdopterRows = <Widget>[
  ListTile(key: _kAdopterRowKey, title: Text('Adopter developer row')),
];

/// 자리 시험(T-171-SETTINGS-19)이 넘기는 앱 묶음 행의 key — 모두에게 보이는 묶음.
const ValueKey<String> _kAppRowKey = ValueKey<String>('app-section-row');

/// 자리 시험(T-171-SETTINGS-19)이 넘기는 앱 묶음 행의 key — 정식 사용자 전용 묶음.
const ValueKey<String> _kMemberRowKey = ValueKey<String>('member-section-row');

/// 자리 시험(T-171-SETTINGS-19)의 앱 묶음 builder — 모두에게 보이는 묶음 ·
/// `isAnonymous` 가 false 일 때만 넣는 묶음 · 행 없는 묶음 순서다.
List<AppSettingsSection> _buildProbeSections(
  BuildContext context, {
  required bool isAnonymous,
}) => <AppSettingsSection>[
  const AppSettingsSection(
    title: 'App section',
    rows: <Widget>[ListTile(key: _kAppRowKey, title: Text('App row'))],
  ),
  if (!isAnonymous)
    const AppSettingsSection(
      title: 'Member section',
      rows: <Widget>[ListTile(key: _kMemberRowKey, title: Text('Member row'))],
    ),
  const AppSettingsSection(title: 'Empty section', rows: <Widget>[]),
];

/// 킷 하네스의 앱 묶음 builder — 빈 목록이다(내 앱 묶음은 Firebase · provider 에
/// 기댈 수 있어 킷 시험 · golden 에 섞이지 않게 한다).
List<AppSettingsSection> _buildNoAppSections(
  BuildContext context, {
  required bool isAnonymous,
}) => const <AppSettingsSection>[];

Future<void> _pumpSettingsScreen(
  WidgetTester tester, {
  required User? user,
  Locale locale = const Locale('en'),
  List<AuthStrategy> strategies = _allStrategies,
  AuthRepository? authRepo,
}) async {
  // 280dp 이상 (PROJECT.md mobile 반응형) — default 800x600 사용.
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        currentUserProvider.overrideWith((ref) => user),
        // 활성 Strategy 직접 주입 — AccountLinkingSection available 계산 결정성.
        activeStrategiesProvider.overrideWith((ref) => strategies),
        // Phase 16.8 — 해제 경로가 실 Firebase 에 닿지 않도록 mock 주입(선택).
        if (authRepo != null)
          authRepositoryProvider.overrideWithValue(authRepo),
        // Phase 17 T-17-NOTIF-12 — 알림 섹션 꺼짐 고정(AsyncData(false)).
        notificationSettingsProvider.overrideWithBuild(
          (ref, notifier) => false,
        ),
        // Phase 17 T-17-PHOTO-09 — 사진 행의 사진 출처 stream 을 data 로 고정
        // (미초기화 Firestore 에 닿지 않게 · 업로드 사진 없음).
        if (user != null)
          linkedProvidersStreamProvider(
            user.uid,
          ).overrideWith((ref) => Stream.value(_kNoPhotoRecord)),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const SettingsScreen(
          developerRows: [],
          appSectionsBuilder: _buildNoAppSections,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// 설정 ListView 를 [finder] 가 보일 때까지 스크롤한다 (Phase 17 Plan 17-15).
///
/// 알림 섹션(Q3-A)이 들어가 Danger zone 이 800×600 의 lazy build 범위 밖으로
/// 밀렸다 — build 되지 않은 위젯은 `ensureVisible` 로 찾을 수 없다.
Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.pumpAndSettle();
}

/// 설정 ListView 의 children 목록을 읽는다.
List<Widget> _readListChildren(WidgetTester tester) {
  final delegate = tester
      .widget<ListView>(find.byType(ListView))
      .childrenDelegate;
  if (delegate case SliverChildListDelegate(:final children)) {
    return children;
  }
  fail('설정 ListView 가 children 목록 delegate 가 아니다: $delegate');
}

/// 설정 ListView 의 마지막 행(children 목록의 마지막 위젯)을 찾는다.
Finder _findLastRow(WidgetTester tester) =>
    find.byWidget(_readListChildren(tester).last);

/// 게스트(익명) 설정 화면을 GoRouter 안에서 pump 하고 provider container 를
/// 돌려준다 (Phase 17.1 T-171-SETTINGS).
///
/// - `authStateProvider` = 익명 mock(`isAnonymous` true) data — 설정 화면의
///   게스트 판정 입력 (RESEARCH Pitfall 6).
/// - 나머지 조건은 [_pumpRoutedSettings] 와 같다.
///
/// [screen] 으로 설정 화면 생성 방식을, [extraOverrides] 로 상태 override 를
/// 바꾼다.
Future<ProviderContainer> _pumpGuestSettings(
  WidgetTester tester, {
  Locale locale = const Locale('ko'),
  Widget screen = const SettingsScreen(
    developerRows: [],
    appSectionsBuilder: _buildNoAppSections,
  ),
  List<Override> extraOverrides = const <Override>[],
}) {
  return _pumpRoutedSettings(
    tester,
    isAnonymous: true,
    user: null,
    locale: locale,
    screen: screen,
    extraOverrides: extraOverrides,
  );
}

/// 정식(비익명) 설정 화면을 GoRouter 안에서 pump 하고 provider container 를
/// 돌려준다 (Phase 17.1 T-171-SETTINGS-11~17).
///
/// `authStateProvider` = 비익명 mock data · `currentUserProvider` = [user] ·
/// 알림 설정 = 꺼짐 고정. 나머지 조건은 [_pumpRoutedSettings] 와 같다.
Future<ProviderContainer> _pumpMemberSettings(
  WidgetTester tester, {
  required User? user,
  Locale locale = const Locale('ko'),
  Widget screen = const SettingsScreen(
    developerRows: [],
    appSectionsBuilder: _buildNoAppSections,
  ),
}) {
  return _pumpRoutedSettings(
    tester,
    isAnonymous: false,
    user: user,
    locale: locale,
    screen: screen,
  );
}

/// 설정 화면을 GoRouter 안에서 pump 하고 provider container 를 돌려준다.
///
/// - `authStateProvider` = [isAnonymous] 를 돌려주는 Firebase 사용자 mock data —
///   설정 화면의 게스트 판정 입력. `currentUserProvider` = [user].
/// - 알림 설정 = 꺼짐 고정(`AsyncData(false)` · 게스트는 읽지 않는다).
/// - 테마 = 실 notifier + 빈 SharedPreferences(→ 시스템) · 언어 = 실 notifier
///   (초기값만 [locale] 로 고정) — 시트 저장이 실제 저장 경로를 탄다.
/// - `MaterialApp.locale` 을 `localeProvider` 에 묶는다(앱 `app.dart` 와 같게).
/// - `/login` · 계정 화면 · 데모 경로는 stub 화면.
/// - 하네스의 설정 화면은 `developerRows` 에 빈 목록을 넘긴다 — 내 개발용 행
///   (Firebase · provider · flavor 에 기댈 수 있다)이 킷 설정 시험 · golden 에
///   섞이지 않게. 앱 묶음 builder 도 빈 목록을 돌려주는 함수
///   (`_buildNoAppSections`)를 넘긴다.
Future<ProviderContainer> _pumpRoutedSettings(
  WidgetTester tester, {
  required bool isAnonymous,
  required User? user,
  required Locale locale,
  required Widget screen,
  List<Override> extraOverrides = const <Override>[],
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final authUser = _MockFbUser();
  when(() => authUser.isAnonymous).thenReturn(isAnonymous);
  when(() => authUser.uid).thenReturn(user?.uid ?? 'anon-uid');

  final router = GoRouter(
    initialLocation: AppRoutes.home,
    routes: [
      GoRoute(path: AppRoutes.home, builder: (context, state) => screen),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const Scaffold(body: Text('LOGIN ROUTE')),
      ),
      GoRoute(
        path: AppRoutes.account,
        builder: (context, state) =>
            const Scaffold(body: Text('ACCOUNT ROUTE')),
      ),
      GoRoute(
        path: AppRoutes.developerDemo,
        builder: (context, state) => const Scaffold(body: Text('DEMO ROUTE')),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      // 테마 build 실패 케이스(T-171-SETTINGS-08)가 재시도 타이머를 남기지 않게.
      retry: (retryCount, error) => null,
      overrides: [
        // 첫 프레임부터 data — 실 앱은 authState(keepAlive)가 설정 진입 전에
        // 이미 값을 가진다.
        authStateProvider.overrideWithValue(AsyncData(authUser)),
        currentUserProvider.overrideWith((ref) => user),
        notificationSettingsProvider.overrideWithBuild(
          (ref, notifier) => false,
        ),
        localeProvider.overrideWithBuild((ref, notifier) => locale),
        ...extraOverrides,
      ],
      child: Consumer(
        builder: (context, ref, _) => MaterialApp.router(
          theme: AppTheme.light(),
          locale: ref.watch(localeProvider),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(SettingsScreen)));
}

/// 열린 선택창의 [RadioListTile] 라벨을 화면 위 → 아래 순서로 돌려준다.
List<String> _sheetLabels<T>(WidgetTester tester) {
  final tiles = find.byType(RadioListTile<T>);
  final entries = [
    for (final element in tiles.evaluate())
      (
        y: tester.getTopLeft(find.byWidget(element.widget)).dy,
        label:
            ((element.widget as RadioListTile<T>).title! as KeepHangulWordsText)
                .data,
      ),
  ]..sort((a, b) => a.y.compareTo(b.y));
  return [for (final entry in entries) entry.label];
}

/// [finder] 문단의 렌더 줄 수 — 같은 폭으로 재배치해 센다.
int _countLines(WidgetTester tester, Finder finder) {
  final rp = tester.renderObject<RenderParagraph>(finder);
  final painter = TextPainter(
    text: rp.text,
    textDirection: rp.textDirection,
    textScaler: rp.textScaler,
    locale: rp.locale,
    strutStyle: rp.strutStyle,
    textWidthBasis: rp.textWidthBasis,
    textHeightBehavior: rp.textHeightBehavior,
  )..layout(maxWidth: rp.constraints.maxWidth);
  final count = painter.computeLineMetrics().length;
  painter.dispose();
  return count;
}

/// 테스트 viewport 를 [size](DPR 1)로 바꾼다 — 테스트 끝에 되돌린다.
void _useViewport(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}

/// [label] 을 title 로 가진 설정 행 [ListTile] 의 subtitle [KeepHangulWordsText].
KeepHangulWordsText _rowValueText(WidgetTester tester, String label) {
  final tile = tester.widget<ListTile>(
    find.ancestor(
      of: findKeepHangulWordsText(label),
      matching: find.byType(ListTile),
    ),
  );
  return tile.subtitle! as KeepHangulWordsText;
}

/// 주석을 걷어낸 [source] 가 계정 화면 경로를 push/go 하는 호출 수 (D-03).
///
/// `push` · `go` · `pushReplacement` · `replace` 와 `…Named` 변형을 모두 센다.
int _countAccountRouteNavigations(String source) => RegExp(
  r'\.(push|go|pushReplacement|replace)(Named)?\(\s*AppRoutes\.account(Name)?\b',
).allMatches(stripBlockComments(stripSlashComments(source))).length;

/// 열린 선택창 [RadioGroup] 의 현재 선택값.
T? _sheetGroupValue<T>(WidgetTester tester) =>
    tester.widget<RadioGroup<T>>(find.byType(RadioGroup<T>)).groupValue;

void main() {
  group('Phase 17 알림 섹션 회귀 (T-17-NOTIF-12)', () {
    // Phase 17.1 Plan 17.1-09 (D-22) — 옛 위치 단언(계정 연결 아래 · Danger zone
    // 위 · 회원탈퇴 탭 경로)은 두 섹션이 계정 화면으로 옮겨 가(D-02) 「알림
    // 섹션이 일반 섹션(언어 행) 아래 · 개발자 위」 로 고쳤다. 꺼짐 고정 override
    // 로 섹션이 꺼짐 렌더되는 의도는 그대로다. 회원탈퇴 탭 경로는
    // account_screen_test(SS3 · SS10)가 잠근다.
    testWidgets('T-17-NOTIF-12: 꺼짐 고정 override — 알림 섹션(꺼짐)이 일반 '
        '섹션(언어 행) 아래 · 개발자 위', (tester) async {
      final en = lookupAppLocalizations(const Locale('en'));
      _useViewport(tester, const Size(800, 2000));
      await _pumpSettingsScreen(
        tester,
        user: _testUser(
          providerIds: const <String>['google.com'],
          signUpProviderId: 'google.com',
        ),
      );

      final section = find.byType(NotificationsSection);
      await _scrollTo(tester, find.text(en.settingsDeveloperSection));
      final toggle = tester.widget<SwitchListTile>(
        find.descendant(of: section, matching: find.byType(SwitchListTile)),
      );
      expect(toggle.value, isFalse);
      expect(toggle.onChanged, isNotNull);

      final generalY = tester
          .getTopLeft(find.text(en.settingsGeneralSection))
          .dy;
      final languageY = tester.getTopLeft(find.text(en.settingsLanguage)).dy;
      final sectionY = tester.getTopLeft(section).dy;
      final developerY = tester
          .getTopLeft(find.text(en.settingsDeveloperSection))
          .dy;
      expect(generalY, lessThan(languageY));
      expect(languageY, lessThan(sectionY));
      expect(sectionY, lessThan(developerY));
      expect(tester.takeException(), isNull);
    });
  });

  group('Phase 17.1 설정 정식 (T-171-SETTINGS-11~13 · 17)', () {
    final ko = lookupAppLocalizations(const Locale('ko'));
    final en = lookupAppLocalizations(const Locale('en'));

    testWidgets('T-171-SETTINGS-11: 정식 — 계정 행(「내 계정」 + 이름) · 일반(테마 · '
        '언어) · 알림 · 개발자 데모 행 순서 · 계정 상세 · 계정 연결 · Danger zone 0 '
        '(D-02 · E3 populated)', (tester) async {
      _useViewport(tester, const Size(800, 2000));
      // 연결 가능 provider 6 — 옛 트리였다면 계정 연결 섹션이 보였을 fixture.
      await _pumpMemberSettings(tester, user: _testUser(displayName: '홍길동'));

      expect(
        findKeepHangulWordsText(ko.settingsAccountSection),
        findsOneWidget,
      );
      expect(findKeepHangulWordsText('홍길동'), findsOneWidget);
      expect(
        findKeepHangulWordsText(ko.settingsGeneralSection),
        findsOneWidget,
      );
      expect(findKeepHangulWordsText(ko.settingsThemeSystem), findsOneWidget);
      expect(findKeepHangulWordsText('한국어'), findsOneWidget);
      expect(find.byType(NotificationsSection), findsOneWidget);
      expect(
        findKeepHangulWordsText(ko.settingsDeveloperSection),
        findsOneWidget,
      );
      expect(findKeepHangulWordsText(ko.demoScreenTitle), findsOneWidget);

      // 계정 상세는 계정 화면으로 옮겨 갔다 (D-02 — copy → move 완료).
      expect(find.byType(ProfilePhotoTile), findsNothing);
      expect(findKeepHangulWordsText(ko.authAccountEmail), findsNothing);
      expect(findKeepHangulWordsTextContaining('me@example.com'), findsNothing);
      expect(findKeepHangulWordsText(ko.authAccountSignUpMethod), findsNothing);
      expect(
        findKeepHangulWordsText(ko.authAccountLinkedAccounts),
        findsNothing,
      );
      expect(find.byType(AccountLinkingSection), findsNothing);
      expect(find.byType(DangerZoneSection), findsNothing);
      expect(findKeepHangulWordsText(ko.settingsGuestLabel), findsNothing);

      // 배치 순서 — 계정 행 → 일반 → 테마 → 언어 → 알림 → 개발자 → 데모 행.
      final ys = [
        tester
            .getTopLeft(findKeepHangulWordsText(ko.settingsAccountSection))
            .dy,
        tester
            .getTopLeft(findKeepHangulWordsText(ko.settingsGeneralSection))
            .dy,
        tester.getTopLeft(findKeepHangulWordsText(ko.settingsTheme)).dy,
        tester.getTopLeft(findKeepHangulWordsText(ko.settingsLanguage)).dy,
        tester.getTopLeft(find.byType(NotificationsSection)).dy,
        tester
            .getTopLeft(findKeepHangulWordsText(ko.settingsDeveloperSection))
            .dy,
        tester.getTopLeft(findKeepHangulWordsText(ko.demoScreenTitle)).dy,
      ];
      for (var i = 1; i < ys.length; i++) {
        expect(ys[i - 1], lessThan(ys[i]));
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('T-171-SETTINGS-12: 계정 행 탭 → 계정 화면 경로 push · 병합 '
        r'label 「내 계정\n이름」 (D-03)', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpMemberSettings(tester, user: _testUser(displayName: '홍길동'));

      expect(
        find.bySemanticsLabel('${ko.settingsAccountSection}\n홍길동'),
        findsOneWidget,
      );
      await tester.tap(findKeepHangulWordsText('홍길동'));
      await tester.pumpAndSettle();

      expect(find.text('ACCOUNT ROUTE'), findsOneWidget);
      handle.dispose();
    });

    for (final (name, user, expected) in <(String, User, String)>[
      ('이름 없음 → 이메일', _testUser(), 'me@example.com'),
      ('이름 · 이메일 없음 → 「-」', _testUser(email: null), '-'),
    ]) {
      testWidgets('T-171-SETTINGS-12: 계정 행 값 $name (UI-SPEC §(S))', (
        tester,
      ) async {
        await _pumpMemberSettings(tester, user: user);

        final row = find.ancestor(
          of: findKeepHangulWordsText(ko.settingsAccountSection),
          matching: find.byType(ListTile),
        );
        expect(
          find.descendant(of: row, matching: find.text(expected)),
          findsOneWidget,
        );
      });
    }

    for (final isAnonymous in const [true, false]) {
      final who = isAnonymous ? '게스트' : '정식';
      testWidgets('T-171-SETTINGS-13: 같은 목록 — $who 알림 섹션 '
          '${isAnonymous ? 0 : 1} · 일반(테마 · 언어) 공통 (D-07)', (tester) async {
        _useViewport(tester, const Size(800, 2000));
        if (isAnonymous) {
          await _pumpGuestSettings(tester);
        } else {
          await _pumpMemberSettings(tester, user: _testUser());
        }

        expect(
          find.byType(NotificationsSection),
          isAnonymous ? findsNothing : findsOneWidget,
        );
        expect(
          findKeepHangulWordsText(ko.settingsGeneralSection),
          findsOneWidget,
        );
        expect(findKeepHangulWordsText(ko.settingsTheme), findsOneWidget);
        expect(findKeepHangulWordsText(ko.settingsLanguage), findsOneWidget);
        expect(findKeepHangulWordsText(ko.demoScreenTitle), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('T-171-SETTINGS-17 ① (옛 SS1): 설정 AppBar 제목 「Settings」', (
      tester,
    ) async {
      await _pumpMemberSettings(
        tester,
        user: _testUser(displayName: 'Jane Doe'),
        locale: const Locale('en'),
      );

      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text(en.settingsTitle),
        ),
        findsOneWidget,
      );
      expect(en.settingsTitle, 'Settings');
    });

    testWidgets('T-171-SETTINGS-17 ② (옛 SS8): 360dp — 스크롤로 말단 행 '
        '도달 · hit-test 가능', (tester) async {
      _useViewport(tester, const Size(360, 640));
      await _pumpMemberSettings(
        tester,
        user: _testUser(displayName: 'Jane Doe'),
        locale: const Locale('en'),
      );

      await _scrollTo(tester, _findLastRow(tester));
      expect(_findLastRow(tester).hitTestable(), findsOneWidget);
    });

    testWidgets('T-171-SETTINGS-17 ③ (옛 SS10): 3버튼 내비 48dp viewPadding — '
        '말단 행 hit-test 가능 + SafeArea geometry 회귀 가드 (G-16-A6-1)', (
      tester,
    ) async {
      // 옛 SS10 과 같은 관측량 — 위젯 테스트에는 시스템 내비게이션 바라는 실제
      // occluder 가 없어 tap 만으로는 SafeArea 유무를 구분하지 못한다. 끝까지
      // 스크롤한 뒤 말단 행 bottom 이 `화면 높이 − inset` 이하인지가 신호다.
      const double screenHeight = 640;
      const double bottomInset = 48; // 3버튼 내비게이션 상당.
      const double safeBottom = screenHeight - bottomInset; // 592.0

      _useViewport(tester, const Size(360, screenHeight));
      // SafeArea 가 읽는 것은 MediaQuery.paddingOf 이므로 viewPadding 과
      // padding 을 **둘 다** 설정해야 inset 이 실제로 반영된다.
      tester.view.viewPadding = const FakeViewPadding(bottom: bottomInset);
      tester.view.padding = const FakeViewPadding(bottom: bottomInset);
      addTearDown(tester.view.resetViewPadding);
      addTearDown(tester.view.resetPadding);

      await _pumpMemberSettings(
        tester,
        user: _testUser(displayName: 'Jane Doe'),
        locale: const Locale('en'),
      );

      // 전제 — 목록이 viewport 를 넘어야 「끝까지 스크롤한 상태」 가 성립한다.
      final scrollable = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(scrollable.position.maxScrollExtent, greaterThan(0));

      await _scrollTo(tester, _findLastRow(tester));
      await tester.drag(find.byType(ListView), const Offset(0, -2000));
      await tester.pumpAndSettle();

      final lastRow = _findLastRow(tester).hitTestable();

      // (a) hit-test 가능 — inset 아래에서도 실제로 탭 대상이 된다.
      expect(lastRow, findsOneWidget);

      // (b) geometry — SafeArea 제거 시 실패하는 유일한 관측량.
      expect(
        tester.getRect(lastRow).bottom,
        lessThanOrEqualTo(safeBottom),
        reason:
            '말단 행의 bottom 이 $safeBottom (= 화면 높이 $screenHeight '
            '− 하단 system inset $bottomInset) 을 넘으면 실 단말의 3버튼 '
            '내비게이션 바에 가려져 탭 불가가 된다. 이 단언은 '
            'settings_screen.dart 의 `body: SafeArea(...)` (`3674ec3`, '
            'G-16-A6-1) 가 제거되면 실패하는 유일한 관측량이다.',
      );

      // (c) 진입 path — 탭이 실제로 데모 경로를 연다.
      await tester.tap(lastRow);
      await tester.pumpAndSettle();
      expect(find.text('DEMO ROUTE'), findsOneWidget);
    });

    testWidgets('T-171-SETTINGS-17 ④ (옛 SS11): 묶음 제목 「일반」 · 「개발자」 '
        '— label 계열 role + onSurfaceVariant', (tester) async {
      _useViewport(tester, const Size(800, 2000));
      await _pumpMemberSettings(
        tester,
        user: _testUser(displayName: 'Jane Doe'),
        locale: const Locale('en'),
      );

      final theme = Theme.of(tester.element(find.byType(SettingsScreen)));
      final headingRole = theme.textTheme.labelMedium;
      for (final label in [
        en.settingsGeneralSection,
        en.settingsDeveloperSection,
      ]) {
        final heading = tester.widget<Text>(find.text(label));
        expect(heading.style?.fontSize, equals(headingRole?.fontSize));
        expect(heading.style?.fontWeight, equals(headingRole?.fontWeight));
        expect(
          heading.style?.color,
          equals(theme.colorScheme.onSurfaceVariant),
        );
      }
    });

    testWidgets('T-171-SETTINGS-14: 정식 ko 280 light — 터치 영역 · 라벨 · 대비 '
        'guideline (설정에는 inline 해제 버튼이 없다)', (tester) async {
      final handle = tester.ensureSemantics();
      _useViewport(tester, const Size(280, 800));
      await _pumpMemberSettings(tester, user: _testUser(displayName: '홍길동'));

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });

    for (final code in const ['ko', 'en', 'ja']) {
      for (final isAnonymous in const [false, true]) {
        final who = isAnonymous ? '게스트' : '정식';
        testWidgets('T-171-SETTINGS-15: $who 280×800 $code — overflow 0 · 행 값 '
            'maxLines 없음 (E3 long-text)', (tester) async {
          _useViewport(tester, const Size(280, 800));
          final l10n = lookupAppLocalizations(Locale(code));
          const names = {'ko': '홍길동', 'en': 'Jane Doe', 'ja': '山田太郎'};
          if (isAnonymous) {
            await _pumpGuestSettings(tester, locale: Locale(code));
          } else {
            await _pumpMemberSettings(
              tester,
              user: _testUser(displayName: names[code]),
              locale: Locale(code),
            );
          }
          expect(tester.takeException(), isNull);

          // 행 값은 softWrap 으로 줄을 늘리고 자르지 않는다 (UI-SPEC E3).
          final topLabel = isAnonymous
              ? l10n.settingsGuestLabel
              : l10n.settingsAccountSection;
          for (final label in [
            topLabel,
            l10n.settingsTheme,
            l10n.settingsLanguage,
          ]) {
            final value = _rowValueText(tester, label);
            expect(value.maxLines, isNull, reason: '$label 값');
            expect(value.overflow, isNull, reason: '$label 값');
          }
          if (!isAnonymous) {
            await _scrollTo(tester, find.byType(NotificationsSection));
            expect(find.byType(NotificationsSection), findsOneWidget);
          }
          // 데모 행(말단)까지 그려도 넘침 0 — ja 데모 행 · en 알림 행 포함.
          await _scrollTo(
            tester,
            findKeepHangulWordsText(l10n.demoScreenTitle),
          );
          final demoSubtitle = _rowValueText(tester, l10n.demoScreenTitle);
          expect(demoSubtitle.maxLines, isNull);
          expect(tester.takeException(), isNull);
        });
      }
    }

    test('T-171-SETTINGS-16: 계정 화면 경로를 push/go 하는 presentation 파일 = '
        '설정 화면 1개 (D-03 — 진입점 1곳)', () {
      const settingsPath =
          'lib/features/settings/presentation/settings_screen.dart';
      // 양성 대조 — 같은 helper 가 설정 화면의 계정 행 push 를 센다.
      expect(_countAccountRouteNavigations(readTrackedFile(settingsPath)), 1);

      final files =
          Directory('lib/features')
              .listSync(recursive: true)
              .whereType<File>()
              .map((file) => file.path.replaceAll(r'\', '/'))
              .where(
                (path) =>
                    path.contains('/presentation/') &&
                    path.endsWith('.dart') &&
                    !path.endsWith('.g.dart') &&
                    !path.endsWith('.freezed.dart'),
              )
              .toList()
            ..sort();
      expect(files, contains(settingsPath));
      final navigating = [
        for (final path in files)
          if (_countAccountRouteNavigations(readTrackedFile(path)) > 0) path,
      ];
      expect(navigating, [settingsPath]);
    });
  });

  group('설정 「개발자」 묶음 개발용 행 자리 (T-171-SETTINGS-18)', () {
    final ko = lookupAppLocalizations(const Locale('ko'));
    final en = lookupAppLocalizations(const Locale('en'));

    testWidgets('T-171-SETTINGS-18 ①: 넘긴 개발용 행 — 「개발자」 heading 아래 '
        '데모 행 뒤 · 목록의 마지막 행', (tester) async {
      _useViewport(tester, const Size(800, 2000));
      await _pumpMemberSettings(
        tester,
        user: _testUser(displayName: 'Jane Doe'),
        locale: const Locale('en'),
        screen: const SettingsScreen(
          developerRows: _kAdopterRows,
          appSectionsBuilder: _buildNoAppSections,
        ),
      );

      final heading = find.text(en.settingsDeveloperSection);
      final adopterRow = find.byKey(_kAdopterRowKey);
      expect(heading, findsOneWidget);
      expect(find.text(en.demoScreenTitle), findsOneWidget);
      expect(adopterRow, findsOneWidget);

      final headingY = tester.getTopLeft(heading).dy;
      final adopterY = tester.getTopLeft(adopterRow).dy;
      expect(headingY, lessThan(adopterY));
      final demoY = tester.getTopLeft(find.text(en.demoScreenTitle)).dy;
      expect(headingY, lessThan(demoY));
      expect(demoY, lessThan(adopterY));

      expect(tester.widget(_findLastRow(tester)).key, _kAdopterRowKey);
      expect(tester.takeException(), isNull);
    });

    testWidgets('T-171-SETTINGS-18 ②: showsDemoRow false(release) — 넘긴 개발용 '
        '행이 있어도 「개발자」 heading · 데모 행 · 개발용 행 0', (tester) async {
      _useViewport(tester, const Size(800, 2000));
      await _pumpGuestSettings(
        tester,
        screen: const SettingsScreen(
          showsDemoRow: false,
          developerRows: _kAdopterRows,
          appSectionsBuilder: _buildNoAppSections,
        ),
      );

      expect(
        findKeepHangulWordsText(ko.settingsDeveloperSection),
        findsNothing,
      );
      expect(findKeepHangulWordsText(ko.demoScreenTitle), findsNothing);
      expect(find.byKey(_kAdopterRowKey), findsNothing);
      expect(findKeepHangulWordsText('Adopter developer row'), findsNothing);
      expect(findKeepHangulWordsText(ko.settingsLanguage), findsOneWidget);
    });
  });

  group('설정 앱 고유 묶음 자리 (T-171-SETTINGS-19)', () {
    final en = lookupAppLocalizations(const Locale('en'));

    testWidgets('T-171-SETTINGS-19 ①: 정식 — 앱 묶음이 알림 섹션 뒤 · 「개발자」 '
        '앞 · 정식 전용 묶음 있음 · 행 없는 묶음 heading 0', (tester) async {
      _useViewport(tester, const Size(800, 2000));
      await _pumpMemberSettings(
        tester,
        user: _testUser(displayName: 'Jane Doe'),
        locale: const Locale('en'),
        screen: const SettingsScreen(
          developerRows: _kAdopterRows,
          appSectionsBuilder: _buildProbeSections,
        ),
      );

      final appHeading = find.text('App section');
      final appRow = find.byKey(_kAppRowKey);
      final memberHeading = find.text('Member section');
      final memberRow = find.byKey(_kMemberRowKey);
      final developerHeading = find.text(en.settingsDeveloperSection);
      final adopterRow = find.byKey(_kAdopterRowKey);
      expect(appHeading, findsOneWidget);
      expect(appRow, findsOneWidget);
      expect(memberHeading, findsOneWidget);
      expect(memberRow, findsOneWidget);
      expect(findKeepHangulWordsText('Empty section'), findsNothing);
      expect(developerHeading, findsOneWidget);

      final ys = <double>[
        tester.getTopLeft(find.byType(NotificationsSection)).dy,
        tester.getTopLeft(appHeading).dy,
        tester.getTopLeft(appRow).dy,
        tester.getTopLeft(memberHeading).dy,
        tester.getTopLeft(developerHeading).dy,
        tester.getTopLeft(adopterRow).dy,
      ];
      for (var i = 0; i < ys.length - 1; i++) {
        expect(ys[i], lessThan(ys[i + 1]), reason: '순서 $i → ${i + 1}');
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('T-171-SETTINGS-19 ②: 게스트 — 앱 묶음이 「일반」 뒤 · 「개발자」 '
        '앞 · 정식 전용 묶음 0 · 알림 섹션 0', (tester) async {
      _useViewport(tester, const Size(800, 2000));
      await _pumpGuestSettings(
        tester,
        locale: const Locale('en'),
        screen: const SettingsScreen(
          developerRows: _kAdopterRows,
          appSectionsBuilder: _buildProbeSections,
        ),
      );

      final appHeading = find.text('App section');
      final appRow = find.byKey(_kAppRowKey);
      final developerHeading = find.text(en.settingsDeveloperSection);
      expect(appHeading, findsOneWidget);
      expect(appRow, findsOneWidget);
      expect(findKeepHangulWordsText('Member section'), findsNothing);
      expect(find.byKey(_kMemberRowKey), findsNothing);
      expect(findKeepHangulWordsText('Empty section'), findsNothing);
      expect(find.byType(NotificationsSection), findsNothing);
      expect(developerHeading, findsOneWidget);

      final ys = <double>[
        tester.getTopLeft(find.text(en.settingsLanguage)).dy,
        tester.getTopLeft(appHeading).dy,
        tester.getTopLeft(appRow).dy,
        tester.getTopLeft(developerHeading).dy,
      ];
      for (var i = 0; i < ys.length - 1; i++) {
        expect(ys[i], lessThan(ys[i + 1]), reason: '순서 $i → ${i + 1}');
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('T-171-SETTINGS-19 ③: 게스트 · showsDemoRow false(release) — '
        '앱 묶음은 보이고 말단 행 = 앱 행 · 빈 묶음 간격 0', (tester) async {
      _useViewport(tester, const Size(800, 2000));
      await _pumpGuestSettings(
        tester,
        locale: const Locale('en'),
        screen: const SettingsScreen(
          showsDemoRow: false,
          developerRows: _kAdopterRows,
          appSectionsBuilder: _buildProbeSections,
        ),
      );

      expect(find.text('App section'), findsOneWidget);
      expect(find.byKey(_kAppRowKey), findsOneWidget);
      expect(
        findKeepHangulWordsText(en.settingsDeveloperSection),
        findsNothing,
      );
      expect(find.byKey(_kAdopterRowKey), findsNothing);
      expect(tester.widget(_findLastRow(tester)).key, _kAppRowKey);
      // 「일반」 앞 간격 1 + 앱 묶음 간격 1 — 행 없는 묶음은 간격도 없다.
      expect(_readListChildren(tester).whereType<Gap>(), hasLength(2));
    });

    testWidgets('T-171-SETTINGS-19 ④: 정식 · showsDemoRow false(release) — '
        '말단 행 = 정식 전용 묶음의 행', (tester) async {
      _useViewport(tester, const Size(800, 2000));
      await _pumpMemberSettings(
        tester,
        user: _testUser(displayName: 'Jane Doe'),
        locale: const Locale('en'),
        screen: const SettingsScreen(
          showsDemoRow: false,
          developerRows: _kAdopterRows,
          appSectionsBuilder: _buildProbeSections,
        ),
      );

      expect(
        findKeepHangulWordsText(en.settingsDeveloperSection),
        findsNothing,
      );
      expect(tester.widget(_findLastRow(tester)).key, _kMemberRowKey);
    });
  });

  group('Phase 17.1 설정 게스트 (T-171-SETTINGS)', () {
    final ko = lookupAppLocalizations(const Locale('ko'));

    testWidgets('T-171-SETTINGS-01: 게스트 — 로그인 · 가입 행 · 일반(테마 · 언어) · '
        '개발자 데모 행 · 알림 · 계정 블록 0 (D-07)', (tester) async {
      _useViewport(tester, const Size(800, 2000));
      await _pumpGuestSettings(tester);

      expect(findKeepHangulWordsText(ko.settingsGuestLabel), findsOneWidget);
      expect(
        findKeepHangulWordsText(ko.settingsSignInOrSignUp),
        findsOneWidget,
      );
      expect(
        findKeepHangulWordsText(ko.settingsGeneralSection),
        findsOneWidget,
      );
      expect(findKeepHangulWordsText(ko.settingsTheme), findsOneWidget);
      expect(findKeepHangulWordsText(ko.settingsThemeSystem), findsOneWidget);
      expect(findKeepHangulWordsText(ko.settingsLanguage), findsOneWidget);
      expect(findKeepHangulWordsText('한국어'), findsOneWidget);
      expect(
        findKeepHangulWordsText(ko.settingsDeveloperSection),
        findsOneWidget,
      );
      expect(findKeepHangulWordsText(ko.demoScreenTitle), findsOneWidget);
      expect(
        findKeepHangulWordsText(ko.settingsDemoScreenSubtitle),
        findsOneWidget,
      );
      // 17 D-02 정정 — 게스트에게 알림 · 정식 전용 블록 0 (T-17.1-07).
      expect(find.byType(NotificationsSection), findsNothing);
      expect(find.byType(DangerZoneSection), findsNothing);
      expect(find.byType(ProfilePhotoTile), findsNothing);
      expect(find.byType(AccountLinkingSection), findsNothing);
      expect(findKeepHangulWordsText(ko.settingsAccountSection), findsNothing);

      // 배치 순서 — 게스트 행 → 일반 → 테마 → 언어 → 개발자 → 데모 행.
      final ys = [
        for (final text in [
          ko.settingsGuestLabel,
          ko.settingsGeneralSection,
          ko.settingsTheme,
          ko.settingsLanguage,
          ko.settingsDeveloperSection,
          ko.demoScreenTitle,
        ])
          tester.getTopLeft(findKeepHangulWordsText(text)).dy,
      ];
      for (var i = 1; i < ys.length; i++) {
        expect(ys[i - 1], lessThan(ys[i]));
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('T-171-SETTINGS-02: 게스트 행 탭 → 로그인 화면 push', (tester) async {
      await _pumpGuestSettings(tester);

      await tester.tap(findKeepHangulWordsText(ko.settingsSignInOrSignUp));
      await tester.pumpAndSettle();

      expect(find.text('LOGIN ROUTE'), findsOneWidget);
    });

    testWidgets('T-171-SETTINGS-03: 테마 행 → 시트(시스템 · 라이트 · 다크 · 시스템 '
        '선택) → 다크 = 저장 + 닫힘 · SnackBar 0 (D-04 · Q2-A)', (tester) async {
      final container = await _pumpGuestSettings(tester);

      await tester.tap(findKeepHangulWordsText(ko.settingsTheme));
      await tester.pumpAndSettle();

      expect(find.byType(RadioListTile<ThemeMode>), findsNWidgets(3));
      expect(_sheetLabels<ThemeMode>(tester), [
        ko.settingsThemeSystem,
        ko.settingsThemeLight,
        ko.settingsThemeDark,
      ]);
      expect(_sheetGroupValue<ThemeMode>(tester), ThemeMode.system);

      await tester.tap(findKeepHangulWordsText(ko.settingsThemeDark));
      await tester.pumpAndSettle();

      expect(find.byType(RadioListTile<ThemeMode>), findsNothing);
      expect(container.read(themeProvider).value, ThemeMode.dark);
      expect(findKeepHangulWordsText(ko.settingsThemeDark), findsOneWidget);
      expect(findKeepHangulWordsText(ko.settingsThemeSystem), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('T-171-SETTINGS-04: 언어 행 → 시트(지원 언어 전부 · '
        '한국어 선택) → English = 저장 + 닫힘 · SnackBar 0 (D-04)', (tester) async {
      final container = await _pumpGuestSettings(tester);
      // 항목 = 지원 언어 순서의 endonym — 앱 언어를 더해도 기대값이 따라간다.
      final expectedLabels = [
        for (final locale in AppLocalizations.supportedLocales)
          localeDisplayName(locale),
      ];
      // 양성 대조 — 아래에서 탭 · 선택값으로 쓰는 두 언어가 목록에 있다.
      expect(expectedLabels, containsAll(<String>['English', '한국어']));

      await tester.tap(findKeepHangulWordsText(ko.settingsLanguage));
      await tester.pumpAndSettle();

      expect(
        find.byType(RadioListTile<Locale>),
        findsNWidgets(AppLocalizations.supportedLocales.length),
      );
      expect(_sheetLabels<Locale>(tester), expectedLabels);
      expect(_sheetGroupValue<Locale>(tester), const Locale('ko'));

      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();

      expect(find.byType(RadioListTile<Locale>), findsNothing);
      expect(container.read(localeProvider), const Locale('en'));
      // 앱 언어가 바로 바뀐다 — 행 라벨도 영어, 값 = English.
      final en = lookupAppLocalizations(const Locale('en'));
      expect(find.text(en.settingsLanguage), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('T-171-SETTINGS-05: 바깥 탭 · back · 현재값 다시 탭 → 시트 닫힘 · '
        '값 불변 · 저장 0 (E4 populated)', (tester) async {
      final container = await _pumpGuestSettings(tester);
      final prefs = await SharedPreferences.getInstance();

      Future<void> openThemeSheet() async {
        await tester.tap(findKeepHangulWordsText(ko.settingsTheme));
        await tester.pumpAndSettle();
        expect(find.byType(RadioListTile<ThemeMode>), findsNWidgets(3));
      }

      void expectThemeUnchanged() {
        expect(find.byType(RadioListTile<ThemeMode>), findsNothing);
        expect(container.read(themeProvider).value, ThemeMode.system);
        expect(findKeepHangulWordsText(ko.settingsThemeSystem), findsOneWidget);
      }

      // 1) 바깥(barrier) 탭 — 시트 위 화면 좌상단.
      await openThemeSheet();
      await tester.tapAt(const Offset(8, 8));
      await tester.pumpAndSettle();
      expectThemeUnchanged();

      // 2) back.
      await openThemeSheet();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expectThemeUnchanged();

      // 3) 현재값(시스템) 다시 탭 — toggleable → null → 닫힘.
      await openThemeSheet();
      await tester.tap(
        find.descendant(
          of: find.byType(RadioListTile<ThemeMode>),
          matching: findKeepHangulWordsText(ko.settingsThemeSystem),
        ),
      );
      await tester.pumpAndSettle();
      expectThemeUnchanged();

      // 언어도 현재값(한국어) 다시 탭 = 닫힘 · 값 불변.
      await tester.tap(findKeepHangulWordsText(ko.settingsLanguage));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(RadioListTile<Locale>),
          matching: findKeepHangulWordsText('한국어'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(RadioListTile<Locale>), findsNothing);
      expect(container.read(localeProvider), const Locale('ko'));

      // 저장 호출 0 — 두 provider 의 저장 키가 비어 있다.
      expect(prefs.getInt('theme_mode'), isNull);
      expect(prefs.getString('locale_language_code'), isNull);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('T-171-SETTINGS-06: showsDemoRow false(release) — 「개발자」 '
        'heading · 데모 행 0 · 언어 행이 마지막 (D-14)', (tester) async {
      await _pumpGuestSettings(
        tester,
        screen: const SettingsScreen(
          showsDemoRow: false,
          developerRows: [],
          appSectionsBuilder: _buildNoAppSections,
        ),
      );

      expect(
        findKeepHangulWordsText(ko.settingsDeveloperSection),
        findsNothing,
      );
      expect(findKeepHangulWordsText(ko.demoScreenTitle), findsNothing);
      expect(find.byIcon(Icons.developer_mode), findsNothing);
      expect(findKeepHangulWordsText(ko.settingsLanguage), findsOneWidget);
      expect(
        findKeepHangulWordsText(ko.settingsSignInOrSignUp),
        findsOneWidget,
      );
    });

    testWidgets('T-171-SETTINGS-07: 데모 행 탭 → 데모 경로 push (D-15)', (
      tester,
    ) async {
      await _pumpGuestSettings(tester);

      await _scrollTo(tester, findKeepHangulWordsText(ko.demoScreenTitle));
      await tester.tap(findKeepHangulWordsText(ko.demoScreenTitle));
      await tester.pumpAndSettle();

      expect(find.text('DEMO ROUTE'), findsOneWidget);
    });

    for (final (name, build) in <(String, FutureOr<ThemeMode> Function())>[
      ('loading(끝나지 않는 build)', () => Completer<ThemeMode>().future),
      ('error(throw 하는 build)', () => throw StateError('theme_load')),
    ]) {
      testWidgets('T-171-SETTINGS-08: 테마 $name → 행 값 「시스템」 · 시트도 시스템 '
          '선택 (E3 · E4 loading)', (tester) async {
        await _pumpGuestSettings(
          tester,
          extraOverrides: [
            themeProvider.overrideWithBuild((ref, notifier) => build()),
          ],
        );

        expect(findKeepHangulWordsText(ko.settingsThemeSystem), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(ListView),
            matching: find.byType(CircularProgressIndicator),
          ),
          findsNothing,
        );

        await tester.tap(findKeepHangulWordsText(ko.settingsTheme));
        await tester.pumpAndSettle();
        expect(_sheetGroupValue<ThemeMode>(tester), ThemeMode.system);
        expect(tester.takeException(), isNull);
      });
    }

    for (final code in const ['ko', 'en', 'ja']) {
      testWidgets('T-171-SETTINGS-10: 게스트 280×800 $code — overflow 0 · '
          '선택창 제목 maxLines 없음 (E3 · E4 long-text)', (tester) async {
        _useViewport(tester, const Size(280, 800));
        final l10n = lookupAppLocalizations(Locale(code));
        await _pumpGuestSettings(tester, locale: Locale(code));

        expect(
          findKeepHangulWordsText(l10n.settingsSignInOrSignUp),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        if (code == 'ja') {
          // UI-SPEC (S) — ja 게스트 값 「ログイン・登録」 1줄.
          expect(
            _countLines(tester, find.text(l10n.settingsSignInOrSignUp)),
            1,
          );
        }

        await tester.tap(findKeepHangulWordsText(l10n.settingsTheme));
        await tester.pumpAndSettle();
        final tiles = tester.widgetList<RadioListTile<ThemeMode>>(
          find.byType(RadioListTile<ThemeMode>),
        );
        expect(tiles, hasLength(3));
        for (final tile in tiles) {
          expect((tile.title! as KeepHangulWordsText).maxLines, isNull);
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('T-171-SETTINGS-10: 가로 780×360 — 테마 · 언어 시트 넘침 0 '
        '(E4 overflow)', (tester) async {
      _useViewport(tester, const Size(780, 360));
      await _pumpGuestSettings(tester);

      await tester.tap(findKeepHangulWordsText(ko.settingsTheme));
      await tester.pumpAndSettle();
      expect(find.byType(RadioListTile<ThemeMode>), findsNWidgets(3));
      expect(tester.takeException(), isNull);
      await tester.tapAt(const Offset(8, 8));
      await tester.pumpAndSettle();

      await tester.tap(findKeepHangulWordsText(ko.settingsLanguage));
      await tester.pumpAndSettle();
      expect(
        find.byType(RadioListTile<Locale>),
        findsNWidgets(AppLocalizations.supportedLocales.length),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('T-171-SETTINGS-10: ko 280 light — 설정 · 선택창 터치 영역 · '
        '라벨 · 대비 guideline', (tester) async {
      final handle = tester.ensureSemantics();
      _useViewport(tester, const Size(280, 800));
      await _pumpGuestSettings(tester);

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      await tester.tap(findKeepHangulWordsText(ko.settingsTheme));
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });
  });
}
