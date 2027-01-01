# 회귀 가드 지도 (유지보수자 문서)

> 킷 사용자 문서가 아니다 — 사용자 문서는 동작만 쓰고, 무엇이 그 동작을 지키는지는 여기 있다([직접 하는 일](../guide.md)).

킷의 동작 하나를 고치기 전에 이 지도에서 그 동작을 지키는 시험을 찾는다. 시험 ID 는
시험 이름의 접두(`test(` · `testWidgets(` · `group(` 의 첫 인자)이고, ID 가 없는 시험은
파일과 시험 · group 이름으로 적는다. 이 문서가 인용한 시험 ID 는 모두 실제 시험 이름으로
선언돼 있어야 한다 — `test/features/home/manual_nested_routes_contract_test.dart` 가 그것을
확인한다.

데모 화면을 지울 때 함께 지우는 시험은 이 지도에 없다 — 그 목록은
[직접 하는 일](../guide.md#-데모-화면--위치--노출-조건--지우는-법) 의 「지우는 법」 에 있다.
호환 장치를 뺄 때 함께 지우는 시험도 없다 — 그 파일은
[호환 장치](../guide.md#8-호환-장치--fluttermaterialdart-를-쓰는-외부-패키지) 의 「빼기」 에 있다.

---

## 홈 화면

| 동작 | 가드 시험 파일 | 시험 ID |
|---|---|---|
| `lib` 에서 알림 탭 이동 리스너(`PendingNotificationRouteListener`)를 만드는 파일은 홈 배선 파일(`_homeScreenPath`) 하나다 | `test/features/home/home_listener_source_guard_test.dart` | T-171-HOME-14 |
| 로그아웃은 세션 종료 관리자(`SessionEnding`)를 거친다 — 관리자를 쓰는 파일 집합과 `signOutAndResetOnboarding()` 을 직접 부르는 파일(관리자 1개)이 고정돼 있다 | `test/features/home/home_listener_source_guard_test.dart` | T-171-HOME-16 |
| 알림 허용 목록 가운데 홈이 아닌 경로는 모두 홈 GoRoute 의 `routes:` 아래에 있다 | `test/core/router/app_router_nesting_test.dart` | T-172-ROUTER-01 |

- T-172-ROUTER-01 의 실패 메시지는 `test/helpers/route_tree.dart` 의
  `describeRouteNotUnderHome` 이 만들고, 가이드 「홈 화면 바꾸기」 ④ 의 코드 블록이 그
  문장을 그대로 싣는다. 문구를 바꾸면 둘을 함께 고친다.

## 알림

| 동작 | 가드 시험 파일 | 시험 ID |
|---|---|---|
| 알림으로 계정 정보 화면을 열면 홈 · 설정 · 계정 정보 3장이 쌓이고 뒤로 2번이면 홈이다 | `test/core/router/app_router_nesting_test.dart` | T-172-STACK-01 |
| 알림으로 연 계정 정보 화면 위에서 새 알림을 받아도 이동한다(홈 리스너가 스택 맨 아래에 남는다) | `test/core/router/app_router_nesting_test.dart` | T-172-LISTENER-01 |
| 알림으로 계정 정보 화면을 열면 `screen_view` 가 `settings` · `account` 순서로 2건이다 | `test/core/router/app_router_nesting_test.dart` | T-172-ANALYTICS-01 |
| 알림 탭으로 열 수 있는 화면은 허용 목록 `kNotificationRoutableRoutes`(킷 기본 `kKitNotificationRoutes` 5개 + 앱이 `appNotificationRoutes` 에 더한 경로)이고, 문자열이 정확히 같을 때만 그 화면으로 간다 | `test/features/notifications/application/notification_route_test.dart` | T-17-PUSH-01 |
| 앱이 보이는 동안 온 푸시는 사용자 파일의 함수(`shouldShowAppForegroundNotification`)가 띄우지 않는다고 답하면 Android 로컬 알림을 만들지 않는다 | `test/features/notifications/application/app_foreground_notification_slot_test.dart` | T-40-ANDROID-02 |
| 그 함수가 던지면 띄우고 오류 보고에 한 번(오류 타입만) 남긴다 | `test/features/notifications/application/app_foreground_notification_slot_test.dart` | T-40-THROW-01 |
| iOS 알림 delegate 가 채널로 물으면 같은 함수가 답하고, 같은 푸시면 두 플랫폼에서 함수가 받는 `data` 가 같다 | `test/features/notifications/application/foreground_notification_channel_test.dart` | T-40-IOS-06 |
| iOS 알림 delegate 는 플러그인 등록 줄 앞에서 한 번 단다 | `test/infrastructure/foreground_notification_native_contract_test.dart` | T-40-NATIVE-02 |
| iOS 알림 delegate 자리에 앱이 먼저 단 것이 있으면 킷은 달지 않는다 | `test/infrastructure/foreground_notification_native_contract_test.dart` | T-40-NATIVE-04 |

- 킷 기본 목록 `kKitNotificationRoutes` 에 화면을 더하면 T-17-PUSH-01 의 킷 기본 기대 Set 에 1줄을 더하고,
  `test/core/router/app_router_observers_test.dart` Test 2 · 3 의 재귀 개수에 1 을 더한다.
- 앱이 `appNotificationRoutes`(`lib/features/notifications/application/app_notification_routes.dart`)에
  더한 경로는 T-17-PUSH-01 의 합친 목록 시험과 T-172-ROUTER-01 이 따라 돌므로 허용 목록 시험은 고치지 않는다 —
  새 화면의 route 를 등록했다면 재귀 개수는 위와 같이 1 을 더한다.
- `firebase_messaging` 판을 올릴 때는 T-40-NATIVE-03 이 플러그인 iOS 소스의 표시 옵션 키 · 원래 delegate 로 넘기는 줄 ·
  알림 처리를 설치하는 때를 새 판에서 다시 본다 — 실패하면 `ios/Runner/ForegroundNotificationGate.swift` 를 그 판에 맞춘다.
- `ios/Runner/ForegroundNotificationGate.swift` 의 동작(배너 · 목록 · 시간 초과)을 보는 자동 시험은 없다 — 고치면 iPhone
  이나 iOS 시뮬레이터에서 앱이 보이는 동안 푸시를 보내 확인한다.

## Android 빌드 도구

| 동작 | 가드 시험 파일 | 시험 ID |
|---|---|---|
| 앱 모듈(`android/app/build.gradle.kts`)에 Kotlin Gradle Plugin 적용 줄(`id("kotlin-android")`)이 없고 jvmTarget 은 `compilerOptions` DSL 로 둔다 | `test/infrastructure/android_build_toolchain_contract_test.dart` | T-176-ANDROID-02 |
| `android/gradle.properties` 의 `android.builtInKotlin=true` · `android.newDsl=false` 와 `android/settings.gradle.kts` 의 KGP 선언이 있다 | `test/infrastructure/android_build_toolchain_contract_test.dart` | T-176-ANDROID-03 |

- 새 DSL 을 켤 때(`android.newDsl=true`)는 T-176-ANDROID-03 의 `android.newDsl=false` 단언을
  `android.newDsl=true` 로 고친다.

## iOS SPM

| 동작 | 가드 시험 파일 | 시험 ID |
|---|---|---|
| Crashlytics 기호 업로드 build phase 가 SPM checkout 경로를 찾는다 | `test/ios/spm_policy_test.dart` | T-16.3-SPM-01 |
| 그 경로 찾기가 실패하면 빈 경로를 넘기지 않고 멈춘다 | `test/ios/spm_policy_test.dart` | T-16.3-SPM-02 |
| `ios/Runner.xcworkspace` 와 `ios/Runner.xcodeproj/project.xcworkspace` 의 `Package.resolved` 가 바이트 단위로 같다 | `test/ios/spm_policy_test.dart` | T-16.3-SPM-03 |

- `flutterfire configure` 를 직접 돌리면 Crashlytics build phase 가 다시 만들어진다 —
  T-16.3-SPM-01 · T-16.3-SPM-02 가 실패하면 그 패치가 사라진 것이다.

## iOS 배포 타겟

| 동작 | 가드 시험 파일 | 시험 ID |
|---|---|---|
| `ios/Runner.xcodeproj/project.pbxproj` 의 `IPHONEOS_DEPLOYMENT_TARGET` 12개가 모두 같은 값이고 하한 15.0 이상이다 | `test/ios/ios_deployment_target_consistency_test.dart` | 없음 — 시험 「Runner pbxproj 의 IPHONEOS_DEPLOYMENT_TARGET 이 전부 같은 값이다」 |
| `ios/Podfile` 이 없다(SPM 만 쓴다 — SPM 을 지원하지 않는 플러그인이 들어오면 Flutter 가 CocoaPods 로 넘어가며 이 파일을 만든다) | `test/ios/ios_deployment_target_consistency_test.dart` | 없음 — 시험 「ios/Podfile 이 존재하지 않는다 (SPM 전용)」 |

## 실행 대상

| 동작 | 가드 시험 파일 | 시험 ID |
|---|---|---|
| `pubspec.yaml` 의 `flutter: config:` 는 `enable-web` · `enable-macos-desktop` · `enable-linux-desktop` · `enable-windows-desktop` 네 키만 `false` 로 둔다 — 다른 키(iOS SPM 스위치 · Android · iOS 대상)는 없다 | `test/infrastructure/pubspec_flutter_config_test.dart` | 없음 — 시험 「킷 pubspec 의 flutter: config: 는 web · 데스크톱 네 대상만 false 로 끈다」 |

- web 이나 데스크톱 대상을 켜면 이 시험의 `_expectedFlutterConfig` 에서 그 줄을 지운다 — 가이드 「Flutter SDK 상향 (FVM)」 ⑨.

## Multi-Provider 인증

| 동작 | 가드 시험 파일 | 시험 ID |
|---|---|---|
| 계정 충돌 오류(Firebase Auth `account-exists-with-different-credential` · Functions `already-exists`)가 이메일 없이 `AccountExistsWithDifferentCredential` 한 꼴로 바뀐다(`_mapAuthException` · `_mapFunctionsException`) | `test/features/auth/data/auth_repository_unknown_fallback_test.dart` | 없음 — 시험 `Test U1:` · `Test U2:` |
| 가입 직후 인증 메일 자동 발송 — provider 별 건너뜀 · `isNewUser` 조건 · 실패해도 로그인 유지 · 호출 순서 | `test/features/auth/data/auth_repository_auto_verify_test.dart` | 없음 — 시험 `V1:` ~ `V15:` |
| Facebook 프로필 사진(`_setFacebookPhotoUrl`) — 응답 모양이 달라도 멈추지 않고, 실패해도 로그인 유지 · 오류에 든 id · URL · 이메일이 사진으로 새지 않는다 · 사진 덮어쓰기는 가입 경로 한정 | `test/features/auth/data/auth_repository_facebook_picture_test.dart` | 없음 — 시험 `F1:` ~ `F8:` · `F9` · `F10` · 가입 경로 group |
| 로그아웃이 각 SDK 와 Firebase Auth 를 차례로 끝낸다 | `test/features/auth/data/auth_repository_test.dart` | 없음 — group `signOut` · `signOut (GoogleSignIn + FacebookAuth 병행 호출)` |
| 이미 가입된 이메일 안내에서 이메일 칸을 자동으로 채우지 않고 포커스도 주지 않는다 | `test/features/auth/presentation/login_screen_account_exists_test.dart` · `test/features/auth/presentation/login_screen_test.dart` | 없음 — 앞 파일 전체 · 뒤 파일의 `AUTH-03-17` |

- 이 표의 시험은 `fvm flutter test test/features/auth/` 로 한 번에 돈다.

## callable 오류 분류

| 동작 | 가드 시험 파일 | 시험 ID |
|---|---|---|
| callable 실패의 오프라인 판정 `isOfflineCallableFailure` 는 code `unavailable` · `deadline-exceeded` 와 details 없는 `unknown` 에서만 참이고 message 는 보지 않는다 | `test/core/functions/offline_callable_failure_test.dart` | 없음 — 시험 `OFFLINE-PRED-01:` · `OFFLINE-PRED-02:` · `OFFLINE-PRED-03:` |
| 인증 callable(로그인 · 재인증 · 계정 연결 · 연결 해제 · 인증 메일 · 비밀번호 재설정 메일)의 오류 매퍼 `_mapFunctionsException` 은 details 없는 `unknown` 을 `NoInternetConnection` 으로, details 있는 `unknown` 을 `ServiceUnavailable` 로 바꾼다 | `test/features/auth/data/auth_repository_test.dart` | 없음 — 시험 `OFFLINE-AUTH-01:` · `OFFLINE-AUTH-02:` |
| 회원탈퇴 callable 의 오류 매퍼 `_mapDeleteError` 는 details 없는 `unknown` 을 `NoInternetConnection` 으로, details 있는 `unknown` 을 `UnknownException` 으로 바꾸고, `unavailable` + `storage_cleanup_failed` 거부는 오프라인 판정보다 먼저 `ServiceUnavailable` 이 된다 | `test/features/settings/data/settings_repository_test.dart` | T-17-WD-03 · 시험 `OFFLINE-DELETE-01:` · `OFFLINE-DELETE-02:` |
| 제공자 측 연결 끊기 callable 의 오류 매퍼 `disconnectOutcomeFromFunctionsException` 은 details 없는 `unknown` 을 `DisconnectFailed(NoInternetConnection)` 으로, details 있는 `unknown` 을 `DisconnectFailed(ServiceUnavailable)` 로 바꾼다 | `test/features/settings/data/disconnect/server_disconnect_step_test.dart` | 없음 — 시험 `OFFLINE-DISCONNECT-01:` · `OFFLINE-DISCONNECT-02:` |
| 테스트 알림 callable 의 오류 매퍼 `TestPushClient._mapRejection` 은 details 없는 `unknown` 을 `TestPushFailed(NoInternetConnection)` 으로, details 있는 `unknown` 을 `TestPushFailed(ServiceUnavailable)` 로 바꾼다 | `test/features/notifications/data/test_push_client_test.dart` | 없음 — 시험 `OFFLINE-PUSH-01:` · `OFFLINE-PUSH-02:` |

- 네 매퍼의 순서는 서버 거부(`details.reason`) → `classifyAppCheckRejection` → `isOfflineCallableFailure` → 나머지 code 분기다.
  판정을 앞 단계(서버 거부 · `classifyAppCheckRejection`) 앞으로 옮겼을 때 결과가 달라지는 곳은 회원탈퇴의 `unavailable` + `storage_cleanup_failed` 거부(T-17-WD-03) 하나이고,
  다른 서버 거부 · App Check 모양은 판정이 거짓인 code 라 판정을 그 앞으로 옮겨도 결과가 같다.
  각 매퍼의 기본 갈래가 판정보다 먼저 details 없는 `unknown` 을 받게 되면 그 매퍼의 `OFFLINE-AUTH-01` · `OFFLINE-DELETE-01` · `OFFLINE-DISCONNECT-01` · `OFFLINE-PUSH-01` 이 실패한다.
- 오프라인 모양에서 Crashlytics 기록이 0 인지는 회원탈퇴 · 테스트 알림 · 제공자 측 연결 끊기 매퍼의 시험만 단언한다(`OFFLINE-DELETE-*` · `OFFLINE-PUSH-*` · `OFFLINE-DISCONNECT-*` 와 code `unavailable` 을 쓰는 T-17-WD-03 · T-17-SEND-09).
  `OFFLINE-AUTH-01` · `OFFLINE-AUTH-02` 는 기록을 남기지 않는 Crashlytics 로 만든 저장소에서 결과 타입만 본다.
- 시험은 Dart 쪽 예외 모양만 만든다 — `cloud_functions` 를 올릴 때는 iOS 플러그인의 `createFlutterError` 가
  오프라인 오류를 여전히 code `unknown` · details 없음으로 넘기는지 플러그인 원문으로 본다.

## 로그인 화면

| 동작 | 가드 시험 파일 | 시험 ID |
|---|---|---|
| 로그인 화면 구성(소셜 버튼 · 「이메일로 계속」 · 이메일 칸 없음) | `test/features/auth/presentation/login_screen_layout_test.dart` · `test/features/auth/presentation/login_screen_test.dart` | 없음 |
| 이메일 로그인 화면 form · 성공 뒤 이동 | `test/features/auth/presentation/email_login_screen_test.dart` · `test/features/auth/presentation/email_login_screen_nav_test.dart` | 없음 |
| 가입 화면 form · 소셜 섹션 없음 · 하단 「로그인」 링크의 진입 경로별 착지 | `test/features/auth/presentation/email_signup_screen_test.dart` | 없음 |
| 「이메일로 계속」 버튼(라벨 · 48 dp 탭 영역) | `test/features/auth/presentation/_widgets/email_auth_cta_test.dart` | 없음 |
| 로그인 안내 시트 — 스크롤 · provider 가 많아도 넘침 0 · 첫 화면의 이메일 버튼 · 소셜 실패 안내 | `test/features/auth/widgets/login_prompt_sheet_overflow_test.dart` · `test/features/auth/widgets/login_prompt_sheet_test.dart` · `test/features/auth/widgets/login_prompt_sheet_error_test.dart` | 없음 |
| 로그인 · 가입 route 등록 · 미인증 접근 허용 목록 | `test/core/router/app_router_observers_test.dart` · `test/core/router/app_routes_test.dart` · `test/core/router/auth_guard_test.dart` | 없음 |
| 로그인 · 가입 화면 문자열 세 언어 원문 | `test/l10n/email_relegation_arb_verbatim_test.dart` | 없음 |
| 이메일 로그인 화면에서 뒤로 가면 로그인 화면으로 돌아온다 | `test/features/auth/presentation/account_linking_sheet_two_step_test.dart` · `test/features/auth/presentation/forgot_password_screen_test.dart` | 없음 — 앞 파일의 group `TS7` |
| 이메일 제출 중에는 소셜 버튼이, 소셜 로그인 중에는 이메일 제출이 잠긴다 | `test/features/auth/presentation/login_screen_test.dart` | 없음 |

## 막는 화면 덮개

| 동작 | 가드 시험 파일 | 시험 ID |
|---|---|---|
| 막힌 동안 프레임워크가 받는 Android 뒤로 가기는 앱 밖으로 나가는 호출(`SystemNavigator.pop`) 한 번이 되고, 아래 route 는 남는다 | `test/features/app_block/app_block_back_test.dart` | T-38-BACK-01 |
| 예측 뒤로 가기 신호(`setFrameworkHandlesBack`)는 막힌 동안 false 이고, 풀리면 아래 Navigator 의 값으로 돌아온다 | `test/features/app_block/app_block_back_test.dart` | T-38-BACK-04 |
| 막혔다 풀려도 아래 Navigator 의 State · 입력 글자 · 대화상자 · 위치가 그대로다 | `test/features/app_block/app_block_overlay_test.dart` | T-38-BLOCK-01 |
| 막는 화면 함수가 던지면 막지 않고 오류 보고에 한 번(오류 타입만) 남긴다 | `test/features/app_block/app_block_guard_test.dart` | T-38-THROW-01 |
| 덮개는 로그아웃 · 탈퇴 진행 오버레이 바깥이라 막힌 동안 막는 화면만 눌린다 | `test/features/app_block/app_block_app_test.dart` | T-38-STACK-01 |

- `App` 을 그리는 킷 시험은 `test/helpers/app_block_fakes.dart` 의 `noAppBlockScreen` 을 넘긴다 — 새로 `App` 을 그리는 시험도 같다.
- 덮개 구조(`lib/features/app_block/presentation/app_block_overlay.dart` · `lib/app.dart` 의 `builder:`)를 바꾸면 `test/features/app_block/` 시험 전부를 함께 본다.

## 프로필 사진

| 동작 | 가드 시험 파일 | 시험 ID |
|---|---|---|
| 올린 파일에 촬영 위치 · 기종 · 설명 글이 없고 방향 · 색 · 그림은 그대로다 | `test/features/settings/data/profile_photo_repository_test.dart` | T-41-REPO-02 |
| JPEG · PNG · GIF 마다 메타데이터 조각이 사라지고 그림 조각은 바이트까지 같다 | `test/features/settings/data/photo_metadata_stripper_test.dart` | T-41-STRIP-01 · T-41-STRIP-02 · T-41-STRIP-03 · T-41-BYTES-01 |
| 방향이 기본값이 아니면 방향만 든 정보를 다시 넣는다 | `test/features/settings/data/photo_metadata_stripper_test.dart` | T-41-ORIENT-01 |
| 쓸 수 없는 사진(셋 밖의 형식 · 읽지 못한 파일 · 5MB 초과)은 Storage · Firestore 를 부르지 않고 오류 보고도 남기지 않는다 | `test/features/settings/data/profile_photo_repository_test.dart` | T-41-REPO-01 · T-17-PHOTO-06 |
| 쓸 수 없는 사진과 올리기 실패의 안내 문구가 다르다 | `test/features/settings/presentation/profile_photo_tile_test.dart` | T-41-COPY-01 · T-41-COPY-02 |
| 프로필 사진 행은 사진 메뉴를 열기 전에 사용자 파일의 함수(`shouldOpenAppProfilePhotoMenu`)에 탭마다 한 번 묻고, 멈추라고 답하면 메뉴도 안내도 띄우지 않는다 | `test/features/settings/presentation/profile_photo_tile_test.dart` | 없음 — 시험 `1YG-WIRE-01:` · `1YG-OPEN-01:` · `1YG-STOP-01:` · `1YG-DIALOG-01:` |
| 그 함수의 답을 기다리는 동안의 탭은 무시하고, 멈춤 · 진행 · 던짐 어느 답 뒤에도 행이 다시 눌린다 | `test/features/settings/presentation/profile_photo_tile_test.dart` | 없음 — 시험 `1YG-WAIT-01:` |
| 그 함수가 던지면(곧바로든 기다린 뒤든) 열라고 답한 것으로 보고 오류 보고에 원인 타입만 남긴다 | `test/features/settings/presentation/profile_photo_tile_test.dart` | 없음 — 시험 `1YG-THROW-01:` · `1YG-THROW-02:` |
| 열라고 답하거나 던졌어도 그때 계정 정보 화면이 맨 앞이 아니거나 로그아웃했거나 사진을 바꾸는 중이면 메뉴를 열지 않고, 메뉴의 「올린 사진 삭제」 는 그때의 사진 유무로 정한다 | `test/features/settings/presentation/profile_photo_tile_test.dart` | 없음 — 시험 `1YG-LEAVE-01:` · `1YG-LEAVE-02:` · `1YG-LEAVE-03:` · `1YG-FRESH-01:` · `1YG-BUSY-01:` |

- 시험용 디코더는 ICC 를 빼도 같은 픽셀을 낸다 — 색 조각을 다루는 코드를 고치면 픽셀이 아니라 바이트를 보는 T-41-COLOR-01 로 확인한다.
- `lib/` 는 dev 의존인 `image` 패키지를 import 하지 않는다 — import 하면 `fvm flutter analyze` 가 `depend_on_referenced_packages` 로 실패한다.
- `image_picker` 나 Flutter 판을 올리면 고른 사진이 어떤 형식으로 넘어오는지 두 플랫폼에서 다시 본다 — JPEG · PNG · GIF 밖의 형식으로 넘어온 사진은 거부된다.
- 계정 정보 화면의 프로필 사진 행을 누르는 킷 시험은 `profilePhotoMenuDeciderProvider` 를 시험용 함수로 override 한다 — 사용자 파일의 함수가 늘 멈추는 앱에서도 킷 시험이 통과한다.

## 디자인 토큰

| 동작 | 가드 시험 파일 | 시험 ID |
|---|---|---|
| 시드 색을 `AppTheme.light` · `AppTheme.dark` 인자로 넣을 수 있다 | `test/core/theme/app_theme_test.dart` | T-03-IN-02 |
| `AppTheme.light() == AppTheme.light()` | `test/core/theme/app_theme_test.dart` | T-03-WR-02 |
| 테마 extension 7종의 값 동등성(`==` · `hashCode`) | `test/core/theme/app_colors_test.dart` · `test/core/theme/app_spacing_test.dart` · `test/core/theme/app_typography_test.dart` · `test/core/theme/app_icon_sizes_test.dart` · `test/core/theme/app_radius_test.dart` · `test/core/theme/app_opacity_test.dart` · `test/core/theme/app_elevation_test.dart` | T-03-WR-02 (앞 세 파일) · `app_icon_sizes_test.dart` · `app_radius_test.dart` · `app_opacity_test.dart` · `app_elevation_test.dart` 는 group `값 동등성` |
| 아래 시트 테마(손잡이 · 위 모서리 = 등록한 `AppRadius` 의 `xl` · 배경 미지정)와 Material 3 기본 그대로 두는 버튼 · 구분선 · 진행 표시 테마 | `test/core/theme/app_theme_test.dart` | 없음 — group `아래 시트 테마` |
| 삭제 버튼 스타일 도우미가 라이트 · 다크의 `error` · `onError` 를 쓰고 비활성 모양은 위젯 기본에 맡긴다 | `test/core/theme/app_button_styles_test.dart` | 없음 — group `삭제 버튼 스타일` |
| 큰 버튼 높이 `kPrimaryCtaHeight`(48) | `test/features/auth/presentation/_widgets/primary_cta_test.dart` · `test/features/auth/presentation/verify_email_screen_test.dart` | 없음 — group `PrimaryCta` · `VerifyEmailScreen` 의 높이 시험 |
| 시맨틱 색의 라이트 · 다크 대비 | `test/core/theme/app_colors_test.dart` | 없음 — group `WCAG AA contrast` |
| `context.appTypography` 가 로케일별 기하와 override 우선순위를 따른다 | `test/core/theme/theme_extensions_test.dart` | T-03-WR-03 |
| extension 이 등록되지 않은 테마에서도 기본 토큰을 돌려준다 | `test/core/theme/theme_extensions_test.dart` | T-03-WR-04 |
| breakpoint 단계 파생(하한만 · 하한이 폭 이하인 마지막 단계 · NaN · 음수는 `compact` · 무한대는 `extraLarge`) | `test/core/theme/app_breakpoint_test.dart` | T-03-WR-05 |
| `isPortrait` 은 `isLandscape` 에서 파생된다 | `test/core/theme/app_breakpoint_test.dart` | T-03-IN-05 |
| 키보드 Tab 1번에 버튼 1개(포커스 wrapper 가 정지점을 더하지 않는다) | `test/features/auth/presentation/_widgets/focus_visible_test.dart` | T-03-CR-01 |
| 포커스 outline 은 키보드 조작(`highlightMode` traditional)일 때만 그린다 | `test/features/auth/presentation/_widgets/focus_visible_test.dart` | T-03-WR-01 |
| 포커스 wrapper 의 제약 잠식 수치 · `borderRadius` 방어 | `test/features/auth/presentation/_widgets/focus_visible_test.dart` | T-03-IN-04 |

## ATT 와 iOS Facebook 로그인

| 동작 | 가드 시험 파일 | 시험 ID |
|---|---|---|
| iOS Limited Login 의 익명 승격 충돌 — 새 nonce 로 다시 로그인하고 같은 nonce credential 을 다시 내지 않는다 | `test/features/auth/data/auth_repository_facebook_limited_conflict_test.dart` | 없음 — group `signInWithFacebook — iOS Limited 익명 승격 충돌 (stage 2)` |
| Limited 토큰이면 Graph API 프로필 사진 호출을 건너뛴다 | `test/features/auth/data/auth_repository_facebook_picture_test.dart` | 없음 — 시험 `F10` |
| ATT 권한 상태와 로그인 요청 옵션(`LoginTracking.enabled` · 해시 nonce)으로 Limited · Classic 이 갈리는 동작 | 없음 — `lib/features/auth/data/auth_repository.dart` 의 `_facebookCredentialOf` docstring 이 근거다 | 자동 회귀 가드 없음 — 실기기에서 확인 |

## 브랜드 자산

소셜 로그인 버튼의 로고 자산 · 라벨 · 색을 지키는 시험은 [브랜드 자산 갱신](brand-assets.md) 에 있다.
