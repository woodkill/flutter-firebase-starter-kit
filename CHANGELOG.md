# Changelog

이 킷의 판별 변경 사항을 이 파일에 적는다.
형식은 [Keep a Changelog](https://keepachangelog.com/ko/1.1.0/)를 따르고, 판 번호는 [Semantic Versioning](https://semver.org/lang/ko/)을 따른다.

**판 번호 규칙**

- merge 뒤 사용자가 손봐야 하는 판은 MAJOR 다 — 사용자 소유 표면 표에서 킷이 고칠 가능성이 `낮음` 인 파일의 변경 · 표의 「충돌 시 조치」 칸 밖의 손질이 필요한 변경 · 콘솔 재설정 · 데이터 마이그레이션. 그 판 절 맨 앞 `### 사용자 조치` 에 할 일과 충돌이 날 파일을 적는다. `### 사용자 조치` 가 없는 판은 merge 만으로 끝난다.
- 새 기능 · 새 로그인 수단을 더한 판은 MINOR 다.
- 수정만 담은 판은 PATCH 다.
- 정식 판 전에는 `1.0.0-rc.N` 처럼 rc 번호만 올린다.

사용자 소유 표면 표는 [킷 업데이트 반영](docs/guide.md#킷-업데이트-반영) 절에 있다.

## [Unreleased]

## [1.0.0-rc.27] - 2027-01-02

### 사용자 조치

이 판은 Flutter 를 3.50.4 로 올리고 화면 코드의 material 패키지를 `package:material_ui` 로 바꾼다. 내 화면과 시험도 이 판을 받을 때 함께 옮긴다(필수). 옮기지 않으면 `fvm flutter analyze` 가 실패하고, 킷 테마를 쓰는 내 시험이 컴파일되지 않는다. 아래를 순서대로 한다.

1. **merge 전에 준비한다.**
   - 커밋하지 않은 변경이 없는지 보고, 지금 판에서 `fvm flutter analyze` 와 `fvm flutter test` 가 통과하는지 확인한다.
   - Xcode 가 26.2 보다 낮으면 올린다 — 낮으면 iOS 빌드가 실패한다. `android/` 를 Android Studio 로 연다면 Android Studio 를 2026.1.2 이상으로 올린다.
2. **merge 하고 충돌을 푼다.**
   - import 줄만 든 충돌 블록은 내 쪽을 받는다 — 옛 import 는 4단계가 옮긴다. 사용자 소유 표면의 40행(`lib/features/splash/presentation/splash_body.dart` · `test/features/splash/splash_body_test.dart`) · 41행(`lib/core/theme/app_color_scheme.dart`) · 18행(`lib/features/home/presentation/home_body.dart`)도 킷이 import 줄만 바꿨다. import 와 그 바로 옆 줄을 고치지 않았다면 충돌이 없다.
   - 앱 패키지 폴더의 `WebAuthCallbackActivity.kt`(8행)는 킷이 주석만 바꿨다. 폴더를 옮긴 앱도 충돌 없이 합쳐지고, 그 주석을 고쳐 충돌이 났으면 내 쪽을 받는다.
   - `pubspec.yaml` 은 내가 더한 패키지 줄을 남기고, 나머지는 킷 줄을 받는다. 패키지 줄은 이름의 알파벳 순서로 둔다 — 어긋나면 `fvm flutter analyze` 가 실패한다.
   - `pubspec.lock` 은 킷 판을 받는다(`git checkout --theirs -- pubspec.lock`). 내 쪽을 받으면 3단계의 코드 생성이 실패한다 — 옛 `build_runner` 와 서로 맞지 않는 새 `analyzer` 가 함께 잡힌다. 지우고 다시 만들지도 않는다 — 다이얼로그 · 시트의 막 진하기와 닫기 동작이 달라진 `material_ui` 새 판이 들어온다.
   - `firebase_database` · `firebase_performance` 처럼 킷에 없는 FlutterFire 패키지를 더했으면 `firebase_core` 5 를 쓰는 판으로 올린다(예: `firebase_database: ^13.2.0`). `dependency_overrides` 로 옛 Firebase 판을 묶어 두었으면 그 줄을 지운다. 그대로 두면 `pub get` 이 `version solving failed` 로 멈춘다.
   - `lib/app.dart` 를 `DynamicColorBuilder` 로 감쌌으면 충돌 블록은 킷 쪽을 받고 다시 감싼다. `dynamic_color` 는 `^2.1.0` 으로 올린다 — 1.x 는 색 타입이 달라 분석 오류가 난다.
3. **SDK 와 생성 코드를 맞춘다.**

   ```bash
   fvm install 3.50.4 --skip-pub-get
   fvm use 3.50.4 --skip-pub-get
   git checkout -- .vscode/settings.json
   fvm flutter pub get
   fvm dart run build_runner build --delete-conflicting-outputs
   ```

4. **내 코드를 옮긴다.** 순서를 바꾸지 않는다.
   - 먼저 import 를 바꾼다.

     ```bash
     fvm dart fix --apply --code=migrate_design_widgets
     ```

   - 번역 대리자를 직접 적은 파일을 찾는다.

     ```bash
     git grep -l 'package:flutter_localizations/flutter_localizations.dart' -- lib test
     ```

     나온 파일마다 그 import 를 지우고 `GlobalMaterialLocalizations.delegate` · `GlobalWidgetsLocalizations.delegate` · `GlobalCupertinoLocalizations.delegate` 세 줄을 `...GlobalMaterialLocalizations.delegates` 한 줄로 바꾼다.
   - 나머지를 고친다.

     ```bash
     fvm dart fix --apply
     fvm flutter gen-l10n
     fvm dart format lib test bin tool
     git diff pubspec.yaml
     ```

     마지막 출력에 `any` 로 끝나는 줄이 새로 생겼으면 대리자를 덜 고친 것이다 — 그 줄을 지우고 위 검색을 다시 한다.
   - 저장소 안에 `path:` 로 둔 패키지가 있으면 두 `dart fix` 가 그 파일까지 고친다. 함께 옮기려면 그 패키지 `pubspec.yaml` 의 `material_ui: any` 를 `material_ui: ^1.6.0` 으로 바꾼다. 그대로 두려면 `git checkout -- <패키지 폴더>` 로 되돌린다 — 이때는 그 파일마다 `fvm flutter analyze` 가 사용 중단을 알린다.
5. **쓰는 것만 직접 고친다.**
   - `FirebaseMessaging` 의 `getToken` · `deleteToken` · `onTokenRefresh` 는 사용 중단이라 분석이 실패한다. 서버가 토큰으로 보내는 동안은 까닭을 적은 줄과 `// ignore: deprecated_member_use` 를 그 위에 둔다.
   - `ref.exists(p)` · `container.exists(p)` 는 `ref.read(p.exists)` · `container.read(p.exists)` 로 바꾼다.
   - `@unfreezed` 모델 생성자 인자의 `final` 을 지운다.
   - `lib/app.dart` 를 `DynamicColorBuilder` 로 감쌌으면 `contrastLevel: 1.0` 둘을 `contrastLevel: 1` 로 바꾸고, 그 테마 줄 위의 「소수로 적는다」 주석과 `// ignore: prefer_int_literals` 두 쌍을 지운다 — 코드 정리가 줄을 나누면 그 주석이 듣지 않아 분석이 `prefer_int_literals` 2건으로 실패한다.
   - provider 의 `.future` 를 `on StateError` 로 잡는 코드는 `on ProviderDisposedException`(`package:flutter_riverpod/misc.dart`)으로 바꾼다. 분석은 이것을 알리지 않는다.
   - `FirebaseAppCheck` 의 `activate` 에 `androidProvider` · `appleProvider` 를 넘기면 `providerAndroid` · `providerApple` 로 바꾼다.
   - callable 의 `stream()` 오류를 `PlatformException` 으로 잡으면 `FirebaseFunctionsException` 으로 바꾼다. 분석은 이것을 알리지 않는다.
   - Android 에서 `StreamBuilder` 를 없애 Storage 업로드를 멈추던 코드는 `UploadTask` 의 `cancel()` 을 부른다. 분석은 이것을 알리지 않는다.
   - `android/app/build.gradle.kts` 의 `minSdk` 를 23 으로 적었으면 24 이상으로 올린다.
   - `fvm flutter analyze` 에 riverpod_lint 진단이 새로 보이면 고친다 — 전에는 `fvm dart analyze` 에만 나왔다.
6. **Android 빌드 스크립트를 본다.** 앱이나 플러그인이 옛 variant API 를 쓰면 Android 빌드가 멈춘다. 찾는 명령은 `docs/guide.md` 「Flutter SDK 상향 (FVM)」 ⑤ 의 「플러그인을 더할 때 — 새 DSL 검사」 에 있다.
7. **iOS 의 Google 로그인 설정을 본다.** Google 을 켰는데 위저드의 「Google — iOS 쪽」 단계를 마치지 않았으면 `./setup.sh` 를 다시 실행해 그 단계까지 마친 뒤 iOS 앱을 다시 빌드한다 — 그대로 두면 iOS 에서 Google 버튼을 누를 때 안내 배너 대신 앱이 꺼진다. 마쳤다면 할 일이 없다.
8. **확인한다.** `fvm flutter analyze` · `fvm dart analyze` 가 둘 다 `No issues found!` 이고 `fvm flutter test` 가 통과해야 한다.
9. **분석과 시험이 통과해도 확인할 것**
   - `flutter/material.dart` 를 쓰는 외부 패키지의 창 · 시트 · 알림을 한 번씩 연다. 오류가 나거나 모양이 다르면 `docs/guide.md` 「디자인 토큰 바꾸기」 8 을 본다.
   - 내 시험의 `expect(find.byTooltip(…), findsNothing)` 가운데 `excludeFromSemantics: true` 인 툴팁을 찾는 것은 툴팁이 있어도 통과한다. `find.byWidgetPredicate((w) => w is Tooltip && w.message == …)` 로 바꾼다.

### Added

- `flutter/material.dart` 를 쓰는 외부 패키지가 앱의 색 · 글꼴 · 기본 문구를 받게 하는 호환 장치 `LegacyMaterialBridge`(`lib/shared/widgets/legacy_material_bridge.dart`)를 `lib/app.dart` 맨 바깥에 둔다. 컴포넌트 테마와 킷의 토큰은 넘어가지 않는다. 알아 둘 것과 빼는 법은 `docs/guide.md` 「디자인 토큰 바꾸기」 8 에 있다.

### Changed

- Flutter 를 3.47.5 에서 3.50.4(Dart 3.14.4)로 올린다. 앱의 화면과 동작은 그대로다. `fvm flutter analyze` 가 riverpod_lint 진단도 보인다. 바뀐 값과 도구가 고치는 파일은 `docs/guide.md` 「Flutter SDK 상향 (FVM)」 에 있다.
- 화면 · 테마 코드가 `package:flutter/material.dart` 대신 `package:material_ui/material_ui.dart` 를 import 하고, `material_ui ^1.6.0` 이 직접 의존이 된다. `go_router` 는 18 로 올라간다. `docs/guide.md` 의 예시 코드도 새 import 를 쓴다.
- Android 빌드 도구를 Gradle 9.5.0 · Android Gradle Plugin 9.3.3 · Kotlin Gradle Plugin 2.4.20 으로 올리고 AGP 의 새 DSL 을 켠다(`android/gradle.properties` 의 `android.newDsl=true`). 빌드 로그에 나오던 Kotlin Gradle Plugin 적용 경고와 `android.newDsl=false` 안내가 사라진다.
- Firebase 패키지 열 개를 다음 major 로 올린다(`firebase_core` 5 · `firebase_auth` 7 · `cloud_firestore` 7 · `cloud_functions` 7 · `firebase_messaging` 17 등 · Firebase iOS SDK 13 · Android BoM 35). 옛 판에 머물면 Flutter 3.50 의 iOS debug 앱에서 `activate` 로 고른 App Check 방식이 무시돼, App Check 를 요구하는 호출이 거부된다.
- iOS 의 Google 로그인 패키지 `google_sign_in_ios ^6.4.0` 을 직접 의존으로 둔다 — Firebase iOS SDK 13 과 함께 풀리는 첫 판이다. 이 판부터 iOS 의 Google 설정을 덜 마친 앱은 Google 버튼을 누르면 안내 배너 대신 꺼지고, 로그에 빠진 설정이 나온다. 위저드를 마친 앱은 그대로다. `docs/setup.md` 의 중단 안내와 Google 「문제 해결」 이 이것을 적는다.
- 코드 생성 패키지를 `freezed` 4 · `json_serializable` 6.15 로 올리고, 함께 오르는 `riverpod` 은 3.5 다.
- 네이버 웹 로그인의 `flutter_web_auth_2` 를 alpha 고정에서 정식판 `^6.0.0` 으로 바꾼다. Android 에서 로그인 탭이 열리고 1초 안에 닫으면 취소 대신 탭이 한 번 더 열릴 수 있다.

### Fixed

- `docs/guide.md` 「내 기능 추가하기」 의 메모 입력 시트 예시가 킷 시험(디자인 값 리터럴 검사)을 통과하지 못하던 것을 고친다.
- `docs/guide.md` 「기기 배경화면 색(dynamic color) 켜기」 의 예시를 따르면 `fvm flutter analyze` 가 `prefer_int_literals` 2건으로 실패하던 것을 고친다.
- `docs/guide.md` 「iOS 의존성 관리 (SPM)」 ③ (다) 의 검사 명령이 새 Firebase 패키지의 선언 꼴도 읽는다.
- `docs/setup.md` 의 Google 「문제 해결」 이 적던 iOS 증상을 실제 증상으로 고친다.

## [1.0.0-rc.26] - 2027-01-01

### 사용자 조치

- `docs/guide.md` 「Cloud Storage · 프로필 사진」 대로 `lib/features/settings/data/profile_photo_repository.dart` 에 자르기 · 필터를 끼운 저장소는 merge 가 충돌 없이 끝났어도 자르기가 `stripPhotoMetadata` 를 부르는 줄보다 위에 있는지 본다 — `try {` 바로 뒤에 끼운 자르기는 충돌 없이 합쳐질 수 있고, 그러면 자른 결과가 올라가지 않는다. 자르기가 그 줄보다 아래에 있거나 `CONFLICT (content)` 가 났다면, 충돌 블록은 킷 쪽을 받고 옛 자르기 줄을 지운 뒤 `final edited = picked;` 를 `final edited = await <내 함수>(picked);` 로 바꾼다(내 함수는 `XFile` 을 받아 `XFile` 을 돌려준다 · 자르기 import 가 충돌 블록과 함께 빠졌으면 다시 더한다). 자르기 말고 다른 고침(고정한 `contentType` · 따로 뺀 올리기 메서드 등) 때문에 이 파일에 `CONFLICT (content)` 가 났을 때도 충돌 블록은 킷 쪽을 받고, 그 고침을 다시 넣는다면 `stripPhotoMetadata` 가 돌려준 `bytes` 와 `contentType` 을 올리게 한다. 끼우지 않았고 이 파일에 충돌도 없다면 할 일이 없다.
- 프로필 사진을 Storage 에 직접 올리는 코드(Android 에서 되찾은 사진을 이어 올리는 코드 등)를 더한 저장소는 그 코드도 원본 대신 `stripPhotoMetadata` 가 돌려준 `bytes` 를 `putData` 로 올리게 고친다(돌려준 값이 null 이면 올리지 않는다) — 이런 코드는 merge 가 충돌도 분석 오류도 없이 끝날 수 있고, 그대로 두면 그 코드가 올린 파일에 촬영 위치가 남을 수 있다. 킷의 `_resolveContentType` 이나 `sniffImageContentType` 을 부르던 코드는 분석 오류가 난다 — 두 함수는 없어졌고, 형식은 `stripPhotoMetadata` 가 돌려준 `contentType` 을 쓴다. 더하지 않았다면 할 일이 없다.

### Added

- 앱이 보이는 동안 온 푸시를 종류나 화면 상태에 따라 띄우지 않는 자리가 생긴다. `lib/features/notifications/application/app_foreground_notification.dart` 의 `shouldShowAppForegroundNotification`(킷 판은 모두 띄운다)이 푸시의 `data` 전체와 내 provider 를 읽는 함수를 받아 `false` 를 돌려주면, 그 푸시는 Android 와 iPhone 모두에서 배너 · 소리 · 배지가 없고 알림 목록에도 남지 않는다. 함수를 그대로 두면 알림 동작이 그대로이고, 앱이 뒤에 있거나 꺼져 있을 때 온 푸시에는 묻지 않는다. 함수가 오류를 던지거나 iPhone 에서 답이 1초 안에 오지 않으면 띄운다고 답한 것으로 본다. iPhone 에서는 새 알림 delegate(`ios/Runner/ForegroundNotificationGate.swift`)가 함수에 묻는다 — 내 `AppDelegate.swift` 가 알림 delegate 를 먼저 달아 둔 저장소는 킷이 그 자리를 건드리지 않아 알림 처리가 그대로이고, iPhone 에서는 함수가 불리지 않아 가린 종류도 뜬다(Android 는 그대로 묻는다). 내가 더한 플러그인이 등록되면서 그 자리를 자기 것으로 바꾸는 저장소는 킷이 단 delegate 가 밀려나 iPhone 에서 함수가 불리지 않을 수 있다. 이 파일은 사용자 소유 표면 50행(킷이 고칠 가능성 `없음`)이고, 쓰는 법과 종류로 가리는 예시는 `docs/guide.md` 「앱이 보이는 동안 온 알림 가리기」 에 있다. 킷 시험은 이 함수 대신 시험용 함수를 넣으므로 함수를 채워도 그대로 돈다. 바뀐 파일은 `app_foreground_notification.dart`(새) · `app_foreground_notification_slot.dart`(새) · `foreground_notification_channel.dart`(새) · `notification_tap_handler.dart` · `local_notifications_service.dart`(주석) · `ios/Runner/ForegroundNotificationGate.swift`(새) · `ios/Runner/AppDelegate.swift` · `ios/Runner.xcodeproj/project.pbxproj` · `docs/guide.md` · `docs/maintainer/regression-guards.md` · 시험이고, 고쳐진 파일 넷(`notification_tap_handler.dart` · `local_notifications_service.dart` · `AppDelegate.swift` · `project.pbxproj`)과 아래 옛 고침이 있는 `messaging_service.dart` 를 고치지 않았고 새 경로에 자기 파일이 없으면 merge 로 끝난다. `bin/rename.dart` 로 앱 ID 를 바꾸거나 Xcode 로 Team 을 고르거나 Swift 파일을 더해 `project.pbxproj` 가 바뀐 저장소도 충돌 없이 합쳐진다. `AppDelegate.swift` 는 `func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {` 줄과 그 아래 `GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)` 줄 사이에 줄을 더했거나 그 두 줄을 고치거나 지운 저장소에서 `CONFLICT (content)` 가 나고, 내 고침을 살리되 킷 줄이 `GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)` 보다 앞에 오게 한다. `project.pbxproj` 는 `AppDelegate.swift` 가 든 네 줄과 저마다의 바로 다음 줄 사이에 줄을 더했거나 그 여덟 줄을 고치거나 지운 저장소(`NaverHostChannel.swift` 를 프로젝트에서 뺀 저장소 등)에서 `CONFLICT (content)` 가 나고, 내 고침을 살리고 `ForegroundNotificationGate.swift` 가 든 킷 줄 넷을 남긴다. `notification_tap_handler.dart` 나 `local_notifications_service.dart` 를 고친 저장소는 더하거나 고치거나 지운 자리가 킷이 바꾼 줄이나 그 바로 옆이면 `CONFLICT (content)` 가 나고, 킷 쪽 줄을 받은 뒤 내 고침을 다시 넣는다. 앱이 보이는 동안 띄우지 않으려고 넣어 둔 옛 고침 — `_showForeground` 에 넣은 조건 · `messaging.setForegroundPresentationOptions()` 줄을 지운 것 · `lib/features/notifications/data/messaging_service.dart` 의 `setForegroundPresentationOptions` 에서 `alert` · `badge` · `sound` 를 끈 것 — 은 충돌이 나든 안 나든 킷 판으로 되돌리고 그 판정을 `shouldShowAppForegroundNotification` 으로 옮긴다. `if (defaultTargetPlatform != TargetPlatform.android) return;` 바로 뒤에 넣은 조건은 충돌 없이 그대로 남아 Android 에서만 듣고, 표시 옵션을 끈 고침도 충돌 없이 그대로 남아 iPhone 에서는 함수가 띄우라고 답해도 뜨지 않는다. `app_foreground_notification.dart` · `ForegroundNotificationGate.swift` 같은 새 경로에 자기 파일을 이미 둔 저장소는 `CONFLICT (add/add)` 가 나고, 자기 파일을 다른 이름으로 옮긴 뒤 킷 판을 받는다.
- 내 함수에 npm 패키지를 더하는 길이 사용자 소유 표면에 든다. `functions/package.json` 의 `dependencies` · `devDependencies`(51행)와 `functions/pnpm-lock.yaml`(52행)은 둘 다 킷이 고칠 가능성 `중간` 이다. 더하는 명령과 함께 커밋할 두 파일은 `docs/guide.md` 「Cloud Functions 함수 더하기」 ① 에, 킷 업데이트와 충돌했을 때 푸는 순서와 명령은 표의 두 행에 있다. 바뀐 파일은 `docs/guide.md` · 시험이다.
- 계정 정보 화면의 프로필 사진 행을 누르면 사진 메뉴가 열리기 전에 내 앱이 먼저 판정하는 자리가 생긴다. `lib/features/settings/presentation/app_profile_photo_menu.dart` 의 `shouldOpenAppProfilePhotoMenu`(킷 판은 늘 연다)가 `false` 를 돌려주면 사진 메뉴가 열리지 않고 킷은 아무것도 보이지 않는다 — 까닭을 알리는 창은 이 함수가 받은 context 로 직접 띄우고, 창이 닫히기를 기다렸다가 답해도 된다. 함수를 그대로 두면 화면 · 동작이 그대로다. 답을 기다리는 동안 행을 다시 누르면 무시하고, 함수가 오류를 던지면 `true` 로 답한 것으로 보고 오류 보고에 오류 타입만 남긴다. `true` 여도 그때 계정 정보 화면이 맨 앞이 아니거나(내 창이 아직 떠 있을 때 포함) 로그아웃했거나 사진을 바꾸는 중이면 메뉴를 열지 않는다. 알려 주는 자리이고 쓰기를 막는 장치가 아니다 — 실제로 막으려면 `storage.rules` · `firestore.rules` 에 조건을 더한다. 이 파일은 사용자 소유 표면 53행(킷이 고칠 가능성 `없음`)이고, 쓰는 법과 까닭 창을 띄우는 예시는 `docs/guide.md` 「프로필 사진 바꾸기를 막고 까닭 알리기」 에 있다. 킷 시험은 이 함수 대신 시험용 함수를 넣으므로 함수를 채워도 그대로 돈다. 바뀐 파일은 `app_profile_photo_menu.dart`(새) · `app_profile_photo_menu_slot.dart`(새) · `profile_photo_menu_decider.dart`(새) · `profile_photo_tile.dart` · `docs/guide.md` · `docs/maintainer/regression-guards.md` · 시험이고, 그 파일들을 고치지 않았고 새 경로에 자기 파일이 없으면 merge 로 끝난다. `profile_photo_tile.dart` 를 고친 저장소는 고친 자리가 킷이 바꾼 줄과 겹치거나 맞닿으면 `CONFLICT (content)` 가 나고, 킷 쪽 줄을 받은 뒤 내 고침을 다시 넣는다 — 행을 누를 때 메뉴를 막으려고 넣어 둔 조건은 새 함수로 옮긴다.

### Changed

- 프로필 사진을 올리기 전에 촬영 위치 · 기종 · 촬영 시각 · 설명 글을 지운다. 방향과 색 정보는 남기고 그림 데이터는 다시 압축하지 않으므로 사진은 같은 방향 · 같은 색 · 같은 화질로 보인다 — 지우는 코드는 새 파일 `lib/features/settings/data/photo_metadata_stripper.dart` 의 `stripPhotoMetadata` 이고 새 패키지는 없다. 앞서 올린 사진과, 업데이트하지 않은 앱이 올리는 사진에는 촬영 위치가 남을 수 있다. JPEG · PNG · GIF 가 아니거나 끝까지 읽지 못한 사진은 이제 올리지 않고 「이 사진은 사용할 수 없습니다. 다른 사진을 선택해 주세요.」 를 보인다. 5MB 를 넘는 사진도 「사진을 올리지 못했습니다. 잠시 후 다시 시도해 주세요.」 대신 이 문구를 보이고, 네트워크 등으로 올리지 못했을 때의 문구는 그대로다. 이 거부는 새 예외 `ProfilePhotoRejectedException`(`ProfilePhotoUploadException` 의 하위 타입)이라 예외 종류를 모두 나열한 내 `switch` 는 그대로 컴파일된다. `ProfilePhotoActionResult` 에는 `rejected` 가 더해져, 이 enum 의 갈래를 모두 나열한 내 `switch` 는 그 갈래를 더할 때까지 컴파일 오류가 난다. 새 문구의 ARB 키는 `errorProfilePhotoUnusable` 이다. 바뀐 파일은 `photo_metadata_stripper.dart`(새) · `profile_photo_repository.dart` · `profile_photo_notifier.dart` · `profile_photo_tile.dart` · `lib/core/error/app_exception.dart` · `lib/core/l10n/exception_l10n.dart` · `app_login_event_dispatch.dart`(주석) · `lib/l10n/` 의 ARB 셋과 생성 파일 · `docs/guide.md` · `docs/maintainer/regression-guards.md` · 시험이고, 그 파일들을 고치지 않았다면 merge 로 끝난다(`profile_photo_repository.dart` 를 고쳤거나 사진을 직접 올린다면 위 「사용자 조치」).

## [1.0.0-rc.25] - 2026-12-22

### Added

- App Check 를 요구하지 않는 callable 을 두는 자리가 생긴다. `functions/test/app_check_exemptions.ts` 의 `APP_CHECK_EXEMPTIONS`(킷 판은 빈 목록)에 파일 · 까닭 · 대신 지키는 것을 적은 파일의 callable 만 `enforceAppCheck: false` 를 쓸 수 있고, 킷의 함수 파일은 적을 수 없다. `functions/` 의 `pnpm test` 는 목록 밖에서 App Check 를 요구하지 않는 callable 과 잘못 적은 항목(파일 없음 · 빈 칸 · 같은 파일 두 번 · 킷 파일 등)을 찾으면 실패한다. 이 파일은 사용자 소유 표면 49행(킷이 고칠 가능성 `없음`)이고, 쓰는 법 · 받아들이는 단점 · 권한 검사 예시는 `docs/guide.md` 「App Check 를 요구하지 않는 함수 두기」 에 있다. 판정은 소스 글자를 세므로, `onCall` · `onCallGenkit` 이름 바로 뒤에(사이에는 공백 · 주석 · 제네릭 `<…>` 만 두고, 제네릭 안에는 앞에 영문자 · 숫자 · `_` 가 붙지 않은 `onCall` 글자가 없다) `(` 가 오지 않는 호출(이름을 바꾼 import 는 실패로 본다) · 옵션을 켜고 그렇게 부른 호출(`onCall?.({enforceAppCheck: true}, h)` 등)이 가리는 같은 파일의 옵션 없는 callable(`onCall(h)` 등 · 켠 호출 하나가 하나씩 가린다) · 세어진 `enforceAppCheck: true` 글자가 그 호출의 실제 값이 아닌 호출(호출 밖 글자 · `true && isProd` · 뒤에 펼친 옵션 등) · 주석 제거가 어긋나는 자리(정규식 리터럴 속 `/*` 등)의 호출은 놓친다 — 목록은 `functions/test/app_check_sentinel.test.ts` 머리말 「한계」 · 「주석 제거의 한계」 에 있다. `enforceAppCheck: true` 글자 수가 그 파일의 호출 수와 다르거나 `enforceAppCheck: false` 글자가 있는 파일(켠 callable 과 옵션을 빠뜨린 callable 을 섞은 파일 · 옵션 상수(`const OPTS = {enforceAppCheck: true}`)를 callable 둘 이상에 넘긴 파일 · `setGlobalOptions` 에 `enforceAppCheck` 를 더한 `src/index.ts` · 문자열 속 `onCall(` 이 있는 파일 등)이 있는 저장소는 merge 뒤 `pnpm test` 가 실패한다 — guide 「Cloud Functions 함수 더하기」 대로 만든 callable 은 해당하지 않는다. `onCall` 을 다른 이름으로 import 한 파일(`import {onCall as x}`)도 merge 뒤 `pnpm test` 가 실패한다 — `onCall` 은 이름 그대로 import 해 쓴다. 두 sentinel(`functions/test/app_check_sentinel.test.ts` · `functions/test/unauthenticated_message_sentinel.test.ts`)은 이제 `src/` 의 `.ts` 밖 `.mts` · `.cts` · `.tsx` 파일도 읽는다 — 그런 파일에 위 꼴의 callable 이나 SDK message 그대로의 `new HttpsError("unauthenticated", "Unauthenticated")` 를 둔 저장소도 merge 뒤 `pnpm test` 가 실패한다. 바뀐 파일은 `functions/test/app_check_exemptions.ts`(새) · `functions/test/app_check_exemption_entry.ts`(새) · `functions/test/app_check_sentinel.test.ts` · `docs/guide.md` · 시험이고, sentinel 시험 파일을 고치지 않았고 새 두 경로에 자기 파일이 없으면 merge 로 끝난다. sentinel 시험 파일(`functions/test/app_check_sentinel.test.ts`)을 직접 고쳐 예외를 넣었던 저장소는 merge 에서 충돌이 나든 안 나든 그 고침을 지우고(판정 쪽을 고친 저장소는 `CONFLICT (content)` 가 나며 충돌 블록에서는 킷 쪽을 받는다) 그 예외를 `app_check_exemptions.ts` 항목으로 옮긴다 — 파일 수집 함수 안에 넣은 건너뛰기는 넣은 자리에 따라 충돌이 나기도 하고(확장자 조건 줄을 고친 꼴 등) 충돌 없이 그대로 남기도 해(`for` 줄 바로 뒤에 넣은 꼴 등), 남은 건너뛰기는 그 파일을 판정에서 계속 빼므로 반드시 지운다. `functions/test/app_check_exemptions.ts` 와 같은 경로에 자기 파일을 이미 둔 저장소는 `CONFLICT (add/add)` 가 나고, 자기 파일을 다른 이름으로 옮긴 뒤 킷 판을 받는다.

## [1.0.0-rc.24] - 2026-12-20

### 사용자 조치

- `docs/guide.md` 「기기 배경화면 색(dynamic color) 켜기」 2단계대로 `lib/app.dart` 의 `MaterialApp.router(...)` 를 `DynamicColorBuilder` 로 감싼 저장소는 이 판을 받을 때 `lib/app.dart` 에서 `CONFLICT (content)` 가 1곳 난다 — 충돌 블록은 킷 쪽을 받은 뒤 그 `MaterialApp.router(...)` 를 같은 2단계대로 다시 감싸고(파일 맨 위 import 는 이미 있다) `fvm dart format lib/app.dart` 를 돌린다. 감싸지 않았다면 할 일이 없다.

### Added

- 모든 화면 위에 막는 화면을 덮는 자리가 생긴다. `lib/features/app_block/presentation/app_block_screen.dart` 의 `buildAppBlockScreen`(킷 판은 null 을 돌려줘 막지 않는다)이 화면을 돌려주면 앱을 켤 때 · 백그라운드에서 돌아올 때 · 함수가 지켜본 값이 바뀔 때 로그인 전 화면을 포함한 모든 화면 위에 그 화면이 덮이고, null 을 돌려주면 보던 화면이 그대로 돌아온다. 함수를 그대로 두면 화면 · 동작이 그대로다. 이 파일은 사용자 소유 표면 48행(킷이 고칠 가능성 `없음`)이고, 쓰는 법과 최소 지원 버전 안내 예시는 `docs/guide.md` 「막는 화면 끼우기」 에 있다. `App` 을 그리는 킷 시험은 막지 않는 시험용 함수를 넘기므로 함수를 채워도 킷 시험은 그대로 돈다. 바뀐 파일은 `app_block_screen.dart`(새) · `app_block_slot.dart`(새) · `app_block_overlay.dart`(새) · `lib/app.dart` · `docs/guide.md` · `docs/maintainer/regression-guards.md` · 시험이고, `lib/app.dart` 를 고치지 않았다면 merge 로 끝난다. `lib/app.dart` 에 줄을 더해 둔 저장소는 더한 줄이 `import 'core/theme/app_theme.dart';` · `/// 마무리 동안 어느 화면 · 다이얼로그 위에서든 진행 오버레이가 덮이게 한다.` · `/// 앱의 루트 위젯을 생성한다.` · `const App({super.key});` · `// 그 바깥을 내비게이션 바 기본 값 영역이 감싸 스플래시가 바꾼 값을 되돌린다.` · `builder: (context, child) => AppSystemBarsRegion(` · `child: SessionEndingOverlay(child: child ?? const SizedBox.shrink()),` 바로 뒤에 있으면 그 자리에서 `CONFLICT (content)` 가 나고(충돌 블록에서 킷 쪽 줄을 받은 뒤 내 줄을 다시 더한다), 그 밖의 자리이면 충돌 없이 합쳐진다. guide 대로 `theme:` · `darkTheme:` 에 시드를 직접 넘겼거나 `theme:` 줄에 `copyWith` 를 붙인 저장소도 충돌 없이 합쳐진다.

## [1.0.0-rc.23] - 2026-12-18

### 사용자 조치

- Kakao · Naver · LINE 을 켠 flavor 는 약관 버전(`lib/features/terms/presentation/app_terms_version.dart` 의 `appTermsVersion`)을 올린 앱 빌드를 내기 전에 `bash scripts/deploy_functions.sh <flavor> --apply` 로 함수를 다시 배포한다 — 이 판 전의 함수는 1 보다 큰 약관 버전을 받지 않아, 그 수단으로 처음 가입한 계정에 서버가 동의 기록을 쓰지 않는다. 약관 버전을 올리지 않으면 동작은 그대로다.
- Kakao · Naver · LINE 을 켠 적이 없는 저장소는 위 항목을 할 일이 없다.
- `lib/features/terms/presentation/terms_notifier.dart` 의 `TermsNotifier.currentVersion` 값을 직접 고친 저장소는 이 판을 받을 때 그 줄에서 `CONFLICT (content)` 가 난다 — 충돌 블록은 킷 쪽 줄(`static const int currentVersion = appTermsVersion;`)을 받고, 내 값을 `app_terms_version.dart` 의 `appTermsVersion` 으로 옮긴다. 같은 저장소가 `functions/src/shared/terms_acceptance_json.ts` 의 `SERVER_TERMS_CURRENT_VERSION` 도 함께 올렸다면 그 줄에서도 `CONFLICT (content)` 가 난다 — 킷 쪽을 받는다(그 상수는 없어지고 서버는 1 이상의 정수를 받는다). 두 값을 고치지 않았다면 할 일이 없다.
- 알림 탭으로 열 화면을 더하며 `lib/features/notifications/application/notification_route.dart` 의 `kNotificationRoutableRoutes` 와 `test/features/notifications/application/notification_route_test.dart` 의 허용 목록 기대 Set 에 경로를 한 줄씩 더해 둔 저장소는 이 판을 받은 뒤 그 경로를 `lib/features/notifications/application/app_notification_routes.dart` 의 `appNotificationRoutes` 로 옮긴다(꼴은 `docs/guide.md` 「홈 화면 바꾸기」 ④ 의 3단계). 더해 둔 줄이 목록의 첫 줄(여는 `{` 줄 바로 다음)이면 그 파일에서 `CONFLICT (content)` 가 난다 — 충돌 블록은 킷 쪽을 받는다(더해 둔 줄은 블록과 함께 빠진다). 그 밖의 자리이면 merge 가 충돌 없이 끝나고 분석 · 시험도 통과하지만, 더해 둔 줄은 킷 기본 목록 `kKitNotificationRoutes` 와 킷 시험의 킷 기본 기대 Set 안에 남는다 — 두 파일에서 그 줄을 지운다. 두 파일에 경로를 더하지 않았다면 할 일이 없다.
- 「홈 화면 바꾸기」 ③ 의 5단계로 클라이언트 `lib/features/notifications/data/test_push_client.dart` 와 그 시험을 지운 저장소는 이 판을 받을 때 그 두 파일에서 `CONFLICT (modify/delete)` 가 난다 — 지운 상태 그대로 `git rm lib/features/notifications/data/test_push_client.dart test/features/notifications/data/test_push_client_test.dart` 로 푼다. 두 파일을 지우지 않았다면 할 일이 없다.

### Added

- 약관을 고친 뒤 이미 동의한 사용자에게 다시 동의를 받는 자리가 생긴다. `lib/features/terms/presentation/app_terms_version.dart` 의 `appTermsVersion`(킷 판은 1)을 올리면, 그보다 낮은 버전으로 동의한 로그인 계정과 게스트 기기가 새 빌드에서 온보딩 화면으로 가 필수 확인 행까지 다시 체크해야 진행하고, 새 버전과 동의 시각이 기록된다. 값을 그대로 두면 화면 · 동작이 그대로다. `TermsNotifier.currentVersion` 은 이 값을 가리키고 이름은 그대로라 이 이름을 쓰는 내 코드 · 시험은 고칠 곳이 없다. 이 파일은 사용자 소유 표면 46행(킷이 고칠 가능성 `없음`)이고, 쓰는 법은 `docs/guide.md` 「약관을 고친 뒤 동의 다시 받기」 에 있다. 킷 시험은 이 값을 따라가거나 시험용 버전을 넣어 보므로 값을 올려도 그대로 통과한다. 바뀐 파일은 `app_terms_version.dart`(새) · `terms_notifier.dart` · `docs/guide.md` · `docs/setup.md` · 시험이고, 그 파일들을 고치지 않았다면 merge 로 끝난다.
- 알림 탭으로 열 화면에 앱이 경로를 더하는 자리가 생긴다. `lib/features/notifications/application/app_notification_routes.dart` 의 `appNotificationRoutes`(킷 판은 빈 목록)에 경로를 더하면 알림 `data.route` 가 그 경로와 정확히 같을 때 그 화면으로 간다 — 더하는 화면은 킷 기본 화면처럼 홈(또는 앱 안 부모) GoRoute 의 `routes` 안에 둔다. 킷 기본 다섯 경로(홈 · 설정 · 계정 정보 · 이용약관 · 개인정보처리방침)는 새 이름 `kKitNotificationRoutes` 에 있고 앱이 뺄 수 없다. `kNotificationRoutableRoutes` 는 이름이 그대로이고 킷 기본과 앱이 더한 경로를 합친 목록이 되며, `const` 가 아니게 되어 내 코드가 이 이름을 `const` 선언 · 기본 인자처럼 상수가 필요한 자리에서 쓰면 컴파일 오류가 난다 — 그 자리는 `final` 이나 실행 때 읽기로 바꾼다. 이 파일은 사용자 소유 표면 47행(킷이 고칠 가능성 `없음`)이고, 쓰는 법은 `docs/guide.md` 「홈 화면 바꾸기」 ④ 에 있다. 경로를 더할 때 `test/features/notifications/application/notification_route_test.dart` 의 허용 목록 기대 Set 은 더는 고치지 않는다. 바뀐 파일은 `app_notification_routes.dart`(새) · `notification_route.dart` · `docs/guide.md` · `docs/maintainer/regression-guards.md` · 시험이고, 그 파일들을 고치지 않았다면 merge 로 끝난다(고쳤다면 위 「사용자 조치」).
- callable 실패가 오프라인 모양인지 가르는 공개 함수 `isOfflineCallableFailure`(`lib/core/functions/offline_callable_failure.dart` · 새 파일)가 생긴다. code `unavailable` · `deadline-exceeded` 와 details 없는 `unknown` 이면 참이고, 내 callable 을 부르는 코드도 서버 거부(`details.reason`)와 `classifyAppCheckRejection` 을 본 뒤 이 함수로 오프라인을 가를 수 있다 — 쓰는 법은 `docs/guide.md` 「Firestore 저장소 · 보안 규칙」 의 「오류 처리」 가운데 「callable 오프라인 판정」 항목에 있다. 같은 이름의 판정 함수를 이 새 파일과 다른 경로의 내 파일에 두고 킷 `lib/core/functions/callable_rejection.dart` 와 함께 import 하는 저장소도 이 판을 받을 때 merge 가 충돌 없이 끝나고 분석도 통과한다. 내 판정 파일이나 그 시험을 새 파일과 같은 경로(`lib/core/functions/offline_callable_failure.dart` · `test/core/functions/offline_callable_failure_test.dart`)에 두었다면 그 파일에서 `CONFLICT (add/add)` 가 난다 — 충돌한 파일은 킷 쪽을 받고, 내 함수가 같은 이름 · 같은 꼴이었다면 부르는 코드는 고치지 않아도 분석을 통과한다. 내 함수 대신 킷 함수를 쓰려면 그 함수를 부르는 파일마다 내 판정 파일 import 를 `offline_callable_failure.dart` import 로 바꾼다 — 한 파일이 두 판정 파일을 함께 import 하면 이름이 겹쳐 분석 오류(`ambiguous_import`)가 난다. 바뀐 파일은 `offline_callable_failure.dart`(새) · `docs/guide.md` · `docs/maintainer/regression-guards.md` · 시험이고, 그 파일들을 고치지 않았고 새 파일 자리에 내 파일이 없다면 merge 로 끝난다.

### Changed

- Kakao · Naver · LINE 로그인 함수(`kakaoCustomToken` · `naverCustomToken` · `naverWebCustomToken` · `lineCustomToken`)가 첫 가입 때 앱이 보낸 약관 동의를 기록하면서 약관 버전의 상한을 두지 않는다 — 1 이상의 정수면 그 버전으로 `users/{uid}.termsAccepted` 를 쓰고, 1 미만 · 정수가 아닌 값 · JavaScript 가 정확히 나타내지 못하는 큰 정수는 지금처럼 기록하지 않고 로그인은 계속한다. 바뀐 파일은 `functions/src/shared/terms_acceptance_json.ts` · 시험이고, 그 파일을 고치지 않았다면 merge 로 끝난다 — 배포는 위 「사용자 조치」 를 본다.

### Fixed

- iPhone 이 오프라인(비행기 모드 · Wi-Fi 끔)일 때 callable 함수 호출이 실패하면 인터넷 연결 오류 대신 다른 안내가 떴다 — Dev Tools 의 테스트 알림 · Kakao · Naver · LINE 로그인 · 재인증 · `emailDelivery` 가 `kit` 일 때의 인증 메일과 비밀번호 재설정 메일은 「서비스를 일시적으로 사용할 수 없습니다.」, 회원탈퇴 확인과 탈퇴 진행 화면의 계정 삭제 실패는 「회원탈퇴에 실패했습니다. 다시 시도해 주세요.」, 계정 정보에서 Kakao · Facebook · Naver · LINE 연결 해제는 「{provider} 앱 연결을 해제하지 못해 연결을 유지했습니다. 잠시 후 다시 시도해 주세요.」(`{provider}` 자리는 수단 이름)였다. iOS 의 `cloud_functions` 는 오프라인 전송 실패를 details 없는 code `unknown` 으로 넘기는데, 킷의 callable 오류 분류가 `unavailable` · `deadline-exceeded` 만 오프라인으로 봤기 때문이다. 이제 그 모양도 오프라인으로 분류해 「인터넷 연결이 없습니다.」 를 보이고, 회원탈퇴 확인과 탈퇴 진행 화면의 계정 삭제 실패는 「네트워크 또는 서비스 오류로 회원탈퇴에 실패했습니다. 잠시 후 다시 시도해 주세요.」, Kakao · Facebook · Naver · LINE 연결 해제는 「네트워크 또는 서비스 오류로 연결을 해제하지 못했습니다. 잠시 후 다시 시도해 주세요.」 를 보인다 — Android 는 `cloud_functions` 가 오프라인 전송 실패(IOException)를 이미 `unavailable` 로 넘기므로 그 안내가 전과 같고, Android 에서도 details 없는 `unknown` 이 오면 같은 분류를 받는다. 계정 연결 · 킷 쪽 연결 해제의 문구와 탈퇴 진행 화면의 행 상태는 전과 같다. 앱 로그인 이벤트 함수(`handleAppLoginEvent`)가 받는 `failure` 값은 iPhone 오프라인 로그인 실패에서 `service_unavailable` 대신 `network` 가 된다(값의 종류는 그대로다). 바뀐 파일은 `lib/features/auth/data/auth_repository.dart` · `lib/features/settings/data/settings_repository.dart` · `lib/features/settings/data/disconnect/disconnect_step.dart` · `lib/features/notifications/data/test_push_client.dart` · `lib/core/functions/callable_rejection.dart`(주석) · 시험이고, 그 파일들을 고치지 않았다면 merge 로 끝난다(두 파일을 지웠다면 위 「사용자 조치」).

## [1.0.0-rc.22] - 2026-12-10

### 사용자 조치

- 켠 flavor 마다 `bash scripts/deploy_functions.sh <flavor> --apply` 로 함수를 다시 배포해 계정 삭제 정리 함수 `cleanupDeletedAccount` 를 올린다 — 모든 프로젝트에 배포되는 공통 함수이고, 아래 더한 동작은 배포한 뒤에 나타난다.
- 조직(Google Workspace) 계정으로 만든 프로젝트는 그 배포 전에 App Engine 기본 서비스 계정(`<your-project-id>@appspot.gserviceaccount.com`)에 `roles/datastore.user` · `roles/storage.objectUser` 를 붙인다 — 명령은 `docs/setup.md` 「조직 계정 프로젝트에서 함수 배포가 막히면」 에 있고, 역할이 없어도 배포는 성공하지만 계정을 지울 때 정리가 실패해 함수 로그에만 남는다.
- 계정 삭제 정리 함수를 배포하기 전에 Firebase 콘솔 · Admin SDK 단건 삭제로 지운 계정은 데이터가 그대로 남아 있다 — Kakao · Naver · LINE 으로 가입했거나 그 수단을 연결한 계정은 그 수단으로 로그인하면 지운 계정의 uid 로 Auth 계정만 새로 생기고 남아 있던 데이터가 다시 붙으며, 다른 계정에 그 수단을 연결하면 거부된다. 정리하려면 그 수단으로 로그인한 뒤 앱의 「회원탈퇴」 를 한다. Google · Apple · Facebook · 이메일만 쓴 계정은 다시 로그인해도 지운 uid 로 돌아가지 않고(Google · Apple · Facebook 로그인은 새 uid 의 새 계정이 되고, 이메일 로그인은 실패하고, 다시 가입하면 새 uid 가 된다) 옛 uid 의 데이터는 남는다 — 그 uid 를 알면 정리 단계 함수 셋(`functions/src/auth/account_cleanup_steps.ts`)과 `deleteUidRateLimitDocs`(`functions/src/shared/rate_limit.ts`)를 그 uid 로 부른다.
- 개인 Google 계정으로 만든 프로젝트는 둘째 항목을 할 일이 없다.

### Added

- Firebase 콘솔 · Admin SDK 단건 삭제(`deleteUser`)로 계정을 지워도 앱의 회원탈퇴처럼 `users/{uid}` 문서 · 로그인 수단 묶음 기록 · Storage 파일 · 기기 알림 토큰 · uid 로 센 호출 횟수 제한 기록을 지우는 계정 삭제 정리 함수 `cleanupDeletedAccount` 를 더했다 — 일괄 삭제(`deleteUsers`)는 삭제 이벤트가 나지 않아 정리하지 않는다. 지우는 길마다의 정리 · 남는 것은 `docs/guide.md` 「알아 둘 동작」 의 「회원탈퇴」 에 있다. 바뀐 파일은 `functions/src/auth/cleanup_deleted_account.ts`(새 파일) · `functions/src/auth/account_cleanup_steps.ts`(새 파일) · `functions/src/index.ts` · `scripts/functions_manifest.json` · `docs/setup.md`(공통 함수 줄) · `docs/guide.md` · 시험이고, 그 파일들을 고치지 않았다면 merge 로 끝난다.

### Changed

- 회원탈퇴 함수(`deleteUserAccount`)가 Storage 파일 · 묶음 기록과 `users/{uid}` 문서 · 기기 알림 토큰을 지우는 단계를 계정 삭제 정리 함수와 같은 정리 단계 함수(`functions/src/auth/account_cleanup_steps.ts`)로 불러 쓴다 — 동작 · 순서 · 응답 · 로그는 그대로다. 바뀐 파일은 `functions/src/auth/delete_user_account.ts` 다.
- 위저드의 함수 빌드 계정 안내가 App Engine 기본 서비스 계정에 `roles/datastore.user` · `roles/storage.objectUser` 를 붙이는 명령도 보이고, 같은 명령을 `docs/setup.md` 「조직 계정 프로젝트에서 함수 배포가 막히면」 에 적었다. 바뀐 파일은 `tool/setup/steps/functions_step.dart` · `docs/setup.md` · 시험이다.

## [1.0.0-rc.21] - 2026-12-08

### 사용자 조치

- Kakao · Naver · LINE 을 켠 flavor 마다 `bash scripts/deploy_functions.sh <flavor> --apply` 로 함수를 다시 배포해 켠 수단의 로그인 함수(`kakaoCustomToken` · `naverCustomToken` · `naverWebCustomToken` · `lineCustomToken`)를 새로 올린다 — 아래 바뀐 동작 · 고친 점은 배포한 뒤에 나타난다.
- 이 판 전에 Kakao · Naver · LINE 으로 가입한 계정은 익명 계정을 이어 쓴 계정일 수 있다 — 익명 계정 자동 정리를 켰거나 켤 프로젝트면 그 계정을 앱의 「회원탈퇴」 로 지우고 다시 가입한다.
- Kakao · Naver · LINE 을 켠 적이 없는 저장소는 위 두 항목을 할 일이 없다.
- `lib/l10n/app_en.arb` · `app_ko.arb` · `app_ja.arb` 에서 `authSignInBlockedByGuestSession` 값을 내 문구로 고친 저장소는 이 판을 받을 때 그 줄과 `lib/l10n/generated/` 의 생성 파일에서 `CONFLICT (content)` 가 난다 — 킷이 그 키 이름을 `authSignInFailedEmailInUse` 로 바꾸고 문구에 `{provider}`(계정 연결 시트가 로그인하라고 한 수단 이름) 자리를 더했기 때문이다. 충돌 블록은 킷 쪽 줄을 받고, 내 문구를 새 키 값으로 옮겨 실패 원인(고른 계정의 이메일을 다른 계정이 이미 씀)에 맞게 고친 뒤 `fvm flutter gen-l10n` 으로 `lib/l10n/generated/` 를 다시 만들어(생성 파일의 충돌은 이것으로 풀린다) 함께 커밋한다. 「같은 키는 내 값」 대로 옛 줄을 남기면 `app_en.arb` 는 빌드가 `authSignInFailedEmailInUse` 를 찾지 못해 멈추고, `app_ko.arb` · `app_ja.arb` 는 그 문구가 영어로 뜬다. 내 시험이 옛 키를 쓰면 `authSignInFailedEmailInUse('<수단 이름>')` 으로 바꾼다.

### Changed

- 게스트로 둘러보다 Kakao · Naver · LINE 으로 처음 가입하면 서버가 새 계정을 만든다 — 지금까지는 둘러보던 익명 계정을 그 계정으로 이어 썼다. 둘러보던 익명 계정은 지우지 않고 빈 채로 남으며, 게스트 데이터는 새 계정으로 옮기지 않는다. 이미 가입한 사람이 게스트 상태에서 같은 수단으로 다시 로그인할 때 거부되던 두 경우(앱이 게스트에게 `users/{uid}` 문서를 써 두었을 때 · 그 수단의 이메일이 다른 계정의 이메일과 같을 때)는 이제 그 계정으로 로그인한다. 처음 가입인데 같은 이메일로 가입된 계정의 수단을 알 수 없으면 게스트 상태에서도 「이 이메일은 다른 방식으로 가입되어 있습니다. 처음 가입한 방식으로 다시 로그인해 주세요.」 로 거부한다. 서버 로그 이벤트 `kakao_anonymous_conflict` · `naver_anonymous_conflict` · `line_anonymous_conflict` · `identity_index_profile_set_failed` 는 더 나오지 않는다. 이 항목은 앱 코드 · 화면을 바꾸지 않는다 — 앱 문구가 바뀐 곳은 아래 계정 연결 시트 항목에 있다. 익명 계정이 생기고 남는 조건은 `docs/guide.md` 「익명 계정 정리」 에 있다. 바뀐 파일은 `functions/src/auth/identity_index.ts` · `functions/src/auth/kakao_custom_token.ts` · `functions/src/auth/naver_profile_to_custom_token.ts` · `functions/src/auth/line_custom_token.ts` · `functions/src/auth/account_exists_error.ts`(주석) · `functions/src/shared/caller_auth.ts`(주석) · `docs/guide.md` · `docs/maintainer/custom-token-provider-add-remove.md` · 시험이고, 그 파일들을 고치지 않았다면 merge 로 끝난다.
- 계정 연결 시트에서 기존 수단으로 로그인하다 고른 계정의 이메일을 다른 계정이 이미 쓰고 있어 실패하면, 「게스트로 이용 중이어서 기존 계정으로 로그인할 수 없습니다. 아래에서 다른 방식으로 로그인해 주세요.」 대신 「고른 계정의 이메일을 다른 계정이 이미 쓰고 있어 로그인하지 못했습니다. 가입할 때 쓴 카카오 계정이 맞는지 확인하거나, 아래에서 다른 방식으로 로그인해 주세요.」 가 뜬다(「카카오」 자리는 시트가 로그인하라고 한 수단 이름). 위 변경으로 게스트 상태가 이 실패의 원인이 아니게 됐다. 문구 키는 `authSignInBlockedByGuestSession` 에서 `authSignInFailedEmailInUse` 로 바뀌었고, 바뀐 파일은 `lib/features/auth/presentation/_widgets/account_linking_sheet.dart` · `lib/features/auth/data/auth_repository.dart`(문서 주석) · `lib/l10n/app_en.arb` · `app_ko.arb` · `app_ja.arb` · `lib/l10n/generated/` · 시험이다.

### Fixed

- 로그인하지 않은 상태에서 Kakao · Naver · LINE 으로 처음 가입할 때 그 이메일이 다른 수단으로 가입된 계정의 이메일과 같으면, 계정 연결 안내 대신 「알 수 없는 오류가 발생했습니다.」 로 끝났다. 서버가 Admin SDK 의 중복 이메일 오류 code(`auth/email-already-exists`)를 다른 이름으로 비교했기 때문이다. 이제 기존 계정의 수단을 알 수 있으면 그 수단을 안내하는 계정 연결 시트가 뜬다. 바뀐 파일은 `functions/src/auth/identity_index.ts` · 시험이고, 그 파일들을 고치지 않았다면 merge 로 끝난다.

## [1.0.0-rc.20] - 2026-12-07

### 사용자 조치

- 저장소에 같은 이름의 백업 규칙 파일(`android/app/src/main/res/xml/backup_rules.xml` · `android/app/src/main/res/xml/data_extraction_rules.xml`)이 있으면 merge 가 두 파일에 `CONFLICT (add/add)` 를 출력한다 — `docs/guide.md` 「사용자 소유 표면」 45행의 「충돌 시 조치」 로 풀고 `git commit --no-edit` 로 merge 를 마친다.
- `android/app/src/main/AndroidManifest.xml` 이 다른 이름의 백업 규칙 파일을 가리키면 그 속성 줄에서 `CONFLICT (content)` 가 난다 — 같은 45행의 「충돌 시 조치」 로 푼다.
- 내 시험이 백업 규칙 파일의 exclude 목록을 고정하고 있으면 그 목록에 `<exclude domain="sharedpref" path="." />` 줄을 더한다.
- 백업 규칙 파일이 없던 저장소는 할 일이 없다.

### Fixed

- 같은 이메일로 다른 수단에 가입된 계정이 있어 계정 연결 시트가 처음 누른 수단의 연결까지 맡는 경우(예: 처음 누른 수단이 Google 이거나 iPhone 에서 추적 허용(ATT)을 하지 않은 Facebook 일 때), 시트의 기존 수단 버튼(Google · Apple · Facebook)을 누르면 그 수단으로 기존 계정에 로그인한 다음 처음 누른 수단을 그 계정에 한 번 연결한다. 시트는 게스트이거나 로그인하지 않은 상태에서 열리는데 지금까지는 기존 계정에 로그인하지 않은 채 연결을 시도해, Apple 버튼은 일반 오류 안내와 함께 시트가 닫히고 게스트로 남았다. 로그인한 계정의 이메일이 시트가 안내한 계정의 이메일과 같을 때만 연결하고(다른 Apple ID · Google 계정을 고르면 그 계정으로 로그인만 한다), 연결을 건너뛰거나 연결이 실패해도 로그인은 그대로이며 기존 수단으로 로그인만 하는 시트 버튼과 같은 「… 계정으로 로그인했습니다. 다른 로그인 수단은 설정 > 내 계정 > 계정 연결에서 추가할 수 있습니다.」 안내가 뜬다. 로그인 단계가 실패하면 시트가 남고 로그인 실패 문구가 뜨며, 재인증을 요구하며 시트를 닫고 로그인 화면으로 보내던 동작은 없어진다. 시트 동작 설명은 `docs/guide.md` 「알아 둘 동작」 의 「같은 이메일로 다른 수단 로그인」 에 있다. `AuthRepository.linkPendingNativeCredential` 의 반환형이 `Future<Result<User>?>` 에서 `Future<Result<PendingLinkOutcome>?>`(새 `lib/features/auth/data/pending_link_outcome.dart` — `linked` · `signedInOnly`)로 바뀐다 — 이 메서드를 직접 부르거나 mock 하는 내 코드 · 시험은 성공 값을 `PendingLinkOutcome` 으로 받도록 고치고, 그런 코드가 없다면 고칠 곳이 없다. `lib/l10n/app_en.arb` 의 문구 키 10개는 설명(`description`)만 바뀌고 값은 그대로다. 바뀐 파일은 `lib/features/auth/data/auth_repository.dart` · `lib/features/auth/data/pending_link_outcome.dart`(새) · `lib/features/auth/presentation/_widgets/account_linking_sheet.dart` · `lib/features/auth/presentation/login_screen.dart`(주석) · `lib/core/error/app_exception.dart`(주석) · `lib/l10n/app_en.arb` · `lib/l10n/generated/app_localizations.dart` · `docs/guide.md` · 시험이고, 그 파일들을 고치지 않았다면 merge 로 끝난다.
- Apple 로그인을 한 번 한 Android 앱이 Google 백업 · 기기 간 이동으로 복원되면(앱을 지웠다가 다시 설치하거나 새 폰으로 옮긴 경우) Apple 로그인 · 연결 · 재인증이 Apple 화면을 열기 전에 「서비스를 일시적으로 사용할 수 없습니다.」 로 끝나고, 앱 데이터를 지울 때까지 계속 실패했다. Firebase 로그인이 `shared_prefs` 에 둔 키 파일은 백업으로 옮겨지지만 그 파일을 잠근 Android Keystore 열쇠는 옮겨지지 않기 때문이다. 이제 `android/app/src/main/AndroidManifest.xml` 의 `<application>` 이 새 규칙 파일 `android/app/src/main/res/xml/backup_rules.xml`(Android 11 이하) · `android/app/src/main/res/xml/data_extraction_rules.xml`(Android 12 이상 · Google 백업 · 기기 간 이동)을 가리키고, 세 곳 모두에서 `shared_prefs` 폴더를 통째로 뺀다. 이 규칙이 든 빌드는 그 전 빌드가 만든 백업을 복원할 때도 이 폴더를 받지 않으므로, 이미 증상이 난 설치는 앱을 업데이트하는 것만으로는 풀리지 않고 앱 데이터를 지우거나 앱을 지우고 새 빌드를 다시 설치하면 풀린다. 대가로 복원된 앱은 SharedPreferences 에 둔 값(약관 동의 · 온보딩 · 테마 · 언어 · 알림 처리 기록과 내 앱이 둔 값) 없이 온보딩부터 다시 시작하고, 사용자는 다시 로그인한다. 동작 설명은 `docs/guide.md` 「알아 둘 동작」 의 「앱 데이터 백업 · 복원」 에 있다. 바뀐 파일은 `android/app/src/main/AndroidManifest.xml` · `android/app/src/main/res/xml/backup_rules.xml`(새) · `android/app/src/main/res/xml/data_extraction_rules.xml`(새) · `docs/guide.md` · 시험이고, 그 파일들을 고치지 않았다면 merge 로 끝난다.
- 설정 위저드(`./setup.sh`)를 `--flavor stg` 나 `--flavor prod` 로 돌린 저장소에서 킷 시험 `test/tool/setup/firebase_app_files_test.dart` 의 T-20-STG-01 이 늘 실패했다(`isOptionsPlaceholder` 기대 true · 실제 false). 위저드는 그 flavor 의 Firebase 설정 파일 셋(`lib/core/firebase/firebase_options_<flavor>.dart` · `ios/config/<flavor>/GoogleService-Info.plist` · `android/app/src/<flavor>/google-services.json`)에 내 프로젝트 값을 쓰고 skip-worktree 로 커밋에서 빼 두는데, 시험이 그 파일을 작업 트리에서 읽었기 때문이다. 이제 시험은 세 파일을 git index(커밋 기준 자리표시)에서 읽어 위저드를 돌린 저장소에서도 통과하고, git 을 쓸 수 없는 트리(git 저장소가 아니거나 git 이 없음)에서만 작업 트리를 읽는다. 바뀐 파일은 `test/tool/setup/firebase_app_files_test.dart` 하나이고, 그 파일을 고치지 않았다면 merge 로 끝난다.
- 설정 위저드의 「앱 실행 · 로그인 확인」 · 「소셜 로그인 확인」 단계에서 iOS 실기기를 고르면, Apple 로그인을 켜지 않았거나 Apple 키 입력을 미룬 flavor 는 `ios/Flutter/<flavor>.xcconfig` 의 `DEVELOPMENT_TEAM` 이 빈 채로 빌드됐다 — Team ID 를 묻는 「App Check — DeviceCheck」 단계가 이 단계들 뒤에 돌기 때문이다. 이때 Flutter 는 이 Mac 키체인의 개발 인증서에서 서명 팀을 고르는데, 환경에 따라 빌드가 서명 오류로 끝나는 경우가 있었다. 이제 두 단계는 iOS 실기기를 골랐고 `DEVELOPMENT_TEAM` 이 비었거나 형식에 맞지 않으면 `flutter run` 전에 `Apple Team ID` 를 한 번 물어 그 파일에 쓰고, 입력을 끝내거나 형식이 세 번 틀리면 앱을 띄우지 않고 멈춘다. iOS 시뮬레이터 · Android 기기를 고르면 묻지 않고, 같은 실행의 뒤 단계는 다시 묻지 않는다. 설명은 `docs/setup.md` 「위저드 실행」 과 `docs/guide.md` 「iOS 서명」 에 있다. 바뀐 파일은 `tool/setup/steps/run_step.dart` · `tool/setup/steps/sign_in_check_step.dart`(주석) · `ios/Flutter/dev.example.xcconfig` · `ios/Flutter/stg.example.xcconfig` · `ios/Flutter/prod.example.xcconfig`(주석) · `docs/setup.md` · `docs/guide.md` · 시험이고, 그 파일들을 고치지 않았다면 merge 로 끝난다.

## [1.0.0-rc.19] - 2026-12-06

### Changed

- 설정 위저드 「로그인 수단 (이메일 · 익명)」 단계가 로그인 설정이 아직 없는 프로젝트를 초기화하기 전에, 이 초기화에서 Firebase 가 프로젝트를 Identity Platform 으로 업그레이드하고 익명 계정 자동 정리를 켠다는 것을 계획 줄에 알리고 값 표(프로젝트 ID · 인증 등급 · 익명 계정 자동 정리와 요금 체계 경고)를 보여 `y` 를 받은 뒤에만 초기화한다 — `N` 이면 프로젝트를 바꾸지 않고 멈춘다. 점검표의 이 단계 ✓ 줄 끝에 인증 등급(`Identity Platform` 또는 `Firebase Authentication(업그레이드 안 됨)`)이 보이고, Identity Platform 이면 익명 자동 정리 켜짐 · 꺼짐도 함께 보인다. `docs/guide.md` 「익명 계정 정리」 가 위저드 초기화의 업그레이드 · 자동 정리와 지금 상태를 확인하는 법을 적고, `docs/setup.md` 「위저드가 하는 일」 이 초기화 전 값 표를 적는다. 바뀐 파일은 `tool/setup/steps/sign_in_step.dart` · `docs/setup.md` · `docs/guide.md` · `test/tool/setup/` 의 위저드 시험 파일이고, 그 파일들을 고치지 않았다면 merge 로 끝난다.

### Fixed

- Kakao 로 처음 가입할 때 카카오계정 이메일이 인증된 이메일이면 인증 메일 · 인증 대기 화면 없이 바로 들어간다. 카카오 ID 토큰에는 이메일 인증 여부가 없어 지금까지는 Kakao 첫 가입이 늘 미인증으로 시작했다. 이제 `kakaoCustomToken` 이 앱이 로그인 · 재인증 때 함께 보낸 카카오 액세스 토큰으로 [OIDC 사용자 정보](https://developers.kakao.com/docs/ko/kakaologin/rest-api)의 `email_verified` 를 확인하고, 응답의 회원번호 · 이메일이 ID 토큰과 같고 값이 `true` 일 때만 이메일을 인증됨으로 다룬다 — 값이 `true` 가 아니거나 확인이 실패하면 지금처럼 미인증으로 다루고 로그인은 막지 않는다. 바뀐 동작은 `kakaoCustomToken` 을 다시 배포하고 새 앱 빌드를 낸 뒤에 나타나며 둘의 순서는 상관없다 — 액세스 토큰을 보내지 않는 옛 앱 빌드는 지금처럼 인증 메일을 거칠 뿐 실패하지 않는다. 이미 미인증으로 만들어진 계정은 그대로이고 메일의 링크로 인증한다. `KakaoSignInResult` 에 선택 인자 `accessToken` 이 더해져 이 타입을 만드는 내 코드 · 시험은 고칠 곳이 없다. 설명은 `docs/guide.md` 「Kakao」 에 있다. 바뀐 파일은 `functions/src/auth/kakao_custom_token.ts` · `functions/src/auth/kakao_userinfo.ts`(새) · `functions/src/auth/naver_custom_token.ts`(주석) · `lib/features/auth/data/kakao_sdk_client.dart` · `lib/features/auth/data/auth_repository.dart` · `docs/guide.md` · 시험이고, 그 파일들을 고치지 않았다면 merge 로 끝난다.

## [1.0.0-rc.18] - 2026-12-04

### Added

- 한국어 문구 줄바꿈 감싸개에 글 일부만 다른 글꼴(검색어와 맞는 부분만 굵게 등)인 문구를 받는 생성자 `KeepHangulWordsText.rich(TextSpan …)` 가 생긴다. 조각마다 글꼴을 그대로 두고, 한글이 든 어절이 조각 경계에 걸쳐도 낱말 단위로 줄을 바꾸며, 낭독은 조각을 이은 원문이다. 조각에는 글자 · `style` 만 둔다 — 탭 인식기 · 위젯 조각 · 조각별 낭독 문구가 있으면 개발 · 시험 중에는 멈춰 알리고, 출시 앱에서는 받은 조각 그대로 `Text.rich` 로 그린다. 기본 생성자 `KeepHangulWordsText(…)` 와 `data` 는 그대로라 이 감싸개를 쓰는 내 코드 · 시험은 고칠 곳이 없고, 내 화면에서 `Text.rich` 로 그리던 한국어 문구를 이 생성자로 바꿀 수 있다 — 쓰는 법은 `docs/guide.md` 「한국어 문구 줄바꿈」 단계 1 에 있다. 바뀐 파일은 `lib/shared/widgets/keep_hangul_words_text.dart` · `docs/guide.md` · 시험이고, 그 파일들을 고치지 않았다면 merge 로 끝난다.

## [1.0.0-rc.17] - 2026-11-30

### 사용자 조치

- `pubspec.yaml` 의 `dependencies` 에 `url_launcher` 를 이미 더해 둔 저장소는 이 판을 받을 때 충돌 없이 `url_launcher:` 줄이 둘 남아 `fvm flutter pub get` 이 `Duplicate mapping key` 로 멈춘다 — 킷이 더한 두 줄(주석 한 줄 · `url_launcher: ^6.3.2`)을 지우고 내 줄을 남긴 뒤 `fvm flutter pub get` 을 다시 실행하고 커밋한다. lock 에 받아 둔 판은 그대로다. `url_launcher` 를 더하지 않았다면 할 일이 없다.

### Added

- 약관 「상세 보기」 가 앱이 정한 웹 문서를 인앱 브라우저로 여는 자리가 생긴다. `lib/features/terms/presentation/app_terms_documents.dart` 의 `buildAppTermsDocuments`(킷 판은 두 약관 모두 앱 안 화면)가 이용약관 · 개인정보처리방침 주소를 따로 돌려주고, 채우지 않으면 화면 · 동작이 그대로다. 약관 동의의 필수 확인 행 `AppTermsConfirmation` 에 선택 인자 `detailUrl` 이 더해져 주면 행 제목이 웹 문서 링크가 되고, 이 인자를 쓰지 않는 기존 코드는 고칠 곳이 없다. 내 앱의 약관 진입점은 `openTermsDocument`(`lib/features/terms/presentation/terms_document_opener.dart`)를 부르면 주소를 정한 약관은 웹 문서를, 정하지 않은 약관은 앱 안 화면을 연다. 알림 탭의 `/terms/service` · `/terms/privacy` 는 그 약관에 주소를 정했으면 홈으로 간 뒤 웹 문서를 연다. 웹 문서 열기가 실패하면 뜨는 하단 알림 문구 키 `termsDocumentOpenFailed` 가 ARB 세 파일과 생성 l10n 에 더해진다(사용자 소유 표면 17행 — 새 키가 `termsDetailPlaceholder` 바로 앞에 들어가므로 그 값을 내 약관 문구로 바꾼 저장소는 세 ARB 와 생성 파일에서 충돌한다 · 충돌 블록에서 새 키와 내 `termsDetailPlaceholder` 값을 함께 남기고 `fvm flutter gen-l10n` 으로 생성 파일을 다시 만든다 · 내 쪽만 남기면 `termsDocumentOpenFailed` 가 없어 빌드가 깨진다). `app_terms_documents.dart` 는 사용자 소유 표면 44행(킷이 고칠 가능성 `없음`)이고, 쓰는 법은 `docs/guide.md` 「약관 문서를 웹 주소로 열기」 · 「약관 동의에 필수 확인 행 더하기」 에 있다. 바뀐 파일은 `app_terms_document_slot.dart`(새) · `app_terms_documents.dart`(새) · `terms_document_opener.dart`(새) · `terms_detail_screen.dart` · `app_terms_confirmation_slot.dart` · `_widgets/terms_checkbox_group.dart` · `pending_notification_route_listener.dart` · ARB 세 파일 · `pubspec.yaml` · `docs/guide.md` · `docs/setup.md` · 시험이고, 그 파일들을 고치지 않았다면 merge 로 끝난다.
  - 의존성: `url_launcher: ^6.3.2` 를 직접 의존으로 올린다(이미 lock 에 있던 같은 판 · 표 12행 — 다른 줄은 자동 병합).
- 로그인 시트와 로그인 화면(`/login`)에서 일어난 일(열림 · 누른 수단 · 끝난 방식 · 로그인 없이 닫힘)을 앱이 받는 자리가 생긴다. `lib/features/auth/presentation/app_login_events.dart` 의 `handleAppLoginEvent`(킷 판은 빈 함수)가 고정 문자열 값(`AppLoginEvent` — 종류 · 출처 · 수단 · 결과 · 실패 묶음)을 받고, 킷은 이 값을 Analytics 에 기록하지 않으므로 함수를 채우지 않으면 수집 항목 · 화면 · 동작이 그대로다. 이메일은 누름까지 알리고 재인증(본인 확인)은 알리지 않는다. `showLoginPromptSheet` · `LoginPromptSheet` · `AuthRequired` · `LoginScreen` 에 선택 인자 `onLoginEvent` 가 더해지고 반환형은 그대로라 이 이름을 쓰는 내 코드는 고칠 곳이 없다. 이 파일은 사용자 소유 표면 43행(킷이 고칠 가능성 `없음`)이고, 쓰는 법과 받는 값 표는 `docs/guide.md` 「로그인 시트 · 화면 이벤트 받기」 에 있다. 로그인 시트 · 화면을 직접 그리는 킷 시험은 이 함수 대신 빈 함수를 넘긴다. 바뀐 파일은 `_widgets/login_prompt_sheet.dart` · `_widgets/auth_required.dart` · `login_screen.dart` · `app_login_event_slot.dart`(새) · `_helpers/app_login_event_dispatch.dart`(새) · `app_login_events.dart`(새) · `docs/guide.md` · `docs/setup.md` · 시험이고, 그 파일들을 고치지 않았다면 merge 로 끝난다.

## [1.0.0-rc.16] - 2026-11-26

### 사용자 조치

- Android 10 ~ 14 기기의 3버튼 · 제스처 내비게이션에서 내 화면의 아래 버튼 · 시트 · 목록 끝이 내비게이션 바에 가리지 않는지 본다 — 가리면 그 부분을 `SafeArea` 로 감싼다(`docs/guide.md` 「알아 둘 동작」 의 「시스템 바 · 화면 아래 여백」). Android 15 이상 폰에서 이미 가리지 않았다면 할 일이 없다.
- AppBar 의 `systemOverlayStyle`(프리셋 `SystemUiOverlayStyle.light` · `.dark` 포함)로 내비게이션 바를 칠하던 내 화면은 그 내비게이션 바 값을 화면 전체를 감싼 `AnnotatedRegion<SystemUiOverlayStyle>` 로 옮긴다 — 그대로 두면 그 화면의 내비게이션 바는 앱 기본값을 따른다(`docs/guide.md` 「알아 둘 동작」 의 「시스템 바 · 화면 아래 여백」). 그런 화면이 없다면 할 일이 없다.
- AppBar 없는 내 화면 가운데 위쪽 바탕의 밝기가 앱 바탕(`colorScheme.surface`)과 다른 화면, 또는 `SystemChrome.setSystemUIOverlayStyle` 로 상태 표시줄을 바꾸던 화면은 그 화면을 `AnnotatedRegion<SystemUiOverlayStyle>` 로 감싼다 — 그대로 두면 Android 에서 그 화면의 상태 표시줄 아이콘 밝기는 Android 버전과 무관하게 앱 기본값(앱 바탕 밝기의 반대)을 따른다(`docs/guide.md` 「알아 둘 동작」 의 「시스템 바 · 화면 아래 여백」). 그런 화면이 없다면 할 일이 없다.
- 화면 golden 을 다시 만들어 둔 저장소(「디자인 토큰 바꾸기」 의 토큰 · 글꼴을 바꾸거나 「홈 화면 바꾸기」 ③ 으로 데모 화면을 지운 뒤)는 이 판을 받을 때 기본 아바타의 사람 아이콘 색이 바뀐 golden 18장(`test/features/settings/presentation/goldens/` 의 `settings_171_guest_ko_280_*` · `settings_171_member_ko_280_*` · `settings_171_picker_language_ko_280_*` · `settings_171_picker_theme_ko_280_*` · `account_171_worst_ko_280_*` · `account_171_worst_end_ko_280_*` · `unlink_dialog_ko_280_*` 16장, `test/features/auth/presentation/goldens/reauth_account_success_*.png` 2장) 가운데 다시 만든 것에서 `CONFLICT (content)` 가 난다 — 어느 쪽이든 다시 만들므로 충돌 난 golden 을 `git checkout --theirs -- <경로>` 와 `git add <경로>` 로 풀고, merge 를 마친 뒤 `fvm flutter test --update-goldens test/features/settings/presentation/settings_screen_golden_test.dart test/features/settings/presentation/account_screen_golden_test.dart test/features/auth/presentation/auth_surfaces_golden_test.dart` 로 다시 만들어 눈으로 본 뒤 커밋한다. golden 을 다시 만든 적이 없다면 할 일이 없다.
- 디자인 리터럴 가드 시험 `test/core/theme/design_literal_scan_test.dart` 의 `_designLiteralMarkerCount` 를 내 값으로 고친 저장소(「홈 화면 바꾸기」 ③ 의 지우는 법으로 데모 화면을 지운 저장소 포함)는 이 판을 받을 때 그 줄에서 `CONFLICT (content)` 가 난다 — 킷 값이 `16` → `18` 로 바뀌었으므로(스플래시 상태 표시줄의 투명 바탕색 표시 하나와 스플래시 내비게이션 바의 투명 바탕색 표시 하나가 생긴다) 충돌 블록을 내 값에 킷 변화량 `+2` 를 더한 값 한 줄(`const int _designLiteralMarkerCount = <내 값 + 2>;`)로 바꾸고 `git add test/core/theme/design_literal_scan_test.dart` 한다. 충돌을 모두 푼 뒤 `git commit --no-edit` 로 merge 를 마친다. 내 값이 `18` 이었다면 그 줄은 충돌 없이 `18` 로 남아 그 시험이 `Expected: <18>` · `Actual: <20>` 로 실패한다 — merge 를 마친 뒤 그 줄을 `20` 으로 고쳐 커밋한다. 그 값을 고치지 않았다면 merge 로 끝난다.
- 온보딩 마지막 화면의 아이콘(`lib/features/onboarding/presentation/onboarding_screen.dart` 에서 셋째 `OnboardingSlide` 의 `icon:` 줄)을 내 아이콘으로 바꿔 둔 저장소는 이 판을 받을 때 그 줄에서 `CONFLICT (content)` 가 난다 — 킷 쪽으로 풀면(내 `icon:` 줄을 지우면) 마지막 화면이 아이콘 없이 그려지고, 내 줄을 남기면 아이콘 원만큼 화면이 길어지며 `test/features/onboarding/onboarding_screen_terms_slide_fit_test.dart` 의 한 화면 시험 일부가 실패한다. 마지막 화면의 아이콘을 바꾸지 않았다면 할 일이 없다.
- 「홈 화면 바꾸기」 ③ 의 5단계로 서버 함수 `sendTestPush` 를 뺀 저장소는 이 판을 받을 때 `functions/src/messaging/send_test_push.ts` · `functions/test/messaging/send_test_push.test.ts` 에서 `CONFLICT (modify/delete)` 가 난다 — 지운 상태 그대로 `git rm functions/src/messaging/send_test_push.ts functions/test/messaging/send_test_push.test.ts` 로 푼다. 그 함수를 빼지 않았다면 할 일이 없다.
- 모든 호출 횟수 제한 기록(`rate_limits`)에 만료 시각 `expireAt` 이 생기므로, 프로젝트마다 한 번 functions 를 다시 배포하고(배포 목록 밖에 남은 함수 — 예: 메일 모드를 끈 뒤 남은 메일 함수 — 는 먼저 지운다) Firestore TTL 정책을 켠 뒤 `rate_limits` 컬렉션을 한 번 통째로 지운다 — 명령과 순서는 `docs/guide.md` 「앱 운영하기」 의 「호출 횟수 제한 기록 정리」 다. 지우는 명령은 `firebase firestore:delete rate_limits --recursive --project <your-project-id>` 이고 확인 질문이 있어 Claude Code 같은 AI 도구 밖 터미널에서 실행한다. 다시 배포하기 전에 지우면 옛 함수가 만료 시각 없는 기록을 다시 만들고 그 기록은 TTL 정책이 지우지 않으며, 지워도 진행 중인 제한 창이 처음부터 다시 열릴 뿐이다. TTL 정책을 켜지 않으면 기록이 기한 없이 남는다.

### Added

- 약관 동의 묶음에 앱이 필수 확인 행(예: 나이 확인)을 더하는 자리가 생긴다. `lib/features/onboarding/presentation/app_terms_confirmations.dart` 의 `buildAppTermsConfirmations`(킷 판은 빈 목록)가 돌려주는 행(`AppTermsConfirmation` — 행 문구 · 안내 문구)이 온보딩 마지막 화면의 개인정보처리방침 아래에 [필수] 배지로 뜨고, 그 행을 체크해야 「시작하기」 로 진행하며 「전체 동의」 가 함께 켜고 끈다. 행이 있을 때만 슬라이드 본문과 약관 묶음 사이 간격이 좁아지고, 행을 켜지 않으면 이 자리 때문에 화면이 바뀌지 않는다. 체크 사실은 동의 기록에 남지 않고, 이 자리는 동의 기록 · 보안 규칙 · 서버 함수를 바꾸지 않는다. 이 파일은 사용자 소유 표면 42행(킷이 고칠 가능성 `없음`)이고, 쓰는 법과 근거는 `docs/guide.md` 「약관 동의에 필수 확인 행 더하기」 에 있다. 온보딩 화면을 직접 그리는 킷 시험은 이 파일 대신 빈 목록으로 그린다. 바뀐 파일은 `onboarding_screen.dart` · `_widgets/terms_checkbox_group.dart` · `app_terms_confirmation_slot.dart`(새) · `app_terms_confirmations.dart`(새) · `docs/guide.md` · `docs/setup.md` · 시험이고, 그 파일들을 고치지 않았다면 merge 로 끝난다.

### Changed

- `KeepHangulWordsText` 가 한 줄보다 넓은 어절 안에서 줄을 바꾸는 자리는 부호를 가리지 않아 닫는 부호(「?」 · 「)」 등)가 줄 맨 앞에, 여는 괄호가 줄 끝에 올 수 있다는 한계를 `docs/guide.md` 「한국어 문구 줄바꿈」 단계 3 과 감싸개 클래스 문서 주석에 적는다 — `Text` 로 그리면 이 꼴이 없고, 어절이 한 줄보다 넓을 때만 생기며 아주 큰 글자나 대화상자 제목 같은 좁은 자리에서 그렇게 된다. 감싸개 동작과 화면은 그대로다. 바뀐 파일은 `docs/guide.md` · `lib/shared/widgets/keep_hangul_words_text.dart`(주석)이고, 그 파일들을 고치지 않았다면 merge 로 끝난다.
- Android 15 미만(API 24 ~ 34) 기기의 시스템 바 동작이 바뀐다 — Android 10 ~ 14 에서 앱 화면이 내비게이션 바 뒤까지 그려지고(edge-to-edge · 상태 표시줄 뒤는 Android 버전과 무관하게 그려진다), Android 15 이상은 OS 가 늘 그렇게 그리므로 아래 스플래시의 3버튼 바와 AppBar 없는 화면의 상태 표시줄 아이콘이 바뀐다. 켜는 코드는 `lib/core/bootstrap.dart` 의 `SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge)` 이고 Android 에서만 `runApp` 전에 부른다. 상태 표시줄은 투명하고, 내비게이션 바 막은 Android 15 이상이면 OS 가 3버튼 내비게이션에 까는 반투명 막이며, Android 10 ~ 14 의 3버튼 내비게이션은 앱 기본값(새 파일 `lib/core/theme/app_system_bars.dart` — 라이트 흰색 · 다크 검정 반투명 · 대비 강제 켬 · 아이콘은 OS 밝기의 반대)이 그 3버튼 막과 같은 모습으로 칠하고 제스처 내비게이션은 Android 15 이상처럼 제스처 띠가 투명하다 — 그 기본값은 `lib/app.dart` 의 `builder` 가 앱 맨 바깥에 건다. Android 에서 AppBar 없는 화면의 상태 표시줄 아이콘도 이 기본값이 앱 바탕 밝기에 맞춰 정한다(`docs/guide.md` 「알아 둘 동작」 의 「시스템 바 · 화면 아래 여백」). 스플래시는 Android 10 이상에서 3버튼 내비게이션 바에 막 없이 스플래시 배경색이 바 아래까지 이어지고(Android 15 이상의 스플래시도 막에서 투명으로 바뀐다) 다음 화면부터 위 막이 깔리며, Android 10 ~ 11 은 네이티브 스플래시의 내비게이션 바가 검정이라 Flutter 스플래시로 넘어갈 때 스플래시 배경색으로 바뀐다. Android 9 이하는 내비게이션 바 뒤로 그리지 않아 아래 여백이 그대로다 — Flutter 의 이 기능이 Android 10 미만에서 동작하지 않는다. Android 8 ~ 9 의 내비게이션 바 색 · 아이콘은 앱이 정한 값을 따르고 Flutter 스플래시 동안은 스플래시 배경색이 아니라 창 바탕색(라이트 흰색 · 다크 검정)이며, Android 7 ~ 7.1 은 앱이 내비게이션 바 색 · 아이콘 밝기를 바꿀 수 없어 OS 기본 모습 그대로이고 스플래시 바도 투명이 되지 않는다. Android 10 ~ 14 에서도 `SafeArea` · `MediaQuery.paddingOf(context).bottom` 이 내비게이션 바 높이를 받는다. 바뀐 파일은 `lib/app.dart` · `lib/core/bootstrap.dart` · `lib/core/theme/app_system_bars.dart`(새) · `lib/features/splash/presentation/splash_frame.dart` 와 시험(`test/core/bootstrap_edge_to_edge_test.dart` · `test/core/theme/app_system_bars_test.dart` · `test/core/theme/design_literal_scan_test.dart` · `test/features/splash/splash_screen_test.dart`)이고, 그 파일들을 고치지 않았다면 merge 로 끝난다 — 내 화면은 위 「사용자 조치」 를 본다.
- 회원탈퇴(`deleteUserAccount`)가 그 계정 uid 로 센 호출 횟수 제한 기록 4종(`rate_limits` 의 `lookupSignInMethods:` · `sendTestPush:` · `sendVerificationMail:` · `sendPasswordResetMail:` + uid)을 함께 지우고, 모든 호출 횟수 제한 기록이 새 창을 열 때 만료 시각 `expireAt`(그 창이 끝나는 시각)을 쓴다 — IP · 이메일 해시로 센 기록과 탈퇴 뒤 남은 기록은 Firestore TTL 정책을 켠 프로젝트에서 만료 뒤 지워진다(`docs/guide.md` 「호출 횟수 제한 기록 정리」 · 「알아 둘 동작」 의 「회원탈퇴」). 운영자가 uid 로 계정을 지우는 도구는 `functions/src/shared/rate_limit.ts` 의 `deleteUidRateLimitDocs` 를 부른다. 각 함수의 한도 · 창 길이와 앱 코드는 그대로다. 바뀐 파일은 `functions/src/shared/rate_limit.ts` · `functions/src/auth/delete_user_account.ts` · `functions/src/auth/lookup_sign_in_methods.ts` · `functions/src/messaging/send_test_push.ts` · `functions/src/email/send_verification_mail.ts` · `functions/src/email/send_password_reset_mail.ts` · `docs/guide.md` 이고, 이 파일들을 고치지 않았다면 merge 로 끝난다.
- 온보딩 마지막 화면 약관 묶음의 이용약관 · 개인정보처리방침 행에서 이름 아래 「상세 보기」 글자 버튼이 없어지고, 두 행의 제목이 앱 강조색(`colorScheme.primary`) 밑줄 링크가 된다 — 제목을 누르면 약관 화면이 열리고 체크는 바뀌지 않으며, 체크는 체크박스 · 배지 · 행의 빈 자리 · 「전체 동의」 로 한다. 두 행은 다른 행처럼 한 줄 높이가 된다. 스크린 리더는 체크 항목과 링크를 따로 읽고 링크는 약관 이름 뒤에 「상세 보기」 를 안내로 읽으며, 키보드로도 링크를 고를 수 있다. 마케팅 행은 그대로다. 바뀐 파일은 `lib/features/onboarding/presentation/_widgets/terms_checkbox_group.dart` · `docs/guide.md` 와 시험이고, 그 파일들을 고치지 않았다면 merge 로 끝난다.

### Fixed

- 설정 화면의 계정 · 게스트 행과 「내 계정」 의 프로필 사진 행에서 사진이 없을 때 그리는 기본 아바타의 사람 아이콘이 원 바탕(`primaryContainer`)의 짝이 아닌 색 역할(`onSurfaceVariant`)이라, 기기에서 대비를 높인 고대비 테마나 `lib/core/theme/app_color_scheme.dart` 에서 `primaryContainer` 와 `onPrimaryContainer` 를 함께 바꾼 팔레트에서 잘 안 보이던 문제를 고친다 — 아이콘은 바탕의 짝 `onPrimaryContainer` 로 그려지므로, 그 파일에서 `primaryContainer` 를 바꿀 때는 `onPrimaryContainer` 도 그 위 글자 색으로 함께 정한다. 바탕 색 · 아바타 크기 · 사진이 있을 때의 모습은 그대로다. 바뀐 파일은 `lib/features/settings/presentation/_widgets/profile_avatar.dart` 와 시험 · golden 이고, 그 파일을 고치지 않았고 위 「사용자 조치」 의 golden 항목에 해당하지 않으면 merge 로 끝난다.
- 앱 시작 준비에 실패하면 스플래시 화면에 뜨는 실패 대화상자의 구름 아이콘이 대화상자 바탕(`surfaceContainerHigh`)의 짝이 아닌 색 역할(오류 상자 `errorContainer` 위 글자 색 `onErrorContainer`)로 그려져, 기기에서 대비를 높인 고대비 테마에서 거의 안 보이고 `lib/core/theme/app_color_scheme.dart` 에서 `errorContainer` · `onErrorContainer` 짝을 바꾼 팔레트에서도 안 보일 수 있던 문제를 고친다 — 아이콘은 이제 대화상자 바탕과 짝인 `error` 로 그려지므로, 그 파일에서 `error` 를 바꿀 때는 대화상자 바탕 `surfaceContainerHigh` 위에서도 보이는 색으로 정한다(대비가 모자라면 새 시험 `test/features/splash/splash_failure_dialog_icon_test.dart` 가 실패해 알려 준다). 아이콘 모양 · 크기와 대화상자의 문구 · 버튼은 그대로다. 바뀐 파일은 `lib/features/splash/presentation/splash_screen.dart` 와 시험이고, 그 파일을 고치지 않았다면 merge 로 끝난다.
- Android 12 이상에서 앱을 켤 때 네이티브 스플래시에서 Flutter 스플래시로 넘어가는 순간 로고가 잠깐 옅어졌다 돌아오던(깜빡임) 문제를 고친다 — 이제 OS 스플래시가 사라지며 하던 짧은 페이드 없이 스플래시 화면을 바로 걷는다. 페이드가 없으면 Flutter 첫 프레임이 그대로 보이므로, 로고 디코딩이 늦은 기기에서 그 프레임에 로고가 빠지고 로고 아래 내용이 화면 가운데로 올라붙지 않도록 앱 시작이 `runApp` 전에 지금 OS 밝기의 스플래시 로고를 다른 초기화와 겹쳐 미리 디코딩해 첫 프레임부터 로고를 원본 ÷ 4 크기로 그린다. 디코딩은 대개 다른 초기화보다 먼저 끝나 시작이 늦어지지 않고, 로고를 읽지 못하거나 0.5초 안에 끝나지 않으면 더 기다리지 않고 지금처럼 시작한다. 로고 · 배경색 · 로고 자리 · 크기는 그대로다. 바뀐 파일은 `android/app/src/main/kotlin/` 아래 앱 패키지 디렉터리의 `MainActivity.kt` · `lib/features/splash/presentation/splash_frame.dart` · `lib/core/bootstrap.dart` 와 시험이고, 그 파일들을 고치지 않았다면 merge 로 끝난다.
- Android 14 이하에서 앱을 켤 때 네이티브 스플래시에서 Flutter 스플래시로 넘어가면 상태 표시줄이 25% 어두운 띠로 바뀌고, 상태 표시줄 바탕색을 정하지 않는 다음 화면(온보딩 등)까지 그 띠가 남던 문제를 고친다 — 이제 Flutter 스플래시가 상태 표시줄 바탕을 투명으로 두므로, Android 12 ~ 14 에서는 상태 표시줄이 네이티브 스플래시와 같은 배경색 그대로 이어지고 그런 다음 화면도 투명 바탕을 이어받는다. Android 11 이하에서는 네이티브 스플래시의 상태 표시줄이 OS 기본 검정이라 넘어갈 때 검정에서 스플래시 배경색으로 바뀌고(띠는 없다), Android 15 이상은 원래 띠가 없어 달라지지 않는다. 내비게이션 바는 위 「Changed」 의 Android 15 미만 edge-to-edge 항목대로 바뀐다. 바뀐 파일은 `lib/features/splash/presentation/splash_frame.dart` 와 시험(`test/features/splash/splash_screen_test.dart` · `test/core/theme/design_literal_scan_test.dart`)이고, 그 파일들을 고치지 않았다면 merge 로 끝난다 — 디자인 리터럴 가드 시험의 표시 수를 내 값으로 고친 저장소는 위 「사용자 조치」 를 본다.
- 온보딩 마지막 화면(약관 동의)이 흔한 폰 크기(360×780 dp · 3버튼 내비게이션)의 기본 글자 크기에서도 한 화면을 넘어 스크롤되고, 필수 약관에 체크하지 않고 「시작하기」 를 누르면 뜨는 오류 문구가 화면 아래 밖에 붙어 보이지 않던 문제를 고친다 — 마지막 화면은 위쪽 아이콘 원을 그리지 않고 제목 · 본문 · 약관 묶음만 그려, 그 크기에서 오류 문구까지 한 화면에 들어간다. 첫째 · 둘째 화면의 아이콘 원과 점 · 「시작하기」 버튼은 그대로다. 바뀐 파일은 `lib/features/onboarding/presentation/onboarding_screen.dart` · `lib/features/onboarding/presentation/_widgets/onboarding_slide.dart` 와 시험이고, 그 파일들을 고치지 않았다면 merge 로 끝난다 — 마지막 화면의 아이콘을 내 아이콘으로 바꿔 둔 저장소는 위 「사용자 조치」 를 본다.

## [1.0.0-rc.15] - 2026-11-20

### 사용자 조치

- `flutter_native_splash.yaml` 의 `color` · `color_dark` 를 내 색으로 바꾼 저장소는 이 판을 받은 뒤 새 내 파일 `lib/features/splash/presentation/splash_body.dart` 가 킷 값(`Color(0xFFFFFFFF)` · `Color(0xFF000000)`)으로 들어오므로, 그 파일의 `kSplashColor` · `kSplashColorDark` 에 yaml 과 같은 색을 `Color(0xFF<6자리>)` 꼴로 적는다(yaml `"#F2B134"` 면 `Color(0xFFF2B134)`) — 안 하면 `test/infrastructure/native_splash_yaml_test.dart` 가 실패하고 그 메시지가 적을 줄(`const Color kSplashColor = Color(0xFFF2B134);` 꼴)을 알려 준다. 로고 그림 경로(`image` · `image_dark`)를 다른 이름으로 바꿨다면 `kSplashImage` · `kSplashImageDark` 에도 같은 경로를 적는다. 그 경로가 `assets/images/splash/` 바로 아래 파일이 아니면(그 아래 하위 디렉터리의 파일도 포함) 그 파일이나 그 파일이 든 디렉터리를 `pubspec.yaml` 의 `flutter:` → `assets:` 에 빌드를 한정하지 않은 항목(`flavors:` · `platforms:` 조건은 `docs/guide.md` 「스플래시 바꾸기」 ②)으로 등록하고, 파일 이름의 대소문자도 실제 파일과 같게 적는다 — 그 시험이 실패하면 그 메시지가 원인과 할 일을 알려 준다. 그 시험이 `flutter_native_splash.yaml` · `pubspec.yaml` 의 어느 줄을 읽지 못했다고 말하면 그 줄을 `docs/guide.md` 「스플래시 바꾸기」 ② 의 꼴로 고친다 — 고칠 꼴(블록 꼴 · 들여쓰기 · `assets:` 목록 항목의 꼴)은 ② 에 있다. `android_12:` 블록의 `color` · `color_dark` 줄은 지우거나 위의 색과 같은 값으로 두고(블록은 남긴다), 그 블록의 `image` · `image_dark` 줄은 지웠다면 되살려 위의 그림 경로와 같은 값으로 적는다 — 이 두 줄이 없거나 다르면 그 시험이 실패한다. 플랫폼별 색 · 로고 키와 배경 그림 키도 그 시험이 보므로 `docs/guide.md` 「스플래시 바꾸기」 ② 대로 맞춘다. yaml 의 색 · 그림 경로를 바꾸지 않았고 `android_12:` 블록의 그림 줄도 그대로이며, 이 판을 받은 뒤 그 시험이 통과하면 할 일이 없다.
- `lib/features/splash/presentation/splash_screen.dart` 의 화면 부분(`build()` 의 진행 표시 · 문구 · 간격)을 고친 저장소는 이 판을 받을 때 그 파일에서 `CONFLICT (content)` 가 난다. 충돌 블록은 킷 쪽(`=======` 와 `>>>>>>>` 사이)을 받는다 — 그 파일에서 화면 부분만 고쳤다면 `git checkout --theirs -- lib/features/splash/presentation/splash_screen.dart` 로 받고 `git add lib/features/splash/presentation/splash_screen.dart` 한다. 고쳤던 로고 아래 내용(진행 표시 · 문구 · 간격)은 `lib/features/splash/presentation/splash_body.dart` 의 `buildSplashBody` 로 옮기고, 그 시험 `test/features/splash/splash_body_test.dart` 의 단언도 함께 고친다 — 배경색 · 로고는 위 항목의 상수가 정하고, 로고는 킷 파일 `lib/features/splash/presentation/splash_frame.dart` 가 화면 정가운데에 그린다. 화면을 고치지 않았다면 할 일이 없다.
- 디자인 리터럴 가드 시험 `test/core/theme/design_literal_scan_test.dart` 의 `_designLiteralMarkerCount` 를 내 값으로 고친 저장소는 이 판을 받을 때 그 줄에서 `CONFLICT (content)` 가 난다 — 킷 값이 `14` → `16` 으로 바뀌었으므로(스플래시 로고 크기 표시 하나가 없어지고 배경색 상수 표시 둘이 생기며, 한국어 줄바꿈 감싸개의 이음 문자 자간 0 표시 하나가 생긴다) 충돌 블록을 내 값에 킷 변화량 `+2` 를 더한 값 한 줄(`const int _designLiteralMarkerCount = <내 값 + 2>;`)로 바꾸고 `git add test/core/theme/design_literal_scan_test.dart` 한다. 충돌을 모두 푼 뒤 `git commit --no-edit` 로 merge 를 마친다. 내 값이 `16` 이었다면 그 줄은 충돌 없이 `16` 으로 남아 그 시험이 `Expected: <16>` · `Actual: <18>` 로 실패한다 — merge 를 마친 뒤 그 줄을 `18` 로 고쳐 커밋한다. 그 값을 고치지 않았다면 merge 로 끝난다.
- 이미 설정 위저드를 끝낸 저장소는 이 판을 받은 뒤 다음 `./setup.sh` 실행에서 「앱 아이콘」 단계가 콘솔 아이콘을 홈 화면 iOS 1024 아이콘으로 다시 만들고 「콘솔 아이콘이 바뀌었습니다 — 각 콘솔에 다시 올리세요」 줄을 보이면 그 줄 앞에 이름이 보이는 로그인 수단의 provider 콘솔에 그 아이콘을 다시 올린다.
- 킷 화면의 한국어 문구를 `find.text('…')` 로 찾던 내 시험은 이 판을 받은 뒤 `findKeepHangulWordsText('…')`(`test/helpers/keep_hangul_words_finder.dart`)로 바꾼다 — 킷 화면의 여러 줄 한국어 문구가 `KeepHangulWordsText` 로 그려져 `find.text` 가 찾지 못한다. 한글이 든 어절 안의 부분 문자열을 찾던 `find.textContaining('…')` 은 `findKeepHangulWordsTextContaining('…')` 으로 바꾸고, 그런 문구의 부재 단언(`findsNothing`)도 두 helper 로 바꾼다(그대로 두면 감싸개 문구에서 늘 통과한다). `tester.widget<Text>` 로 그 문구를 읽던 곳은 `tester.widget<KeepHangulWordsText>` 로 읽는다. 킷 화면 위젯의 `title` · `child` · `content` 를 `as Text` · `whereType<Text>()` 로 꺼내던 시험은 문구 언어와 무관하게 `KeepHangulWordsText` 로 바꾼다(`as Text` 는 `type 'KeepHangulWordsText' is not a subtype of type 'Text'` 로 실패하고, `whereType<Text>()` 는 오류 없이 빈 목록을 낸다). 한국어 문구를 `tester.renderObject<RenderParagraph>(…)` 로 읽던 곳은 `find.descendant(of: …, matching: find.byType(RichText))` 로 찾는다 — 그대로 두면 `type 'RenderSemanticsAnnotations' is not a subtype of type 'RenderParagraph' in type cast` 로 실패한다. 한글이 없는 문구를 `find.text` 로 찾는 시험은 그대로 둔다. 위 꼴의 시험이 없다면 merge 로 끝난다.
- 화면 golden 을 다시 만들어 둔 저장소(「디자인 토큰 바꾸기」 의 토큰 · 글꼴을 바꾼 뒤)는 이 판을 받을 때 한국어 문구 줄 위치가 바뀐 golden 16장(`test/features/home/goldens/home_171_guest_announcement_ko_280_*.png` 2장, `test/features/settings/presentation/goldens/` 의 `settings_171_member_ko_280_*` · `settings_171_picker_language_ko_280_*` · `settings_171_picker_theme_ko_280_*` · `unlink_dialog_ko_280_*` · `withdrawal_progress_ko_280_*` 14장)에서 `CONFLICT (content)` 가 난다 — 어느 쪽이든 다시 만들므로 그 16장을 `git checkout --theirs -- <경로>` 와 `git add <경로>` 로 풀고, merge 를 마친 뒤 `fvm flutter test --update-goldens test/features/home/home_announcement_golden_test.dart test/features/settings/presentation/settings_screen_golden_test.dart test/features/settings/presentation/account_screen_golden_test.dart test/features/settings/presentation/withdrawal_disconnect_golden_test.dart` 로 다시 만들어 눈으로 본 뒤 커밋한다. golden 을 다시 만든 적이 없다면 할 일이 없다.
- 「홈 화면 바꾸기」 ③ 의 지우는 법으로 데모 화면을 지운 저장소는 이 판을 받을 때 `lib/features/demo/presentation/demo_screen.dart` · `test/features/demo/demo_account_debug_test.dart` · `test/features/demo/demo_dev_tools_test.dart` · `test/features/demo/demo_screen_test.dart` 에서 `CONFLICT (modify/delete)` 가 나고, `lib/features/settings/presentation/settings_screen.dart` · `test/features/settings/presentation/notifications_section_test.dart` · `test/features/settings/presentation/settings_screen_test.dart` · 위 디자인 리터럴 표시 수 줄 · golden 8장(홈 `home_171_guest_announcement_ko_280_*` 2장 · 설정 `settings_171_member_ko_280_*` · `settings_171_picker_language_ko_280_*` · `settings_171_picker_theme_ko_280_*` 6장)에서 `CONFLICT (content)` 가 난다. 데모 파일 넷은 `git rm <경로>` 로 푼다. 세 파일은 `docs/guide.md` 「킷 업데이트 반영」 규칙 3 대로 충돌 블록을 푼다 — 킷 쪽이 ③ 에서 지운 자리의 줄뿐인 블록은 내 쪽만 남기고, `settings_screen_test.dart` 의 나머지 블록은 킷 쪽 `findKeepHangulWordsText` 단언을 받되 ③ 에서 지운 데모 행 단언은 넣지 않고 「개발자」 heading 단언은 `findsNothing` 으로 둔 다음 `git add` 한다. 표시 수 줄은 위 항목대로 ③ 에서 줄인 내 값에 `+2` 를 더한다. golden 8장은 `git checkout --theirs -- <경로>` 와 `git add <경로>` 로 풀고, merge 를 마친 뒤 ③ 의 golden 명령(`settings_screen_golden_test.dart` · `home_announcement_golden_test.dart` 두 파일)으로 다시 찍어 커밋한다. 데모 화면을 지우지 않았다면 할 일이 없다.

### Added

- 사용자 소유 파일 `lib/features/splash/presentation/splash_body.dart` 가 생긴다 — 스플래시 배경색 상수 `kSplashColor` · `kSplashColorDark`, 로고 경로 상수 `kSplashImage` · `kSplashImageDark`, 로고 아래 내용을 만드는 `buildSplashBody` 가 있고, 그 시험 `test/features/splash/splash_body_test.dart` 와 함께 사용자 소유 표면 40행(킷이 고칠 가능성 `낮음` · 충돌 시 조치 「내 값」)이다. 킷 틀 `lib/features/splash/presentation/splash_frame.dart`(`SplashFrame` · `SplashBodyBuilder`)가 배경 · 로고 · 상태 표시줄을 그리고 로고 아래에 그 내용을 놓으며, `SplashScreen(bodyBuilder: …)` 인자로 다른 내용을 넘길 수 있다(킷 스플래시 시험이 시험용 내용을 넘긴다). `test/infrastructure/native_splash_yaml_test.dart` 가 `flutter_native_splash.yaml` 의 색 · 그림 경로(`android_12:` 블록 · 플랫폼별 키 포함)를 그 상수와 대조하고, 어긋나면 고칠 선언을 메시지로 보여 준다. 두 스플래시를 함께 바꾸는 절차는 `docs/guide.md` 「스플래시 바꾸기」 에 있다.
- 설정 위저드 「앱 아이콘」 단계가 원본 이미지 하나로 홈 화면 앱 아이콘(iOS 15장 · Android 5장)과 Android adaptive 아이콘(`mipmap-anydpi-v26/ic_launcher.xml` · 밀도별 전경 · `values/ic_launcher_background.xml`)을 켠 수단의 콘솔 아이콘과 함께 만든다 — 투명 원본은 배경색을 한 번 묻고, `./setup.sh --app-icon` 이 아이콘만 새 원본으로 다시 만든다.
- 공용 위젯 `lib/shared/widgets/keep_hangul_words_text.dart` 의 `KeepHangulWordsText` 가 생긴다 — 여러 줄 한국어 문구가 한글이 든 어절 가운데서 줄바뀌지 않게 그리고, 스크린 리더는 원문을 읽으며, 한글이 없는 문구는 `Text` 와 같다. 시험 finder `test/helpers/keep_hangul_words_finder.dart` 의 `findKeepHangulWordsText` · `findKeepHangulWordsTextContaining` 이 감싸개로 그린 문구를 원문으로 찾고, 쓰는 법은 `docs/guide.md` 「한국어 문구 줄바꿈」 에 있다. 문자열을 돌려주는 함수는 제공하지 않는다 — `String` 만 받는 자리(`Tooltip.message` 등)에는 쓰지 않는다. 한글 음절 사이에 이음 문자를 넣는 문자열 helper 를 직접 쓰던 곳은 `KeepHangulWordsText(문구)` 한 줄로 바꾼다 — 감싸개는 한글이 든 어절 전체(한글 ↔ 라틴 · 숫자 · 괄호 경계 포함)를 묶어 그 helper 와 줄바꿈 자리가 다르다.
- 사용자 소유 파일 `lib/core/theme/app_color_scheme.dart` 가 생긴다 — `buildAppColorScheme` 이 시드에서 만든 팔레트를 받아 버튼 · 스위치 같은 Material 위젯과 킷 화면(온보딩 · 로그인 · 설정 · 스플래시)의 색 역할(`primary` · `primaryContainer` 등)을 정해 돌려주고, 사용자 소유 표면 41행(킷이 고칠 가능성 `없음` · 충돌 시 조치 「충돌 없음」)이다. 킷 판은 받은 팔레트를 그대로 돌려주므로 이 자리 때문에 앱 색 · golden 이 바뀌지는 않는다. 킷 파일 `lib/core/theme/app_color_scheme_slot.dart`(`AppColorSchemeInput` · `AppColorSchemeBuilder`)가 자리의 꼴을 정하고, `AppTheme.light()` · `AppTheme.dark()` 가 `colorSchemeBuilder` 인자로 다른 함수를 받는다(킷 golden 시험이 받은 팔레트를 그대로 돌려주는 함수를 넘긴다). 견본 다섯과 글자 대비 확인 시험 예시는 `docs/guide.md` 「색 역할 직접 정하기」 에 있다. `lib/core/theme/app_theme.dart` 를 고친 저장소만 사용자 소유 표면 21행의 충돌 시 조치 칸대로 충돌을 푼다.

### Changed

- Flutter 스플래시의 배경 · 로고가 앱 테마가 아니라 기기의 라이트 · 다크 설정을 따라 네이티브 스플래시와 같은 값이다 — 킷 기본 화면 배경이 테마 표면색에서 `#FFFFFF` · `#000000` 으로 바뀌고, 다크면 `logo_dark.png` 를 그린다. 로고는 화면 정가운데에 원본 ÷ 4 크기로 놓여 네이티브 스플래시에서 넘어갈 때 움직이지 않고, 글자 · 진행 표시 색과 상태 표시줄 아이콘은 배경 밝기를 따른다. 실패 대화상자는 앱 테마 그대로다. `docs/guide.md` 「스플래시 바꾸기」 의 권장 로고 원본이 1152x1152(가운데 지름 약 750픽셀 원 안 · 원 밖 투명) 규격으로 바뀐다 — 이 규격이어야 Android 12 이상에서도 두 화면의 로고 크기가 같다. 라우터로 앱 전체를 여는 킷 시험(`test/core/router/app_router_nesting_test.dart` · `test/widget_test.dart` 등)은 내 `buildSplashBody` 를 그린다. 바뀐 킷 파일은 `lib/features/splash/presentation/splash_screen.dart` · `splash_frame.dart`(새) · `lib/features/demo/presentation/demo_screen.dart`(주석) · `scripts/release_user_action.sh`(40행 판정) · `docs/guide.md` · `assets/images/splash/README.md` · 시험이고, 위 「사용자 조치」 의 스플래시 · 디자인 리터럴 표시 수 · 데모 화면 항목에 해당하지 않으면 merge 로 끝난다.
- 앱 아이콘 단계가 콘솔에 앱 아이콘 칸이 있는 수단을 켜지 않아도 늘 돌고, 콘솔 아이콘은 홈 화면 iOS 1024 아이콘에서 만들어진다 — 위저드를 끝낸 저장소를 다시 실행했을 때 켠 수단의 콘솔 아이콘 가운데 지금 홈 화면 아이콘에서 만든 것이 아닌 것(다시 켠 수단 포함)이 있으면 콘솔 아이콘을 다시 만들고, 기존 파일과 바이트가 달라진 수단에만 「콘솔에 다시 올리세요」 를 알린다. 아이콘 생성은 sips 크기 줄이기에서 Dart `image` 패키지(개발 의존성)로 바뀌고, sips 는 원본 크기 읽기와 sRGB PNG 변환만 한다. 콘솔 아이콘을 바꾸는 길은 「아이콘 폴더를 지우고 다시 실행」 에서 `./setup.sh --app-icon` 으로 바뀐다.
- 킷 화면 · 데모의 여러 줄 한국어 문구(공용 오류 위젯 · 온보딩 · 스플래시 · 약관 · 404 · 인증 · 데모 · 설정 · 계정 · 홈 공지 · 게스트 안내)가 `KeepHangulWordsText` 로 그려져 한글 어절 단위로 줄을 바꾼다 — 바뀐 킷 파일은 `lib/features/` 의 킷 화면 · 위젯 31개와 `lib/shared/widgets/` 의 공용 위젯 4개다. 줄 위치가 바뀐 ko 280 폭 golden 16장(홈 게스트 공지 2 · 설정 회원 화면과 언어 · 테마 선택 시트 6 · 연결 해제 대화상자 4 · 탈퇴 진행 4)만 갱신됐고, 나머지 golden(ja · en 전부 포함)은 바이트까지 같다. 사용자 소유 파일(홈 본문 · 홈 화면 · 스플래시 본문 · 설정의 개발자 · 앱 설정 묶음)에는 감싸개를 쓰지 않았고 ARB 문구는 바뀌지 않았다. 킷 화면 파일을 고치지 않았고 위 「사용자 조치」 의 golden · 데모 화면 항목에 해당하지 않으면 merge 로 끝난다.

### Fixed

- 설정 위저드가 끌어다 놓거나 붙여 넣은 글을 bracketed paste 표시(`ESC[200~` · `ESC[201~`)로 감싸 보내는 터미널에서도 표시를 지운 값을 받는다. 이런 터미널에서 「앱 아이콘」 단계의 원본 이미지 경로를 Finder 에서 끌어다 놓으면 `파일이 없습니다` 가 세 번 나온 뒤 위저드가 멈추던 문제를 고친다 — 표시가 붙은 앱 이름 · 지원 이메일 같은 답을 그대로 받던 일도 함께 없어진다. Apple `.p8` 파일 경로 질문도 원본 이미지 경로 질문과 같은 규칙으로 Finder 에서 끌어다 놓은 경로(공백 앞 `\` · 따옴표 · `file://` 주소)를 받는다. 바뀐 파일은 `tool/setup/terminal.dart` · `tool/setup/providers/path_input.dart` · `tool/setup/providers/apple_key_input.dart` · `tool/setup/steps/app_icon_step.dart` · `test/tool/setup/` 의 위저드 시험 파일이고, 그 파일들을 고치지 않았다면 merge 로 끝난다.
- 온보딩 마지막 화면의 약관 행이 기기 글자 크기를 크게 하거나 폭이 좁은 화면에서 오른쪽으로 넘치거나 약관 이름이 한 글자씩 세로로 그려지거나 보이지 않던 문제를 고친다 — 「상세 보기」 는 약관 이름 아래 줄에 이름과 같은 시작선으로 놓이고, 「필수」 · 「선택」 표시는 이름 바로 뒤에 붙어 한 줄에 들어가지 않으면 다음 줄로 내려가며 한 줄 폭보다 넓을 때만 줄여 그린다. 링크가 여는 약관 화면과 문구는 그대로다. 바뀐 파일은 `lib/features/onboarding/presentation/_widgets/terms_checkbox_group.dart` 와 시험이고, 그 파일을 고치지 않았다면 merge 로 끝난다.
- 설정 「내 계정」 의 「연결된 계정」 과 「개발자 · 데모 화면」 의 「계정 디버그 정보」 카드에서 기기 글자 크기를 키우면 로그인 수단 이름에만 글자 배율이 두 번 걸려 주변 글자보다 크게 그려지던 문제를 고친다 — 이름도 주변 글자와 같은 배율로 커지고, 기본 글자 크기에서는 화면이 그대로다. 바뀐 파일은 `lib/shared/auth/provider_label_formatter.dart` · `lib/features/settings/presentation/_widgets/linked_accounts_value.dart` · `lib/features/settings/presentation/account_screen.dart`(주석) 와 시험이고, 그 파일들을 고치지 않았다면 merge 로 끝난다.
- 라이트 모드 온보딩 화면의 상태 표시줄 아이콘(시계 · 배터리)이 밝은 바탕에서 흰색이라 잘 안 보이던 문제를 고친다 — 아이콘 색이 화면 바탕의 밝기를 따라 라이트 모드에서는 어둡고 다크 모드에서는 밝으며, 상단 바가 화면 바탕을 그대로 비추는 모습은 그대로다. 바뀐 파일은 `lib/features/onboarding/presentation/onboarding_screen.dart` 와 시험이고, 그 파일을 고치지 않았다면 merge 로 끝난다.

## [1.0.0-rc.14] - 2026-11-13

### 사용자 조치

- 설정 화면의 알림 섹션 줄(`const NotificationsSection()`)과 「개발자」 묶음 줄 사이에 내 묶음을 직접 넣은 저장소는 이 판을 받을 때 `lib/features/settings/presentation/settings_screen.dart` 의 그 자리에서 `CONFLICT (content)` 가 난다. 충돌 블록은 킷 쪽(`=======` 와 `>>>>>>>` 사이)만 남기고, 그 파일에 남은 내 묶음 위젯의 import 줄을 지운다. 내 묶음은 `lib/features/settings/presentation/app_settings_sections.dart` 의 `buildAppSettingsSections` 목록에 `AppSettingsSection(title: …, rows: […])` 한 항목으로 옮기고(제목은 `context.l10n.<내 키>`), 그 위젯 파일 import 와 `../../../core/l10n/l10n_extensions.dart` import 를 그 파일에 더한다 — 두 줄은 그 파일의 relative import 사이에 경로 글자 순으로 넣는다(`fvm dart analyze` 가 순서를 본다). 두 파일을 `git add` 한 뒤 `git commit --no-edit` 로 merge 를 마친다. 그 묶음이 든 설정 golden 을 다시 찍어 두었다면 merge 뒤 `fvm flutter test --update-goldens test/features/settings/presentation/settings_screen_golden_test.dart` 로 다시 찍는다 — 킷 설정 시험 · golden 은 내 묶음 없이 그린다. 새 파일 `app_settings_slot.dart` · `app_settings_sections.dart` 는 충돌 없이 들어온다. 그렇게 넣은 묶음이 없다면 할 일이 없다.

### Added

- 설정 화면에 앱 고유 묶음 · 행을 더하는 자리가 생긴다. `lib/features/settings/presentation/app_settings_sections.dart` 의 `buildAppSettingsSections`(킷 판은 빈 목록)가 돌려주는 묶음(`AppSettingsSection` — 제목 · 행 목록)이 알림 섹션 뒤(게스트는 「일반」 뒤) · 「개발자」 묶음 앞에 뜨고 release 빌드에서도 보인다. 게스트에게 숨길 묶음 · 행은 앞에 `if (!isAnonymous)` 를 붙이고, 행이 없는 묶음은 제목도 뜨지 않는다. 이 파일은 사용자 소유 표면 39행(킷이 고칠 가능성 `없음`)이다. 킷 테마 · 언어 행과 같은 모양의 행을 만드는 법과 킷 선택창 `showChoiceSheet` 사용은 `docs/guide.md` 「설정 화면에 앱 고유 묶음 · 행 더하기」 에 있다. 설정 화면을 직접 그리는 킷 설정 시험과 golden 은 앱 묶음 없이 빈 목록으로 그린다. 바뀐 파일은 `lib/features/settings/presentation/settings_screen.dart` · `app_settings_slot.dart`(새) · `app_settings_sections.dart`(새) · `_widgets/choice_sheet.dart`(doc) · `docs/guide.md` · 시험이고, 설정 화면에 묶음을 직접 넣지 않았다면 merge 로 끝난다(넣었다면 위 「사용자 조치」).

## [1.0.0-rc.13] - 2026-11-11

### 사용자 조치

- 화면 golden 을 다시 만들어 둔 저장소(「디자인 토큰 바꾸기」 의 토큰 · 글꼴을 바꾼 뒤)는 이 판을 받을 때 `test/features/auth/presentation/goldens/reauth_account_success_light.png` · `test/features/auth/presentation/goldens/reauth_account_success_dark.png` 에서 `CONFLICT (content)` 가 난다 — 어느 쪽이든 다시 만들므로 `git checkout --theirs -- <두 경로>` 와 `git add <두 경로>` 로 풀고, merge 를 마친 뒤 `fvm flutter test --update-goldens test/features/auth/presentation/auth_surfaces_golden_test.dart test/features/settings/presentation/account_screen_golden_test.dart` 로 다시 만들어 눈으로 본 뒤 커밋한다. golden 을 다시 만든 적이 없다면 할 일이 없다.

### Added

- 계정 정보 화면 「계정 연결」 절을 그리는 `AccountLinkingSection` 에 모양 인자 `shape` 가 생긴다 — `AccountLinkingShape.icon`(기본 · 원형 아이콘 버튼 줄)과 `AccountLinkingShape.button`(폭 전체 글자 버튼 목록)이다. 원형 아이콘 버튼 `BrandedSocialIconButton` 은 로그인 버튼과 같은 브랜드 스킨(배경색 · 외곽선 · 로고)을 쓰고, 크기 · 간격 · 로고 비율은 `lib/features/auth/presentation/_widgets/branded_social_button.dart` 맨 위 상수 `kBrandIconButtonSize`(48) · `kBrandIconButtonGap`(8) · `kBrandIconLogoHeightRatio`(0.5 — Google · Kakao · Facebook) · `kAppleIconLogoHeightRatio`(1.2) · `kNaverIconLogoHeightRatio`(0.375) · `kLineIconLogoHeightRatio`(0.59)다. 아이콘 줄 위 안내 문구 ARB 키 `settingsAccountLinkingGuide`(ko · en · ja)가 생기고, ARB 를 고친 저장소는 사용자 소유 표면 표 17행대로 합친다.

### Changed

- 내 계정 화면 「계정 연결」 절이 폭 전체 글자 버튼 세로 목록에서 안내 문구 한 줄과 원형 아이콘 버튼 줄(아직 연결하지 않은 수단만 · 한 줄에 들어가면 한 줄 · 넘치면 반씩 두 줄)로 바뀐다. 글자 버튼 목록으로 되돌리려면 `lib/features/settings/presentation/account_screen.dart` 의 `AccountLinkingSection(leadingGap: true)` 에 `shape: AccountLinkingShape.button` 을 더하고 `fvm flutter test --update-goldens test/features/settings/presentation/account_screen_golden_test.dart test/features/auth/presentation/auth_surfaces_golden_test.dart` 로 golden 을 다시 만든다. Facebook 로그인을 켠 앱은 Facebook 앱 검수를 신청하기 전에 `docs/guide.md` 「소셜 로고 · 브랜드 자산」 의 「Facebook 검수 전」 대로 하고, 그 절의 「알고 둔 가이드와의 차이」 표에서 아이콘 줄이 각 가이드 문장과 다른 곳을 본다. 바뀐 파일은 `lib/features/settings/presentation/_widgets/account_linking_section.dart` · `lib/features/auth/presentation/_widgets/branded_social_button.dart` · `lib/core/theme/brand_focus_wrapper.dart` · `lib/features/settings/presentation/account_screen.dart` · `lib/l10n/` · `docs/guide.md` · `assets/brand/*/README.md` · 시험 · golden 이고, `account_linking_section.dart` · `branded_social_button.dart` · `lib/core/theme/` 를 고치지 않았다면 merge 로 끝난다(`lib/core/theme/` 를 고쳤다면 사용자 소유 표면 표 21행).

## [1.0.0-rc.12] - 2026-11-08

### Added

- 투명도 토큰 `context.appOpacity` 에 흐림 세 단계 `veilSubtle` 0.2 · `veilMedium` 0.4 · `veilStrong` 0.6 이 생긴다. 콘텐츠를 보이게 둔 채 뒤로 물릴 때 흰색 · 검정을 섞는 비율(알파 하나)이고, 색은 쓰는 쪽이 `colorScheme.surfaceContainerLowest`(밝은 테마 흰색) · `colorScheme.scrim`(검정) 같은 `ColorScheme` 역할에서 고른다. 값은 킷이 정한 것이고(Material 3 · Flutter SDK 토큰 데이터에 없다) 앱은 `const AppOpacity().copyWith(veilMedium: …)` 로 덮어쓴다. 킷 화면은 이 값을 쓰지 않아 화면 결과는 같고, 「디자인 토큰 바꾸기」 대로 `copyWith(extensions:)` 에 `const AppOpacity()` 를 등록한 코드는 그대로 두어도 새 값을 기본값으로 읽는다. 쓰는 법은 「디자인 토큰 바꾸기」 3번에 있다. 바뀐 파일은 `lib/core/theme/app_opacity.dart` · `docs/guide.md` · 시험이고, `lib/core/theme/` 를 고치지 않았다면 merge 로 끝난다(고쳤다면 사용자 소유 표면 표 21행).

## [1.0.0-rc.11] - 2026-11-08

### 사용자 조치

- 알림 색을 손으로 바꾼 저장소(`android/app/src/main/res/values/colors.xml` 의 `notification_color` · `lib/features/notifications/data/local_notifications_service.dart` 의 `_kNotificationColor`)는 이 판을 받을 때 두 파일에서 충돌이 난다. `colors.xml` 은 킷이 지운 파일이라 `CONFLICT (modify/delete)` 가 난다 — 그 파일에서 `notification_color` 줄과 그 위 알림 색 설명 주석을 지우고, 남은 `<color>` 가 없으면 `git rm android/app/src/main/res/values/colors.xml`, 있으면 `git add android/app/src/main/res/values/colors.xml` 한다(그 줄을 남겨도 빌드는 되지만 빌드가 `brandColor` 로 만든 값이 이겨 쓰이지 않는다). `local_notifications_service.dart` 는 `CONFLICT (content)` 가 난다 — 충돌 블록마다 킷 쪽(`=======` 와 `>>>>>>>` 사이)만 남기고 `git add` 한다. 그 뒤 손으로 넣었던 색을 `config/dev.json` · `config/stg.json` · `config/prod.json` 의 `brandColor` 에 `#RRGGBB` 로 쓰고 다시 빌드한다 — 이 판부터 알림 색은 `brandColor` 하나를 따르므로 알림 색을 브랜드 색과 다르게 두었다면 두 색이 하나가 된다. 알림 색을 손으로 바꾸지 않았다면 할 일이 없다.
- 「홈 화면 바꾸기」 ③ 의 지우는 법으로 데모 화면을 지운 저장소는 이 판을 받을 때 `lib/features/demo/presentation/demo_screen.dart` 에서 `CONFLICT (modify/delete)` 가 난다 — `git rm lib/features/demo/presentation/demo_screen.dart` 로 푼다. 데모 화면을 지우지 않았다면 할 일이 없다.
- 간격 토큰 `AppSpacing` 의 `xs` · `sm` 을 바꿔 둔 저장소는 이 판부터 킷 화면의 배지 · 배너 · 안내 상자 모서리가 그 값을 따르지 않는다 — 모서리도 그 값으로 두려면 「디자인 토큰 바꾸기」 2번의 `extensions:` 리스트에 `const AppRadius().copyWith(xs: …, sm: …)` 를 넣는다. 간격 토큰을 바꾸지 않았다면 할 일이 없다.
- 화면 golden 을 다시 만들어 둔 저장소(「디자인 토큰 바꾸기」 의 토큰 · 글꼴을 바꾼 뒤)는 이 판을 받을 때 `test/features/auth/presentation/goldens/login_prompt_sheet_light.png` · `test/features/auth/presentation/goldens/login_prompt_sheet_dark.png` 에서 `CONFLICT (content)` 가 난다 — 어느 쪽이든 다시 만들므로 `git checkout --theirs -- <두 경로>` 와 `git add <두 경로>` 로 풀고, merge 를 마친 뒤 `fvm flutter test --update-goldens test/features/auth/presentation/auth_surfaces_golden_test.dart` 로 다시 만들어 눈으로 본 뒤 커밋한다. golden 을 다시 만든 적이 없다면 할 일이 없다.
- `AppBreakpoint` 가 Material 3 화면 폭 5단계(`compact` 0 · `medium` 600 · `expanded` 840 · `large` 1200 · `extraLarge` 1600 — 하한만)가 되어 `maxWidth` · `contains` 가 없어진다 — 그 둘을 쓴 코드는 컴파일되지 않으므로 `AppBreakpoint.fromWidth(width)` 결과 비교나 `minWidth` 로 바꾸고, 280 · 360 · 674 를 기준으로 나눈 분기(예: `medium` 을 360 이상으로 본 코드)는 새 단계로 다시 본다. `lib/core/theme/app_breakpoint.dart` 를 고친 저장소는 이 판을 받을 때 `CONFLICT (content): Merge conflict in lib/core/theme/app_breakpoint.dart` 가 난다 — 충돌 블록마다 킷 쪽(`=======` 와 `>>>>>>>` 사이)을 남기고 고쳤던 값을 새 enum 에 다시 얹은 뒤 `git add lib/core/theme/app_breakpoint.dart` 한다. 두 API 를 쓰지 않았고 그 파일을 고치지 않았다면 할 일이 없다.
- 디자인 리터럴 가드 시험 `test/core/theme/design_literal_scan_test.dart` 가 `lib/` 의 색 · 글자 · 간격 · 둥글기 · 아이콘 크기 · 투명도 · elevation · motion 같은 디자인 숫자 · 상수를 잡는다 — 가드가 보지 않는 곳은 `lib/core/theme/` · 테마 조립 파일 `lib/app.dart` · 브랜드 버튼 파일 · 생성 파일이라 `lib/app.dart` 의 `copyWith` override 는 그대로 둔다. 내 코드에 그런 값이 있으면 merge 뒤 그 시험이 `<경로>:<줄> — <가드 이름>` 으로 실패한다 — 「디자인 토큰 바꾸기」 의 「무엇에 어떤 토큰을 쓰나」 표대로 토큰 · 컴포넌트 테마로 바꾸거나, 한 컴포넌트만의 치수면 바로 윗줄에 `// design-literal: <이유>` 를 달고 그 시험의 `_designLiteralMarkerCount` 를 올린다. 가드를 쓰지 않으려면 그 시험 파일과 `test/docs/design_token_table_contract_test.dart` 를 지운다. 「홈 화면 바꾸기」 ③ 의 지우는 법으로 데모 화면을 지운 저장소는 `_designLiteralMarkerCount` 를 3 내린다(킷 값 그대로면 14 → 11). 내 코드에 디자인 리터럴이 없고 데모 화면을 지우지 않았다면 할 일이 없다.
- 「디자인 토큰 바꾸기」 2번 · 3번대로 `lib/app.dart` 의 `theme:` · `darkTheme:` 줄을 고친 저장소는 이 판을 받을 때 그 바로 아래에 더해진 고대비 두 줄(`highContrastTheme:` · `highContrastDarkTheme:`)과 이어져 `CONFLICT (content): Merge conflict in lib/app.dart` 가 난다 — 충돌 블록에서 내 `theme:` · `darkTheme:` 두 줄과 킷의 고대비 두 줄(위 이유 주석 포함)을 모두 남기고, 고대비 두 줄에도 테마 줄과 같은 `copyWith` 를 붙인 뒤 `git add lib/app.dart` 한다. 테마 줄을 고치지 않았다면 할 일이 없다.

### Added

- 브랜드 원색 토큰 `context.appColors.brand` 가 생긴다. config `brandColor` 의 색 그대로(비우거나 형식이 틀리면 `#673AB7`)이고 라이트 · 다크가 같은 값이라, 시드에서 다시 계산한 `colorScheme.primary` 와 달리 로고 · 지도 강조처럼 브랜드 hex 그대로가 필요한 곳에 쓴다(위에 올릴 글자 색 · 대비는 쓰는 쪽이 정한다). `AppColors.fromBrightness(...)` 를 `brand` 없이 부르면 같은 config 색이 들어가므로 「디자인 토큰 바꾸기」 대로 `copyWith(extensions:)` 에 토큰을 다시 등록한 코드는 그대로 둔다. 바뀐 파일은 `lib/core/theme/app_colors.dart` · `lib/core/theme/app_theme.dart` · `lib/app.dart` · `docs/guide.md` · `config/README.md` · `docs/setup.md` · 시험이고, `lib/core/theme/` 를 고치지 않았다면 merge 로 끝난다(고쳤다면 사용자 소유 표면 표 21행).
- 디자인 토큰에 모서리 둥글기 `context.appRadius`(`xs` 4 · `sm` 8 · `md` 12 · `lg` 16 · `xl` 28 — Material 3 모양 단계)와 투명도 `context.appOpacity`(Material 3 상태 레이어 `hover` 0.08 · `focus` 0.1 · `pressed` 0.1 · `dragged` 0.16, 비활성 `disabled` 0.38 · `disabledContainer` 0.12, 킷 가림막 `scrim` 0.32 · 비활성 표시 `inactive` 0.3)가 생기고, 아이콘 크기 `context.appIconSizes` 가 `xs` 16 · `sm` 20 · `md` 24 · `lg` 32 · `xl` 48 · `xxl` 64 여섯 단계가 된다(`sm` 은 그대로). 킷 화면의 모서리 · 아이콘 크기 · 투명도 숫자와 간격 토큰으로 정하던 모서리를 이 토큰으로 바꾸며 화면 결과는 같다. 「디자인 토큰 바꾸기」 대로 `copyWith(extensions:)` 에 네 extension 을 다시 등록한 코드는 그대로 두어도 새 토큰을 기본값으로 읽고, 새 토큰을 조정하려면 그 리스트에 `const AppRadius()` · `const AppOpacity()` 를 더한다. 바뀐 파일은 `lib/core/theme/app_radius.dart` · `lib/core/theme/app_opacity.dart` · `lib/core/theme/app_icon_sizes.dart` · `lib/core/theme/app_theme.dart` · `lib/core/theme/theme_extensions.dart` · `lib/shared/widgets/error_banner.dart` · `lib/features/auth/presentation/_widgets/account_linking_sheet.dart` · `lib/features/auth/presentation/_widgets/auth_in_progress_overlay.dart` · `lib/features/auth/presentation/_widgets/login_prompt_sheet.dart` · `lib/features/auth/presentation/forgot_password_screen.dart` · `lib/features/auth/presentation/verify_email_screen.dart` · `lib/features/demo/presentation/demo_screen.dart` · `lib/features/not_found/presentation/not_found_screen.dart` · `lib/features/onboarding/presentation/_widgets/onboarding_indicator.dart` · `lib/features/onboarding/presentation/_widgets/terms_checkbox_group.dart` · `docs/guide.md` · 시험이고, `lib/core/theme/` 를 고치지 않았다면 merge 로 끝난다(고쳤다면 사용자 소유 표면 표 21행).
- 앱 테마에 아래 시트 테마(`bottomSheetTheme` — 손잡이를 켜고 위 모서리는 `AppRadius` 의 `xl`)가 생겨 킷 시트 네 곳이 모양 인자 없이 열린다. 되돌리기 어려운 동작의 버튼 색은 `context.colorScheme.destructiveTextButtonStyle` · `destructiveFilledButtonStyle` · `destructiveOutlinedButtonStyle`(`lib/core/theme/app_button_styles.dart`)로, 큰 버튼 높이 48 은 `kPrimaryCtaHeight` 로 한 곳에 둔다(Material 3 버튼 기본 높이는 40). 홈 배너 두 곳의 아래 선은 구분선 테마를 따르는 테두리로 그린다. 화면 결과는 아래 「Changed」 의 시트 배경 말고는 같고, 쓰는 법은 「디자인 토큰 바꾸기」 7번에 있다. 바뀐 파일은 `lib/core/theme/app_button_styles.dart`(새) · `lib/core/theme/app_theme.dart` · `lib/features/auth/presentation/_widgets/account_linking_sheet.dart` · `lib/features/auth/presentation/_widgets/login_prompt_sheet.dart` · `lib/features/auth/presentation/_widgets/primary_cta.dart` · `lib/features/auth/presentation/verify_email_screen.dart` · `lib/features/demo/presentation/demo_screen.dart` · `lib/features/home/presentation/_widgets/announcement_bar.dart` · `lib/features/home/presentation/_widgets/guest_banner.dart` · `lib/features/onboarding/presentation/_widgets/terms_checkbox_group.dart` · `lib/features/settings/presentation/_widgets/choice_sheet.dart` · `lib/features/settings/presentation/_widgets/profile_photo_sheet.dart` · `lib/features/settings/presentation/_widgets/withdrawal_confirmation_dialog.dart` · `lib/features/settings/presentation/account_screen.dart` · `lib/features/settings/presentation/withdrawal_disconnect_screen.dart` · `docs/guide.md` · 시험 · golden 두 장이고, `lib/core/theme/` 를 고치지 않았다면 merge 로 끝난다(고쳤다면 사용자 소유 표면 표 21행).
- 디자인 토큰에 그림자 높이 `context.appElevation`(`level0` 0 · `level1` 1 · `level2` 3 · `level3` 6 · `level4` 8 · `level5` 12 — Material 3 elevation 단계)이 생기고, `AppTheme.light()` · `AppTheme.dark()` 가 대비 단계 `contrastLevel`(기본 0.0)과 색 변형 `dynamicSchemeVariant`(기본 `tonalSpot`)를 받으며, `lib/app.dart` 가 같은 시드의 대비 1.0 팔레트를 `highContrastTheme` · `highContrastDarkTheme` 로 넘겨 iOS 13 이상 · Android 14(API 34) 이상에서 OS 의 대비 설정을 높이면 그 테마를 쓴다. 기본값이면 화면 결과는 같고, 「디자인 토큰 바꾸기」 대로 `copyWith(extensions:)` 에 토큰을 다시 등록한 코드는 그대로 두어도 새 토큰을 기본값으로 읽는다(조정하려면 그 리스트에 `const AppElevation()` 을 더한다). 쓰는 법은 「디자인 토큰 바꾸기」 1번의 「대비 단계 · 색 변형 · 고대비 테마」 소절과 3번에 있다. 바뀐 파일은 `lib/core/theme/app_elevation.dart`(새) · `lib/core/theme/app_theme.dart` · `lib/core/theme/theme_extensions.dart` · `lib/app.dart` · `docs/guide.md` · 시험이고, `lib/core/theme/` 를 고치지 않았다면 merge 로 끝난다(고쳤다면 사용자 소유 표면 표 21행 · `lib/app.dart` 의 테마 줄을 고쳤다면 위 「사용자 조치」).
- 버튼 · 스플래시 안 작은 원형 진행 표시가 공용 위젯 `SmallProgressIndicator`(`lib/shared/widgets/small_progress_indicator.dart` — 굵기 2 · 지름은 `context.appIconSizes` 값을 넘긴다)가 되어 큰 버튼(`PrimaryCta`)과 스플래시 두 곳이 함께 쓴다. 화면 결과는 같고, 내 화면의 작은 스피너에도 이 위젯을 쓸 수 있다. 바뀐 파일은 `lib/shared/widgets/small_progress_indicator.dart`(새) · `lib/features/auth/presentation/_widgets/primary_cta.dart` · `lib/features/splash/presentation/splash_screen.dart` · `docs/guide.md` · 시험이고, `lib/core/theme/` 를 고치지 않았다면 merge 로 끝난다(고쳤다면 사용자 소유 표면 표 21행).
- 디자인 리터럴 가드 시험 `test/core/theme/design_literal_scan_test.dart`(패턴 · 제외 목록은 `test/helpers/design_literal_scan.dart`)와 guide 「디자인 토큰 바꾸기」 의 「무엇에 어떤 토큰을 쓰나」 표 · 규칙 · 예시가 생기고, 킷 화면의 디자인 숫자 · 상수를 토큰 · SDK 상수(`Durations` · `Easing`) · 표시 주석을 단 이름 붙인 상수로 바꾸며 화면 결과는 아래 「Changed」 의 두 곳 말고는 같다. 가드가 내 코드에서 실패하거나 데모 화면을 지웠다면 위 「사용자 조치」 를 본다. 바뀐 파일은 `lib/features/auth/presentation/_widgets/account_linking_sheet.dart` · `lib/features/auth/presentation/_widgets/auth_in_progress_overlay.dart` · `lib/features/auth/presentation/_widgets/login_prompt_sheet.dart` · `lib/features/auth/presentation/_widgets/primary_cta.dart` · `lib/features/auth/presentation/forgot_password_screen.dart` · `lib/features/auth/presentation/verify_email_notifier.dart` · `lib/features/auth/presentation/verify_email_screen.dart` · `lib/features/demo/presentation/demo_screen.dart` · `lib/features/onboarding/presentation/onboarding_screen.dart` · `lib/features/settings/presentation/_widgets/choice_sheet.dart` · `lib/features/settings/presentation/_widgets/danger_zone_section.dart` · `lib/features/settings/presentation/_widgets/profile_photo_sheet.dart` · `lib/features/settings/presentation/_widgets/profile_photo_tile.dart` · `lib/features/settings/presentation/_widgets/withdrawal_confirmation_dialog.dart` · `lib/features/splash/presentation/splash_screen.dart` · `docs/guide.md` · `test/README.md` · 시험이고, `lib/core/theme/` 를 고치지 않았다면 merge 로 끝난다(고쳤다면 사용자 소유 표면 표 21행).

### Changed

- 로그인 안내 시트 · 계정 연결 시트의 배경이 Material 3 기본 `surfaceContainerLow` 가 되어 설정의 선택창 · 사진 메뉴 시트와 같은 색이다(킷 기본 시드 라이트 `#EDE6EE` → `#F8F1FA` · 다크 `#2C292F` → `#1D1B20`). 킷 golden `test/features/auth/presentation/goldens/login_prompt_sheet_light.png` · `login_prompt_sheet_dark.png` 가 바뀌고, 내 화면 golden 이 이 두 시트를 그리면 그 golden 도 「디자인 토큰 바꾸기」 「확인 방법」 대로 다시 만든다. golden 을 다시 만들어 둔 저장소는 위 「사용자 조치」 를 본다.
- `AppBreakpoint` 가 Material 3 window size class 5단계(`compact` · `medium` · `expanded` · `large` · `extraLarge`)이고 각 단계는 하한만 갖는다 — `fromWidth` 는 하한이 폭 이하인 마지막 단계라 킷 지원 폭 280 ~ 599dp 는 `compact`, 600 ~ 674dp 는 `medium` 이다. 킷 화면은 이 값을 쓰지 않아 화면 결과는 같고, 이 API 를 쓴 코드나 그 파일을 고친 저장소는 위 「사용자 조치」 를 본다. 바뀐 파일은 `lib/core/theme/app_breakpoint.dart` · `docs/guide.md` · 시험이다.
- 온보딩 슬라이드 전환 곡선이 Material 3 표준 곡선 `Easing.standard` 가 된다(시간 300ms 는 그대로) — 슬라이드가 넘어가는 움직임이 조금 달라진다. 바뀐 파일은 `lib/features/onboarding/presentation/onboarding_screen.dart` 다.
- 회원탈퇴 확인 창의 경고 줄(둘째 줄)이 `titleMedium` 스타일이 되어 자간이 0.5 → 0.15 로 좁아진다(색 `error` · 굵기 w500 · 크기는 그대로). 이 다이얼로그는 golden 이 없어 킷 golden 은 바뀌지 않는다. 바뀐 파일은 `lib/features/settings/presentation/_widgets/withdrawal_confirmation_dialog.dart` 다.

### Fixed

- 알림 색이 config `brandColor` 를 따른다. 앱 안 알림과, 앱이 뒤에 있거나 꺼져 있을 때 Android 가 그리는 FCM 알림의 색이 브랜드 색과 따로 킷 보라 `#673AB7` 로 남던 문제를 고친다 — 빌드가 `brandColor` 로 리소스 `notification_color` 를 만들고(비우거나 형식이 틀리면 `#673AB7`), 앱 안 알림도 같은 값을 쓴다. 사용자 소유 표면 표 22행은 알림 아이콘만 남는다. 바뀐 파일은 `android/app/build.gradle.kts` · `android/app/src/main/res/values/colors.xml`(삭제) · `lib/features/notifications/data/local_notifications_service.dart` · `docs/guide.md` · 시험이고, 알림 색을 손으로 바꿨다면 위 「사용자 조치」 를 본다.

## [1.0.0-rc.10] - 2026-11-06

### 사용자 조치

- merge 뒤 `functions/` 의 `pnpm run lint` 가 필드 객체를 먼저 넘긴 logger 호출(`logger.info({event: "…"}, "…")` 꼴)을 거부한다. 내가 더한 함수 파일에 그런 호출이 있으면 인자 순서만 `logger.info("…", {event: "…"})` 로 바꾼다(메시지 · 필드 내용은 그대로).
- 「홈 화면 바꾸기」 ③ 의 지우는 법으로 데모 화면을 지운 저장소는 이 판을 받을 때 `lib/features/settings/presentation/settings_screen.dart` 의 생성자 · 「개발자」 묶음 자리에서 `CONFLICT (content)` 가 난다. 충돌 블록마다 킷 쪽(`=======` 와 `>>>>>>>` 사이)을 받은 뒤 「개발자」 묶음의 `const _DemoRow(),` 한 줄만 다시 지우고, `import 'package:flutter/foundation.dart';` 줄이 없으면 다시 넣은 다음 `git add` 한다. `test/features/settings/presentation/settings_screen_test.dart` 가 충돌하면 `git checkout --theirs -- <그 파일>` 로 킷 판을 받은 뒤 `docs/guide.md` 「홈 화면 바꾸기」 ③ 「지우는 법」 4단계의 그 파일 항목(상수까지 지웠다면 1단계의 하네스 항목도)을 다시 따르고 `git add` 한다. 새 파일 `lib/features/settings/presentation/developer_rows.dart` 는 충돌 없이 들어온다. 데모 화면을 지우지 않았다면 할 일이 없다.

### Added

- 설정 화면 「개발자」 묶음에 내 개발용 행을 더하는 자리가 생긴다. `lib/features/settings/presentation/developer_rows.dart` 의 `buildAppDeveloperRows()`(킷 판은 빈 목록)에 행을 더하면 「개발자 · 데모 화면」 행 뒤에 뜨고 release 빌드에서는 묶음째 빠진다. 이 파일은 사용자 소유 표면 38행(킷이 고칠 가능성 `없음`)이다. 데모를 지우는 법은 「개발자」 묶음 전체 대신 `const _DemoRow(),` 한 줄과 `_DemoRow` 클래스를 지우는 꼴이 되고, 데모 행도 내 행도 없으면 「개발자」 제목도 뜨지 않는다(`docs/guide.md` 「홈 화면 바꾸기」 ③ 「지우는 법」). 킷 설정 시험과 golden 은 개발용 행 없이 그려 내 행이 섞이지 않는다. 바뀐 파일은 `lib/features/settings/presentation/settings_screen.dart` · `developer_rows.dart`(새) · `docs/guide.md` · 시험이고, 데모를 지우지 않았다면 merge 로 끝난다(지웠다면 위 「사용자 조치」).

### Fixed

- 킷 Cloud Functions 운영 로그의 `event` · `uid` · `code` 같은 필드가 Cloud Logging `jsonPayload` 필드로 남아 `jsonPayload.event="ping_invoked"` 같은 필터와 로그 기반 지표에 쓸 수 있다. 킷 함수의 logger 호출이 필드 객체를 먼저 넘겨 이 필드들이 `textPayload` 문자열 안에 섞이던 문제를 고친다. 바뀐 파일은 `functions/src/` 의 함수 파일 · `functions/test/` 의 시험 · `functions/.eslintrc.js` · `docs/guide.md` 이고, 그 파일들을 고치지 않았다면 merge 로 끝난다(내가 더한 함수 파일은 위 「사용자 조치」).

## [1.0.0-rc.9] - 2026-11-06

### 사용자 조치

- merge 뒤 `lib/l10n/app_en.arb` 의 `appTitle` 을 내 앱의 기본 이름(`config/<flavor>.json` 의 `appName` 에서 ` Dev` · ` Stg` 를 뗀 값)으로 맞춘다. 두 값이 다르면 iOS · Android 첫 빌드가 두 값과 고칠 파일을 알리며 멈춘다. `./setup.sh` 를 다시 실행하면 「앱 정체성」 단계가 이 값을 맞춘다. 맞춘 뒤 `fvm flutter pub get` 으로 다시 만든 `lib/l10n/generated/` 를 함께 커밋한다.
- `ios/Runner.xcodeproj/project.pbxproj` 에 Runner 빌드 단계 「Localize Launcher Name」 하나가 더해지고, `android/app/build.gradle.kts` 에 홈 화면 이름 생성 task · `app_name` 리소스 줄이 더해지며 `manifestPlaceholders["appName"]` 값이 `@string/app_name` 으로 바뀐다. 두 파일을 고치지 않았다면 merge 로 끝나고, 충돌하면 그 줄들은 킷 값을 받는다(사용자 소유 표면 표 7행 · 9행).
- 킷 `lib/l10n/app_ko.arb` · `app_ja.arb` 의 `appTitle` 이 빠진다. 그 언어 이름을 내 값으로 두었다면 merge 충돌에서 내 줄을 남긴다.
- Android 빌드는 `--dart-define-from-file=config/<flavor>.json` 없이 하면 config 이름이 빌드에 들어오지 않았다는 오류로 멈춘다. 빌드 명령마다 이 옵션을 붙인다.

### Added

- 홈 화면 앱 이름이 기기 언어를 따른다. 그 언어 ARB 의 `appTitle` 이 이름이고, 빌드가 iOS · Android 이름 파일을 빌드 산출물 안에만 만든다. dev · stg 의 다른 언어 이름에는 config `appName` 이 ` Dev` · ` Stg` 로 끝나면 같은 접미사가 붙는다. 언어를 더할 때 `ios/` · `android/` 파일은 고치지 않는다 — 빌드가 그 언어의 이름 파일을 만든다(절차는 [언어별 앱 이름 넣기 · 앱 언어 추가하기](docs/guide.md#언어별-앱-이름-넣기--앱-언어-추가하기)). 빌드된 iOS 앱은 ARB 언어 목록을 앱이 다루는 언어로 알린다. 바뀐 파일은 `tool/launcher_names.dart`(새) · `ios/Runner.xcodeproj/project.pbxproj` · `android/app/build.gradle.kts` · `docs/guide.md` · `docs/setup.md` · 시험이고, 두 네이티브 파일은 위 「사용자 조치」 를 본다.
- 설정 위저드에 「언어별 앱 이름」 단계가 「앱 정체성」 다음에 들어간다. 영어 아닌 ARB(`lib/l10n/app_ko.arb` · `app_ja.arb` · 더한 언어)마다 홈 화면 · 앱 안 제목에 쓸 이름을 묻고 그 ARB 의 `appTitle` 에 쓰며, Enter 면 기본 이름을 그대로 기록해 그 언어는 다시 묻지 않는다. 기존 사용자가 merge 뒤 `./setup.sh` 를 다시 실행하면 이 단계가 할 일로 보이고, 영어 `appTitle` 이 내 앱의 기본 이름과 다르면 「앱 정체성」 단계도 할 일로 보인다(위 「사용자 조치」 첫 항목). 입력은 앞뒤 공백을 떼고, 빈 이름 · 이어진 공백 · ` Dev` · ` Stg` 로 끝나는 이름은 받지 않고 다시 묻는다 — 공백 규칙은 빌드의 이름 생성기와 같고, 접미사는 flavor 접미사와 겹치므로 위저드가 받지 않는다 — 다시 물을 때 「빌드가 붙인다」 고 알리는 것은 지금 flavor 의 표시 이름이 그 접미사로 끝날 때뿐이다(ARB 에 손으로 쓴 접미사 값은 빌드가 거부하지 않는다). 한국어 화면의 앱 이름(ko `appTitle`, 없으면 영어 `appTitle`)이 마지막 커밋과 달라지면 홈 화면 golden 2장을 다시 만드는 명령을 끝 요약에 안내한다(이 단계가 이름을 물은 실행이면 단계 직후에도 · 실행은 하지 않는다) — 「앱 정체성」 에서 기본 이름만 바꾼 경우도 안내한다. 이 판정이 커밋된 ARB 원문을 읽는 git 명령은 실행 기록(`.setup/logs/`)에 본문 대신 글자 수만 남긴다. 바뀐 파일은 `tool/setup/steps/app_names_step.dart`(새) · `tool/setup/arb_titles.dart`(새) · `tool/setup/locale_endonyms.dart`(새) · `tool/setup/config_files.dart` · `tool/setup/steps/flavor_steps.dart` · `tool/setup/completion.dart` · `tool/setup/git_tree.dart` · `tool/setup/command_runner.dart` · `tool/launcher_names.dart` · `docs/setup.md` · `docs/guide.md` · 시험이고, 모두 킷 전용(사용자 소유 표면 32행)이라 merge 로 끝난다.

### Changed

- 앱 안 제목(홈 AppBar · Android 최근 앱)이 config `appName` 대신 앱 언어의 ARB `appTitle` 이고, config `appName` 이 ` Dev` · ` Stg` 로 끝나면 같은 접미사를 붙인다. 설정 위저드 「앱 정체성」 단계가 `lib/l10n/app_en.arb` 의 `appTitle` 에 표시 이름에서 접미사를 뗀 값도 쓰고, 다시 실행하면 영어 `appTitle` 과 표시 이름의 어긋남을 맞춘다. 킷의 영어 `appTitle` 은 example 표시 이름의 기본 이름 `StarterKit` 이다. 바뀐 파일은 `lib/app.dart` · `lib/core/l10n/app_title.dart` · `lib/core/config/app_config.dart`(주석) · `lib/l10n/app_en.arb` · `app_ko.arb` · `app_ja.arb` · `lib/l10n/generated/` · `tool/setup/steps/identity_step.dart` · 홈 공지 golden 2장(`test/features/home/goldens/`) · `test/tool/setup/` 의 위저드 시험 파일 등 시험이고, ARB 는 위 「사용자 조치」 를 본다.
- 설정 위저드 「앱 정체성」 이 기본 이름을 바꿀 때(처음 실행 · 표시 이름 다시 쓰기 · 다시 실행의 영어 `appTitle` 맞추기) 옛 기본 이름과 같은 다른 언어 `appTitle` 도 새 기본 이름으로 함께 바꾼다. `lib/l10n/app_en.arb` 의 `@appTitle` 설명은 위저드가 영어 아닌 언어마다 이 키를 쓰고 기본 이름 그대로인 언어는 같은 값을 둔다는 뜻으로 바뀌고, `lib/l10n/generated/app_localizations.dart` 가 함께 바뀐다. 바뀐 파일은 `tool/setup/steps/identity_step.dart` · `lib/l10n/app_en.arb` · `lib/l10n/generated/` · 시험이고, ARB 는 위 「사용자 조치」 의 영어 `appTitle` 맞추기를 그대로 본다(설명 줄은 자동 병합된다).

### Fixed

- 재인증 성공 뒤 계정 화면으로 돌아오는 golden 시험과 계정 정보 화면 golden 시험이 시험을 돌리는 컴퓨터의 시간대와 상관없이 통과한다. 두 시험이 가입일을 UTC 시각으로 줘 계정 화면이 그 컴퓨터의 시간대로 날짜를 그리는 바람에, 시간대가 UTC 보다 서쪽(예: 미국 서부 `America/Los_Angeles`)이거나 UTC+12 이상(예: 뉴질랜드 `Pacific/Auckland`)이면 「가입일」 날짜가 하루 어긋나 이 시험들이 실패하던 문제를 고친다. 바뀐 파일은 `test/features/auth/presentation/auth_surfaces_golden_test.dart` · `test/features/settings/presentation/account_screen_golden_test.dart` 이고, 그 파일들을 고치지 않았다면 merge 로 끝난다.

## [1.0.0-rc.8] - 2026-11-03

### 사용자 조치

- 킷 테마(`AppTheme`)로 화면을 그리는 golden 시험을 직접 만든 저장소는 merge 뒤 `fvm flutter test --update-goldens <그 시험 파일>` 로 golden 을 다시 만든다. 테마 글꼴이 Pretendard JP 로 바뀌어 글자 모양이 달라진다. 킷 하네스의 `loadGoldenFonts()`(`test/features/settings/presentation/settings_golden_harness.dart`)를 쓰는 시험은 앱 글꼴도 함께 올라가므로 다시 만들기만 하면 된다. 글꼴을 직접 올리는 시험은 `setUpAll` 에서 `await loadAppFont();`(`test/helpers/app_font.dart`)도 부른다 — flutter_tester 는 `pubspec.yaml` 의 글꼴을 스스로 올리지 않아, 부르지 않으면 글자가 네모 상자로 그려진다. 직접 만든 golden 시험이 없으면 할 일이 없다.

### Changed

- 앱 전체 글자(한글 · 가나 · 한자 · 영문)를 킷이 싣는 Pretendard JP 글꼴로 그린다. 기기 대체 글꼴은 기기와 앱 언어마다 달라, 앱 언어를 일본어로 두면 일부 Android 기기에서 한글이 명조로 그려지는 등 글꼴이 섞이던 문제를 고친다. 앱 크기가 약 13.1MB(압축 약 6.9MB) 늘어나고, 소셜 로그인 버튼 라벨은 그대로 기기 기본 글꼴이다. 바뀐 파일은 `assets/fonts/pretendard-jp/` · `pubspec.yaml` · `lib/core/theme/app_theme.dart` · `LICENSE` · `test/helpers/app_font.dart` · 화면 golden 하네스 두 파일(`test/features/settings/presentation/settings_golden_harness.dart` · `test/features/auth/presentation/auth_surfaces_golden_test.dart`) · 화면 golden 이다. 직접 만든 golden 시험이 있으면 위 「사용자 조치」 를 본다. 글꼴을 바꾸거나 빼려면 `docs/guide.md` 「디자인 토큰 바꾸기」 의 「6. 앱 글꼴 바꾸기 · 빼기」 를 따른다.

## [1.0.0-rc.7] - 2026-11-03

### Fixed

- 설정 위저드 「Naver 로그인」 단계가 밑줄(`_`)이 든 Client ID · Client Secret 을 받는다. 콘솔에서 복사한 값인데 `형식이 맞지 않습니다` 가 세 번 나오고 위저드가 멈추던 문제를 고친다. 바뀐 파일은 `tool/setup/providers/key_formats.dart` · `test/tool/setup/` 의 위저드 시험 파일이고, 그 파일들을 고치지 않았다면 merge 로 끝난다.
- 설정 위저드 「Kakao 로그인」 · 「Naver 로그인」 단계의 할 일 줄과 `docs/setup.md` · `docs/guide.md` 의 안내가 이메일과 함께 이름 · 프로필 사진을 받는 설정을 적는다 — Kakao 는 「닉네임」 · 「프로필 사진」 동의항목을 [선택 동의] 로, Naver 는 「별명」 · 「프로필 사진」 을 추가 제공 항목으로 켠다. 킷은 이 값을 계정 이름과 계정 사진으로 보이는데 안내에 빠져 있어, 안내대로 설정한 앱은 계정 정보 화면의 「이름」 행이 「-」 로 보이고 Naver 는 프로필 사진도 오지 않던 문제를 고친다. 이미 콘솔을 설정한 앱은 그대로 동작하고, 이 항목을 켜야 이름과 사진이 온다. 바뀐 파일은 `tool/setup/steps/kakao_step.dart` · `tool/setup/steps/naver_step.dart` · `test/tool/setup/` 의 위저드 시험 파일 · `docs/setup.md` · `docs/guide.md` 이고, 그 파일들을 고치지 않았다면 merge 로 끝난다.
- `docs/guide.md` 「사용자 소유 표면」 표가 `pubspec.yaml` 의 `flutter:` 아래 `assets` · `fonts` · `config` 도 사용자가 바꾸는 자리로 적는다. 표에 없어 앱 자산이나 글꼴을 더한 일이 표 밖 수정으로 읽히던 문제를 고친다. 같은 자리에 킷과 사용자가 서로 다른 항목을 더해 충돌하면 양쪽 줄을 모두 남기라고도 적는다 — 「같은 줄은 내 값」 대로 풀면 킷 쪽 줄이 사라져 그 자산이 빌드에서 빠진다. 바뀐 파일은 `docs/guide.md` 이고 merge 로 끝난다.
- Cloud Functions 배포 스크립트 시험(`functions/test/deploy_functions_script.test.ts`)이 배포 묶음 수를 함수 개수로 계산해 확인한다. 스크립트는 함수를 10개씩 나눠 배포하는데 시험이 1묶음으로 고정돼 있어, `scripts/functions_manifest.json` 의 `common` 에 함수를 더해 배포할 함수가 10개를 넘으면 이 시험이 실패하던 문제를 고친다. 바뀐 파일은 그 시험 파일 · `docs/guide.md` 이고, 그 파일들을 고치지 않았다면 merge 로 끝난다.
- Android 에서 LINE 로그인 「허용」 뒤 앱 화면으로 바로 돌아온다. LINE 앱이 최근 앱에 떠 있으면 LINE 메인 화면이 앞에 남아 사용자가 직접 앱으로 돌아가야 했고, LINE 앱이 없어 웹으로 로그인하면 브라우저 탭이 앱 위에 남아 탭을 직접 닫아야 로그인이 끝나던 문제를 고친다 — LINE SDK 의 콜백 화면이 앱과 다른 작업(task)에 열려, 기다리던 앱의 로그인 화면이 앞으로 오지 못했다. 이제 앱의 `LineAuthCallbackActivity` 가 콜백을 받아 앱 작업의 로그인 화면으로 결과를 바로 넘기고, 그 위의 브라우저 탭도 함께 닫힌다. 바뀐 파일은 `android/app/src/main/kotlin/` 아래 앱 패키지 디렉터리의 `MainActivity.kt` · `android/app/src/main/AndroidManifest.xml` · `android/app/build.gradle.kts` · 새 시험 파일 `test/infrastructure/line_auth_task_return_contract_test.dart` 이고, 그 파일들을 고치지 않았다면 merge 로 끝난다. 앱 패키지 경로를 바꾼 저장소에서도 git 이 옮긴 `MainActivity.kt` 로 자동 병합한다.

## [1.0.0-rc.6] - 2026-10-28

### Fixed

- 설정 위저드 시험 `test/tool/setup/identity_step_test.dart` 가 저장소의 stg 자리표시 `android/app/src/stg/google-services.json` 을 복사하지 않고 시험 안에서 만든다. 위저드로 앱 ID 를 바꾼 저장소에서도 이 시험이 통과한다. 바뀐 파일은 그 시험 파일 하나이고 merge 로 끝난다.
- 온보딩 화면 시험(`test/features/onboarding/onboarding_screen_test.dart`)이 마지막 슬라이드의 약관 체크박스를 누르기 전에 그 체크박스를 화면 안으로 스크롤한다. 3장 제목 · 본문(`lib/l10n/app_*.arb` 의 `onboardingSlide3Title` · `onboardingSlide3Body`)을 킷 문구보다 길게 바꾼 저장소에서도 이 시험이 통과한다 — 1.0.0-rc.5 의 온보딩 화면 시험 항목에 적은 「이 시험은 고치지 않아도 된다」 는 3장 문구를 길게 바꾼 경우에는 맞지 않았다. 바뀐 파일은 그 시험 파일 하나이고, 그 파일을 고치지 않았다면 merge 로 끝난다.
- 설정 화면 시험(`test/features/settings/presentation/settings_screen_test.dart`)이 설정 목록 전체를 세로로 긴 시험 화면에 그리거나 알림 섹션까지 스크롤한 뒤 확인하고, 약관 상세 화면 시험(`test/features/terms/terms_detail_screen_test.dart`)이 본문 문구를 다국어 문구(`AppLocalizations`)에서 읽는다. 설정 화면(`lib/features/settings/presentation/settings_screen.dart`)에 섹션을 하나 더 넣거나 `lib/l10n/app_*.arb` 의 약관 본문(`termsDetailPlaceholder`)을 바꾼 저장소에서도 이 시험들이 통과한다. 바뀐 파일은 그 시험 파일 둘이고, 두 파일을 고치지 않았다면 merge 로 끝난다.
- 설정 위저드 「Cloud Functions 배포」 단계가 공개 호출(`allUsers` 의 `roles/run.invoker`)을 앱이 부르는 함수(`onCall` · `onRequest`)에만 확인하고 붙이고, Auth · Firestore · 스케줄 같은 백그라운드 함수는 배포됐는지만 본다. `scripts/functions_manifest.json` 의 `common` 에 백그라운드 함수를 더한 저장소에서 1세대 함수면 이 단계가 늘 실패하고 2세대 함수면 앱이 부르지 않는 함수에 공개 호출이 붙던 문제와, 빌드가 실패해 상태가 `ACTIVE` 가 아닌 함수를 「다시 시도」 가 다시 배포하지 않아 같은 자리에서 멈추던 문제를 고친다. 바뀐 파일은 `tool/setup/steps/functions_step.dart` · `test/tool/setup/` 의 위저드 시험 파일 · `docs/setup.md` · `docs/guide.md` 이고, 그 파일들을 고치지 않았다면 merge 로 끝난다.
- 조직(Google Workspace) 계정으로 만든 프로젝트에서 「Cloud Functions 배포」 단계가 함수 빌드 계정(기본 Compute 서비스 계정)에 역할이 없어 빌드가 실패한 것을 알아보고 원인과 역할을 붙이는 명령을 보인다. 공개 호출이 조직 정책에 막혔을 때의 안내에는 조직 정책 관리자가 이 프로젝트에만 예외를 두는 명령이 더해진다. 위저드는 프로젝트 역할과 조직 정책을 바꾸지 않고, 절차는 `docs/setup.md` 의 「조직 계정 프로젝트에서 함수 배포가 막히면」 에 있다. 바뀐 파일은 `tool/setup/steps/functions_step.dart` · `test/tool/setup/` 의 시험 파일과 시험 자료 · `docs/setup.md` 이고, 그 파일들을 고치지 않았다면 merge 로 끝난다.
- 설정 위저드 「앱 정체성」 단계에서 정한 표시 이름이 홈 화면 런처 이름이 된다 — Android 는 `config/<flavor>.json` 의 `appName` 을, iOS 는 `ios/Flutter/<flavor>.xcconfig` 의 `DISPLAY_NAME` 을 쓴다. 위저드에 넣은 이름과 상관없이 Android 는 `flutter_starter_kit`, iOS 는 `Flutter Starter Kit` 로 보이던 문제를 고친다. `--dart-define-from-file` 없이 빌드한 Android 앱의 런처 이름은 `flutter_starter_kit` 이다. 바뀐 파일은 `ios/Runner/Info.plist` · `android/app/src/main/AndroidManifest.xml` · `android/app/build.gradle.kts` · `test/infrastructure/launcher_label_contract_test.dart` · `docs/setup.md` 이고, 그 파일들을 고치지 않았다면 merge 로 끝난다.
- `ios/Flutter/<flavor>.example.xcconfig` 의 `DISPLAY_NAME` 이 `config/<flavor>.example.json` 의 `appName` 과 같다 — dev `StarterKit Dev` · stg `StarterKit Stg` · prod `StarterKit` 이다. 설정 위저드 「앱 정체성」 단계를 거치기 전에 빌드한 앱이 Android 홈 화면에는 `StarterKit Dev`, iOS 홈 화면에는 `FSK Dev`(stg 는 `FSK Stg`, prod 는 `Flutter Starter Kit`)로 보이던 문제를 고친다. 이미 만든 `ios/Flutter/<flavor>.xcconfig` 는 merge 로 바뀌지 않고, 위저드 「앱 정체성」 단계가 표시 이름을 정하면 두 파일에 같은 값이 들어간다. 바뀐 파일은 `ios/Flutter/dev.example.xcconfig` · `ios/Flutter/stg.example.xcconfig` · `ios/Flutter/prod.example.xcconfig` · `test/infrastructure/launcher_label_contract_test.dart` · `test/tool/setup/config_files_test.dart` · `test/tool/setup/identity_step_test.dart` · `test/bin/rename_test.dart` 이고, 그 파일들을 고치지 않았다면 merge 로 끝난다.

## [1.0.0-rc.5] - 2026-10-27

### Fixed

- 킷 유지보수 문서와 같은 경로에 자기 작업 문서를 둔 저장소에서 킷 유지보수용 시험(문서 금지 패턴 · 문서 꼴 · 문서와 코드 대조 등)이 켜져 내 문서 때문에 실패하던 문제를 고친다. 이 시험들은 킷 저장소에만 있는 발행 규칙 파일이 있을 때만 돌고, 킷을 받은 저장소에서는 늘 건너뛴다(테스트 결과의 `~N`). 바뀐 파일은 `test/helpers/planning_docs.dart` 와 그 헬퍼를 쓰는 시험 파일이다.
- 로그인 · 가입 화면과 로그인 안내 시트의 다국어 문구를 원문 그대로 고정하는 시험(`test/l10n/email_relegation_arb_verbatim_test.dart`)이 킷 저장소에서만 돈다. `lib/l10n/app_*.arb` 의 그 문구를 바꾼 저장소에서는 이 시험이 실패하지 않고 건너뛴다.
- 온보딩 화면 시험(`test/features/onboarding/onboarding_screen_test.dart`)이 슬라이드 1 · 2 의 제목 · 본문을 다국어 문구(`AppLocalizations`)에서 읽고 슬라이드 아이콘을 화면에서 읽는다. `lib/l10n/app_*.arb` 의 온보딩 문구나 `lib/features/onboarding/presentation/onboarding_screen.dart` 의 슬라이드 아이콘을 바꿔도 이 시험은 고치지 않아도 된다.

## [1.0.0-rc.4] - 2026-10-25

### 사용자 조치

- merge 뒤 `fvm flutter pub get` 을 실행한다. woody_lints 2.0.0 이 새 규칙을 켜므로, 킷이 고치지 않은 내 코드에 info 진단이 생겨 `fvm flutter analyze` 가 실패할 수 있다. `fvm dart fix --apply` 로 고칠 수 있는 것을 고치고 나머지는 손으로 고친다. 규칙을 끄려면 `analysis_options.yaml` 의 `linter: rules:` 에 `<규칙>: false` 를 적는다. 내 무시 주석에는 바로 윗줄에 이유 주석이 있어야 한다(`document_ignores`) — [정적 분석 — woody_lints · riverpod_lint](docs/guide.md#정적-분석--woody_lints--riverpod_lint).
- `pubspec.yaml` 의 `dependencies` · `dev_dependencies` 가 이름 순으로 바뀐다. 의존성을 더하거나 고친 저장소는 이 두 블록에서 충돌한다 — 킷의 순서를 받고 내 항목을 이름 순 자리에 다시 넣은 뒤 `fvm flutter pub get` 을 한다. `name` · `description` · `version` 줄은 내 값 그대로 둔다.
- 직접 하는 일 문서(`docs/guide.md`) 「킷 업데이트 반영」 사용자 소유 표면 표에서 이 판이 고치는 파일과 조치: 9행 `ios/Runner.xcodeproj/project.pbxproj`(Crashlytics 업로드 빌드 스크립트 안 주석의 문서 참조 한 곳 — 번들 ID 줄은 그대로라 대개 자동 병합된다) · 10행 `config/*.example.json` · `ios/Flutter/*.example.xcconfig`(고치지 않았다면 충돌 없음 — 새 키 `appCheckDebugToken` 은 아래 Added 항목대로 내 config 에 채우고, xcconfig 예시는 주석만 바뀐다) · 12 · 13행 `pubspec.yaml` · `pubspec.lock`(위 항목대로 · lock 이 충돌하면 표의 조치대로 킷 판을 받고 `fvm flutter pub get`) · 19행 `lib/core/router/app_router.dart`(import 순서만 — 충돌은 직접 합친다) · 20행 `lib/features/demo/` · `test/features/demo/`(데모를 지웠다면 규칙 1 의 `git rm` · 「데모를 지웠다면」 규칙 3) · 데모를 지우며 고친 테스트 `test/features/home/home_listener_source_guard_test.dart` · `test/helpers/route_tree.dart`(지운 T-171-HOME-15 · `buildRoutesWithoutNamed` 자리의 줄을 킷이 고쳐 `CONFLICT (content)` 가 난다 — 충돌 블록마다 `<<<<<<<` 와 `=======` 사이의 내 쪽(지운 상태)만 남기고 표시 줄 셋과 킷 쪽 줄을 지운 뒤 `git add`) · 22행 `lib/features/notifications/data/local_notifications_service.dart`(알림 id 를 고르는 함수의 한 줄 — `_kNotificationColor` 줄은 그대로라 대개 자동 병합되고, 겹치면 내 값) · 23행 `ios/Runner/Info.plist` · 24행 `android/app/src/main/AndroidManifest.xml` · 28행 `ios/Runner/Runner.entitlements`(세 파일 모두 XML 주석 한 줄만 바뀐다 — 충돌하면 그 주석 줄은 내 파일 그대로 둔다) · 26행 `lib/core/config/app_config.dart`(새 config 키 상수와 주석 — `defaultFunctionsRegion` 줄은 그대로라 대개 자동 병합된다) · 29행 `README.md`(내 앱 소개로 바꿨다면 충돌한다 — 표의 조치대로 내 값) · 30행 `.gitignore`(`/.setup/` 줄과 주석 — 대개 자동 병합된다) · 32행 `setup.sh` · `bin/setup.dart` · `tool/setup/` · `CONTRIBUTING.md` · `.github/`(킷 전용 · 고치지 않았다면 충돌 없음).

### Added

- 설정 위저드 `./setup.sh` 를 더한다. macOS 에서 개발 도구를 확인하고(없으면 확인을 받은 뒤 Homebrew 로 설치한다) 앱 정체성 · Firebase 프로젝트 만들기와 결제 연결 · Firestore · Storage · 이메일 로그인 · 앱 등록 · App Check 디버그 토큰 · Cloud Functions 배포를 거쳐 dev flavor 앱 실행과 로그인 확인까지 진행한다. 다시 실행하면 끝난 단계를 건너뛴다. 실행 기록은 `.setup/logs/` 에 남는다. 새 파일은 `setup.sh` · `bin/setup.dart` · `tool/setup/` 이고, `.gitignore` 에 `/.setup/` 한 줄이 더해진다 — README 「빠른 시작」.
- config 에 `appCheckDebugToken` 키를 더한다. debug 빌드가 쓰는 App Check 디버그 토큰이고, 위저드가 값을 만들어 Firebase 의 iOS · Android 앱에 등록한다. 비워 두면 지금처럼 앱이 만든 토큰을 로그에 출력한다. 바뀐 파일은 `config/*.example.json` · `lib/core/config/app_config.dart` · `lib/core/bootstrap.dart` 이고, merge 뒤 `./setup.sh` 를 다시 실행하면 내 `config/<flavor>.json` 에 빈 키를 채운다 — `docs/setup.md` 「위저드가 채우는 설정 키」.
- 설정 위저드에 로그인 수단 고르기 · 출시용 단계 · flavor 선택을 더한다. `./setup.sh --providers` 가 로그인 수단 체크 목록을 열고, 켠 수단마다 provider 콘솔에 넣을 값을 보여 준 뒤 키를 한 번 입력받아 config · xcconfig · Secret Manager · Firebase 로그인 설정에 기록하고, 함수를 배포하고, 앱에서 그 수단으로 로그인했는지 확인한다. Kakao · Naver · LINE 을 켜면 함수를 배포한 뒤 함수 런타임 서비스 계정에 서명 권한(Token Creator)이 있는지 확인하고, 없으면 부여한다. 뺀 수단은 가입자 수를 세어, 한 수단이라도 가입자가 있으면 목록을 바꾸지 않고 Remote Config 로 버튼만 숨기는 방법을 안내한다. 그 수단의 배포된 함수는 따로 묻고 예라고 답할 때만 지운다. 위저드 끝에 출시용 단계(App Check 의 Play Integrity · DeviceCheck 등록과 APNs 키 업로드 안내)가 이어진다 — 「지금 안 함」 으로 미룰 수 있고, 남은 일은 끝에 목록으로 보인다. `./setup.sh --flavor stg`(또는 `--flavor prod`)는 그 flavor 의 Firebase 프로젝트에 같은 흐름을 적용한다. 바뀐 파일은 `bin/setup.dart` · `tool/setup/` 이고 merge 로 끝난다 — README 「빠른 시작」 · `docs/setup.md` 「로그인 수단 켜기」.
- 설정 위저드에 앱 아이콘 단계를 더한다. 로그인 수단 가운데 Naver · Kakao · LINE · Facebook · Google 을 켜면 정사각 원본 이미지 하나(1024 픽셀 이상)를 받아 provider 마다 콘솔 규격의 PNG 를 `.setup/icons/`(git 에 올라가지 않는다)에 만들고 Finder 로 연 뒤, 그 provider 의 값 표에 경로를 보인다. 「지금 안 함」 으로 미룰 수 있고, 다시 실행하면 보관한 원본으로 새로 켠 수단의 파일만 만든다. 바뀐 파일은 `tool/setup/` 이고 merge 로 끝난다 — README 「빠른 시작」.

### Changed

- `scripts/firebase-configure.sh` 가 `config/<flavor>.json` 의 `firebaseProjectId` 를 먼저 쓰고, 그 값이 비었거나 자리표시 값(`your-project-<flavor>`)일 때만 `PROJECT_ID_PREFIX` 로 프로젝트 ID 를 정한다. 어느 값을 썼는지는 출력의 `project source:` 줄에 보인다. config 파일이 있으면 `jq` 가 필요하다. 상수 3줄은 그대로라 merge 로 끝난다 — `docs/guide.md` 「킷 업데이트 반영」 사용자 소유 표면 표 4행.
- woody_lints 를 tag `v2.0.0` 으로 고정하고 묶음 프리셋 `package:woody_lints/recommended.yaml` 로 받는다. 새 규칙 75개가 켜지고, 킷 코드(lib · test · tool · bin)에는 그 진단이 남지 않는다. riverpod_lint plugin 은 프리셋이 `^3.1.9` 범위로 선언하고 분석할 때 pub.dev 에서 받는다. 바뀐 파일은 `pubspec.yaml` · `pubspec.lock` · `analysis_options.yaml` 과 킷 코드 다수이고, 앱 동작은 그대로다. 설정 위저드는 설정 파일에서 키 · 변수 · 리전 자리를 찾지 못한 실패를 전용 예외로 알리고(화면 문구는 같다), 그 밖의 예상하지 못한 오류는 단계 실패로 감추지 않고 위저드를 멈춘다 — [정적 분석 — woody_lints · riverpod_lint](docs/guide.md#정적-분석--woody_lints--riverpod_lint).
- 사용자 매뉴얼을 `docs/setup.md`(위저드로 하는 일) · `docs/guide.md`(직접 하는 일) 두 파일로 나누고 `docs/manual.md` 를 없앤다. 킷의 문서 · 코드 주석 · 위저드 안내는 두 가이드의 절을 가리킨다. 원본 매뉴얼을 고친 저장소는 이 판을 받을 때 그 파일에서 `CONFLICT (modify/delete)` 가 난다 — 고친 내용을 두 가이드의 해당 절로 옮긴 뒤 `git rm docs/manual.md` 로 푼다. 고치지 않았다면 merge 로 끝난다.
- `pubspec.yaml` 의 `flutter:` 절 맨 앞에 `config:` 를 두어 web · macOS · Linux · Windows 대상을 끈다. 킷은 Android · iOS 앱만 만들고, `fvm flutter devices` 에 Android · iOS 기기만 보이며 기기를 지정하지 않은 `fvm flutter run` 이 web · 데스크톱용 Flutter 파일을 내려받지 않는다. 새 시험 `test/infrastructure/pubspec_flutter_config_test.dart` 가 그 네 줄을 지킨다. `pubspec.yaml` 의 `flutter:` 줄 바로 아래를 고치지 않았다면 merge 로 끝난다. web 이나 데스크톱 대상을 쓰려면 그 대상의 줄을 `pubspec.yaml` 과 그 시험의 기대값에서 함께 지운다 — `docs/guide.md` 「Flutter SDK 상향 (FVM)」 ⑨.

### Removed

- `pubspec.yaml` `dev_dependencies` 의 `riverpod_lint` 줄을 뺀다. plugin 은 옵션 파일의 `plugins:` 로 받는다(프리셋이 선언한다).
- 공통 함수 `mirrorTermsAcceptanceSnapshot` 을 뺀다. 킷 앱은 이 함수를 부르지 않는다 — 약관 동의는 앱이 Firestore 에 직접 기록하고, Kakao · Naver · LINE 로그인은 그 로그인 함수가 새 계정에 기록한다. 이미 배포한 프로젝트에서는 `firebase functions:delete mirrorTermsAcceptanceSnapshot --region <functionsRegion> --project <your-project-id>` 로 지운다(`--region` 은 `config/<flavor>.json` 의 `functionsRegion` 값) — `scripts/deploy_functions.sh` 는 배포 목록(`scripts/functions_manifest.json`)의 함수만 배포하므로 이 함수를 저절로 지우지 않고, 남겨 둬도 앱 동작은 같다. 바뀐 파일은 `functions/src/` · `functions/test/` · `scripts/functions_manifest.json` 이고 merge 로 끝난다. `firestore.rules` 는 `users` 규칙 위 주석 두 줄만 바뀌므로 그 주석을 고치지 않았다면 merge 로 끝난다 — `docs/guide.md` 「킷 업데이트 반영」 사용자 소유 표면 표 25행.

## [1.0.0-rc.3] - 2026-10-14

### 사용자 조치

- 데모 화면을 지운 저장소는 이 판을 받을 때 `lib/features/demo/presentation/demo_screen.dart` 에서 `CONFLICT (modify/delete)` 가 난다 — `git rm lib/features/demo/presentation/demo_screen.dart` 로 푼다. `test/features/home/home_listener_source_guard_test.dart` 가 충돌하면 `git checkout --theirs -- test/features/home/home_listener_source_guard_test.dart` 로 킷 판을 받은 뒤 T-171-HOME-15 를 지우고, T-171-HOME-16 기대 집합에서 `demo_screen.dart`(상수 `_demoScreenPath`)를 다시 빼고, 쓰는 곳이 없어진 `_demoScreenPath` 선언을 지운 다음 `git add` 한다. 데모 화면을 지우지 않았다면 할 일이 없다 — `docs/guide.md` 「킷 업데이트 반영」 「충돌 풀기」 규칙 3 · 「홈 화면 바꾸기」 ③ 「지우는 법」 4단계.

### Added

- 로그아웃과 회원탈퇴 마무리 동안 화면 전체를 덮는 진행 오버레이를 더한다. 로그아웃은 확인한 직후, 회원탈퇴는 서버 삭제가 끝난 직후부터 온보딩 화면이 뜰 때까지 스피너와 「로그아웃 처리 중…」 · 「탈퇴 처리 중…」 문구가 보이고 입력이 막힌다. 로그아웃이 예외로 끝나면 바로 걷히고, 30초가 지나면 로그아웃은 계속 진행한 채 오버레이만 걷힌다. 새 문구 키는 `authSigningOut` · `withdrawalFinalizing` 이다(영어 · 한국어 · 일본어). 로그아웃 뒤 목적지를 온보딩이 아닌 화면으로 바꿨다면 그 화면의 route `builder` 를 `SessionEndingArrival` 로 감싼다 — `docs/guide.md` 「알아 둘 동작」 절.
- Google 로그인 버튼에 쓰는 자산 두 가지를 싣는다. Google Sans 라틴 subset 글꼴(`assets/fonts/googlesans/` · SIL OFL 1.1)은 버튼 라벨의 영문만 그리고, 한글 · 가나는 기기 글꼴로 그려진다. gradient G 투명 PNG 4장(`assets/brand/google/` · 1 ~ 4배)은 Google 이 배포하는 공식 버튼 SVG 의 G 를 Chrome 으로 그린 것이다. Google 로그인 브랜드 가이드가 버튼 글꼴로 Google Sans Medium 을, 로고로 gradient G 를 요구한다. 바뀐 파일은 `assets/fonts/googlesans/` · `assets/brand/google/` · `pubspec.yaml` · `LICENSE` 다. 만드는 절차는 각 디렉터리의 `README.md` 에 있다 — `docs/guide.md` 「소셜 로고 · 브랜드 자산」.
- 테스트 안내 `test/README.md` 를 더한다 — 디렉터리 구조 · 분류별로 기능을 바꾸거나 지울 때 할 일 · 이름 짓기 · 린트 기준 · golden 갱신 · 커밋 전에 돌릴 검사. 복사해 쓸 수 있는 예제 테스트 2개(`test/examples/` — `LoginNotifier` unit · `NotFoundScreen` widget)와 `AuthRepository` 를 만드는 테스트 헬퍼 `buildAuthRepository` · 공용 mock(`test/helpers/auth_mocks.dart`)이 함께 들어간다. 바뀐 파일은 `test/` 아래뿐이라 merge 로 끝난다.

### Changed

- Android 빌드 도구를 Gradle 9.3.1 · Android Gradle Plugin 9.1.0 · Kotlin Gradle Plugin 2.4.0 · google-services Gradle 플러그인 4.5.0 · Crashlytics Gradle 플러그인 3.0.8 로 올린다. Flutter 가 내던 지원 종료 경고 3건이 사라지고, Kotlin Gradle Plugin 적용 경고는 FlutterFire 플러그인 8개를 나열하는 1줄이 남는다(빌드를 막지 않는다 — FlutterFire 가 플러그인 빌드 파일을 바꾸면 사라진다). `android/app/build.gradle.kts` 는 `buildFeatures { resValues = true }` 와 `kotlin { compilerOptions { … } }` 를 쓴다 — 앱 ID · 서명 줄은 그대로라 merge 로 끝난다. 바뀐 파일은 `android/settings.gradle.kts` · `android/gradle/wrapper/gradle-wrapper.properties` · `android/app/build.gradle.kts` 다. Android Studio 로 `android/` 를 열려면 2025.3.2 이상이 필요하다 — `docs/guide.md` 「Flutter SDK 상향 (FVM)」 ⑤.
- 앱 모듈이 Android Gradle Plugin 의 내장 Kotlin 을 쓴다 — `android/gradle.properties` 가 `android.builtInKotlin=true` 이고 `android/app/build.gradle.kts` 에 `kotlin-android` 플러그인 줄이 없다. Naver 웹 로그인에 쓰는 `flutter_web_auth_2` 는 `6.0.0-alpha.8` 로 고정한다 — 내장 Kotlin 을 지원하는 판이 아직 정식판 전 alpha 뿐이라서이고, 정식판이 나오면 올린다. `google_sign_in_android` · `shared_preferences_android` · `kakao_flutter_sdk_auth` · `kakao_flutter_sdk_common` · `kakao_flutter_sdk_user` 는 patch 판으로 오른다. `flutter_web_auth_2` 를 따라 `flutter_web_auth_2_platform_interface` 가 6.0.0-alpha.2 로, `window_to_front` 가 1.0.0 으로 오르고, `material_ui` 1.6.0 · `cupertino_ui` 1.1.2 가 새 transitive 의존성으로 들어온다(Flutter SDK 의 `material.dart` · `cupertino.dart` 와 별개 패키지다). 이 둘 때문에 `pubspec.lock` 의 SDK 하한이 Dart 3.13.0 · Flutter 3.47.0 이 된다 — `.fvmrc` 의 Flutter 로 `fvm flutter pub get` 하면 lock 그대로 끝나고, 다른 Flutter 를 쓰면 3.47.0 이상이어야 lock 이 그대로 받아진다. `pubspec.yaml` 의 `environment: sdk` 하한은 그대로다. 앱 동작은 그대로다. 바뀐 파일은 `android/gradle.properties` · `android/app/build.gradle.kts` · `pubspec.yaml` · `pubspec.lock` 이고, merge 뒤 `fvm flutter pub get` 으로 끝난다(`docs/guide.md` 「킷 업데이트 반영」) — `docs/guide.md` 「Flutter SDK 상향 (FVM)」 ⑤.
- `flutter_line_sdk` 를 3.0.0 으로 올린다. 새 Android Gradle Plugin 에서 Android 빌드가 되는 판이다. iOS 는 15.0 이상 · LineSDK 5.17 이상을 요구하고, 킷의 iOS 핀(5.17.0)은 그대로다. 바뀐 파일은 `pubspec.yaml` · `pubspec.lock` 이다 — `docs/guide.md` 「iOS 의존성 관리 (SPM)」 ②.
- 소셜 로그인 버튼 6개(Google · Apple · Facebook · Kakao · Naver · LINE)를 한 벌의 골격으로 그린다 — 높이 48 · radius 12 · 라벨 16 · 굵기 500 · 로고와 라벨 가운데 묶음 · 로고 상자 20dp(Naver 18 · LINE 은 높이 20 에 종횡비 유지 · Apple 은 공식 medium 로고를 버튼 높이에 맞춤) · 비활성 투명도 0.38. 라벨 글꼴은 기기 기본이다 — Android 는 영문이 킷이 싣는 Roboto 이고 한글 · 가나는 기기 글꼴, iOS 는 시스템 글꼴이며 Google 버튼의 영문만 Google Sans 다. 배경색 · 글자색 · 외곽선 · 로고 · 문구는 브랜드 가이드 값 그대로다. 버튼마다 크기 · 모서리 · 글꼴이 달라 한 화면에 놓으면 들쭉날쭉했다. 바뀐 파일은 `lib/features/auth/presentation/_widgets/branded_social_button.dart` · `assets/brand/apple/` · `assets/brand/google/` · `pubspec.yaml` 이다. 버튼 값이나 로고를 바꾸면 버튼 기준 그림(golden)을 다시 만든다 — `docs/guide.md` 「소셜 로고 · 브랜드 자산」.
- 휴대폰 글자 크기를 키워도 소셜 로그인 버튼의 글자는 1.34배까지만 커지고 버튼 높이와 로고는 그대로다. 버튼 밖 글자는 설정대로 커진다. 큰 글자 설정에서 버튼 글자가 잘리는 일을 줄인다. 상한은 `lib/features/auth/presentation/_widgets/branded_social_button.dart` 의 `kBrandLabelScaleCap` 이다.
- 「이미 가입된 이메일입니다」 시트의 소셜 버튼 글자가 수단 이름(예: 「카카오」)에서 로그인 문구(예: 「카카오 로그인」)로 바뀐다. 로그인 화면의 같은 버튼과 문구가 같아진다. 새 문구 키는 없다. 바뀐 파일은 `lib/features/auth/presentation/_widgets/account_linking_sheet.dart` 다.

### Removed

- Pretendard · Inter 번들 글꼴을 뺀다(`assets/fonts/pretendard/` · `assets/fonts/inter/` · `pubspec.yaml` 의 `Pretendard` · `Inter` family 선언 · `LICENSE` 제3자 자산 목록의 두 줄). 소셜 로그인 버튼이 더는 쓰지 않는다. 앱 코드에서 이 두 family 이름을 `fontFamily` 로 직접 쓰고 있었다면 그 글자는 기기 기본 글꼴로 그려진다 — 계속 쓰려면 글꼴 파일과 `pubspec.yaml` 선언을 자기 프로젝트에 다시 싣는다.
- 옛 4색 Google G(`assets/brand/google/btn_signin_icon.svg`)를 뺀다. Google 로그인 버튼은 gradient G PNG 를 쓴다.

### Fixed

- 회원탈퇴에서 서버 삭제가 끝난 뒤 온보딩 화면으로 넘어가기 전에 「탈퇴」 버튼과 뒤로 가기가 다시 살아나던 문제를 고친다. 이미 삭제된 계정으로 「탈퇴」 를 다시 누를 수 없다.

## [1.0.0-rc.2] - 2026-10-10

### Added

- 인증 메일 · 비밀번호 재설정 메일을 킷이 보내는 `kit` 모드를 더한다. `config/<flavor>.json` 의 `emailDelivery` 로 고르고, 키가 없거나 비었거나 `firebase` 면 지금처럼 Firebase 가 보낸다. `kit` 은 내 발송 서비스(SMTP)와 Trigger Email 확장으로 보내고, 확장 값은 내가 만드는 `extensions/firestore-send-email.env.<your-project-id>` 에 적는다 — `docs/guide.md` 「인증 메일 발송 모드 켜고 끄기」 절.
- `kit` 모드의 인증 · 재설정 메일 템플릿을 한국어 · 영어 · 일본어로 제공한다. 메일 머리에 앱 이름(로고를 두면 로고)이 나오고 버튼은 `brandColor` 로 칠한다. 문구는 `functions/src/email/copy.json` 에서 고친다 — `docs/guide.md` 「인증 메일 발송 모드 켜고 끄기」 절.
- `kit` 모드 메일의 링크는 킷의 결과 페이지(인증 · 비밀번호 재설정)로 열린다 — 앱 이름 · 색 · 로고가 들어간다. `kit` 을 켜는 `bash scripts/deploy_email.sh <flavor> kit --apply` 가 결과 페이지를 Firebase Hosting 에 함께 배포하고, 로고는 `hosting/public/logo.png` 에 두면 페이지와 메일 머리에 함께 쓰인다. `firebase` 모드 메일의 링크는 지금처럼 Firebase 기본 페이지로 열린다. 새 파일을 merge 때 어떻게 다루는지는 「킷 업데이트 반영」 절의 사용자 소유 표면 표에 있다 — `docs/guide.md` 「인증 결과 페이지 바꾸기」 절.
- config 의 `firebaseWebApiKey` 키를 더한다. `kit` 모드의 결과 페이지는 이 키로만 Firebase 를 초기화하고 메일 링크에 실린 키는 쓰지 않는다 — 다른 프로젝트에서 만든 링크는 「사용할 수 없는 링크」 로 끝난다. `kit` 을 켤 때 이 키(웹 API 키)를 채운다. 값은 Google Cloud Console → API 및 서비스(APIs & Services) → 사용자 인증 정보(Credentials) 의 `Browser key (auto created by Firebase)` 다. 비었거나 자리표시 값이면 결과 페이지 빌드가 `FAIL:` 로 멈춘다. `firebase` 모드는 채우지 않아도 된다. merge 뒤 `diff config/dev.example.json config/dev.json` 으로 새 키를 내 파일에 옮겨 적는다 — `docs/setup.md` 「위저드가 채우는 설정 키」 · `docs/guide.md` 「인증 메일 발송 모드 켜고 끄기」 「켜기」 ②.
- config 의 `brandColor` 키(`#RRGGBB`)가 앱 테마 · 결과 페이지 · 메일의 브랜드 색을 정한다. 비우거나 형식이 틀리면 `#673AB7` 로 동작하고, 바꾼 뒤에는 앱을 다시 빌드한다 — `docs/setup.md` 「위저드가 채우는 설정 키」.
- 앱이 보내는 인증 · 재설정 메일이 앱 언어(한국어 · 영어 · 일본어)로 온다. `firebase` 모드에서도 같다 — `docs/guide.md` 「인증 메일 발송 모드 켜고 끄기」 절.
- README 머리에 지금 판이 `v1.0.0` 전의 pre-release 판이라 판마다 구조와 설정이 바뀔 수 있다는 안내를 둔다 — README 머리.

### Fixed

- 앱 ID 변경 도구(`bin/rename.dart`)가 키 없는 빌드용 Firebase placeholder(Android `google-services.json` 2종의 `package_name` · iOS `GoogleService-Info.plist` 3종의 `BUNDLE_ID`)도 새 앱 ID 로 바꾼다. 앱 ID 를 바꾼 뒤 `--flavor stg` · `--flavor prod` Android 빌드가 `No matching client found for package name` 으로 멈추던 문제를 고친다. 실 값으로 바꾼 파일은 건드리지 않는다.
- placeholder 검사 테스트가 기대 앱 ID 를 `android/app/build.gradle.kts` 의 `applicationId` 와 `ios/Runner.xcodeproj/project.pbxproj` 의 번들 ID 에서 읽는다. 앱 ID 를 바꾼 저장소에서도 `fvm flutter test` 가 통과한다.
- 앱 ID 변경 도구가 `--apply` 뒤 안내하는 빌드 확인 명령에 flavor 를 준다(`--flavor dev --dart-define-from-file=config/dev.json`, 키 없이 확인할 때는 `--flavor stg`). flavor 없는 명령은 이 프로젝트에서 빌드되지 않는다.
- 앱 ID 변경 도구가 미리 보기에서 센 자리만 바꾼다. `project.pbxproj` · 내 xcconfig · `scripts/firebase-configure.sh` 의 주석 줄이 같은 값을 품고 있어도 그 줄은 그대로 둔다.
- 앱 ID 변경 도구가 내 config 파일의 `appName` 을 바꿀 때 키와 값 사이의 공백을 그대로 둔다.
- 앱 ID 변경 도구가 내 xcconfig(`ios/Flutter/<flavor>.xcconfig`)의 번들 ID 줄을 바꿀 때 줄 끝 공백을 그대로 둔다.
- README 머리를 검사하는 테스트가 킷 저장소에서만 돈다. README 를 내 앱 소개로 바꾼 저장소에서도 `fvm flutter test` 가 통과한다.
- `ios/Runner.xcodeproj/project.pbxproj` 에 `DEVELOPMENT_TEAM` 이 없는지 검사하는 테스트가 킷 저장소에서만 돈다. Xcode 에서 Team 을 골라 그 줄이 생긴 저장소에서도 `fvm flutter test` 가 통과한다. Team ID 는 그대로 `ios/Flutter/<flavor>.xcconfig` 에 적는다.

## [1.0.0-rc.1] - 2026-10-07

### Added

- 초기 공개 — 킷의 첫 공개 판이다. 아래 기능을 담는다.
- 로그인: 이메일 · 게스트와 소셜 로그인 6종(Google · Apple · Facebook · Kakao · Naver · LINE)을 제공하고, config 의 `enabledAuthProviders` 로 수단마다 켜고 끈다.
- 계정: 로그인 수단 연결 · 해제와 회원 탈퇴를 제공한다.
- 앱 진입: 스플래시 · 온보딩 · 약관 동의를 거쳐 홈으로 들어간다.
- 다국어: 영어 · 한국어 · 일본어(en · ko · ja) 문구를 ARB 로 관리한다.
- 환경 분리: dev · stg · prod flavor 를 `--dart-define-from-file` 로 나눈다.
- 디자인 시스템: ThemeExtension 기반 디자인 토큰과 라이트 · 다크 테마를 제공한다.
- Firebase: Crashlytics · Analytics · Remote Config(Kill Switch) · Cloud Storage · Cloud Functions · FCM(알림을 눌러 해당 화면 열기)을 연결한다.
- 홈: 앱의 홈 화면을 바꿔 끼우는 교체 지점과 개발자 데모 화면(release 빌드 제외)을 제공한다.
- 함수 배포 스크립트(`scripts/deploy_functions.sh`)가 켠 로그인 수단에 맞는 Cloud Functions 만 배포한다.
- 키 없는 빌드 게이트(`scripts/verify_placeholder_builds.sh`)가 실제 키 없이도 flavor 별 Android · iOS 빌드가 되는지 확인한다.
- 앱 ID 변경 도구(`bin/rename.dart`)가 Android 앱 ID · iOS 번들 ID · 앱 이름 · Firebase 프로젝트 ID 접두어를 새 값으로 바꾼다(미리 보기가 기본).
- 정적 분석: woody_lints · riverpod_lint 규칙으로 코드를 검사한다.

[Unreleased]: https://github.com/woodkill/flutter-firebase-starter-kit/compare/v1.0.0-rc.27...HEAD
[1.0.0-rc.27]: https://github.com/woodkill/flutter-firebase-starter-kit/releases/tag/v1.0.0-rc.27
[1.0.0-rc.26]: https://github.com/woodkill/flutter-firebase-starter-kit/releases/tag/v1.0.0-rc.26
[1.0.0-rc.25]: https://github.com/woodkill/flutter-firebase-starter-kit/releases/tag/v1.0.0-rc.25
[1.0.0-rc.24]: https://github.com/woodkill/flutter-firebase-starter-kit/releases/tag/v1.0.0-rc.24
[1.0.0-rc.23]: https://github.com/woodkill/flutter-firebase-starter-kit/releases/tag/v1.0.0-rc.23
[1.0.0-rc.22]: https://github.com/woodkill/flutter-firebase-starter-kit/releases/tag/v1.0.0-rc.22
[1.0.0-rc.21]: https://github.com/woodkill/flutter-firebase-starter-kit/releases/tag/v1.0.0-rc.21
[1.0.0-rc.20]: https://github.com/woodkill/flutter-firebase-starter-kit/releases/tag/v1.0.0-rc.20
[1.0.0-rc.19]: https://github.com/woodkill/flutter-firebase-starter-kit/releases/tag/v1.0.0-rc.19
[1.0.0-rc.18]: https://github.com/woodkill/flutter-firebase-starter-kit/releases/tag/v1.0.0-rc.18
[1.0.0-rc.17]: https://github.com/woodkill/flutter-firebase-starter-kit/releases/tag/v1.0.0-rc.17
[1.0.0-rc.16]: https://github.com/woodkill/flutter-firebase-starter-kit/releases/tag/v1.0.0-rc.16
[1.0.0-rc.15]: https://github.com/woodkill/flutter-firebase-starter-kit/releases/tag/v1.0.0-rc.15
[1.0.0-rc.14]: https://github.com/woodkill/flutter-firebase-starter-kit/releases/tag/v1.0.0-rc.14
[1.0.0-rc.13]: https://github.com/woodkill/flutter-firebase-starter-kit/releases/tag/v1.0.0-rc.13
[1.0.0-rc.12]: https://github.com/woodkill/flutter-firebase-starter-kit/releases/tag/v1.0.0-rc.12
[1.0.0-rc.11]: https://github.com/woodkill/flutter-firebase-starter-kit/releases/tag/v1.0.0-rc.11
[1.0.0-rc.10]: https://github.com/woodkill/flutter-firebase-starter-kit/releases/tag/v1.0.0-rc.10
[1.0.0-rc.9]: https://github.com/woodkill/flutter-firebase-starter-kit/releases/tag/v1.0.0-rc.9
[1.0.0-rc.8]: https://github.com/woodkill/flutter-firebase-starter-kit/releases/tag/v1.0.0-rc.8
[1.0.0-rc.7]: https://github.com/woodkill/flutter-firebase-starter-kit/releases/tag/v1.0.0-rc.7
[1.0.0-rc.6]: https://github.com/woodkill/flutter-firebase-starter-kit/releases/tag/v1.0.0-rc.6
[1.0.0-rc.5]: https://github.com/woodkill/flutter-firebase-starter-kit/releases/tag/v1.0.0-rc.5
[1.0.0-rc.4]: https://github.com/woodkill/flutter-firebase-starter-kit/releases/tag/v1.0.0-rc.4
[1.0.0-rc.3]: https://github.com/woodkill/flutter-firebase-starter-kit/releases/tag/v1.0.0-rc.3
[1.0.0-rc.2]: https://github.com/woodkill/flutter-firebase-starter-kit/releases/tag/v1.0.0-rc.2
[1.0.0-rc.1]: https://github.com/woodkill/flutter-firebase-starter-kit/releases/tag/v1.0.0-rc.1
