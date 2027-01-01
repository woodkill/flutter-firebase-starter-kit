# 직접 하는 일 — 내 앱 만들고 출시하기

이 문서는 위저드로 준비한 앱을 내 앱으로 바꾸고 출시 · 운영하는 일 — 화면 · 기능 · 디자인 바꾸기, Firebase 서비스 쓰기, 빌드 · 출시, 운영, 킷 업데이트 반영 — 을 다룬다.
- 먼저 [설정 위저드로 앱 준비하기](setup.md) 로 처음 설정을 끝낸다.

## 목차

1. [홈 화면 바꾸기](#홈-화면-바꾸기)
2. [내 기능 추가하기](#내-기능-추가하기)
3. [디자인 토큰 바꾸기](#디자인-토큰-바꾸기)
4. [한국어 문구 줄바꿈](#한국어-문구-줄바꿈)
5. [앱 아이콘 바꾸기](#앱-아이콘-바꾸기)
6. [스플래시 바꾸기](#스플래시-바꾸기)
7. [언어별 앱 이름 넣기 · 앱 언어 추가하기](#언어별-앱-이름-넣기--앱-언어-추가하기)
8. [인증 메일 발송 모드 켜고 끄기](#인증-메일-발송-모드-켜고-끄기)
9. [인증 결과 페이지 바꾸기](#인증-결과-페이지-바꾸기)
10. [Firebase 서비스 쓰기](#firebase-서비스-쓰기)
11. [빌드 · 출시](#빌드--출시)
12. [출시 전 점검](#출시-전-점검)
13. [앱 운영하기](#앱-운영하기)
14. [킷 업데이트 반영](#킷-업데이트-반영)
15. [정적 분석 — woody_lints · riverpod_lint](#정적-분석--woody_lints--riverpod_lint)
16. [Git Hooks 활성화 (선택)](#git-hooks-활성화-선택)
17. [Flutter SDK 상향 (FVM)](#flutter-sdk-상향-fvm)
18. [iOS 의존성 관리 (SPM)](#ios-의존성-관리-spm)
19. [테스트 돌리기](#테스트-돌리기)
20. [알아 둘 동작](#알아-둘-동작)

---

## 홈 화면 바꾸기

앱 홈을 내 화면으로 바꿀 때 보는 절이다. 킷의 홈(`/`)은 킷 사용자가 바꾸는
**본문**과 킷이 유지하는 **배선**으로 나뉘어 있다. 계정 정보 · 데모 · 404 화면은 홈
밖의 설정 · 계정 정보 화면 · 데모 화면에 있다(맨 아래 표).

| 파일 | 맡는 일 | 킷 사용자가 |
|------|---------|-------------|
| `lib/features/home/presentation/home_screen.dart` (`HomeScreen`) | AppBar(앱 제목 · 게스트 「로그인」 · 설정 아이콘) · 알림 탭 이동 리스너 · 운영 공지 배너 · 게스트 안내 바 · 본문 자리 | 그대로 둔다 |
| `lib/features/home/presentation/home_body.dart` (`HomeBody`) | 본문 | **바꾼다** |
| `lib/features/home/presentation/_widgets/announcement_bar.dart` · `guest_banner.dart` | 공지 배너 · 게스트 안내 바 위젯 | 모양 · 문구를 바꿀 때만 |

### ① 기본 방법 — `home_body.dart` 만 바꾼다

1. `HomeBody` 의 `build` 를 앱 홈 내용으로 바꾼다.
   - 클래스 이름과 `const HomeBody()` 로 부를 수 있는 생성자는 남긴다 — `home_screen.dart` 가 `const Expanded(child: HomeBody())` 로 부른다.
   - 개발자 안내 카드가 필요 없으면 `showsDeveloperGuide` 인자와 카드 코드를 지워도 된다(그때는 `test/features/home/home_body_test.dart` 도 함께 고친다).
2. `home_screen.dart` 는 손대지 않는다.
   - 알림 탭 이동 · 공지 · 게스트 안내 · 설정 진입은 이 파일이 맡으므로, 본문을 통째로 바꿔도 그 기능은 그대로 남는다.
3. 지금 본문 — **release 빌드는 빈 본문**(`SizedBox.shrink`)이다.
   - 그 밖 빌드(debug · profile)는 개발자 안내 카드 1장(「이 본문을 앱 홈으로 바꾸세요」 + 「데모 화면 열기」 버튼)이다.
   - 분기는 `showsDeveloperGuide` 기본값 const `!kReleaseMode` 하나다.
4. 본문은 `Expanded` 안에 들어가 높이가 정해져 있다.
   - 내용이 길면 스크롤 위젯으로 감싼다(280 dp 폭 · 가로 회전에서도 넘치지 않게).
5. **앱 이름** — 홈 AppBar 제목과 Android 최근 앱 화면 제목(`onGenerateTitle`)은 앱 언어의 ARB `appTitle` 이고, config `appName` 이 ` Dev` · ` Stg` 로 끝나면 같은 접미사를 붙인다.
   - 두 곳이 `resolveAppTitle`(`lib/core/l10n/app_title.dart`) 한 함수를 쓴다.
   - 홈 화면 이름도 같은 조건이다 — 표시 이름에서 접미사를 지우면 두 곳 모두 접미사가 없다.
   - 영어 `appTitle` 은 config `appName`(`config/{flavor}.json`)에서 접미사를 뗀 값과 같아야 한다 — 위저드 「앱 정체성」 이 함께 쓴다.
   - 언어별 이름은 [언어별 앱 이름 넣기 · 앱 언어 추가하기](#언어별-앱-이름-넣기--앱-언어-추가하기) 를 본다.
   - 게스트 홈은 AppBar 오른쪽에 「로그인」 · 설정 아이콘이 있어 280 dp 에서 긴 이름은 한 줄로 말줄임된다.
6. 본문을 바꾸면 홈을 그리는 시험 두 곳도 맞춘다.
   - 앱 기동 시험 `test/widget_test.dart` 는 홈에 개발자 안내 카드 제목이 보이는지 본다 — 카드를 지웠으면 그 단언을 새 본문 내용으로 바꾼다.
   - 홈 golden `home_171_guest_announcement_ko_280_{light,dark}.png` 는 본문까지 찍으므로 그 시험 파일 하나로 다시 만든다.
   ```bash
   fvm flutter test --update-goldens test/features/home/home_announcement_golden_test.dart
   ```

### ② 화면을 통째로 바꿀 때 — 옮길 배선 체크리스트

`home_screen.dart` 를 다른 화면으로 바꾸거나 `AppRoutes.home` 의 builder 가 다른
위젯을 띄우게 할 때는 아래 5가지를 새 화면에 옮기고, 6번째(홈 GoRoute 의
`routes:`)는 라우터에 그대로 둔다 — 빠뜨리면 생기는 일은 표에 있다.

| 배선 | 지금 위치 | 빠뜨리면 생기는 일 |
|------|-----------|--------------------|
| 알림 탭 이동 리스너 `PendingNotificationRouteListener` | `lib/features/notifications/presentation/pending_notification_route_listener.dart` · `home_screen.dart` 본문 맨 위 | 알림을 탭해도 대상 화면으로 가지 않는다 — **오류 · 로그 없이 끊긴다.** 저장된 이동 요청을 꺼내 쓰는 곳이 이 위젯 하나다 |
| 운영 공지 배너 `AnnouncementBar` | `_widgets/announcement_bar.dart` · AppBar 바로 아래(게스트 · 정식 모두) | Remote Config 공지([Firebase 서비스 쓰기](#firebase-서비스-쓰기) 의 Remote Config)가 어디에도 보이지 않는다 |
| 게스트 안내 바 `GuestBanner` | `_widgets/guest_banner.dart` · 공지 배너 아래(게스트일 때만) | 게스트에게 가입 안내가 사라진다 |
| 게스트 「로그인」 버튼 | `home_screen.dart` AppBar `actions`(게스트일 때 `context.push(AppRoutes.login)`) | 게스트가 로그인 화면으로 가는 길이 설정의 「로그인 · 가입」 행 하나만 남는다 |
| 설정 아이콘 | `home_screen.dart` AppBar `actions`(`context.push(AppRoutes.settings)` · 게스트 포함) | 설정 · 계정 정보 · 알림 받기 · 데모 화면으로 가는 길이 사라진다 |
| 홈 GoRoute 의 하위 route `routes:`(설정 · 계정 · 탈퇴 · 데모 · 약관 2) | `lib/core/router/app_router.dart` 의 `AppRoutes.home` GoRoute | 알림으로 연 설정 · 계정 · 약관 화면이 스택 1장(「뒤로」 없음)이 되고 홈 리스너가 트리에서 빠진다 — `test/core/router/app_router_nesting_test.dart` 의 구조 시험이 실패한다. builder 만 바꾸고 `routes:` 는 그대로 둔다 |

- **리스너는 위젯 트리에 1개만, 홈 화면에만 둔다.**
  - 종료 상태에서 알림을 탭하면 스플래시 → 홈 → 대상 순서로 가는데, 이 순서는 홈이 그려진 뒤 홈의 리스너가 요청을 꺼내 쓰기 때문에 성립한다.
  - 다른 화면에 두면 그 화면이 먼저 요청을 꺼내 쓸 수 있어 이 순서가 보장되지 않는다.
- **테스트가 실수를 잡는다** — `test/features/home/home_listener_source_guard_test.dart`.
  - 이 파일의 한 시험은 `lib` 에서 리스너를 만드는 파일이 홈 배선 파일 하나인지 본다 (빠뜨리거나 다른 파일에 하나 더 두면 실패).
  - **홈 파일 이름을 바꾸면 이 테스트의 `_homeScreenPath` 도 바꾼다.**
  - 같은 파일의 다른 시험은 세션 종료 관리자 (`sessionEndingProvider.notifier`)를 쓰는 파일 집합과 `signOutAndResetOnboarding()` 을 직접 부르는 파일(관리자 1개)을 고정한다 — 로그아웃 버튼을 다른 화면에 더하면 그 화면에서 `SessionEnding.signOut()` 을 부르고 그 파일을 기대 집합에 더한다.
  - 홈 화면 테스트(`test/features/home/home_screen_test.dart`)와 홈 golden `home_171_guest_announcement_ko_280_{light,dark}.png` (`home_announcement_golden_test.dart`)도 새 화면 기준으로 다시 만든다.
  - 새 화면이 본문으로 `HomeBody` 를 쓰지 않으면 홈 본문을 보는 시험 두 곳도 새 화면 기준으로 고친다 — 앱 기동 시험 `test/widget_test.dart` 의 안내 카드 제목 단언과 `test/features/home/announcement_bar_test.dart` 가로 모드 시험의 본문(`HomeBody`) 높이 단언이다.
  - 홈 파일 · 클래스 이름을 바꾸면(예: `my_home_screen.dart` · `MyHomeScreen`) lib · test 에서 옛 이름을 쓰는 곳을 모두 새 이름으로 바꾼다 — `grep -rlw HomeScreen lib test` · `grep -rlwF home_screen.dart lib test` 로 찾는다(import · `find.byType` · doc 참조 · source guard `_homeScreenPath`).
  - 두 명령은 단어 단위로 찾으므로 옛 이름을 품은 새 이름(`MyHomeScreen` · `my_home_screen.dart`)은 잡지 않는다 — 다 바꾸면 아래 계약 시험 파일 하나만 남는다.
  - 이 절의 문구를 지키는 `test/features/home/manual_home_replacement_contract_test.dart` 의 토큰 목록은 이 절을 함께 고칠 때만 바꾼다.

### ③ 데모 화면 — 위치 · 노출 조건 · 지우는 법

- **위치:** `lib/features/demo/presentation/demo_screen.dart`(`DemoScreen` 한 파일) · 경로 `/settings/developer`(`AppRoutes.developerDemo`) — 설정 GoRoute 의 하위 route(`AppRoutes.developerDemoSegment`)다.
  - 개발 · 데모 기능이 여기 있다 — 환경 정보 카드 · 날짜 · 숫자 · 복수형 쇼케이스 · 색 · 글꼴 · 간격 쇼케이스 · 보호된 기능 예시 · **계정 디버그 정보**(UID 탭 복사 · 가입 수단 · 연결된 계정 · 프로필 사진 URL 썸네일) · Dev Tools.
- **노출 조건:**
  - **release 빌드에는 없다.**
    - 데모 GoRoute 를 `if (!kReleaseMode)` 로만 등록하므로 (`lib/core/router/app_router.dart`) release 에서는 그 경로가 404(`NotFoundScreen`) 이고, 진입점 2곳도 같은 조건으로 사라진다.
    - 스토어 배포본은 release 로 만든다.
  - **profile 빌드에서는 열린다.**
    - 실기기에서 계정 디버그 정보를 확인 화면으로 쓸 때를 위한 것이다.
    - profile 빌드를 배포하면 UID · 환경 정보가 보이므로 배포에 쓰지 않는다.
  - **Dev Tools 는 debug 빌드만**(`kDebugMode`) — 온보딩 초기화 · 테스트 오류 · 테스트 Analytics · 테스트 알림 · 강제 로그아웃.
    - ID 토큰 복사도 debug 빌드만이다.
    - profile 데모에서는 보이지 않는다.
- **진입 2곳:** 설정 맨 아래 「개발자」 묶음의 첫 행 「개발자 · 데모 화면」(게스트 포함 · `SettingsScreen.showsDemoRow` 기본값 `!kReleaseMode`)과 홈 개발자 안내 카드의 「데모 화면 열기」 버튼.
  - 둘 다 데모 위젯을 import 하지 않고 경로 문자열 (`context.push(AppRoutes.developerDemo)`)만 쓴다 — release 바이너리에 데모 코드가 남지 않게 하려는 것이다.
  - `home_body.dart` 를 바꿔 카드가 사라져도 설정 행은 남는다.
  - 「개발자」 묶음에는 내 개발용 행도 데모 행 뒤에 둘 수 있다 — [바꿀 수 있는 지점](#바꿀-수-있는-지점) 의 「설정 「개발자」 묶음에 개발용 행 더하기」 다.
- **데모에 production 배선을 넣지 않는다.**
  - 데모 화면이 알림 리스너 · 공지 배너 · 라우트 상수 · 테마 provider 를 import 하면 `test/features/home/home_listener_source_guard_test.dart` 의 시험이 실패한다.
  - 테마 · 언어 바꾸기는 설정 한 곳이다.
- **게스트 로그아웃은 없다.**
  - 개발 중 처음 상태로 돌리려면 데모 Dev Tools 의 강제 로그아웃(debug)을 쓴다.
  - profile · release 빌드의 게스트는 앱 데이터 삭제로만 처음 상태가 된다.
- **지우는 법(데모를 앱에서 빼기):**
  1. `app_router.dart` 설정 GoRoute 의 `routes` 안에 있는 `if (!kReleaseMode)` 데모 GoRoute(`path: AppRoutes.developerDemoSegment`) 1개와 `demo_screen.dart` import 를 지운다.
     - `AppRoutes` 의 데모 상수 3개(`developerDemo` · `developerDemoName` · `developerDemoSegment`)는 남겨도 테스트가 그대로 통과한다.
     - 상수까지 지우면 쓰는 곳도 함께 고친다 — `test/core/router/app_routes_test.dart` T-172-ROUTES-01~03 의 데모 항목 1줄씩(`hasLength` 14 → 13 · 14 → 13 · 6 → 5, 테스트 이름 · reason 의 개수도), `test/core/router/auth_guard_test.dart` T-171-ROUTER-06 삭제, `settings_screen_test.dart` · `home_body_test.dart` 하네스의 데모 stub GoRoute(`path: AppRoutes.developerDemo`) 삭제, `home_body.dart` doc 의 `[AppRoutes.developerDemo]` 참조 삭제.
     - 상수를 지우면 그 상수를 쓰는 2단계의 진입점 2곳(`settings_screen.dart` · `home_body.dart`)과 4단계에서 정리할 테스트(`app_router_observers_test.dart` · `test/features/demo/`)가 그 단계를 마칠 때까지 컴파일되지 않는다 — 4단계까지 이어서 하고, 확인(analyze · `grep`)은 4단계 끝에서 한 번에 한다.
  2. 진입점 2곳 — `settings_screen.dart` 「개발자」 묶음의 `const _DemoRow(),` 한 줄과 `_DemoRow` 클래스, `home_body.dart` 카드의 버튼 — 을 지운다.
     - 「개발자」 묶음 자체(`showsDemoRow` 조건과 heading)는 지우지 않는다 — `developer_rows.dart` 에 내 개발용 행이 있으면 묶음이 그 행들로 남고, 없으면 묶음째 화면에서 빠진다.
  3. `lib/features/demo/` 폴더를 지운다.
  4. 테스트를 정리한다 — 아래 항목을 위에서부터 차례로 따라 한다.
     - `test/features/demo/` — 폴더째(3파일) 지운다.
     - `test/core/router/app_router_observers_test.dart` — T-171-ROUTER-02 · 03 이 든 group 을 통째로 지우고, Test 2 · 3 의 재귀 개수 `14`(비 release)를 `13` 으로 고친다(최상위 `8` 은 그대로 · Test 2 이름의 「14개」 · `developerDemo` 도).
       - `test/helpers/route_tree.dart` 는 남기되(다른 테스트 여러 파일이 import 한다) `buildRoutesWithoutNamed` 만 지운다 — T-171-ROUTER-03 전용이라 그 group 과 함께 호출자가 사라진다.
     - `test/features/home/home_listener_source_guard_test.dart` — T-171-HOME-15
       를 지우고, T-171-HOME-16 기대 집합에서 `demo_screen.dart`(상수
       `_demoScreenPath`)를 뺀다.
     - `test/features/settings/presentation/settings_screen_test.dart` — T-171-SETTINGS-07 은 지운다.
       - 데모 행을 보는 01 · 11 · 13 · 15 는 지우지 말고, 데모 행 기대를 빼거나 기준을 새 마지막 행(정식은 알림 스위치 · 게스트는 언어 행 — 13 · 15 는 둘 다, 01 은 게스트로 본다)으로 바꾼다.
       - 「개발자」 heading 을 보는 01 · 11 의 기대는 `findsNothing` 으로 바꾸고, T-17-NOTIF-12 는 알림 섹션까지 스크롤하게 바꾼 뒤 「개발자」 위치 비교를 빼고, 17 ④ 는 묶음 제목 목록에서 「개발자」 를 뺀다 — 시험 하네스는 개발용 행을 넘기지 않아(`developerRows` 에 빈 목록) 데모 행이 빠지면 묶음째 숨는다.
       - 18 ① 은 데모 행 기대와 데모 행 위치 비교만 뺀다 — 넘긴 개발용 행이 「개발자」 heading 아래 마지막 행으로 뜨는지는 그대로 본다.
       - 06 · 17 ② · 18 ② · 19 는 그대로 둔다 — 17 ② 는 데모 행이 아니라 목록의 마지막 행을 찾고, 19 는 개발용 행을 넘겨 「개발자」 heading 이 남는다.
       - 17 ③ 은 (c) 데모 경로 탭 단언을 지우고, `screenHeight` 640 을 목록이 넘치는 값(예: 400)으로 줄인다 — 목록이 짧아져 스크롤이 생기지 않으므로 전제 단언(`maxScrollExtent > 0`)이 실패한다.
       - 전제 단언은 지우지 않는다(지우면 (b) geometry 단언이 스크롤 없이 통과해 회귀 가드가 빈다).
       - 같은 테스트의 `safeBottom` 옆 주석 `// 592.0` 은 새 값(400 이면 `352.0`)으로 고친다.
     - `test/features/settings/presentation/notifications_section_test.dart` —
       T-17-NOTIF-05 위치 테스트(「… 개발자 위에 있다」)는 지우지 말고 「개발자」
       기준 단언만 뺀다.
     - `test/features/home/home_body_test.dart` — T-171-HOME-11 에서 버튼 · 데모
       경로 이동 단언을 지운다.
     - 가이드 계약 테스트 2파일 — 이 ③ 절을 가이드에서 함께 지울 때만 고친다(③ 을 남기면 그대로 둔다).
       - `test/features/home/manual_nested_routes_contract_test.dart` 는 T-172-DOCS-07(바로 위 주석 1줄 포함)과 그 테스트용 선언(상수 `_demoHeading` · `_demoSegmentParts`, `main` 의 `demoSection`)을 지우고, ③ 을 가리키는 주석도 지운다 — 파일 머리말의 `T-172-DOCS-07` 줄과 안전 규칙 끝의 ③ 항목 2개(「③ 데모 상수 이름은」 · 「예외:」).
       - `test/features/home/manual_home_replacement_contract_test.dart` 는 T-171-DOCS-02 필수 토큰 목록에서 `lib/features/demo/presentation/demo_screen.dart` 1줄을 뺀다(그 경로는 ③ 에만 있다).
     - `test/features/settings/presentation/settings_screen_golden_test.dart` ·
       `test/features/home/home_announcement_golden_test.dart` — 데모 행 · 카드가
       찍힌 golden(설정 8장 · 홈 2장)을 이 두 파일만 다시 만든다. 두 경로를 인자로
       준 아래 명령을 그대로 쓴다 — 인자 없이 돌리면 모든 golden 이 다시 찍힌다:
       ```bash
       fvm flutter test --no-pub --update-goldens \
         test/features/settings/presentation/settings_screen_golden_test.dart \
         test/features/home/home_announcement_golden_test.dart
       git status --short -- '*.png'
       ```
       마지막 줄(`git status`)의 출력이 정확히 10장(설정 `settings_171_*` 8 · 홈
       `home_171_*` 2 · 모두 `M`)인지 확인한다.
     - `test/core/theme/design_literal_scan_test.dart` — `_designLiteralMarkerCount` 에서 3 을 뺀다(데모 화면의 표시 주석 3개가 빠진다).
     - 끝으로 `fvm dart analyze` 가 0 건이 될 때까지, 지운 파일을 가리키거나 쓰는 곳이 없어진 import · 선언 · 지역 변수를 lib · test 모두에서 지운다(라우터 테스트의 `demo_screen.dart` · 테스트 전용 import · mock 클래스와 그 뒤 2차로 드러나는 `auth_repository.dart` import, source guard 의 `_demoScreenPath`, 알림 섹션 테스트의 `sectionBottom`, 2단계 뒤 `home_body.dart` 의 `go_router` 등).
       - 하나를 지우면 다른 것이 새로 드러날 수 있으므로 analyze 는 0 건이 될 때까지 되풀이한다.
       - analyze 가 0 건이면 `grep -rn developerDemo lib test` 도 본다 — 1단계에서 상수까지 지웠다면 0 건이어야 한다.
       - 상수를 남겼다면 `lib/core/router/app_routes.dart` 의 상수 3개와 1단계에 적은 상수 참조처(`app_routes_test.dart` · `auth_guard_test.dart` T-171-ROUTER-06 · 두 하네스의 데모 stub GoRoute · `home_body.dart` doc)만 남는다.
  5. Dev Tools 의 테스트 알림 버튼이 같이 사라진다.
     - 서버 함수 `sendTestPush` 까지 빼려면 `functions/src/index.ts` 의 `export {sendTestPush} …` 줄과 `functions/src/messaging/` · 그 시험 `functions/test/messaging/` 를 지우고, 배포 목록 `scripts/functions_manifest.json` 의 `common` 에서 `"sendTestPush"` 항목을 뺀다 — 배포 목록과 export 가 다르면 `cd functions && pnpm test` 의 배포 목록 시험이 실패한다.
     - 클라이언트 `lib/features/notifications/data/test_push_client.dart` 와 그 시험도 함께 지운 뒤 배포된 함수를 `firebase functions:delete sendTestPush --region <functionsRegion> --project <your-project-id>` 로 지운다(`--region` 은 `config/dev.json` 의 `functionsRegion` 값).
     - export 만 남기면 다음 배포가 함수를 다시 만든다.

### ④ 알림 탭으로 열 화면 — 허용 목록

- 알림 payload `data.route` 로 열 수 있는 화면은 `kNotificationRoutableRoutes` (`lib/features/notifications/application/notification_route.dart`)이고, 이 목록은 킷 기본 **5개**와 앱이 더한 경로를 합친 것이다.
  - 킷 기본 5개는 `/`(홈) · `/settings`(설정) · `/settings/account`(계정 정보) · `/terms/service` · `/terms/privacy` 이고, 앱이 뺄 수 없다.
  - 앱이 더하는 경로는 내 파일 `lib/features/notifications/application/app_notification_routes.dart` 의 `appNotificationRoutes` 에 적는다(킷 판은 빈 목록 · 더하는 법은 아래 3단계).
  - 문자열이 정확히 같을 때만 그 화면으로 가고, 목록 밖 · 없음 · 외부 URL 은 홈이다([FCM 알림](#fcm-알림) 의 「탭 이동」).
  - `/terms/service` · `/terms/privacy` 는 그 약관에 웹 문서 주소를 정했으면 홈으로 간 뒤 인앱 브라우저로 연다 — [약관 문서를 웹 주소로 열기](#약관-문서를-웹-주소로-열기).
- **새 화면을 더하는 법:** 아래 5단계를 차례로 따른다(예시 이름 = 공지 화면 `notices`).
  - 알림으로 연 화면에 「뒤로」 가 있고 홈 리스너가 트리에 남으려면 새 화면이 홈 하위 route 여야 한다([FCM 알림](#fcm-알림) 의 「결과 스택」).
  1. `AppRoutes`(`lib/core/router/app_routes.dart`)에 조각 · 전체 경로 · name 상수
     3개를 더한다 — 예: `noticesSegment = 'notices'` · `notices = '/$noticesSegment'`
     · `noticesName = 'notices'`.
     ```dart
     static const String noticesSegment = 'notices';
     static const String notices = '/$noticesSegment';
     static const String noticesName = 'notices';
     ```
  2. 새 화면(예: `lib/features/notices/presentation/notices_screen.dart` 의 `NoticesScreen`)을 만들고, `lib/core/router/app_router.dart` 에서 그 파일을 import 한 뒤 **홈 GoRoute(`AppRoutes.home`)의 `routes:` 안에**(앱 안 부모 화면이 있으면 그 GoRoute 의 `routes:` 안에) 등록한다.
     - 하위 route 의 `path` 는 `/` 없는 조각 상수다.
     - `name` 은 필수다 — Analytics 의 화면 이름(GA4 screen name)으로 쓰이고, 4단계의 `test/core/router/app_router_observers_test.dart` Test 3 이 모든 route 에 `name` 이 있는지와 그 개수를 본다.
     ```dart
     GoRoute(
       path: AppRoutes.noticesSegment,
       name: AppRoutes.noticesName,
       builder: (context, state) => const NoticesScreen(),
     ),
     ```
  3. `lib/features/notifications/application/app_notification_routes.dart` 의 `appNotificationRoutes` 에 `AppRoutes.notices` 를 더하고, 파일 머리 주석 줄 아래에 `AppRoutes` 를 import 한다.
     - 이 파일은 내 파일이라 킷이 고치지 않는다 — 킷 기본 5개는 이 목록에 적지 않아도 열린다.
     - 경로 상수를 다른 파일에 두었으면 그 파일을 import 하고, 경로가 여럿이면 쉼표로 잇는다.
     ```dart
     import '../../../core/router/app_routes.dart';

     const Set<String> appNotificationRoutes = <String>{AppRoutes.notices};
     ```
  4. `test/core/router/app_router_observers_test.dart` Test 2 · 3 의 재귀 개수 (Test 2 의 `collectGoRoutes(…).length` · Test 3 의 `names.length` 기대값) `14` 를 `15` 로 고친다.
     - Test 2 이름의 「14개」 도 「15개」 로 고친다.
     - 최상위 `8` 은 그대로다(데모를 지웠다면 `13` → `14` — 지금 값에 1 을 더한다).
  5. `fvm dart analyze` 가 0 건인지, 전체 `fvm flutter test` 가 통과하는지 본다.

  **최상위에 두면 실패한다.** 알림으로 열었을 때 「뒤로」 가 없고 홈 리스너가
  트리에서 빠지므로 `test/core/router/app_router_nesting_test.dart` 의 구조 시험이
  아래 메시지로 실패한다(예시 `/notices`):
  ```text
  알림 허용 목록 경로 /notices 가 홈 하위 route 가 아니다 (첫 match = /notices). lib/core/router/app_router.dart 의 홈 GoRoute routes 안으로 옮긴다 — docs/guide.md 「홈 화면 바꾸기」 ④
  ```
  query · 경로 변수는 쓸 수 없다.
- **넣지 않는 화면:** `appNotificationRoutes` 에는 앞 단계 상태 없이 열리면 안 되는 흐름 화면(스플래시 · 온보딩 · 로그인 · 가입 · 이메일 로그인 · 비밀번호 찾기 · 이메일 인증 · 탈퇴 진행)과 release 에 없는 데모 경로 `/settings/developer` 를 넣지 않는다.
- **정식 사용자 전용 화면은 guard 로 막는다.**
  - 계정 정보 화면이 선례다 — 게스트가 알림 탭 · 딥링크 · 앱 안 이동으로 `/settings/account` 에 오면 `lib/core/router/auth_guard.dart` 분기 (3) 이 `/settings` 로 돌린다.
  - 새 정식 전용 화면도 같은 분기에 조건 1개를 더한다.

### 계정 정보 · 데모 · 404 화면 위치

| 항목 | 위치 |
|------------|-----------|
| 테마 · 언어 바꾸기 | 설정 「일반」 묶음의 테마 · 언어 행(누르면 아래 시트) |
| 계정 정보(프로필 사진 · 이름 · 이메일 · 가입일 · 가입 수단 · 연결된 계정) · 연결 해제 · 계정 연결 · 로그아웃 · 회원탈퇴 | 설정 → 내 계정(계정 정보 화면 · `lib/features/settings/presentation/account_screen.dart` · `/settings/account`) — 정식 사용자만. 설정 맨 위 계정 행이 유일한 진입점이다 |
| UID 복사 · 프로필 사진 URL · ID 토큰 복사 · 환경 정보 · 디자인 쇼케이스 · Dev Tools | 데모 화면(위 ③) |
| 404 화면 | `NotFoundScreen`(`lib/features/not_found/presentation/not_found_screen.dart`) — 요청 경로 · 쿼리는 개인 정보가 섞일 수 있어 그리지 않는다. 404 화면을 바꾸려면 이 파일 하나만 고친다 |

## 내 기능 추가하기

킷 위에 첫 기능을 만드는 길을 한 예로 따라간다.
- 예는 사용자별 메모 목록이다 — 로그인한 사용자마다 Firestore `users/{uid}/memos` 에 자기 메모를 두고, 홈에서 들어가는 목록 화면 하나에서 메모를 추가(입력 시트)하고 지운다.
- 메모는 정식 사용자만 쓴다.
- 게스트가 「메모 추가」 를 누르면 킷의 로그인 권유 시트(`LoginPromptSheet`)가 뜬다.

**전제:**

- 위저드로 dev 설정을 끝내 앱이 실행된다([설정 위저드로 앱 준비하기](setup.md)).
- rules 시험을 돌리려면 `functions/` 에서 `pnpm install` 을 한 번 해 두고 JDK(Java 11
  이상)가 있어야 한다.

폴더 구조 · Freezed · Riverpod generator · import 순서 · 문서 주석 같은 코딩 규칙의 원문은
[코딩 규칙](../.claude/rules/flutter.md) 에 있다. 이 절의 코드는 그 규칙을 따르고, 킷의
알림 토큰 저장소(`lib/features/notifications/`)와 같은 꼴로 쓴다.

### ① 기능 폴더 만들기

기능 하나는 `lib/features/<기능>/` 아래에 층별 폴더로 둔다.
- 메모 기능이 만드는 파일은 아래와 같다.
- 시험은 `test/` 아래 같은 경로에, rules 시험은 `functions/test/rules/` 에 둔다.

```text
lib/features/memos/
├── domain/memo.dart                   # Freezed 모델
├── data/memo_repository.dart          # withConverter 저장소
├── application/memo_providers.dart    # 목록 · 추가 · 삭제 provider
└── presentation/
    ├── memo_list_screen.dart          # 목록 화면
    └── _widgets/memo_add_sheet.dart   # 입력 시트
test/features/memos/
├── data/memo_repository_test.dart
└── presentation/memo_list_screen_test.dart
functions/test/rules/memos.rules.test.ts
```

같은 기능 안의 파일끼리는 상대 경로로 import 한다.
- `_widgets/` 는 그 화면에서만 쓰는 위젯을 둔다.

### ② Freezed 모델

`lib/features/memos/domain/memo.dart` 를 만든다.
- 시각 필드는 킷의 `TimestampConverter` 로 Firestore Timestamp 와 `DateTime` 을 바꾼다.
- 문서 id 는 저장하지 않고 읽을 때만 채운다.

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/firestore/timestamp_converter.dart';

part 'memo.freezed.dart';
part 'memo.g.dart';

/// 메모 본문의 최대 글자 수 — `firestore.rules` 의 memos 규칙과 같다.
const int kMemoMaxLength = 500;

/// `users/{uid}/memos/{memoId}` 문서 모델.
///
/// 저장하는 키는 [text] · [createdAt] 둘이고 `firestore.rules` 의 memos
/// `hasOnly` 목록과 같아야 한다 — 필드를 더하면 rules 도 함께 고친다.
/// [id] 는 문서 id 를 담는 자리라 저장하지 않는다.
@freezed
abstract class Memo with _$Memo {
  /// [Memo] 를 생성한다.
  const factory Memo({
    /// 메모 본문.
    required String text,

    /// 만든 시각 (Firestore Timestamp).
    @TimestampConverter() required DateTime createdAt,

    /// 문서 id — 읽을 때 저장소가 채운다.
    @Default('')
    @JsonKey(includeFromJson: false, includeToJson: false)
    String id,
  }) = _Memo;

  /// JSON(Firestore 문서 데이터)에서 [Memo] 를 만든다.
  factory Memo.fromJson(Map<String, dynamic> json) => _$MemoFromJson(json);
}
```

`kMemoMaxLength` 는 ⑧ 의 rules 와 같은 값이다 — 한쪽을 바꾸면 다른 쪽도 바꾼다.

### ③ withConverter 저장소

`lib/features/memos/data/memo_repository.dart` 를 만든다.
- 컬렉션 참조를 `withConverter<Memo>` 로 고정하고, 쓰기는 킷의 `guardResult` 로 감싸 `Result<void>` 를 돌려준다.
- `guardResult` 의 첫 인자는 `'<저장소>_<메서드>'` 꼴의 코드 경로 이름이다 — 사용자 값 · 메모 본문은 넣지 않는다.

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/crashlytics/crashlytics_service.dart';
import '../../../core/error/guard_result.dart';
import '../../../core/error/result.dart';
import '../../../core/providers/firebase_providers.dart';
import '../domain/memo.dart';

part 'memo_repository.g.dart';

/// `users/{uid}/memos` 타입 안전 저장소.
///
/// 컬렉션 참조를 `withConverter` 로 [Memo] 에 고정해 raw map 을 다루지 않는다.
/// 쓰기는 [guardResult] 를 거쳐 [Result] 를 돌려준다 — 예상치 못한 오류는
/// Crashlytics 에 1회 기록하고 실패로 바꾼다.
class MemoRepository {
  /// [MemoRepository] 를 생성한다.
  MemoRepository({
    required FirebaseFirestore firestore,
    required CrashlyticsService crashlytics,
  }) : _firestore = firestore,
       _crashlytics = crashlytics;

  final FirebaseFirestore _firestore;
  final CrashlyticsService _crashlytics;

  /// [uid] 의 memos 서브컬렉션을 [Memo] typed 참조로 돌려준다.
  CollectionReference<Memo> _memos(String uid) => _firestore
      .collection('users')
      .doc(uid)
      .collection('memos')
      .withConverter<Memo>(
        fromFirestore: (snapshot, _) {
          final data = snapshot.data();
          if (data == null) {
            throw StateError('memos 문서 데이터가 없다');
          }
          return Memo.fromJson(data).copyWith(id: snapshot.id);
        },
        toFirestore: (memo, _) => memo.toJson(),
      );

  /// [uid] 의 메모를 만든 시각 내림차순으로 지켜본다.
  Stream<List<Memo>> watchAll(String uid) => _memos(uid)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((snapshot) => [for (final doc in snapshot.docs) doc.data()]);

  /// [text] 로 [uid] 의 새 메모를 만든다.
  Future<Result<void>> add({required String uid, required String text}) =>
      guardResult('memo_repository_add', () async {
        await _memos(uid).add(Memo(text: text, createdAt: DateTime.now()));
      }, crashlytics: _crashlytics);

  /// [uid] 의 [memoId] 메모를 지운다.
  Future<Result<void>> delete({required String uid, required String memoId}) =>
      guardResult(
        'memo_repository_delete',
        () => _memos(uid).doc(memoId).delete(),
        crashlytics: _crashlytics,
      );
}

/// [MemoRepository] Provider.
@Riverpod(keepAlive: true)
MemoRepository memoRepository(Ref ref) {
  return MemoRepository(
    firestore: ref.watch(firebaseFirestoreProvider),
    crashlytics: ref.watch(crashlyticsServiceProvider),
  );
}
```

### ④ Riverpod provider

`lib/features/memos/application/memo_providers.dart` 를 만든다.
- 목록은 킷의 `authStateProvider` 로 지금 사용자를 보고, 게스트(익명) · 로그아웃이면 빈 목록이다.
- 추가 · 삭제는 정식 사용자가 아니면 저장소를 부르지 않는다.

```dart
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/error/result.dart';
import '../../../core/providers/firebase_providers.dart';
import '../data/memo_repository.dart';
import '../domain/memo.dart';

part 'memo_providers.g.dart';

/// 로그인한 정식 사용자의 메모 목록 (만든 시각 내림차순).
///
/// 게스트(익명) · 로그아웃 상태는 빈 목록이다 — 메모는 정식 사용자만 쓴다.
@riverpod
Stream<List<Memo>> memoList(Ref ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null || user.isAnonymous) {
    return Stream.value(const <Memo>[]);
  }
  return ref.watch(memoRepositoryProvider).watchAll(user.uid);
}

/// 메모 추가 · 삭제를 맡는다.
///
/// 정식 사용자가 아니면 저장소를 부르지 않고 [UnauthenticatedException] 실패를
/// 돌려준다 — 화면의 `AuthRequired` 와 `firestore.rules` 도 같은 조건으로 막는다.
@riverpod
class MemoEditor extends _$MemoEditor {
  @override
  void build() {}

  /// [text] 로 새 메모를 만든다.
  Future<Result<void>> add(String text) {
    final uid = _regularUid();
    if (uid == null) {
      return Future.value(const Result.failure(UnauthenticatedException()));
    }
    return ref.read(memoRepositoryProvider).add(uid: uid, text: text);
  }

  /// [memoId] 메모를 지운다.
  Future<Result<void>> delete(String memoId) {
    final uid = _regularUid();
    if (uid == null) {
      return Future.value(const Result.failure(UnauthenticatedException()));
    }
    return ref.read(memoRepositoryProvider).delete(uid: uid, memoId: memoId);
  }

  /// 정식 사용자의 uid 를 돌려준다 — 게스트 · 로그아웃이면 null 이다.
  String? _regularUid() {
    final user = ref.read(authStateProvider).value;
    return user == null || user.isAnonymous ? null : user.uid;
  }
}
```

### ⑤ 목록 화면 · 추가 시트

목록 화면 `lib/features/memos/presentation/memo_list_screen.dart` 를 만든다.
- 「메모 추가」 버튼은 킷의 `AuthRequired` 로 감싼다 — 정식 사용자면 `onAuthenticated` 가 입력 시트를 띄우고, 게스트 · 로그아웃이면 `showLoginPromptSheet` 가 로그인 권유 시트를 띄운다.
- 목록 · 불러오기 실패(「다시 시도」 버튼)는 킷의 `AsyncValueView` 가, 삭제 실패는 `showErrorSnackBar` 가 그린다.
- 여러 줄이 될 수 있는 한국어 문구는 `Text` 대신 `KeepHangulWordsText` 로 그린다 — [한국어 문구 줄바꿈](#한국어-문구-줄바꿈).
- 화면 · 위젯 · 테마 파일은 `package:material_ui/material_ui.dart` 를 import 한다 — `package:flutter/material.dart` 는 사용 중단이라 `fvm flutter analyze` 가 실패한다.
  - 아직 그것을 쓰는 외부 패키지를 더했으면 [호환 장치](#8-호환-장치--fluttermaterialdart-를-쓰는-외부-패키지) 를 본다.

```dart
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/error/result.dart';
import '../../../core/l10n/l10n_extensions.dart';
import '../../../shared/widgets/async_value_view.dart';
import '../../../shared/widgets/error_snack_bar.dart';
import '../../../shared/widgets/keep_hangul_words_text.dart';
import '../../auth/presentation/_widgets/auth_required.dart';
import '../application/memo_providers.dart';
import '../domain/memo.dart';
import '_widgets/memo_add_sheet.dart';

/// 메모 목록 화면 — 메모를 추가(입력 시트)하고 지운다.
///
/// 「메모 추가」 는 [AuthRequired] 로 감싸 게스트가 누르면 로그인 권유 시트를
/// 띄운다.
class MemoListScreen extends ConsumerWidget {
  /// [MemoListScreen] 을 생성한다.
  const MemoListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.memoListTitle)),
      floatingActionButton: AuthRequired(
        onAuthenticated: () => unawaited(showMemoAddSheet(context)),
        child: FloatingActionButton.extended(
          onPressed: null,
          icon: const Icon(Icons.add),
          label: Text(l10n.memoAddAction),
        ),
      ),
      body: AsyncValueView<List<Memo>>(
        value: ref.watch(memoListProvider),
        onRetry: () => ref.invalidate(memoListProvider),
        data: (memos) => memos.isEmpty
            ? Center(child: KeepHangulWordsText(l10n.memoEmpty))
            : ListView.builder(
                itemCount: memos.length,
                itemBuilder: (context, index) => _MemoTile(
                  key: ValueKey(memos[index].id),
                  memo: memos[index],
                ),
              ),
      ),
    );
  }
}

/// 메모 한 줄 — 본문과 삭제 버튼.
class _MemoTile extends ConsumerWidget {
  const _MemoTile({required this.memo, super.key});

  final Memo memo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListTile(
      title: KeepHangulWordsText(memo.text),
      trailing: IconButton(
        tooltip: context.l10n.memoDeleteAction,
        icon: const Icon(Icons.delete_outline),
        onPressed: () => unawaited(_delete(context, ref)),
      ),
    );
  }

  /// 메모를 지우고, 실패하면 SnackBar 로 알린다.
  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final result = await ref.read(memoEditorProvider.notifier).delete(memo.id);
    if (!context.mounted) {
      return;
    }
    if (result case Failure(:final exception)) {
      showErrorSnackBar(context, exception);
    }
  }
}
```

입력 시트 `lib/features/memos/presentation/_widgets/memo_add_sheet.dart` 를 만든다.
- 저장에 실패하면 시트를 닫지 않고 입력란 아래에 킷의 오류 문구를 보인다.

```dart
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/error/result.dart';
import '../../../../core/l10n/exception_l10n.dart';
import '../../../../core/l10n/l10n_extensions.dart';
import '../../../../core/theme/theme_extensions.dart';
import '../../../../shared/widgets/keep_hangul_words_text.dart';
import '../../application/memo_providers.dart';
import '../../domain/memo.dart';

/// 메모 입력 시트를 띄운다.
Future<void> showMemoAddSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const MemoAddSheet(),
  );
}

/// 메모 한 줄을 입력해 저장하는 시트.
class MemoAddSheet extends ConsumerStatefulWidget {
  /// [MemoAddSheet] 를 생성한다.
  const MemoAddSheet({super.key});

  @override
  ConsumerState<MemoAddSheet> createState() => _MemoAddSheetState();
}

class _MemoAddSheetState extends ConsumerState<MemoAddSheet> {
  final _controller = TextEditingController();
  bool _isSaving = false;
  String? _errorText;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// 입력을 저장한다 — 성공하면 시트를 닫고, 실패하면 입력란 아래에 알린다.
  Future<void> _save() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isSaving) {
      return;
    }
    setState(() => _isSaving = true);
    final result = await ref.read(memoEditorProvider.notifier).add(text);
    if (!mounted) {
      return;
    }
    switch (result) {
      case Success():
        Navigator.of(context).pop();
      case Failure(:final exception):
        setState(() {
          _isSaving = false;
          _errorText = resolveExceptionMessage(context, exception);
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final spacing = context.appSpacing;
    return Padding(
      padding: EdgeInsets.only(
        left: spacing.lg,
        right: spacing.lg,
        bottom: spacing.lg + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _controller,
            autofocus: true,
            maxLength: kMemoMaxLength,
            decoration: InputDecoration(
              hintText: l10n.memoInputHint,
              errorText: _errorText,
            ),
            onSubmitted: (_) => unawaited(_save()),
          ),
          Gap(spacing.md),
          FilledButton(
            onPressed: _isSaving ? null : _save,
            child: KeepHangulWordsText(l10n.memoAddAction),
          ),
        ],
      ),
    );
  }
}
```

### ⑥ 홈 하위 라우트와 진입 버튼

1. `lib/core/router/app_routes.dart` 의 `AppRoutes` 에 경로 상수 셋(GoRoute 용 조각 · 전체 경로 · name)을 더한다.
   - `developerDemoName` 상수 다음에 빈 줄 하나를 두고 넣는다.

```dart
  /// 메모 목록 화면의 홈 하위 상대 경로 조각 — GoRoute.path 전용.
  static const String memosSegment = 'memos';

  /// 메모 목록 화면 path.
  static const String memos = '/$memosSegment';

  /// 메모 목록 화면 name.
  static const String memosName = 'memos';
```

2. `lib/core/router/app_router.dart` 에서 import 목록의 `home_screen.dart` 줄 다음에 아래
   줄을 넣는다.

```dart
import '../../features/memos/presentation/memo_list_screen.dart';
```

3. 같은 파일의 홈 `GoRoute`(`path: AppRoutes.home`) 의 `routes:` 목록 맨 끝 — 약관 (`AppRoutes.termsPrivacySegment`) `GoRoute` 다음 — 에 아래를 넣는다.
   - 홈 하위에 두면 목록 화면에서 「뒤로」 가 홈으로 돌아온다.

```dart
          GoRoute(
            path: AppRoutes.memosSegment,
            name: AppRoutes.memosName,
            builder: (context, state) => const MemoListScreen(),
          ),
```

4. 라우트 개수를 세는 킷 시험을 고친다.
   - `test/core/router/app_router_observers_test.dart` 는 라우트 전체(하위 포함) 개수와 name 개수를 14 로 센다.
   - 라우트 하나를 더했으므로 두 곳을 15 로 바꾼다(최상위 개수 8 은 그대로).

```dart
        expect(
          collectGoRoutes(router.configuration.routes).length,
          15,
          reason: '재귀 15',
        );
```

```dart
      expect(names.length, 15);
```

   킷 업데이트를 받을 때 이 시험 파일이 충돌할 수 있다 — 합치는 법은
   [킷 업데이트 반영](#킷-업데이트-반영) 에 있다.

5. 홈 본문 `lib/features/home/presentation/home_body.dart` 에 진입 버튼을 둔다.
   - 개발자 안내 카드의 「데모 화면 열기」 버튼(`FilledButton.tonal`) 다음에 아래를 넣는다.
   - release 빌드의 홈 본문은 비어 있으므로, 내 홈 화면을 만들 때([홈 화면 바꾸기](#홈-화면-바꾸기)) 이 버튼을 그 본문으로 옮긴다.

```dart
              Gap(spacing.sm),
              FilledButton.tonal(
                onPressed: () => context.push(AppRoutes.memos),
                child: KeepHangulWordsText(l10n.memoListTitle),
              ),
```

   같은 파일 import 목록의 `theme_extensions.dart` 줄 다음에 감싸개 import 를 넣는다.

```dart
import '../../../shared/widgets/keep_hangul_words_text.dart';
```

   홈 본문이 바뀌므로 홈 golden 은 ⑩ 에서 다시 만든다.

### ⑦ ARB 세 언어

`lib/l10n/app_en.arb` · `app_ko.arb` · `app_ja.arb` 에 같은 키 다섯을 더한다.
- 각 파일의 맨 끝 항목(`app_en.arb` 는 `@` 설명 블록의 닫는 `}`, `app_ko.arb` · `app_ja.arb` 는 문자열 값) 뒤에 쉼표를 붙이고, 파일의 마지막 `}` 앞에 아래 줄을 넣는다.
- 설명(`@` 키)은 템플릿 파일인 `app_en.arb` 에만 둔다.

`lib/l10n/app_en.arb`:

```json
  "memoListTitle": "Memos",
  "@memoListTitle": {
    "description": "Memo list screen title and the home entry button label"
  },

  "memoAddAction": "Add memo",
  "@memoAddAction": {
    "description": "Memo list add button and memo input sheet save button label"
  },

  "memoEmpty": "No memos yet.",
  "@memoEmpty": {
    "description": "Memo list empty state message"
  },

  "memoInputHint": "Write a memo",
  "@memoInputHint": {
    "description": "Memo input sheet text field hint"
  },

  "memoDeleteAction": "Delete memo",
  "@memoDeleteAction": {
    "description": "Memo list delete button tooltip"
  }
```

`lib/l10n/app_ko.arb`:

```json
  "memoListTitle": "메모",
  "memoAddAction": "메모 추가",
  "memoEmpty": "아직 메모가 없어요.",
  "memoInputHint": "메모를 입력하세요",
  "memoDeleteAction": "메모 삭제"
```

`lib/l10n/app_ja.arb`:

```json
  "memoListTitle": "メモ",
  "memoAddAction": "メモを追加",
  "memoEmpty": "メモはまだありません。",
  "memoInputHint": "メモを入力",
  "memoDeleteAction": "メモを削除"
```

### ⑧ Firestore rules 와 rules 시험

`firestore.rules` 의 `match /users/{userId}` 안, 알림 토큰 블록(`match /fcmTokens/{token}`) 의 닫는 `}` 다음에 아래를 넣는다.
- 알림 토큰과 같은 꼴이다 — 본인(`isOwner`)이면서 정식 사용자(`isRegular`)만 읽고 쓰고, 저장 키는 `hasOnly` 로 모델의 두 키만 받는다.
- 본문 길이 상한은 ② 의 `kMemoMaxLength` 와 같다.
- 메모 고치기는 화면에 없으므로 `update` 는 열지 않는다.

```text
      // memos 서브컬렉션 — 정식 사용자 본인의 메모.
      match /memos/{memoId} {
        allow read, delete: if isOwner(userId) && isRegular();
        allow create: if isOwner(userId) && isRegular()
          && request.resource.data.keys().hasOnly(['text', 'createdAt'])
          && request.resource.data.text is string
          && request.resource.data.text.size() > 0
          && request.resource.data.text.size() <= 500
          && request.resource.data.createdAt is timestamp;
      }
```

rules 시험 `functions/test/rules/memos.rules.test.ts` 를 만든다.
- 본인 허용 · 키 · 길이 위반 거부 · 게스트 거부 · 다른 사용자 거부를 에뮬레이터에서 확인한다.

```ts
// `pnpm test:rules` 전용 — users/{uid}/memos 규칙을 에뮬레이터에서 확인한다.
import {readFileSync} from "fs";
import * as path from "path";
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from "@firebase/rules-unit-testing";
import type {
  RulesTestContext,
  RulesTestEnvironment,
} from "@firebase/rules-unit-testing";
import {
  deleteDoc,
  doc,
  getDoc,
  setDoc,
  setLogLevel,
  Timestamp,
} from "firebase/firestore";

const RULES_PATH = path.resolve(__dirname, "../../../firestore.rules");

let testEnv: RulesTestEnvironment;

/**
 * 정식(비익명) 사용자 context 를 만든다.
 * @param {string} uid 인증 uid.
 * @return {RulesTestContext} context.
 */
function regularUser(uid: string): RulesTestContext {
  return testEnv.authenticatedContext(uid, {
    firebase: {sign_in_provider: "google.com"},
  });
}

/**
 * 게스트(익명) 사용자 context 를 만든다.
 * @param {string} uid 익명 uid.
 * @return {RulesTestContext} context.
 */
function anonymousUser(uid: string): RulesTestContext {
  return testEnv.authenticatedContext(uid, {
    firebase: {sign_in_provider: "anonymous"},
  });
}

/**
 * 앱이 쓰는 꼴의 메모 문서를 만든다.
 * @param {string} text 본문.
 * @return {Record<string, unknown>} 메모 문서.
 */
function memo(text: string): Record<string, unknown> {
  return {text, createdAt: Timestamp.now()};
}

beforeAll(async () => {
  setLogLevel("error");
  testEnv = await initializeTestEnvironment({
    projectId: "demo-starter-kit",
    firestore: {rules: readFileSync(RULES_PATH, "utf8")},
  });
});

afterEach(async () => {
  await testEnv.clearFirestore();
});

afterAll(async () => {
  await testEnv.cleanup();
});

describe("users/{uid}/memos rules", () => {
  it("정식 사용자 본인은 메모를 쓰고 읽고 지운다", async () => {
    const alice = regularUser("alice").firestore();
    const memoPath = "users/alice/memos/m1";
    await assertSucceeds(setDoc(doc(alice, memoPath), memo("hello")));
    await assertSucceeds(getDoc(doc(alice, memoPath)));
    await assertSucceeds(deleteDoc(doc(alice, memoPath)));
  });

  it("정한 키 밖 · 빈 본문 · 너무 긴 본문은 거부한다", async () => {
    const alice = regularUser("alice").firestore();
    await assertFails(
      setDoc(doc(alice, "users/alice/memos/m2"), {...memo("hi"), extra: 1}),
    );
    await assertFails(setDoc(doc(alice, "users/alice/memos/m3"), memo("")));
    await assertFails(
      setDoc(doc(alice, "users/alice/memos/m4"), memo("a".repeat(501))),
    );
  });

  it("게스트 · 다른 사용자는 거부한다", async () => {
    const ghost = anonymousUser("ghost").firestore();
    await assertFails(setDoc(doc(ghost, "users/ghost/memos/m5"), memo("hi")));
    const bob = regularUser("bob").firestore();
    await assertFails(setDoc(doc(bob, "users/alice/memos/m6"), memo("hi")));
    await assertFails(getDoc(doc(bob, "users/alice/memos/m6")));
  });
});
```

저장소 루트에서 rules 시험을 돌린다.
- Firestore · Storage 에뮬레이터가 `demo-` 프로젝트로 떠서 실제 Firebase 프로젝트에 접속하지 않는다.

```bash
cd functions && pnpm test:rules
```

### ⑨ unit · widget 시험

저장소 시험 `test/features/memos/data/memo_repository_test.dart` 를 만든다.
- Firestore 는 mocktail 로 대신하고(킷의 `fcm_token_repository_test.dart` 와 같은 꼴), 추가 성공 · 저장 키 · 오류 처리를 본다.
- 저장 키 시험은 모델의 키가 ⑧ 의 `hasOnly` 목록과 어긋나면 실패한다.
- 시험에서 감싸개 문구를 찾는 법은 [한국어 문구 줄바꿈](#한국어-문구-줄바꿈) 단계 4 를 따른다.

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_starter_kit/core/crashlytics/crashlytics_service.dart';
import 'package:flutter_starter_kit/core/error/app_exception.dart';
import 'package:flutter_starter_kit/core/error/result.dart';
import 'package:flutter_starter_kit/features/memos/data/memo_repository.dart';
import 'package:flutter_starter_kit/features/memos/domain/memo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockCrashlyticsService extends Mock implements CrashlyticsService {}

class _MockFirestore extends Mock implements FirebaseFirestore {}

// cloud_firestore 의 sealed 타입을 mocktail mock 으로 대신하는 시험 전용 우회다.
// ignore: subtype_of_sealed_class
class _MockRawCollection extends Mock
    implements CollectionReference<Map<String, dynamic>> {}

// cloud_firestore 의 sealed 타입을 mocktail mock 으로 대신하는 시험 전용 우회다.
// ignore: subtype_of_sealed_class
class _MockRawDoc extends Mock
    implements DocumentReference<Map<String, dynamic>> {}

// cloud_firestore 의 sealed 타입을 mocktail mock 으로 대신하는 시험 전용 우회다.
// ignore: subtype_of_sealed_class
class _MockMemoCollection extends Mock implements CollectionReference<Memo> {}

// cloud_firestore 의 sealed 타입을 mocktail mock 으로 대신하는 시험 전용 우회다.
// ignore: subtype_of_sealed_class
class _MockMemoDoc extends Mock implements DocumentReference<Memo> {}

class _FakeStackTrace extends Fake implements StackTrace {}

void main() {
  late _MockCrashlyticsService crashlytics;
  late _MockMemoCollection memos;
  late MemoRepository repository;
  ToFirestore<Memo>? capturedToFirestore;

  setUpAll(() {
    registerFallbackValue(_FakeStackTrace());
    registerFallbackValue(
      Memo(text: 'fallback', createdAt: DateTime.utc(2026)),
    );
    // mocktail 은 `element is T` 로 fallback 을 찾는다 — 파라미터 타입을
    // 명시한 함수 선언이라야 런타임 타입이 typedef 와 같아진다.
    Memo fromFallback(
      DocumentSnapshot<Map<String, dynamic>> _,
      SnapshotOptions? _,
    ) => throw UnimplementedError();
    Map<String, Object?> toFallback(Memo _, SetOptions? _) =>
        <String, Object?>{};
    registerFallbackValue(fromFallback);
    registerFallbackValue(toFallback);
  });

  setUp(() {
    crashlytics = _MockCrashlyticsService();
    memos = _MockMemoCollection();
    capturedToFirestore = null;
    final firestore = _MockFirestore();
    final users = _MockRawCollection();
    final userDoc = _MockRawDoc();
    final rawMemos = _MockRawCollection();

    when(
      () => crashlytics.recordError(
        any<Object>(),
        any<StackTrace?>(),
        reason: any(named: 'reason'),
        fatal: any(named: 'fatal'),
      ),
    ).thenAnswer((_) async {});
    when(() => firestore.collection('users')).thenReturn(users);
    when(() => users.doc(any())).thenReturn(userDoc);
    when(() => userDoc.collection('memos')).thenReturn(rawMemos);
    when(
      () => rawMemos.withConverter<Memo>(
        fromFirestore: any(named: 'fromFirestore'),
        toFirestore: any(named: 'toFirestore'),
      ),
    ).thenAnswer((invocation) {
      final to = invocation.namedArguments[#toFirestore];
      if (to is ToFirestore<Memo>) capturedToFirestore = to;
      return memos;
    });

    repository = MemoRepository(firestore: firestore, crashlytics: crashlytics);
  });

  test('add 는 typed 컬렉션에 메모를 더하고 성공을 돌려준다', () async {
    when(() => memos.add(any())).thenAnswer((_) async => _MockMemoDoc());

    final result = await repository.add(uid: 'alice', text: 'hello');

    expect(result, isA<Success<void>>());
    final added = verify(() => memos.add(captureAny())).captured.single;
    expect(added, isA<Memo>().having((memo) => memo.text, 'text', 'hello'));
  });

  test('저장하는 키는 rules 의 hasOnly 목록과 같다', () async {
    when(() => memos.add(any())).thenAnswer((_) async => _MockMemoDoc());
    await repository.add(uid: 'alice', text: 'hello');

    final toFirestore = capturedToFirestore;
    if (toFirestore == null) {
      fail('withConverter 의 toFirestore 를 받지 못했다');
    }
    final json = toFirestore(
      Memo(text: 'hello', createdAt: DateTime.utc(2026)),
      null,
    );
    expect(json.keys.toSet(), {'text', 'createdAt'});
  });

  test('Firestore 오류는 실패로 바꾸고 Crashlytics 에 기록한다', () async {
    when(() => memos.add(any())).thenThrow(
      FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
    );

    final result = await repository.add(uid: 'alice', text: 'hello');

    expect(
      result,
      isA<Failure<void>>().having(
        (failure) => failure.exception,
        'exception',
        isA<UnknownException>(),
      ),
    );
    verify(
      () => crashlytics.recordError(
        any<Object>(),
        any<StackTrace?>(),
        reason: 'memo_repository_add',
        fatal: any(named: 'fatal'),
      ),
    ).called(1);
  });
}
```

목록 화면 시험 `test/features/memos/presentation/memo_list_screen_test.dart` 를 만든다.
- 목록 provider 를 override 해 빈 상태와 메모 줄을 본다.

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter_kit/features/memos/application/memo_providers.dart';
import 'package:flutter_starter_kit/features/memos/domain/memo.dart';
import 'package:flutter_starter_kit/features/memos/presentation/memo_list_screen.dart';
import 'package:flutter_starter_kit/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// [memos] 를 목록 provider 값으로 주고 [MemoListScreen] 을 띄운다.
Future<void> _pumpScreen(WidgetTester tester, List<Memo> memos) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [memoListProvider.overrideWith((ref) => Stream.value(memos))],
      child: const MaterialApp(
        locale: Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MemoListScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  final en = lookupAppLocalizations(const Locale('en'));

  testWidgets('메모가 없으면 빈 상태 문구와 추가 버튼을 보인다', (tester) async {
    await _pumpScreen(tester, const <Memo>[]);

    expect(find.text(en.memoEmpty), findsOneWidget);
    expect(find.text(en.memoAddAction), findsOneWidget);
  });

  testWidgets('메모마다 본문과 삭제 버튼을 보인다', (tester) async {
    await _pumpScreen(tester, [
      Memo(id: 'm2', text: 'second', createdAt: DateTime.utc(2026, 2, 3)),
      Memo(id: 'm1', text: 'first', createdAt: DateTime.utc(2026, 2, 2)),
    ]);

    expect(find.text('second'), findsOneWidget);
    expect(find.text('first'), findsOneWidget);
    expect(find.byTooltip(en.memoDeleteAction), findsNWidgets(2));
  });
}
```

### ⑩ 코드 생성 · 분석 · 시험

저장소 루트에서 차례로 돌린다.
- Freezed · Riverpod 코드를 만들고, ARB 문구를 생성한다.

```bash
fvm dart run build_runner build --delete-conflicting-outputs
fvm flutter gen-l10n
```

⑥ 에서 홈 본문에 버튼을 더했으므로 홈 golden 두 장을 이 파일 하나로 다시 만든다.

```bash
fvm flutter test --update-goldens test/features/home/home_announcement_golden_test.dart
```

분석 두 가지와 전체 시험, rules 시험을 돌린다.
- 분석은 둘 다 `No issues found!` 여야 한다 — `fvm dart analyze` 는 info 진단이 있어도 종료 코드가 0 이므로 출력 줄로 본다.

```bash
fvm flutter analyze
fvm dart analyze
fvm flutter test
cd functions && pnpm test:rules
```

### 확인 방법

1. 바꾼 rules 를 dev 프로젝트에 올린다.
   - `<your-project-id>` 는 `config/dev.json` 의 `firebaseProjectId` 값이다.

```bash
firebase deploy --only firestore:rules --project <your-project-id>
```

2. 앱을 실행한다.

```bash
fvm flutter run --flavor dev --dart-define-from-file=config/dev.json
```

3. 정식 사용자로 로그인한 뒤 홈의 「Memos」(한국어 화면은 「메모」) 버튼을 누른다.
   - 「메모 추가」 → 입력 → 「메모 추가」 를 누르면 시트가 닫히고 메모가 목록 맨 위에 생긴다.
   - Firebase 콘솔 Firestore 의 `users/<uid>/memos` 에 문서가 하나 생긴다.
   - 휴지통 아이콘을 누르면 목록과 콘솔에서 사라진다.
4. 로그아웃한 뒤 게스트로 들어가 홈의 같은 버튼으로 목록을 연다.
   - 목록은 비어 있고, 「메모 추가」 를 누르면 로그인 권유 시트가 뜬다.

- **정식 사용자인데 저장하면 입력란 아래에 오류 문구가 나오거나, 목록이 「다시 시도」 와 함께 오류를 보인다:**
  - 프로젝트의 rules 에 memos 블록이 없다 — 1번의 배포를 하지 않았거나 다른 프로젝트에 올렸다.
  - `--project` 값을 확인하고 다시 배포한 뒤 「다시 시도」 를 누른다.

### 되돌리기

1. 만든 파일을 지운다 — `lib/features/memos/` · `test/features/memos/` ·
   `functions/test/rules/memos.rules.test.ts`.
2. ⑥ 에서 더한 경로 상수 셋 · import 줄(라우터 · 홈 본문) · `GoRoute` · 홈 진입 버튼을 지우고,
   `app_router_observers_test.dart` 의 두 개수를 14 로 돌린다.
3. ⑦ 의 ARB 키 다섯을 세 파일에서 지우고 `fvm flutter gen-l10n` 을 돌린다.
4. ⑧ 의 `match /memos/{memoId}` 블록을 지우고 확인 방법 1번의 명령으로 rules 를 다시 배포한다.
   - 이미 쓴 메모 문서는 Firebase 콘솔에서 지운다.
5. ⑩ 의 순서(코드 생성 → 홈 golden 다시 만들기 → 분석 · 시험)를 다시 돌린다.

## 디자인 토큰 바꾸기

앱의 색 · 글꼴 · 글자 스타일 · 간격 · 아이콘 크기 · 모서리 둥글기 · 투명도 · 그림자 높이(elevation) · 화면 폭 분기 · 키보드 포커스 테두리 · 컴포넌트 모양(아래 시트 · 삭제 버튼 · 큰 버튼 높이)을 내 앱에 맞게 바꾸는 절차다.
- 브랜드 색 하나만 바꾸려면 아래 1번의 `brandColor` 만 고친다.
  - 앱 테마 · 브랜드 원색 토큰 `context.appColors.brand` · 알림 색이 모두 이 값을 따른다.
  - 버튼 · 스위치 같은 Material 위젯의 색은 `brandColor` 그대로가 아니다(밝은 색은 갈색 · 검정은 청록) — 그대로 쓰려면 [색 역할 직접 정하기](#색-역할-직접-정하기) 를 본다.
- 스플래시의 로고 아래 글자 · 진행 표시는 `lib/app.dart` 의 테마가 아니라 `AppTheme.light()` · `AppTheme.dark()` 에 config `brandColor` 시드와 OS 대비 설정(0.0 · 1.0)만 넘긴 테마를 쓴다.
  - `lib/app.dart` 의 테마 줄에서 바꾼 것(시드 · 대비 단계 · 색 변형 · 컴포넌트 테마 · `copyWith(extensions:)` 로 넣은 토큰 · 글자 스타일)은 스플래시에 보이지 않는다. `lib/core/theme/` 의 기본값이나 `AppTheme` 을 고친 값은 스플래시에도 보인다.
  - [색 역할 직접 정하기](#색-역할-직접-정하기) 의 `buildAppColorScheme` 이 바꾼 색 역할도 스플래시에 보인다.
  - 라이트 · 다크는 스플래시 배경 밝기를 따르고, 배경색 · 로고는 [스플래시 바꾸기](#스플래시-바꾸기) 가 정한다.

**전제:** 위저드로 처음 설정을 끝내 `config/dev.json` 이 있다([설정 위저드로 앱 준비하기](setup.md)).

킷의 디자인 토큰은 **`ThemeExtension` 7종** 이다.

| Extension | 파일 | 담는 것 |
|---|---|---|
| `AppColors` | `lib/core/theme/app_colors.dart` | 브랜드 원색 `brand` 와 `ColorScheme` 에 없는 앱 고유 시맨틱 컬러 6종 |
| `AppTypography` | `lib/core/theme/app_typography.dart` | M3 `TextTheme` 15 스타일의 **override 레이어** |
| `AppSpacing` | `lib/core/theme/app_spacing.dart` | 4 의 배수 간격 스케일 7단계 |
| `AppIconSizes` | `lib/core/theme/app_icon_sizes.dart` | 아이콘 크기 6단계(`xs` 16 ~ `xxl` 64) |
| `AppRadius` | `lib/core/theme/app_radius.dart` | 모서리 둥글기 5단계(Material 3 모양 단계) |
| `AppOpacity` | `lib/core/theme/app_opacity.dart` | 투명도 — Material 3 상태 · 비활성 값과 킷 가림막 · 비활성 표시 · 흐림 값 |
| `AppElevation` | `lib/core/theme/app_elevation.dart` | Material 3 그림자 높이 6단계(`level0` 0 ~ `level5` 12) |

일곱 extension 을 `ThemeData` 로 조립하는 곳은 `AppTheme.light()` / `AppTheme.dark()` (`lib/core/theme/app_theme.dart`) 이고, 앱이 테마를 넘기는 곳은 `lib/app.dart` 의 `theme: AppTheme.light(seedColor: seed),` / `darkTheme: AppTheme.dark(seedColor: seed),` 두 줄이다.
- `ColorScheme` 은 시드 색 하나에서 `ColorScheme.fromSeed` 로 파생되고, extension 7종은 `AppColors.fromBrightness(...)` · `AppTypography.empty` · `const AppSpacing()` · `const AppIconSizes()` · `const AppRadius()` · `const AppOpacity()` · `const AppElevation()` 순서로 등록된다.

이 밖에 반응형은 `AppBreakpoint` + `ResponsiveX`
(`lib/core/theme/app_breakpoint.dart`) 가, 키보드 focus outline 은
`BrandFocusWrapper` (`lib/core/theme/brand_focus_wrapper.dart`) 가 맡는다.

앱 코드는 `ThemeX` extension(`lib/core/theme/theme_extensions.dart`) 의
**아홉 getter** 로 토큰을 읽는다.

| getter | 반환 | extension 미등록 테마에서의 동작 |
|---|---|---|
| `context.appColors` | `AppColors` | `AppColors.fromBrightness(theme.brightness)` 로 폴백 |
| `context.appTypography` | `AppTypography` (합성 결과) | 테마 `textTheme` 기하를 그대로 반영 |
| `context.appSpacing` | `AppSpacing` | `const AppSpacing()` 으로 폴백 |
| `context.appIconSizes` | `AppIconSizes` | `const AppIconSizes()` 으로 폴백 |
| `context.appRadius` | `AppRadius` | `const AppRadius()` 으로 폴백 |
| `context.appOpacity` | `AppOpacity` | `const AppOpacity()` 으로 폴백 |
| `context.appElevation` | `AppElevation` | `const AppElevation()` 으로 폴백 |
| `context.colorScheme` | `ColorScheme` | `Theme.of` 직통 |
| `context.textTheme` | `TextTheme` | `Theme.of` 직통 — **extension override 미반영** |

일곱 토큰 getter 는 extension 이 등록되지 않은 테마에서도 기본 토큰으로 폴백하므로,
자체 `ThemeData` 를 쓰거나 위젯 테스트에서 맨몸 `MaterialApp()` 을 써도 크래시하지
않는다.

### 무엇에 어떤 토큰을 쓰나

내 화면 코드에서 디자인 값을 어디서 읽을지 고르는 표다 — 「쓰지 않는 것」 열의 꼴은 아래 가드 시험이 `lib/` 에서 찾아 실패시킨다.

| 디자인 속성 | 쓰는 것 | 쓰지 않는 것 | 기본값 출처 |
|---|---|---|---|
| 색 | `context.colorScheme` · `context.appColors` | `Colors.red` 같은 이름 색(`material-colors`) · `Color(0xFF6750A4)`(`color-hex`) · `Color.fromARGB(255, …)`(`color-from-components`) | M3 sys(시드에서 파생) · 킷(`AppColors`) |
| 글자 | `context.appTypography` | `fontSize: 14`(`font-size-number`) · `fontWeight: FontWeight.w500`(`font-weight-literal`) · 새 `TextStyle(…)`(`text-style-constructor`) | M3 sys(type scale) |
| 간격 | `context.appSpacing` | `EdgeInsets.all(16)`(`edge-insets-number`) · `Gap(8)`(`gap-number`) | 킷 |
| 둥글기 | `context.appRadius` · 알약 꼴은 `StadiumBorder` | `BorderRadius.circular(12)`(`radius-number`) | M3 sys(shape) |
| 아이콘 크기 | `context.appIconSizes` | `Icon(…, size: 24)`(`icon-size-number`) | 킷 |
| 투명도 | `context.appOpacity` | `withValues(alpha: 0.5)`(`alpha-number`) | M3 sys(state) · 킷 |
| elevation | `context.appElevation` | `elevation: 2`(`elevation-number`) | M3 sys(elevation) |
| motion | SDK 상수 `Durations.medium2` · `Easing.standard` | `Curves.easeOut`(`curves-literal`) · 화면 코드의 `Duration(milliseconds: 300)`(`duration-literal`) | M3 sys(motion) |
| 테두리 굵기 | 컴포넌트 기본값 1 · 바꾸려면 `ThemeData` 의 컴포넌트 테마 | `BorderSide(width: 2)`(`border-width-number`) | M3 comp |
| 화면 폭 | `AppBreakpoint.fromWidth` · `context.breakpoint` | `width > 600` 같은 숫자 비교(`width-compare-number`) | M3 sys(window size class) |
| 컴포넌트 모양 | `ThemeData` 의 컴포넌트 테마(`cardTheme` 등) | 호출부마다 `Card(shape: …, elevation: …)` 넘기기 — 숫자는 둥글기 · elevation 행의 가드가 잡는다 | M3 comp |
| 한 컴포넌트만의 치수 | 이름 붙인 상수 + 바로 윗줄 표시 주석 | 표시 없는 `SizedBox(width: 40)`(`sized-box-number`) · 간격 토큰을 크기로 쓴 `SizedBox.square(dimension: spacing.xl)`(`spacing-as-size`) · `strokeWidth: 2`(`stroke-width-number`) · `height * 0.9`(`ratio-literal`) | 킷 |

1. **시스템 값은 토큰 getter 나 SDK 상수로 읽는다.**
   - 색 · 글자 · 간격 · 둥글기 · 아이콘 크기 · 투명도 · elevation 은 `context.` getter 로, motion 은 SDK 의 `Durations` · `Easing` 으로 읽는다.
2. **컴포넌트 역할 값은 `ThemeData` 의 컴포넌트 테마에 한 번 둔다.**
   - 카드 · 입력창처럼 같은 종류의 컴포넌트가 함께 쓰는 모양은 `lib/app.dart` 의 `theme:` · `darkTheme:` 줄에서 `copyWith` 로 컴포넌트 테마를 넣는다.
   - 킷 `AppTheme` 은 아래 시트 말고는 컴포넌트 테마를 미리 채우지 않는다 — 그 밖의 컴포넌트는 Material 3 기본값이다.
3. **한 컴포넌트만의 치수는 이름 붙인 상수로 두고 바로 윗줄에 `// design-literal: <이유>` 를 단다.**
   - 이유에는 토큰을 쓰지 않는 까닭(브랜드 가이드의 고정 치수 · 그 위젯 하나만의 크기 등)을 적는다.

카드 모양을 정하는 나쁨 / 좋음 예시다.

```dart
// 나쁨 — 카드를 쓰는 곳마다 모양 숫자를 넘긴다.
Card(elevation: 2, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), child: content)
```

```dart
// 좋음 — lib/app.dart 의 theme: 줄에 카드 테마를 한 번 둔다(darkTheme: · 고대비 두 줄도 같은 꼴).
theme: AppTheme.light(seedColor: seed).copyWith(
  cardTheme: CardThemeData(
    elevation: 2,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
  ),
),

// 화면 코드는 모양 인자 없이 쓴다.
Card(child: content)
```

**가드 시험:** `test/core/theme/design_literal_scan_test.dart` 가 `lib/` 에서 위 표 「쓰지 않는 것」 꼴을 찾아 `<경로>:<줄> — <가드 이름>` 으로 실패한다.
- 가드가 보지 않는 곳은 `lib/core/theme/` · `lib/l10n/generated/` · `lib/features/auth/presentation/_widgets/branded_social_button.dart` · `lib/app.dart` · 생성 파일(`*.g.dart` · `*.freezed.dart` · `*.gr.dart` · `*.gen.dart`)이다.
- 주석은 Dart 문법이 아니라 글자로 가린다 — 들여쓰기를 뺀 줄 머리가 `//` 인 줄을 먼저 지우고 블록 주석을 지우며, 그 밖의 글자는 줄 끝 `//` 주석 · 문자열 안 글자까지 보고, 정확한 규칙은 `test/helpers/design_literal_scan.dart` 머리 주석에 있다.
- 테마 조립 파일 `lib/app.dart` 는 가드 밖이다 — 2번 · 3번 · 위 「좋음」 예시처럼 토큰 · 컴포넌트 테마를 `copyWith` 로 바꾸는 값은 이 파일에 둔다.
- 간격 · 크기 숫자는 인자마다, 1 미만 비율 소수(`0.x` · `.x`)는 곱의 앞이든 뒤든 잡는다 — 0 도 숫자 리터럴로 잡히므로 한 변만 0 이면 `EdgeInsets.only` 로 그 변을 생략한다.
- 간격 · 크기(`EdgeInsets` · `SizedBox`) 숫자 인자(`이름:` 포함)는 공백을 빼고 바로 앞이 호출의 여는 괄호이거나, 쉼표이고 여는 괄호 바로 뒤부터 그 쉼표 직전까지가 닫는 괄호 없이 400자(세는 법은 `test/helpers/design_literal_scan.dart` 의 `findDesignLiteralHits` 문서 순서 2 · 3) 이하일 때만 잡는다.
- `Gap(` · `Radius.circular(` · `Color.fromARGB(` 처럼 여는 괄호 바로 뒤 숫자를 보는 꼴은 공백을 빼고 바로 앞이 여는 괄호일 때만 잡고, 두 조건의 괄호 · 쉼표는 코드 · 줄 끝 `//` 주석 · 문자열 어디에 있든 센다.
- 표시 주석은 리터럴이 있는 줄(여러 줄 호출이면 숫자가 있는 인자 줄) 바로 윗줄에 둔다.
- `TextStyle(…)` 처럼 호출 자체가 가드 대상이면 여는 줄 위에도 표시를 단다 — 숫자 인자가 다른 줄에 있으면 표시가 2개이고 `_designLiteralMarkerCount` 도 2 올린다.
- 화면(`presentation`) · `lib/shared/` 의 `Duration(` 은 표시를 단 이름 붙인 `const` 선언(`static const Duration _kDelay = Duration(…);` 꼴)만 통과한다.
- 표시를 더하면 그 시험 파일의 `_designLiteralMarkerCount` 를 올리고, 표시가 있는 파일을 지우면 내린다.
- 가드를 쓰지 않으려면 그 시험 파일과 표 계약 시험 `test/docs/design_token_table_contract_test.dart` 를 함께 지운다.
- 패턴 목록과 제외 목록은 `test/helpers/design_literal_scan.dart` 에 있다.

소셜 로그인 버튼(`lib/features/auth/presentation/_widgets/branded_social_button.dart`)은 앱 테마의 색 · 글자 스타일을 읽지 않는다 — 디자인 토큰을 바꿔도 버튼 외관은 그대로다.
- 버튼 높이 `kBrandButtonHeight`(48) · 모서리 `kBrandButtonRadius`(12) 같은 파일 상단 상수는 여섯 provider 버튼이 함께 쓰는 공통 골격이고 각 provider 의 브랜드 가이드에 맞춘 값이라, 디자인 토큰 작업에서는 고치지 않는다.
- `AppRadius` · `AppOpacity` 를 바꿔도 버튼 모서리(`kBrandButtonRadius`) · 비활성 투명도는 그대로다.

### 1. 시드 컬러 교체 — M3 팔레트 전체 전환

앱의 시드 색은 config 의 `brandColor` 다. `lib/app.dart` 가 `AppTheme.brandColor`(config
`brandColor` 를 읽은 색)를 라이트 · 다크 테마에 같은 시드로 넘긴다.

```dart
final Color seed = AppTheme.brandColor;
```

**① config 의 `brandColor` 를 바꾼다.**
- `config/dev.json` 의 `brandColor` 를 `#RRGGBB` 형식으로 쓴다. 아래는 example 파일의 값이다.

```json
"brandColor": "#673AB7"
```

비우거나 형식이 틀리면 `app_theme.dart` 의 상수 `AppTheme.seedColor` (`Colors.deepPurple`)로 칠한다.
- 같은 `brandColor` 가 `kit` 발송 모드 메일과 결과 페이지의 색에도 쓰인다 — `kit` 모드면 [발송 모드 절](#인증-메일-발송-모드-켜고-끄기) 「켜기」 ④ · ⑥ 을 다시 한다.
- stg · prod 는 `config/stg.json` · `config/prod.json` 의 같은 키다.

**② 앱을 다시 빌드한다.**
- `brandColor` 는 빌드 때 들어간다.

```bash
fvm flutter run --flavor dev --dart-define-from-file=config/dev.json
```

- 시드 하나에서 `ColorScheme.fromSeed` 가 M3 팔레트 **전체**(primary /
  secondary / tertiary / surface / error 및 각 `on-` 쌍)를 파생하므로,
  개별 색을 일일이 지정하지 않아도 된다.
- 로고 · 지도 강조 · 일러스트처럼 브랜드 hex 그대로가 필요한 곳은 `context.appColors.brand` 를 쓴다.
  - `colorScheme.primary` 는 시드에서 다시 계산한 색이라 `brandColor` 와 다르다. `brand` 는 라이트 · 다크가 같은 값이므로 위에 올릴 글자 색 · 대비는 쓰는 쪽이 정한다.
  - Material 위젯 · 킷 화면의 `primary` 를 브랜드 색으로 정하려면 [색 역할 직접 정하기](#색-역할-직접-정하기) 를 본다.
- 알림 색도 같은 `brandColor` 다 — 앱 안 알림과, 앱이 뒤에 있거나 꺼져 있을 때 Android 가 그리는 알림이 모두 이 색이다.
  - Android 알림 색은 빌드가 리소스 `notification_color` 로 만들므로 `brandColor` 를 바꾼 뒤 다시 빌드해야 바뀐다.
- 앱 색만 메일 · 결과 페이지와 다르게 하려면 `lib/app.dart` 의 두 줄에 시드를 직접 넘긴다(예: `theme: AppTheme.light(seedColor: Colors.teal),` / `darkTheme: AppTheme.dark(seedColor: Colors.teal),`).
  - **라이트와 다크에 같은 시드를 넘긴다** — 서로 다른 시드를 넘기면 두 모드의 팔레트가 어긋난다.
  - 이때 `context.appColors.brand` 는 넘긴 시드를 따르고, 알림 색은 config `brandColor` 를 따른다.
  - 스플래시는 이 시드를 따르지 않는다 — [디자인 토큰 바꾸기](#디자인-토큰-바꾸기) 머리의 스플래시 항목을 본다.
- 상수 `AppTheme.seedColor` 를 고쳐도 되지만 킷 새 판을 받을 때 충돌하므로 config 의
  `brandColor` 를 쓴다.

#### 색 역할 직접 정하기

버튼 · 스위치 같은 Material 위젯과 킷 화면(온보딩 · 로그인 · 설정 · 스플래시)의 색은 시드에서 다시 계산한 팔레트의 색 역할이라, 밝은 브랜드 색은 갈색 · 검정은 청록처럼 `brandColor` 와 다른 색이 된다.

**`lib/core/theme/app_color_scheme.dart` 의 `buildAppColorScheme` 을 고쳐 색 역할을 정한다.**
- 이 함수 하나가 기본 테마와 고대비 테마에 함께 쓰이고, `ThemeData` 가 팔레트에서 만드는 값도 따라간다.
- 스플래시도 이 함수가 돌려준 색 역할을 쓴다.
- 킷 판은 받은 팔레트를 그대로 돌려준다.
- 함수가 받는 `input` 은 시드 팔레트 `input.scheme` · 시드 `input.seedColor` · 대비 단계 `input.contrastLevel` · 색 변형 `input.dynamicSchemeVariant` 넷을 담는다.
- 팔레트를 만드는 길은 둘이다.
  - `input.scheme.copyWith(…)` 로 바꿀 역할만 덮어쓴다(아래 견본 1 · 2 · 4 · 5).
  - 받은 시드 · 밝기 · 대비로 `ColorScheme.fromSeed` 를 다른 색 변형으로 다시 만든다(아래 견본 3).
- 받은 밝기(`input.scheme.brightness`)의 팔레트를 돌려준다 — 라이트 테마에 다크 팔레트를 돌려주면 디버그 빌드가 멈춘다.
  - 같은 입력에는 늘 같은 팔레트를 돌려준다. 앱은 화면을 다시 그릴 때마다 테마를 새로 만든다.
- 기기 배경화면 색을 켜면 `input.seedColor` 는 기기 색이다 — 브랜드 색이 필요하면 `AppTheme.brandColor` 를 직접 읽는다.
- 킷 golden 시험은 받은 팔레트로 그리므로 이 함수를 고쳐도 바뀌지 않는다.
  - 글자 역할의 대비를 낮추면 킷 접근성 시험이 실패한다 — 그 화면의 글자가 실제로 안 보인다는 뜻이다.
  - 대비 단계(`input.contrastLevel`)를 버려 고대비 테마에 기본 테마와 같은 팔레트를 돌려주면 `test/app_high_contrast_test.dart` 가 실패한다 — `ColorScheme.fromSeed` 로 다시 만들 때는 `contrastLevel: input.contrastLevel` 을 넘긴다.
- 킷 새 판을 받을 때 이 파일은 내 파일이다 — [킷 업데이트 반영](#킷-업데이트-반영) 의 사용자 소유 표면 표 41행대로 처리한다.

아래 표에서 내 상황에 맞는 견본을 고른다.

| 상황 | 지금 보이는 색(라이트 `primary`) | 견본 |
|---|---|---|
| 브랜드 색을 버튼 색으로 그대로 쓰고 싶다(파랑 `#3182F6`) | `#435E91` — 탁한 파랑 | 1 |
| 브랜드 색이 밝다(노랑 `#F2B134`) | `#7C580D` — 갈색 | 2 |
| 브랜드 색이 무채색이다(검정 `#111111`) | `#006874` — 청록 | 3 |
| 둘째 브랜드 색이 있다 | 둘째 색이 팔레트에 없다 | 4 |
| 고대비 테마는 대비를 지키고 기본 테마만 브랜드 색으로 쓰고 싶다 | 기본 · 고대비 모두 시드에서 다시 계산한 색 | 5 |

견본은 이 파일의 첫 줄 주석 아래를 통째로 바꾸는 내용이다.

**견본 1 — 라이트 테마의 버튼 색을 브랜드 색 그대로 쓴다.**
- 라이트 팔레트의 `primary` 를 브랜드 색으로 바꾸고, 그 위 글자(`onPrimary`)는 흰색 · 검정 가운데 대비가 큰 쪽으로 고른다.
- 다크 팔레트는 받은 그대로 둔다 — 다크 `primary` 까지 브랜드 색으로 바꾸면 어두운 브랜드 색은 다크 바탕 위 글자 대비가 낮아 잘 안 보인다(보라 `#673AB7` 은 2.53).
- 브랜드 색에 따라 라이트 바탕 위 `primary` 글자의 대비가 4.5 보다 낮아진다(파랑 `#3182F6` 은 3.54) — 아래 대비 확인 시험으로 확인한다.

```dart
import 'package:material_ui/material_ui.dart';

import 'app_color_scheme_slot.dart';

/// 라이트 팔레트의 `primary` 를 브랜드 색(시드) 그대로 쓴다.
///
/// - `onPrimary` 는 흰색 · 검정 가운데 브랜드 색과 대비비가 큰 쪽이다 —
///   대비비는 `(밝은 쪽 휘도 + 0.05) / (어두운 쪽 휘도 + 0.05)` 다.
/// - 다크 팔레트는 받은 그대로 둔다 — 어두운 브랜드 색이 다크 바탕 위
///   글자로 쓰여도 잘 보이게 한다.
ColorScheme buildAppColorScheme(AppColorSchemeInput input) {
  if (input.scheme.brightness == Brightness.dark) {
    return input.scheme;
  }
  final brand = input.seedColor;
  final luminance = brand.computeLuminance();
  final whiteText = 1.05 / (luminance + 0.05);
  final blackText = (luminance + 0.05) / 0.05;
  return input.scheme.copyWith(
    primary: brand,
    onPrimary: whiteText > blackText ? Colors.white : Colors.black,
  );
}
```

**견본 2 — 밝은 브랜드 색을 강조 바탕에 쓴다.**
- 노랑 · 주황처럼 밝은 브랜드 색을 강조 바탕(`primaryContainer`)에 그대로 쓰고, 버튼 같은 `primary` 에는 진한 색 `_ink` 를 쓴다.
- 다크 팔레트는 `primary` 를 브랜드 색으로 두고 그 위 글자를 `_ink` 로 쓴다.
- 브랜드 색이 어두우면 받은 팔레트를 그대로 둔다 — `_ink` 는 내 앱의 글자 · 버튼 색으로 바꾼다.

```dart
import 'package:material_ui/material_ui.dart';

import 'app_color_scheme_slot.dart';

/// 진한 색 — 내 앱의 글자 · 버튼 색으로 바꾼다.
const Color _ink = Color(0xFF2B2B2B);

/// 밝은 브랜드 색(노랑 · 주황 같은 색)을 강조 바탕(`primaryContainer`)에 그대로
/// 쓰고, 버튼 같은 `primary` 에는 진한 색(`_ink`)을 쓴다.
///
/// - 브랜드 색이 어두우면 받은 팔레트를 그대로 둔다.
/// - 다크 팔레트는 `primary` 를 브랜드 색으로 두고, 그 위 글자
///   (`onPrimary`)를 진한 색으로 쓴다.
ColorScheme buildAppColorScheme(AppColorSchemeInput input) {
  final brand = input.seedColor;
  if (ThemeData.estimateBrightnessForColor(brand) != Brightness.light) {
    return input.scheme;
  }
  final scheme = input.scheme;
  if (scheme.brightness == Brightness.dark) {
    return scheme.copyWith(primary: brand, onPrimary: _ink);
  }
  return scheme.copyWith(
    primary: _ink,
    onPrimary: Colors.white,
    primaryContainer: brand,
    onPrimaryContainer: _ink,
  );
}
```

**견본 3 — 무채색 브랜드 색으로 무채색 팔레트를 만든다.**
- 기본 색 변형은 검정 · 회색 · 흰색 시드에서도 청록 팔레트를 만들므로, 받은 시드 · 밝기 · 대비로 `monochrome` 색 변형 팔레트를 다시 만든다.
- `monochrome` 팔레트는 시드와 상관없이 무채색이다 — 브랜드 색이 무채색일 때만 쓴다.

```dart
import 'package:material_ui/material_ui.dart';

import 'app_color_scheme_slot.dart';

/// 무채색(검정 · 회색 · 흰색) 브랜드 — 팔레트를 `monochrome` 색 변형으로 다시
/// 만든다.
///
/// - 기본 색 변형은 무채색 시드에서도 색이 든 팔레트(청록)를 만든다.
/// - 받은 시드 · 밝기 · 대비로 다시 만들어 무채색 팔레트를 쓴다.
ColorScheme buildAppColorScheme(AppColorSchemeInput input) =>
    ColorScheme.fromSeed(
      seedColor: input.seedColor,
      brightness: input.scheme.brightness,
      contrastLevel: input.contrastLevel,
      dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
    );
```

**견본 4 — 둘째 브랜드 색을 `tertiary` 계열에 둔다.**
- 둘째 색 `_secondBrand` 로 만든 팔레트의 강조 색 넷을 `tertiary` · `onTertiary` · `tertiaryContainer` · `onTertiaryContainer` 에 넣는다 — `_secondBrand` 는 내 앱의 값으로 바꾼다.
- 킷 화면은 데모 화면의 색 견본 목록 말고는 `tertiary` 계열을 쓰지 않아 그대로이고, 내 화면에서 강조색으로 쓴다.
- 같은 넷을 `secondary` 계열에 두면 홈 화면 공지 바와 토널 버튼(`FilledButton.tonal`)이 둘째 색이 된다.
- `tertiaryFixed` · `tertiaryFixedDim` · `onTertiaryFixed` · `onTertiaryFixedVariant` 는 첫 시드 값이다 — 쓰면 그 넷에 둘째 팔레트 `primaryFixed` · `primaryFixedDim` · `onPrimaryFixed` · `onPrimaryFixedVariant` 도 넣는다.

```dart
import 'package:material_ui/material_ui.dart';

import 'app_color_scheme_slot.dart';

/// 둘째 브랜드 색 — 내 앱의 값으로 바꾼다.
const Color _secondBrand = Color(0xFF00897B);

/// 둘째 브랜드 색으로 만든 팔레트의 강조 색 넷을 `tertiary` 계열에 둔다.
///
/// - 둘째 색 팔레트는 받은 밝기 · 대비 · 색 변형으로 만든다.
/// - 그 팔레트의 `primary` · `onPrimary` · `primaryContainer` ·
///   `onPrimaryContainer` 를 `tertiary` 계열 넷에 넣는다.
ColorScheme buildAppColorScheme(AppColorSchemeInput input) {
  final second = ColorScheme.fromSeed(
    seedColor: _secondBrand,
    brightness: input.scheme.brightness,
    contrastLevel: input.contrastLevel,
    dynamicSchemeVariant: input.dynamicSchemeVariant,
  );
  return input.scheme.copyWith(
    tertiary: second.primary,
    onTertiary: second.onPrimary,
    tertiaryContainer: second.primaryContainer,
    onTertiaryContainer: second.onPrimaryContainer,
  );
}
```

**견본 5 — 고대비 테마는 받은 팔레트를 그대로 둔다.**
- 기본 대비에서는 견본 1 처럼 라이트 `primary` 를 브랜드 색으로 바꾸고, 고대비 테마(`contrastLevel` 1 이상)는 받은 팔레트를 그대로 둔다.
- OS 의 대비 설정을 높인 기기에서는 고대비 팔레트의 글자 대비가 그대로 지켜진다.

```dart
import 'package:material_ui/material_ui.dart';

import 'app_color_scheme_slot.dart';

/// 기본 대비에서만 라이트 팔레트의 `primary` 를 브랜드 색(시드) 그대로 쓴다.
///
/// - 고대비 테마(`contrastLevel` 1 이상)는 받은 팔레트를 그대로 둔다 — 고대비
///   팔레트의 대비를 지킨다.
/// - `onPrimary` 는 흰색 · 검정 가운데 브랜드 색과 대비비가 큰 쪽이다 —
///   대비비는 `(밝은 쪽 휘도 + 0.05) / (어두운 쪽 휘도 + 0.05)` 다.
/// - 다크 팔레트는 받은 그대로 둔다 — 어두운 브랜드 색이 다크 바탕 위
///   글자로 쓰여도 잘 보이게 한다.
ColorScheme buildAppColorScheme(AppColorSchemeInput input) {
  if (input.contrastLevel >= 1) {
    return input.scheme;
  }
  if (input.scheme.brightness == Brightness.dark) {
    return input.scheme;
  }
  final brand = input.seedColor;
  final luminance = brand.computeLuminance();
  final whiteText = 1.05 / (luminance + 0.05);
  final blackText = (luminance + 0.05) / 0.05;
  return input.scheme.copyWith(
    primary: brand,
    onPrimary: whiteText > blackText ? Colors.white : Colors.black,
  );
}
```

**글자 대비를 시험으로 확인한다.**
- 아래 시험을 내 `test/` 에 새 파일로 저장하고 `_brand` 를 config `brandColor` 값으로 바꾼다 — 파일 이름은 아래 명령의 이름을 쓴다.
  - `flutter test` 는 config 를 읽지 않으므로 시드를 시험에 직접 적는다.
- 기본 · 고대비 테마의 라이트 · 다크에서 글자 · 바탕 짝 일곱의 대비가 4.5 이상인지 본다.
  - 4.5 는 일반 글자의 WCAG AA 기준이고, 대비비는 `(밝은 쪽 휘도 + 0.05) / (어두운 쪽 휘도 + 0.05)` 다.

```dart
// 내 앱 팔레트의 글자 대비 확인 — 기본 · 고대비 테마의 라이트 · 다크에서 짝 일곱을 본다.
import 'package:flutter_starter_kit/core/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// 내 브랜드 색 — config 의 `brandColor` 와 같은 값으로 바꾼다.
const Color _brand = Color(0xFF673AB7);

/// 일반 글자의 대비 기준(WCAG AA)이다.
const double _minContrast = 4.5;

/// 두 색의 대비비 `(밝은 쪽 휘도 + 0.05) / (어두운 쪽 휘도 + 0.05)` 를 돌려준다.
double _contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return la > lb ? (la + 0.05) / (lb + 0.05) : (lb + 0.05) / (la + 0.05);
}

void main() {
  final themes = <String, ThemeData>{
    'light': AppTheme.light(seedColor: _brand),
    'dark': AppTheme.dark(seedColor: _brand),
    'light high contrast': AppTheme.light(seedColor: _brand, contrastLevel: 1),
    'dark high contrast': AppTheme.dark(seedColor: _brand, contrastLevel: 1),
  };
  for (final MapEntry(key: name, value: theme) in themes.entries) {
    test('$name — 글자 · 바탕 짝의 대비가 $_minContrast 이상이다', () {
      final s = theme.colorScheme;
      final pairs = <String, (Color, Color)>{
        'onPrimary / primary': (s.onPrimary, s.primary),
        'onPrimaryContainer / primaryContainer': (
          s.onPrimaryContainer,
          s.primaryContainer,
        ),
        'onSecondaryContainer / secondaryContainer': (
          s.onSecondaryContainer,
          s.secondaryContainer,
        ),
        'onTertiaryContainer / tertiaryContainer': (
          s.onTertiaryContainer,
          s.tertiaryContainer,
        ),
        'primary / surface': (s.primary, s.surface),
        'onSurface / surface': (s.onSurface, s.surface),
        'onSurfaceVariant / surface': (s.onSurfaceVariant, s.surface),
      };
      for (final MapEntry(key: pair, value: (fg, bg)) in pairs.entries) {
        expect(
          _contrastRatio(fg, bg),
          greaterThanOrEqualTo(_minContrast),
          reason: '$name 테마의 $pair 대비가 $_minContrast 보다 낮다',
        );
      }
    });
  }
}
```

- 실패하면 메시지의 테마 이름과 짝 이름을 보고 그 역할의 색을 고친다.

```bash
fvm flutter test test/color_contrast_test.dart
```

#### 대비 단계 · 색 변형 · 고대비 테마

`AppTheme.light()` · `AppTheme.dark()` 는 시드 말고도 대비 단계 `contrastLevel` 과 색 변형 `dynamicSchemeVariant` 를 받는다.
- 둘 다 `ColorScheme.fromSeed` 에 그대로 넘어가고, 기본값(`0.0` · `DynamicSchemeVariant.tonalSpot`)이면 지금 팔레트 그대로다.

```dart
theme: AppTheme.light(seedColor: seed, contrastLevel: 0.5),
darkTheme: AppTheme.dark(seedColor: seed, contrastLevel: 0.5),
```

- `contrastLevel` 은 -1.0 ~ 1.0 이다.
  - 0.0 이 기본이고 0.5 는 중간 대비, 1.0 은 높은 대비다. -1.0 쪽으로 낮추면 색 쌍의 대비가 줄어든다.
- `dynamicSchemeVariant` 는 9값 가운데 하나다.
  - `tonalSpot`(기본) · `fidelity` · `monochrome` · `neutral` · `vibrant` · `expressive` · `content` · `rainbow` · `fruitSalad` 이다.
  - `fidelity` 는 팔레트가 시드 색에 가깝다.
- 라이트와 다크에 같은 값을 넘긴다.
  - 시드처럼 두 모드에 다른 값을 넘기면 팔레트가 어긋난다.
- `lib/app.dart` 의 `highContrastTheme:` · `highContrastDarkTheme:` 두 줄은 같은 시드의 대비 1.0 팔레트다.
  - iOS 13 이상 · Android 14(API 34) 이상에서 OS 의 대비 설정을 높이면 앱이 이 두 테마를 쓴다.
  - 테마 줄(`theme:` · `darkTheme:`)에 `copyWith` 를 붙였다면 고대비 두 줄에도 같은 `copyWith` 를 붙인다 — 붙이지 않으면 대비를 높인 기기에서 바꾼 값이 빠진다.
  - 색 역할은 테마 줄의 `copyWith` 대신 [색 역할 직접 정하기](#색-역할-직접-정하기) 에서 한 번 바꾼다 — 기본 · 고대비 테마와 스플래시가 함께 바뀐다.
- `context.appColors` 의 `success` · `warning` · `info` 와 그 `on-` 짝은 대비 단계를 따르지 않는다.
  - 대비를 높인 테마에서도 같은 색이다. 바꾸려면 고대비 두 줄의 `copyWith(extensions:)` 에 3번의 `AppColors` 를 따로 넣는다.

#### 기기 배경화면 색(dynamic color) 켜기

킷은 기기 배경화면 색을 쓰지 않는다 — 쓰려면 `dynamic_color` 패키지를 더해 기기 색을 시드로 넘긴다.

1. **패키지를 더한다.**

   ```bash
   fvm flutter pub add dynamic_color
   ```

2. **`lib/app.dart` 의 `MaterialApp.router(...)` 를 `DynamicColorBuilder` 로 감싸 기기 색을 시드로 넘긴다.**

   ```dart
   return DynamicColorBuilder(
     builder: (ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
       final Color dynamicSeed = lightDynamic?.primary ?? seed;
       return MaterialApp.router(
         theme: AppTheme.light(seedColor: dynamicSeed),
         darkTheme: AppTheme.dark(seedColor: dynamicSeed),
         highContrastTheme: AppTheme.light(seedColor: dynamicSeed, contrastLevel: 1),
         highContrastDarkTheme: AppTheme.dark(seedColor: dynamicSeed, contrastLevel: 1),
         // 나머지 인자는 그대로 둔다.
       );
     },
   );
   ```

   - 파일 맨 위에 `import 'package:dynamic_color/dynamic_color.dart';` 를 더한다.
   - 고대비 테마 두 줄 위의 「소수로 적는다」 주석과 `// ignore: prefer_int_literals` 두 쌍을 지운다.
     - 코드 정리가 감싼 두 줄을 나누면 그 주석이 듣지 않는다. `1.0` 과 함께 남겨 두면 분석이 `prefer_int_literals` 2건으로 실패한다.
   - 킷 테마는 시드 하나에서 팔레트를 다시 만들므로 기기 팔레트와 똑같지는 않다.

- 기기 색은 Android 12 이상에서만 오고, 그 밖의 기기(iOS 포함)에서는 `null` 이라 킷 시드 팔레트를 쓴다.
- 기기 색을 쓰면 `context.appColors.brand` 도 기기 색이 되지만, 알림 색 · `kit` 모드 메일 · 결과 페이지는 config `brandColor` 그대로라 기기 색과 어긋난다.
  - 어긋나지 않게 하려면 이 소절을 쓰지 않고 `brandColor` 를 브랜드 색으로 둔다.
  - [색 역할 직접 정하기](#색-역할-직접-정하기) 의 `input.seedColor` 도 기기 색이다 — 브랜드 색이 필요하면 그 함수에서 `AppTheme.brandColor` 를 직접 읽는다.
- 위젯 시험 · golden 시험 환경에서는 기기 색이 오지 않아 킷 시드로 그린다.
  - 기기 색은 Android 12 이상 기기에서 앱을 실행해 확인한다.

### 2. 타이포그래피 계약 — `context.appTypography` 가 유일한 경로

1. **`AppTheme` 이 등록하는 extension 은 `AppTypography.empty` 다.**
   - 15 필드가 모두 빈 `TextStyle()` 인 **순수 override 레이어**이고, 기하(fontSize / fontWeight / baseline / fontFamily)를 하나도 담지 않는다.
2. **완성된 스타일은 반드시 `context.appTypography` 로 얻는다.**
   - `ThemeX.appTypography` 는 호출 시점에 `AppTypography.fromTextTheme(Theme.of(context).textTheme).merge(등록된 override)` 를 계산한다.
   - 로케일 기하가 적용된 테마 `textTheme` 을 밑바탕으로 사용자 override 를 얹은 **합성 결과**다.
3. **⚠ `Theme.of(context).extension<AppTypography>()` 를 직접 읽지 않는다.**
   - 등록된 값이 `AppTypography.empty` 라 **빈 스타일**이 돌아온다.
   - 크래시도 경고도 없이 글자가 기본값으로 그려져 늦게 발견된다.
4. **override 를 등록하지 않은 기본 상태에서는 `context.appTypography.X` 와 `context.textTheme.X` 가 같은 값이다.**
   - ko/ja 로케일의 dense 기하 (`textBaseline: ideographic`)가 Flutter 의 `ThemeData.localize` 를 거쳐 자동 반영되게 하려는 구조다.
   - 기하를 extension 에 미리 넣어 두면 로케일을 바꿀 때 어긋난다.
5. **글꼴은 `ThemeData(fontFamily:)` 또는 `textTheme` 으로 바꾼다** — extension 을 건드리지 않는다.
   - 등록 레이어에 `fontFamily` 가 있으면 `merge` 단계에서 사용자가 바꾼 글꼴을 다시 덮어쓴다. 등록 레이어를 `empty` 로 두는 까닭이다.
   - 킷이 싣는 앱 글꼴과 바꾸거나 빼는 자리는 [6. 앱 글꼴 바꾸기 · 빼기](#6-앱-글꼴-바꾸기--빼기) 를 본다.

일부 스타일만 바꾸려면 `AppTypography.empty.copyWith(...)` 로 override 를 채워 등록한다.
- `lib/app.dart` 의 `theme:` 줄에서 `AppTheme.light(seedColor: seed)` 뒤에 `copyWith` 를 붙인다(다크도 같은 꼴로 `Brightness.dark` 를 쓴다).

```dart
// 타이포그래피 부분 override — extensions 리스트에 7종을 모두 넣는다.
theme: AppTheme.light(seedColor: seed).copyWith(
  extensions: <ThemeExtension<dynamic>>[
    AppColors.fromBrightness(Brightness.light),
    const AppSpacing(),
    const AppIconSizes(),
    const AppRadius(),
    const AppOpacity(),
    const AppElevation(),
    AppTypography.empty.copyWith(
      bodyMedium: const TextStyle(fontSize: 15, height: 1.5),
      titleLarge: const TextStyle(fontWeight: FontWeight.w700),
    ),
  ],
),
```

`lib/app.dart` 는 extension 파일을 import 하지 않는다.
- 위 코드와 3번의 코드를 넣을 때 파일 맨 위 `import 'core/theme/app_theme.dart';` 옆에 아래 일곱 줄을 더한다.

```dart
import 'core/theme/app_colors.dart';
import 'core/theme/app_elevation.dart';
import 'core/theme/app_icon_sizes.dart';
import 'core/theme/app_opacity.dart';
import 'core/theme/app_radius.dart';
import 'core/theme/app_spacing.dart';
import 'core/theme/app_typography.dart';
```

> ⚠ **`ThemeData.copyWith(extensions:)` 는 기존 extension map 을 통째로 교체한다** (병합하지 않는다).
> - 위 리스트에서 `AppTypography` 만 넘기면 `AppColors` · `AppSpacing` · `AppIconSizes` · `AppRadius` · `AppOpacity` · `AppElevation` 이 **등록에서 사라진다**.
> - `ThemeX` 의 폴백 덕에 크래시는 나지 않지만, `copyWith` 로 조정해 둔 색 · 간격 · 아이콘 크기 · 둥글기 · 투명도 · 그림자 높이 값이 조용히 기본 토큰으로 돌아간다.
> - **항상 일곱 원소를 모두 나열한다.**

`copyWith` 에 넘길 수 있는 인자는 M3 15 스타일과 같은 이름이다 — `displayLarge` / `displayMedium` / `displaySmall` / `headlineLarge` / `headlineMedium` / `headlineSmall` / `titleLarge` / `titleMedium` / `titleSmall` / `bodyLarge` / `bodyMedium` / `bodySmall` / `labelLarge` / `labelMedium` / `labelSmall`.
- 지정하지 않은 속성은 `TextStyle.merge` 로 테마 값이 유지되므로, `fontSize` 만 바꾸고 `fontWeight` 는 테마를 따르는 부분 override 를 할 수 있다.

### 3. 시맨틱 컬러 · 간격 · 둥글기 · 투명도 · elevation 커스터마이징

**`AppColors`** 는 `ColorScheme` 에 없는 앱 고유 시맨틱 컬러 6종 (`success` / `warning` / `info` + 각각의 `onSuccess` / `onWarning` / `onInfo`) 을 담는다.
- `AppColors.fromBrightness(Brightness)` 로 라이트/다크 기본 토큰을 만들고 `copyWith` 로 개별 색만 바꾼다.
- `brand` 는 1번의 브랜드 원색이고, `AppColors.fromBrightness(Brightness)` 는 `brand` 를 넘기지 않으면 config `brandColor` 의 색을 넣는다.

```dart
AppColors.fromBrightness(Brightness.light)
    .copyWith(success: const Color(0xFF00897B));
```

**`AppSpacing`** 은 **4 의 배수 7단계**다(등차 4dp 가 아니다 — `xl` 은 `lg` 의
+8 이다).

| 토큰 | 값 (dp) | 토큰 | 값 (dp) |
|---|---|---|---|
| `xs` | 4 | `xl` | 24 |
| `sm` | 8 | `xxl` | 32 |
| `md` | 12 | `xxxl` | 48 |
| `lg` | 16 | | |

`const AppSpacing()` 이 기본값이고, `const AppSpacing().copyWith(md: 16)` 처럼
개별 단계만 조정한다.

**`AppIconSizes`** 는 아이콘 크기 토큰 6단계다.

| 토큰 | 값 (dp) | 킷이 쓰는 곳 |
|---|---|---|
| `xs` | 16 | 메일 확인 화면 안내 줄 |
| `sm` | 20 | 오류 · 완료 배너 |
| `md` | 24 | 킷 화면은 쓰지 않는다 |
| `lg` | 32 | 데모 환경 카드 |
| `xl` | 48 | 메일 확인 화면 머리 |
| `xxl` | 64 | 404 화면 |

- `md` 24 는 `IconThemeData` 기본 크기와 같은 값이다.
  - `md` 를 바꿔도 `size` 를 생략한 아이콘은 그대로다 — 테마 기본 크기까지 바꾸려면 `ThemeData` 의 `iconTheme` 를 바꾼다.
- `const AppIconSizes().copyWith(sm: 18)` 처럼 개별 단계만 조정한다.

**`AppRadius`** 는 모서리 둥글기 토큰 5단계다 — 값은 Material 3 모양 단계와 같다.

| 토큰 | 값 (dp) | Material 3 이름 | 킷이 쓰는 곳 |
|---|---|---|---|
| `xs` | 4 | extraSmall | 약관 동의 배지 |
| `sm` | 8 | small | 오류 배너 · 안내 상자 |
| `md` | 12 | medium | 킷 화면은 쓰지 않는다 |
| `lg` | 16 | large | 킷 화면은 쓰지 않는다 |
| `xl` | 28 | extraLarge | 아래 시트 위 모서리 |

- 완전히 둥근 모양(알약 꼴)은 토큰 대신 `StadiumBorder` 를 쓴다.
- 모서리는 간격 토큰과 따로다 — `AppSpacing` 을 바꿔도 모서리는 그대로다.

**`AppOpacity`** 는 투명도 토큰이다.

| 토큰 | 값 | 뜻 |
|---|---|---|
| `hover` | 0.08 | Material 3 상태 레이어 — 마우스를 올림 |
| `focus` | 0.1 | Material 3 상태 레이어 — 포커스 |
| `pressed` | 0.1 | Material 3 상태 레이어 — 누르는 중 |
| `dragged` | 0.16 | Material 3 상태 레이어 — 끄는 중 |
| `disabled` | 0.38 | 비활성 글자 · 아이콘 |
| `disabledContainer` | 0.12 | 비활성 바탕 · 외곽선 |
| `scrim` | 0.32 | 킷 가림막(로그인 진행 화면) |
| `inactive` | 0.3 | 킷 비활성 표시(온보딩에서 현재 페이지가 아닌 점) |
| `veilSubtle` | 0.2 | 킷 흐림 — 옅게 |
| `veilMedium` | 0.4 | 킷 흐림 — 보통 |
| `veilStrong` | 0.6 | 킷 흐림 — 짙게 |

- 킷 화면이 쓰는 값은 `scrim` · `inactive` 둘이고, 나머지는 직접 만드는 위젯에 쓰는 값이다 — `hover` ~ `disabledContainer` 는 Material 3 값, 흐림 세 단계는 킷 값이다.
- 흐림(`veilSubtle` · `veilMedium` · `veilStrong`)은 콘텐츠를 보이게 둔 채 뒤로 물릴 때 흰색이나 검정을 섞는 비율(알파 하나)이다.
  - 지도 · 사진을 흐리게 물리는 옵션이나 위젯을 덮는 막처럼 직접 만드는 화면에 쓴다.
  - 색은 쓰는 쪽이 `ColorScheme` 역할에서 고른다 — 흰색은 `colorScheme.surfaceContainerLowest`(밝은 테마는 흰색 · 어두운 테마는 거의 검정이라 바탕 쪽으로 물린다), 검정은 `colorScheme.scrim` 이다.
  - `ColoredBox(color: context.colorScheme.surfaceContainerLowest.withValues(alpha: context.appOpacity.veilMedium))` 처럼 역할 색에 흐림 값을 얹는다.
  - 흰색 · 검정을 `Colors.white` · `Colors.black` 으로 쓰면 위 「무엇에 어떤 토큰을 쓰나」 표의 색 행 가드(`material-colors`)가 화면 코드에서 잡는다.
  - `scrim` 은 모달 뒤를 막는 가림막 한 값이고, 흐림은 콘텐츠를 보이게 둔 채 물리는 세 단계다.
- `const AppOpacity().copyWith(veilMedium: 0.5)` 처럼 개별 값만 조정한다.

**`AppElevation`** 은 그림자 높이 토큰 6단계다 — 값은 Material 3 elevation 단계와 같다.

| 토큰 | 값 (dp) | Material 3 이름 |
|---|---|---|
| `level0` | 0 | `md.sys.elevation.level0` |
| `level1` | 1 | `md.sys.elevation.level1` |
| `level2` | 3 | `md.sys.elevation.level2` |
| `level3` | 6 | `md.sys.elevation.level3` |
| `level4` | 8 | `md.sys.elevation.level4` |
| `level5` | 12 | `md.sys.elevation.level5` |

- 킷 화면은 쓰지 않는다 — 카드 · 버튼 같은 컴포넌트의 기본 elevation 은 각 위젯과 컴포넌트 테마가 갖는다.
- `const AppElevation().copyWith(level1: 2)` 처럼 개별 단계만 조정한다.

여섯 extension(`AppColors` · `AppSpacing` · `AppIconSizes` · `AppRadius` · `AppOpacity` · `AppElevation`) 모두 위 2번의
`extensions:` 리스트에 함께 넣어 등록한다.

- **일곱 extension 은 모든 필드로 `==` / `hashCode` 를 비교한다.**
  - 그래서 `lib/app.dart` 처럼 `build` 안에서 테마를 매번 새로 만들어도 `ThemeData` 가 같다고 판정되고, `copyWith` 로 바꾼 테마도 App 을 다시 그릴 때마다 테마 전환 애니메이션이 다시 돌지 않는다.
  - 직접 extension 을 더 만들 때도 `==` / `hashCode` 를 모든 필드로 구현한다.
- **extension 이 등록되지 않은 테마에서도 일곱 토큰 getter 는 크래시하지 않는다.**
  - `AppTheme` 을 쓰지 않고 자체 `ThemeData` 를 만들거나 위젯 테스트가 맨몸 `MaterialApp()` 을 써도 기본 토큰으로 폴백한다.

### 4. 반응형 breakpoint 계약

Material 3 window size class 5단계다(`lib/core/theme/app_breakpoint.dart`).

| breakpoint | 하한 (dp) | 폭 범위 |
|---|---|---|
| `compact` | 0 | 600 미만 |
| `medium` | 600 | 600 이상 ~ 840 미만 |
| `expanded` | 840 | 840 이상 ~ 1200 미만 |
| `large` | 1200 | 1200 이상 ~ 1600 미만 |
| `extraLarge` | 1600 | 1600 이상 |

- 각 단계는 하한만 갖는다 — `AppBreakpoint.fromWidth(width)` 는 하한이 폭 이하인 마지막 단계다(600dp → `medium` · 599dp → `compact`).
- 킷은 모바일 전용(280~674dp)이라 실제로 만나는 단계는 `compact` 와 `medium` 일부다.
- 킷 화면은 `context.breakpoint` 를 쓰지 않는다 — 내 화면을 폭으로 나눌 때 쓰는 값이다.

컨테이너의 **지역 제약**을 기준으로 분기하려면 `LayoutBuilder` 안에서
`fromWidth` 를 직접 호출한다.

```dart
LayoutBuilder(
  builder: (context, constraints) {
    final bp = AppBreakpoint.fromWidth(constraints.maxWidth);
    return bp == AppBreakpoint.compact ? const _Narrow() : const _Wide();
  },
);
```

이 코드를 쓰는 파일은 `lib/core/theme/app_breakpoint.dart` 를 import 한다.

`context.breakpoint` 는 `MediaQuery.sizeOf(context).width`, 즉 **화면 전체 폭** 기준이다.
- 그래서 bottom sheet, 분할 레이아웃, 패딩된 칼럼 안에서는 실제 가용 폭과 어긋난다 — 640dp 화면 안의 300dp 컨테이너에서 `context.breakpoint` 는 `medium` 이지만 지역 breakpoint 는 `compact` 다.
- 화면 방향은 `context.isLandscape` / `context.isPortrait`(후자는 전자의 부정으로 파생) 로 읽는다.

### 5. 키보드 focus outline (접근성)

`BrandFocusWrapper` (`lib/core/theme/brand_focus_wrapper.dart`) 는 브랜드 규격이 고정된 버튼을 감싸 **키보드 focus 도착 시에만** outline 을 그린다 (WCAG 2.1 SC 2.4.7 Focus Visible, Level AA).
- 소셜 로그인 버튼은 이 wrapper 로 감싸져 있고, 내 버튼에도 같은 wrapper 를 쓸 수 있다(쓰는 파일에서 `lib/core/theme/brand_focus_wrapper.dart` 를 import 한다).

- 생성자는 다음과 같고, `borderRadius` 는 음수를 `assert` 로 거부한다.

  ```dart
  BrandFocusWrapper({
    required Widget child,
    required double borderRadius,
    bool isEnabled = true,
  })
  ```

- **Tab 1회당 버튼 1개다.**
  - wrapper 는 traversal 정지점을 만들지 않는다 — 내부 `Focus` 가 `canRequestFocus: false` + `skipTraversal: true` 라 버튼 앞에 「Enter 가 먹지 않는 죽은 Tab stop」 이 생기지 않는다.
  - `isEnabled: false` 면 `descendantsAreFocusable` 로 자손 focus 진입 자체를 막는다(disabled button).
- **outline 은 키보드 조작에서만 보인다.**
  - 조건은 자손 focus 보유 **그리고** `FocusManager.highlightMode == FocusHighlightMode.traditional` 의 AND 다.
  - 손가락 터치로 들어온 focus, 다이얼로그 닫힘 후 focus 복원, 코드에서 호출한 `requestFocus()` 에서는 그리지 않는다.
  - 입력 수단이 실행 중에 바뀌면 구독한 리스너가 outline 을 다시 계산한다.
- **외관은 hardcode 다** — 2dp solid border, 2dp offset(padding), 라이트 테마는 검정 `Color(0xFF000000)` / 다크 테마는 흰 `Color(0xFFFFFFFF)`, outline 모서리는 `borderRadius + 4`(2dp offset + 2dp border 만큼 바깥에 그려진다).
  - M3 `colorScheme` / `textTheme` 토큰을 읽지 않으므로 `ThemeData` 를 어떻게 바꿔도 focus indicator 가 달라지지 않는다.
  - `ThemeData.focusColor` 나 `colorScheme.primary` 로 바꾸지 않는다 — 테마 tint 로 물들면 outline 과 버튼 배경의 대비가 깨진다.

> ⚠ **wrapper 는 child 제약을 가로 · 세로 각 8dp 잠식한다.**
> - border 2dp + padding 2dp 로 사방 4dp 씩 줄어든다.
> - 부모가 크기를 정하면 **300x48 → child 292x40** 이 되어 브랜드 규정 높이(48dp)와 최소 터치 타겟이 함께 깨진다.
> - **버튼 높이는 wrapper 바깥이 아니라 child 안에서 정한다** — 소셜 로그인 버튼은 child 안의 `SizedBox(height: kBrandButtonHeight)` 로 높이를 정한다.

**a11y 위임:** 감싸는 버튼이 `Semantics(excludeSemantics: true)` 로 자손의 focus 의미론을 막는 경우가 있다.
- 그래서 wrapper 는 `includeSemantics: false` 로 자기 의미론을 숨기는 대신 `Semantics(focusable:, onFocus:)` 를 직접 노출하고, focus 요청을 첫 traversal 자손(실제 버튼의 `InkWell`)에게 넘긴다.
- 스크린리더의 focus 요청이 실제 버튼에 닿는다.

### 6. 앱 글꼴 바꾸기 · 빼기

킷은 앱 글꼴로 Pretendard JP 를 싣고 테마 글꼴(`AppTheme.fontFamily`)로 건다 — 앱 언어 · OS 와 상관없이 한글 · 가나 · 한자 · 영문이 같은 글꼴로 그려진다.
- 파일은 `assets/fonts/pretendard-jp/PretendardJPVariable.ttf` 이고 앱 크기가 약 13.1MB(압축 약 6.9MB) 늘어난다.
- 소셜 로그인 버튼 라벨은 이 글꼴을 쓰지 않는다 — Android 는 Roboto, iOS 는 시스템 글꼴로 그리고 한글 · 가나는 기기 글꼴로 넘긴다.
- 키보드 · 알림 · 시스템 권한 창처럼 OS 가 그리는 화면은 이 글꼴과 상관없다.
- 한글 · 가나 · 한자가 없는 글꼴로 바꾸면 그 글자는 기기 글꼴로 그려져 기기 · 앱 언어마다 모양이 달라진다.

다른 글꼴로 바꾸거나 빼려면 아래 자리를 함께 고친다.

1. **글꼴 디렉터리를 바꾸거나 지운다.**
   - 바꾸려면 `assets/fonts/` 아래에 내 글꼴 디렉터리(글꼴 파일 · 라이선스 파일 · 출처 README)를 만들어 `git add` 하고 `git rm -r assets/fonts/pretendard-jp` 로 킷 글꼴을 지운다.
   - 빼려면 `git rm -r assets/fonts/pretendard-jp` 만 한다. 시험이 git 이 추적하는 파일 목록을 보므로 `git add` · `git rm` 으로 바꾼다.
2. **`pubspec.yaml` 의 `flutter:` → `fonts:` 에서 `PretendardJP` family 블록을 고치거나 지운다.**
   - 바꾸려면 `- family: PretendardJP` 를 내 family 이름으로, 그 아래 `- asset:` 경로를 내 글꼴 파일 경로로 고친다. 가변 글꼴이면 `weight:` 줄 없이 쓴다.
   - 빼려면 블록 세 줄(`- family: PretendardJP` · `fonts:` · `- asset: assets/fonts/pretendard-jp/PretendardJPVariable.ttf`)과 그 위 주석 세 줄을 지운다.
3. **`lib/core/theme/app_theme.dart` 의 `AppTheme.fontFamily` 를 고치거나 지운다.**
   - 바꾸려면 `static const String fontFamily = 'PretendardJP';` 의 값을 내 family 이름으로 고친다.
   - 빼려면 그 상수와 doc 주석, `light()` · `dark()` 의 `ThemeData(...)` 안 `fontFamily: fontFamily` 인자, `[fontFamily] 를 테마 글꼴로 건다.` doc 주석 줄 셋을 지운다. 앱 글자가 기기 기본 글꼴로 돌아간다.
4. **`LICENSE` 제3자 자산 절의 `assets/fonts/pretendard-jp/OFL.txt` 줄을 내 라이선스 파일 줄로 바꾸거나 지운다.**
   - 목록은 경로 알파벳 순이다.
5. **시험의 글꼴 값을 고친다.**
   - 바꾸려면 `test/helpers/app_font.dart` 의 `kAppFontAssetPath` 와 `test/core/theme/app_font_test.dart` 맨 위 값(family 이름 · 파일 크기 · sha256 · 라이선스 파일 경로 · 크기 · sha256)을 내 파일 값으로 고친다.
   - 크기는 `wc -c`, sha256 은 `shasum -a 256` 으로 잰다.
   - 빼려면 그 두 파일을 지우고, `test/features/settings/presentation/settings_golden_harness.dart` · `test/features/auth/presentation/auth_surfaces_golden_test.dart` 의 `await loadAppFont();` 줄과 `import '../../../helpers/app_font.dart';` 줄을 지운다.
   - 라이선스 파일 수가 바뀌면 `test/release/public_artifacts_test.dart` 의 `expect(listed.length, 10, …)` 의 `10` 을 `LICENSE` 제3자 절 목록 줄 수에 맞춘다.
   - 내 화면 golden 하네스를 만들었다면 그 하네스도 `loadAppFont()` 를 부른다(빼면 그 호출을 지운다).
   - 고친 뒤 `fvm dart format lib test` 로 Dart 파일을 정리한다. import 줄을 지운 자리의 빈 줄과 경로 길이가 바뀐 줄을 포매터가 맞춘다.
6. **화면 golden 을 다시 만든다.**

   ```bash
   fvm flutter test --update-goldens \
     test/features/auth/presentation/auth_surfaces_golden_test.dart \
     test/features/home/home_announcement_golden_test.dart \
     test/features/not_found/not_found_screen_golden_test.dart \
     test/features/settings/presentation/account_screen_golden_test.dart \
     test/features/settings/presentation/settings_screen_golden_test.dart \
     test/features/settings/presentation/withdrawal_disconnect_golden_test.dart \
     test/shared/widgets/error_fallback_golden_test.dart
   ```

   - 소셜 버튼 golden(`test/features/auth/presentation/_widgets/branded_social_button_golden_test.dart`)은 글꼴과 상관없어 다시 만들지 않는다.
   - 다시 만든 그림은 이 절 「확인 방법」 의 golden 안내대로 눈으로 본 뒤 커밋한다.
7. **분석과 시험을 돌리고 앱에서 글꼴을 확인한다.**
   - `fvm flutter analyze` 와 `fvm flutter test` 가 통과하는지 본다.
   - 앱을 다시 빌드해 앱 언어를 일본어로 바꾼 뒤 설정 화면 「言語」 행의 선택창에서 「한국어」 가 바꾼 글꼴로 그려지는지 본다.

### 7. 컴포넌트 모양 — 아래 시트 · 삭제 버튼 · 큰 버튼 높이

버튼 높이 · 시트 모서리 같은 컴포넌트 기본값은 Flutter 위젯이 Material 3 값으로 갖고 있고, 킷은 Material 3 와 다르게 정한 것만 아래 자리에 둔다.
- 위 1 ~ 6번 토큰은 앱 전체가 함께 쓰는 값이고, 컴포넌트 하나의 기본 모양을 바꾸는 자리는 `ThemeData` 의 컴포넌트 테마다.
- 버튼 · 구분선 · 진행 표시는 Material 3 기본값(버튼 높이 40 · 구분선 굵기 1 · `outlineVariant` · 진행 표시 굵기 4)을 쓴다. 버튼 · 스플래시 안 작은 진행 표시는 굵기 2 를 쓴다.

| 자리 | 킷 값 | 고칠 곳 |
|---|---|---|
| 아래 시트 | 손잡이를 켠다 · 위 모서리 `AppRadius` 의 `xl`(28) · 배경은 Material 3 기본 `surfaceContainerLow` | `lib/core/theme/app_theme.dart` 의 `bottomSheetTheme` |
| 삭제 · 로그아웃 · 탈퇴 버튼 | 글자 또는 `FilledButton` 바탕이 `error` | `lib/core/theme/app_button_styles.dart` |
| 큰 버튼 높이 | 48 — Material 3 버튼 기본 높이는 40 · 소셜 로그인 버튼과 같은 높이 | `lib/features/auth/presentation/_widgets/primary_cta.dart` 의 `kPrimaryCtaHeight` |
| 작은 진행 표시 | 굵기 2 · 크기는 `context.appIconSizes` 를 넘긴다 · Material 3 기본 굵기는 4 | `lib/shared/widgets/small_progress_indicator.dart` 의 `SmallProgressIndicator` |

1. **아래 시트는 `showModalBottomSheet` 에 모양 인자 없이 연다.**
   - 손잡이 · 위 모서리 · 배경은 `bottomSheetTheme` 를 따른다. 시트 하나만 다르게 하려면 그 호출에 `shape:` · `backgroundColor:` 를 넘긴다.
2. **되돌리기 어려운 동작의 버튼은 `style:` 에 `context.colorScheme.destructiveTextButtonStyle` 처럼 버튼 종류에 맞는 도우미를 넘긴다.**
   - `FilledButton` 은 `destructiveFilledButtonStyle`, `OutlinedButton` 은 `destructiveOutlinedButtonStyle` 이고 `lib/core/theme/app_button_styles.dart` 를 import 한다.
3. **`PrimaryCta` 와 나란히 서는 버튼은 `SizedBox(height: kPrimaryCtaHeight)` 로 감싼다.**
   - 나머지 버튼은 Material 3 기본 높이 40 이고, 탭 영역은 높이와 상관없이 48 이다.
4. **띠 아래에 선만 그으려면 `Divider` 대신 `Container` 의 `decoration: BoxDecoration(border: Border(bottom: Divider.createBorderSide(context)))` 로 감싼다.**
   - 선 굵기 · 색은 구분선 테마를 따르고, 선 두께만큼 높이가 늘어 내용과 겹치지 않는다.

- `copyWith(extensions:)` 로 `AppRadius` 의 `xl` 을 바꿔도 아래 시트 모서리는 그대로다 — 시트까지 바꾸려면 `lib/core/theme/app_radius.dart` 의 기본값을 고치거나 `bottomSheetTheme` 도 함께 바꾼다.
- 자체 `ThemeData` 를 쓰면 `AppTheme` 의 `bottomSheetTheme` 를 함께 옮긴다 — 없으면 킷 시트에 손잡이가 그려지지 않는다.

### 8. 호환 장치 — `flutter/material.dart` 를 쓰는 외부 패키지

킷은 화면을 `package:material_ui` 로 그리고, 아직 `package:flutter/material.dart` 를 쓰는 외부 패키지를 위해 `lib/app.dart` 맨 바깥에 호환 장치 `LegacyMaterialBridge`(`lib/shared/widgets/legacy_material_bridge.dart`)를 둔다.
- 그 패키지의 위젯도 앱의 색 · 글꼴 · 기본 문구(「취소」 · 「복사」 등)로 그려진다 — 패키지를 더할 때 내 화면에서 할 일은 없다.
- 컴포넌트 테마(`cardTheme` 등)와 킷의 토큰(`context.appColors` 등)은 그 패키지에 전달되지 않는다.

**패키지의 위젯이 오류를 내면**

- `No Material widget found` → 그 위젯만 `flutter/material.dart` 의 `Material(type: MaterialType.transparency)` 로 감싼다.
  - `InkWell` · `ListTile` · `TextField` 가 그렇다. release 빌드의 `InkWell` 은 누르는 순간 오류가 난다.
- `No ScaffoldMessenger widget found` 처럼 `Scaffold` · `ScaffoldMessenger` 를 찾는 오류 → 감싸서 풀 수 없다.
  - 패키지를 `material_ui` 를 쓰는 판으로 올린다.

**그 패키지를 그리는 시험**

- 시험의 `MaterialApp` 에도 `builder: (context, child) => LegacyMaterialBridge(child: child!)` 를 넣는다.
- 패키지의 위젯을 타입으로 찾을 때는 `flutter/material.dart` 의 타입으로 찾는다 — `material_ui` 의 같은 이름으로는 찾지 못한다.

**빼기** — 앱이 쓰는 패키지가 모두 `material_ui` 로 옮기면 지운다.

- `lib/app.dart` 의 `LegacyMaterialBridge(` 한 겹과 import 를 지운다.
  - 내 시험의 `builder` 에 넣은 것도 함께 지운다.
- `lib/shared/widgets/legacy_material_bridge.dart` 와 `test/shared/widgets/legacy_material_bridge_test.dart` 를 지운다.

### 확인 방법

- 앱을 다시 빌드해 실행한다.
  - 설정 「일반」 묶음의 테마 행에서 라이트 · 다크를 바꿔 가며 바꾼 색 · 글자 · 간격이 두 모드에 모두 맞는지 본다.

  ```bash
  fvm flutter run --flavor dev --dart-define-from-file=config/dev.json
  ```

- 토큰 시험을 돌린다.
  - 기본값을 바꿨다면 그 값을 단언하는 시험도 함께 고친다.

  ```bash
  fvm flutter test test/core/theme
  ```

- 전체 시험을 돌린다(`fvm flutter test`).
  - 화면 golden 시험은 `AppTheme.light()` / `AppTheme.dark()` 의 기본 시드로 그리므로, config 의 `brandColor` 만 바꿨으면 golden 이 바뀌지 않는다.
  - `lib/core/theme/` 의 상수 · 기본 토큰을 바꿨으면 화면 golden 이 실패한다 — 테스트 파일 옆 `failures/` 의 비교 이미지를 보고, 의도한 변화일 때만 실패한 golden 시험 파일 하나를 대상으로 `fvm flutter test --update-goldens <파일>` 로 기준 이미지를 다시 만든다.
  - 다시 만든 기준 이미지는 눈으로 확인한 뒤 커밋한다 ([테스트 돌리기](#테스트-돌리기)).
- `BrandFocusWrapper` 로 감싼 버튼을 바꿨다면 실제 기기에서 세 가지를 본다 — 위젯
  시험이 외부 키보드 · 스크린리더 동작을 모두 대신하지 못한다.
  1. 외부 키보드 Tab 1회당 버튼 1개씩 이동하고, Tab 직후 Enter 로 바로 동작한다
     (중간에 아무 반응 없는 정지점이 끼지 않는다).
  2. TalkBack / VoiceOver 스와이프로 각 버튼에 닿고 더블탭으로 동작한다.
  3. 손가락으로 터치한 뒤에는 outline 이 보이지 않는다.

### 문제 해결

- **글자가 기본 스타일로 나온다.**
  - `Theme.of(context).extension<AppTypography>()` 를 직접 읽으면 등록된 `AppTypography.empty` 의 빈 스타일이 돌아온다.
  - 완성된 스타일은 `context.appTypography` 로만 얻는다.
- **`copyWith` 로 바꾼 색 · 간격 · 둥글기 · 투명도 · 그림자 높이가 기본값으로 돌아갔다.**
  - `copyWith(extensions:)` 는 map 을 통째로 교체하므로 `AppColors` · `AppTypography` · `AppSpacing` · `AppIconSizes` · `AppRadius` · `AppOpacity` · `AppElevation` 일곱을 항상 함께 나열한다.
- **디자인 리터럴 가드 시험이 실패한다.**
  - 실패 줄의 가드 이름으로 위 「무엇에 어떤 토큰을 쓰나」 표의 행을 찾아 「쓰는 것」 열의 값으로 바꾼다.
  - 한 컴포넌트만의 치수라면 바로 윗줄에 `// design-literal: <이유>` 를 달고 `test/core/theme/design_literal_scan_test.dart` 의 `_designLiteralMarkerCount` 를 하나 올린다.
- **`BrandFocusWrapper` 로 감싼 버튼이 8dp 작아졌다.**
  - 부모가 wrapper 의 크기를 정했다.
  - border 2dp + padding 2dp 가 사방 4dp 를 먹으므로 규격 크기는 child 안에서 정한다.
- **라이트와 다크의 팔레트가 어긋난다.**
  - `AppTheme.light()` 와 `AppTheme.dark()` 에 서로 다른 `seedColor` 를 넘겼다.
  - 두 줄에 같은 시드를 넘긴다.
- **`brandColor` 를 바꿨는데 앱 색이 보라색이다.**
  - 값이 `#RRGGBB` 형식이 아니면 `AppTheme.seedColor` 로 칠한다.
  - 형식을 고친 뒤 앱을 다시 빌드한다.
- **`brandColor` 를 넣었는데 버튼 색이 그 색이 아니다(노랑은 갈색 · 검정은 청록).**
  - 버튼 · 스위치 같은 Material 위젯은 `brandColor` 가 아니라 시드에서 다시 계산한 팔레트의 `primary` 로 칠한다.
  - 그 색을 직접 정하려면 [색 역할 직접 정하기](#색-역할-직접-정하기) 의 견본을 `lib/core/theme/app_color_scheme.dart` 에 넣는다.
- **화면 golden 의 글자가 네모 상자로 그려진다.**
  - 테마가 쓰는 글꼴을 golden 하네스가 올리지 않으면 flutter 시험 환경은 그 글자를 상자로 그린다.
  - 두 하네스가 `loadAppFont()` 를 부르는지, `kAppFontAssetPath` 가 `pubspec.yaml` 의 asset 경로와 같은지 본다.

### 되돌리기

- 커밋하기 전의 코드 변경은 `git checkout -- lib/app.dart lib/core/theme/` 로 되돌린다.
  - 다시 만든 golden 기준 이미지도 같은 꼴로 그 `goldens/` 디렉터리를 되돌린다.
- `brandColor` 는 example 값 `#673AB7` 로 되돌리고 앱을 다시 빌드한다(`kit` 모드면
  [발송 모드 절](#인증-메일-발송-모드-켜고-끄기) 「켜기」 ④ · ⑥ 도 다시 한다).
- 킷 새 판을 받을 때 `lib/core/theme/` 토큰은 내 값으로 남기고, `app_theme.dart` 의 색 역할 자리 배선과 `app_color_scheme_slot.dart` 의 충돌은
  [킷 업데이트 반영](#킷-업데이트-반영) 의 사용자 소유 표면 표 21행대로 처리한다.

## 한국어 문구 줄바꿈

여러 줄로 감길 수 있는 한국어 문구를 그릴 때 보는 절이다. `Text` 는 「…길게 누르세 / 요」 처럼 낱말 가운데서 줄을 바꾸고, `KeepHangulWordsText` 로 그리면 한글이 든 어절 안에서는 줄을 바꾸지 않는다.

### 단계

1. 화면 파일에 감싸개 import 한 줄을 더하고 `Text(` 를 `KeepHangulWordsText(` 로 바꾼다.
   - import 경로는 `lib/features/<기능>/presentation/` 아래 파일 기준이다.
   - 인자는 그대로 둔다 — 감싸개는 `key` 와, `Text` 와 같은 이름의 `style` · `textAlign` · `softWrap` · `overflow` · `maxLines` · `semanticsLabel` · `textScaler` 를 받는다.
   - 그 밖의 인자(`strutStyle` · `textDirection` · `locale` 등)를 쓰는 자리는 감싸개로 바꾸지 않는다.
   - 글 일부만 다른 글꼴인 `Text.rich(TextSpan(…))` 는 `KeepHangulWordsText.rich(TextSpan(…))` 로 바꾸고, 조각에는 글자 · `style` 만 둔다.
   - `KeepHangulWordsText.rich` 는 `const` 로 만들 수 없다 — 바꾼 자리와 그 자리를 감싼 `const` 는 떼고, `fvm dart fix --apply` 로 `const` 를 붙일 수 있는 나머지 자리에 다시 붙인다.
   - 탭 링크 · 위젯 조각 · 조각별 낭독 문구가 있는 `Text.rich` 는 그대로 둔다 — 감싸개에 넘기면 개발 · 시험 중에는 멈추고, 출시 앱에서는 받은 조각 그대로 `Text.rich` 로 그린다.

   ```dart
   import '../../../shared/widgets/keep_hangul_words_text.dart';

   // 바꾸기 전
   Center(child: Text(l10n.memoEmpty))

   // 바꾼 뒤
   Center(child: KeepHangulWordsText(l10n.memoEmpty))
   ```

   ```dart
   import '../../../core/theme/theme_extensions.dart';
   import '../../../shared/widgets/keep_hangul_words_text.dart';

   // 굵게 그릴 조각의 글꼴은 테마 토큰으로 정한다
   final matchStyle = context.appTypography.titleSmall;

   // 바꾸기 전
   return Text.rich(
     TextSpan(
       children: [
         TextSpan(text: before),
         TextSpan(text: match, style: matchStyle),
         TextSpan(text: after),
       ],
     ),
     maxLines: 2,
     overflow: TextOverflow.ellipsis,
   );

   // 바꾼 뒤
   return KeepHangulWordsText.rich(
     TextSpan(
       children: [
         TextSpan(text: before),
         TextSpan(text: match, style: matchStyle),
         TextSpan(text: after),
       ],
     ),
     maxLines: 2,
     overflow: TextOverflow.ellipsis,
   );
   ```

2. 여러 줄이 될 수 있는 본문 · 안내 · 오류 배너 · 대화상자 · 스낵바 · `ListTile` 부제 · 버튼 라벨에 건다.
   - 한 줄로 그리는 자리에는 걸지 않는다 — `AppBar` 제목, `maxLines: 1` · `softWrap: false` 인 `Text`, 입력칸의 `errorText` · `labelText` · `hintText` · `helperText` 다.
   - `Tooltip.message` 처럼 `String` 만 받는 자리에는 감싸개를 쓸 수 없다 — 문자열을 돌려주는 함수는 제공하지 않는다.
   - 킷 화면의 여러 줄 한국어 문구는 이미 감싸개로 그린다 — 홈 본문(`home_body.dart`)처럼 내가 바꾸는 화면 파일의 문구는 킷이 감싸지 않으므로 이 단계대로 직접 감싼다.
3. 감싸개가 묶는 단위를 확인한다.
   - 공백으로 나뉜 덩어리 가운데 한글이 든 어절을 한 단위로 묶어, 줄이 모자라면 어절째 다음 줄로 넘긴다.
   - 감싸개 소스(`lib/shared/widgets/keep_hangul_words_text.dart`)의 `_isCjkNonHangul` 범위 목록에 든 글자(CJK 문장부호 · 가나 · 한자 · 전각 기호 가운데 일부)와 맞닿은 경계는 묶지 않고 원래 줄바꿈을 따른다 — 같은 범주라도 목록 밖 글자는 어절 안에서 묶인다.
   - 공백 없는 긴 덩어리가 한 줄보다 넓으면 그 안에서 글자 단위로 줄을 바꿔 넘치지 않는다.
   - 이때 줄을 바꾸는 자리는 부호를 가리지 않아 닫는 부호(「?」 · 「)」 등)가 줄 맨 앞에, 여는 괄호가 줄 끝에 올 수 있고, `Text` 로 그리면 이 꼴이 없다. 어절이 한 줄보다 넓을 때만 생기며, 아주 큰 글자나 대화상자 제목 같은 좁은 자리에서 그렇게 된다.
   - 일본어 · 영어 문구는 한글이 없으므로 `Text` 와 같다 — 그 화면에 들어온 한글 값(사용자 이름 등)만 어절 단위로 묶인다.
   - 스크린 리더는 원문을 읽는다 — `semanticsLabel` 을 주면 그 값을 읽는다.
   - 문구 원문(ARB)은 바꾸지 않는다.
   - `SelectionArea` 로 감싸 복사하면 보이지 않는 이음 문자가 함께 복사된다 — 복사할 문구는 감싸개 대신 `Text` 로 그린다.
4. 시험에서 감싸개로 그린 한국어 문구는 `test/helpers/keep_hangul_words_finder.dart` 의 `findKeepHangulWordsText('원문')` 으로 찾는다.
   - `find.text` 가 감싸개 문구를 찾는지는 문구마다 다르다 — 까닭은 그 파일의 머리 주석에 있다.
   - 한글이 든 어절 안의 부분 문자열을 찾던 `find.textContaining('…')` 은 `findKeepHangulWordsTextContaining('…')` 으로 바꾼다.
   - 부재 단언(`findsNothing`)도 두 helper 로 바꾼다.
   - 한글이 없는 문구에서 두 helper 는 `find.text` · `find.textContaining` 과 같은 개수를 찾는다 — 다만 감싸개 안 문구는 안쪽 `Text` 대신 감싸개 위젯을 돌려주므로 `tester.widget<KeepHangulWordsText>` 로 읽는다.
   - `tester.widget<Text>` 로 읽던 곳은 `tester.widget<KeepHangulWordsText>` 로 읽는다.
   - `KeepHangulWordsText.rich` 로 그린 문구도 조각 글자를 이어 붙인 원문으로 찾는다.

   ```dart
   // 바꾸기 전
   expect(find.text('아직 메모가 없어요.'), findsOneWidget);
   final Text empty = tester.widget<Text>(find.text('아직 메모가 없어요.'));

   // 바꾼 뒤
   expect(findKeepHangulWordsText('아직 메모가 없어요.'), findsOneWidget);
   final KeepHangulWordsText empty = tester.widget<KeepHangulWordsText>(
     findKeepHangulWordsText('아직 메모가 없어요.'),
   );
   ```

### 확인 방법

- 좁은 폭(280dp) 기기나 에뮬레이터에서 기기 글자 크기를 가장 크게 두고 그 화면을 연다.
  - 어절 끝 음절 하나만 다음 줄로 넘어간 줄이 없어야 한다.
- 시험을 돌린다.

  ```bash
  fvm flutter test --no-pub
  ```

### 문제 해결

- **`find.text` 가 0개를 찾는다.**
  - 감싸개로 그린 한국어 문구다.
  - 「단계」 4 대로 `findKeepHangulWordsText` 로 찾는다.
- **시험이 `type 'KeepHangulWordsText' is not a subtype of type 'Text'` 로 실패한다.**
  - `as Text` · `tester.widget<Text>` 로 읽는 대상을 `KeepHangulWordsText` 로 바꾼다.
  - 감싸개는 문구 언어와 무관하게 위젯 타입이 `Text` 가 아니므로 한글이 없는 영어 문구 시험에서도 난다.
- **시험이 `type 'RenderSemanticsAnnotations' is not a subtype of type 'RenderParagraph' in type cast` 로 실패한다.**
  - 한글이 든 감싸개 문구를 `tester.renderObject<RenderParagraph>(<감싸개 finder>)` 로 읽었다 — 감싸개의 첫 render object 는 낭독 문구를 다는 `Semantics` 쪽이다.
  - `find.descendant(of: <감싸개 finder>, matching: find.byType(RichText))` 로 찾아 읽는다.
- **`whereType<Text>()` 로 모은 목록이 비어 있다.**
  - 감싸개는 `Text` 가 아니어서 오류 없이 걸러진다 — 기대 목록이 빈 시험은 늘 통과한다.
  - `whereType<KeepHangulWordsText>()` 로 바꾸고 원문은 `.data` 로 읽는다.
- **시험이 `KeepHangulWordsText.rich 가 처리하지 않는 조각이 있다.` 로 멈춘다.**
  - 조각에 글자 · `style` 밖의 항목이 있다 — 메시지가 그 조각의 위치와 항목 이름을 알린다.
  - 「단계」 1 대로 그 글은 `Text.rich` 로 그린다.

- **golden 시험이 실패한다.**
  - 감싸개를 건 문구의 줄 위치가 바뀌었다.
  - 바뀐 그림에서 어절 단위로 줄이 바뀌었는지 보고, 줄 위치가 바뀐 golden 의 시험 파일만 `--update-goldens` 로 다시 찍는다.

  ```bash
  fvm flutter test --no-pub --update-goldens test/features/<기능>/<시험 파일>
  ```

- **직접 만든 줄바꿈 helper 가 있다.**
  - 한글 음절 사이에 보이지 않는 이음 문자를 넣는 문자열 helper 를 `Text(helper(문구), semanticsLabel: 문구)` 로 쓰던 곳은 `KeepHangulWordsText(문구)` 한 줄로 바꾸고 helper 를 지운다.
  - 감싸개는 한글이 든 어절 전체(한글 ↔ 라틴 · 숫자 · 괄호 경계 포함)를 묶어 그 helper 와 줄바꿈 자리가 다르고, 문자열을 돌려주는 함수는 제공하지 않는다.

### 되돌리기

- `KeepHangulWordsText(` 를 `Text(` 로 되돌리고 감싸개 import 를 지운다.
  - `KeepHangulWordsText.rich(` 로 바꾼 곳은 `Text.rich(` 로 되돌린다.
- 시험의 `findKeepHangulWordsText` 를 `find.text` 로, `findKeepHangulWordsTextContaining` 을 `find.textContaining` 으로 되돌린다.
  - `tester.widget<KeepHangulWordsText>` 로 읽던 곳도 `tester.widget<Text>` 로 되돌린다.

## 앱 아이콘 바꾸기

홈 화면 · 앱 목록의 앱 아이콘과 로그인 수단 콘솔에 올리는 아이콘은 설정 위저드의 「앱 아이콘」 단계가 원본 이미지 하나로 함께 만든다.
- 바꾸려면 `./setup.sh --app-icon` 을 실행한다([위저드 실행](setup.md#위저드-실행) 의 「앱 아이콘 단계」).
- 이 절은 위저드 밖에서 하는 일이다.

**전제:**

- 정사각 · 1024x1024 이상 원본 이미지가 있다 — 투명 로고면 위저드가 배경색을 묻는다.
- 홈 화면 아이콘 파일에 커밋하지 않은 변경이 없고, 그 자리에 git 이 추적하지 않는 파일(gitignored 포함)이 없다.

### 단계

1. 원본 이미지를 준비한다.
2. `./setup.sh --app-icon` 을 실행한다.
   - 위저드가 묻는 것은 [위저드 실행](setup.md#위저드-실행) 의 「앱 아이콘 단계」 에 있다.
3. 끝 요약의 커밋 명령으로 바뀐 아이콘 파일과 새 adaptive 파일을 커밋한다.
   - 커밋 명령에는 아이콘 파일만 든다 — 그 밖의 미커밋 추적 파일은 끝 요약이 수만 알리고 커밋 명령에 넣지 않는다.
4. 앱을 다시 빌드해 기기에 설치한다.

   ```bash
   fvm flutter run --flavor dev --dart-define-from-file=config/dev.json
   ```

5. 위저드의 「만든 앱 아이콘」 표 아래에 `콘솔 아이콘이 바뀌었습니다 — 각 콘솔에 다시 올리세요` 가 나왔으면 그 줄 앞에 이름이 보이는 수단의 콘솔에 새 아이콘을 다시 올린다.
   - 올리는 곳은 [로그인 수단 켜기](setup.md#로그인-수단-켜기) 의 수단별 절에 있다.

**Apple 로그인 화면의 아이콘.**
- Apple 로 로그인 동의 화면은 Services ID 의 primary App ID 로 정한 앱의 App Icon 을 보인다([Apple 로그인 켜기](setup.md#apple-로그인-켜기)).

### 확인 방법

- 파일 크기 · 알파 채널을 본다.
  - iOS 1024 아이콘은 `1024` · `hasAlpha: no` 여야 한다.

  ```bash
  sips -g pixelWidth -g pixelHeight -g hasAlpha ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png
  ```

- 기기의 홈 화면 · 앱 목록에서 아이콘을 본다.
  - Android 8 이상은 런처가 아이콘을 원 · 둥근 사각형 등으로 잘라 보인다.

### 문제 해결

- **홈 화면에 예전 아이콘이 남아 있다.**
  - 기기가 아이콘을 캐시한다.
  - 앱을 지우고 다시 설치한다.
- **위저드가 「아이콘 파일 자리나 그 폴더가 링크」 로 멈춘다.**
  - 위저드가 보인 경로의 링크를 지우고 그 자리에 링크가 가리키던 파일 · 폴더를 복사해 둔 뒤 다시 실행한다.
  - 다시 실행이 다른 까닭으로 멈추면 그 까닭의 항목을 따른다 — 「커밋하지 않은 변경」 이면 되돌리지 말고 커밋한다(되돌리면 링크가 돌아온다).
- **위저드가 「커밋하지 않은 변경」 으로 멈춘다.**
  - 위저드가 보인 경로의 파일을 커밋하거나 되돌린 뒤 다시 실행한다 — 홈 화면 아이콘 파일은 아래 「되돌리기」 로 되돌린다.
- **위저드가 「git 이 추적하지 않는 아이콘 파일」 로 멈춘다.**
  - 위저드가 보인 경로의 파일을 저장소 밖으로 옮기거나 지운 뒤 다시 실행한다 — 덮어쓰면 git 으로 되살릴 수 없는 파일이다.
- **위저드가 「같은 이름의 아이콘 리소스」 로 멈춘다.**
  - 위저드가 보인 경로의 파일을 옮기거나 지운다 — 이 단계가 쓰는 아이콘 리소스와 같은 이름을 정의하는 파일이다([위저드 실행](setup.md#위저드-실행) 의 「앱 아이콘 단계」).
- **App Store 업로드가 큰 앱 아이콘 오류로 거절된다.**
  - iOS 1024 아이콘에 알파 채널이 있다.
  - `./setup.sh --app-icon` 으로 아이콘을 다시 만든다.

### 되돌리기

- 커밋하기 전이면 아래 명령으로 아이콘 파일을 마지막 커밋 상태로 되돌리고 위저드가 새로 만든 파일 7개를 지운다.

  ```bash
  git checkout -- ios/Runner/Assets.xcassets/AppIcon.appiconset/ android/app/src/main/res/mipmap-*/ic_launcher.png
  rm -f android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml android/app/src/main/res/mipmap-*/ic_launcher_foreground.png android/app/src/main/res/values/ic_launcher_background.xml
  ```

  - 아이콘을 아직 커밋한 적이 없으면 마지막 커밋 상태가 킷 기본 아이콘이다.
  - 폴더째 지우지 않는다 — `mipmap-anydpi-v26` 에 둔 다른 파일을 남기고, 빈 폴더는 git 이 보지 않는다.
  - adaptive 파일을 이미 커밋했다면 지우지 말고 그 파일도 `git checkout --` 로 되돌린다.
- 킷 새 판을 받을 때 앱 아이콘 파일은 내 파일이다 — [킷 업데이트 반영](#킷-업데이트-반영) 의 사용자 소유 표면 표 16행대로 충돌이 나면 `git checkout --ours -- <파일>` 로 내 파일을 남긴다.

## 스플래시 바꾸기

앱을 켤 때 보이는 두 화면 — 네이티브 스플래시(OS 가 그리는 첫 화면)와 Flutter 스플래시(로고 · 진행 표시 · 준비 문구) — 를 함께 내 것으로 바꾸는 절차다.
- 두 화면은 기기의 라이트 · 다크 설정을 따라 같은 배경색 · 같은 로고를 같은 자리 · 같은 크기로 보인다. 앱 설정의 테마는 홈 화면부터 적용된다.
- 두 화면 사이 3버튼 내비게이션 바 모양은 [알아 둘 동작](#알아-둘-동작) 의 「시스템 바 · 화면 아래 여백」 에 있다.
- 킷의 스플래시 로고 `assets/images/splash/logo.png` · `logo_dark.png` 는 128x128 투명 PNG 라 화면에 보이지 않는다 — 배경색(라이트 흰색 · 다크 검은색)만 보인다.

**전제:** 네이티브 스플래시 파일은 `pubspec.yaml` 의 `dependencies` 에 있는 `flutter_native_splash` 가 만든다.
- 네이티브 스플래시 설정은 저장소 루트의 `flutter_native_splash.yaml` 이다.
- Flutter 스플래시의 배경색 · 로고 경로와 로고 아래 내용은 내 파일 `lib/features/splash/presentation/splash_body.dart` 에 있다.

### 단계

**① 로고 그림을 바꾼다.**
- `assets/images/splash/logo.png`(라이트) · `logo_dark.png`(다크)를 같은 이름의 내 그림으로 덮어쓴다.

- 원본은 1152x1152 PNG 로 만든다(알파 채널 유지).
  - 로고는 가운데 지름 약 750픽셀 원 안에 두고, 원 밖은 투명으로 둔다.
  - 화면의 로고 크기는 원본 픽셀 ÷ 4 다(1152 → 288).
- Android 12 이상은 원본 크기와 상관없이 로고 그림을 288 크기 상자로 그리고 가운데만 보인다.
  - 그래서 이 규격이어야 네 화면(iOS · Android 11 이하 · Android 12 이상 · Flutter 스플래시)의 로고가 같은 크기다.
- 128x128 보다 작게 두지 않는다 — iOS 는 `LaunchImage.imageset` 의 @1x · @2x · @3x 그림을 이 원본에서 만들고, 원본이 1x1 이면 파생 그림이 깨져 Xcode 빌드가 `Distill failed for unknown reasons` 로 실패한다.
  - 로고를 넣기 전 자리 그림도 128x128 이상 투명 PNG 로 둔다.

**② 배경색 · 그림 경로를 두 파일에 같은 값으로 적는다.**
- `flutter_native_splash.yaml` 과 `lib/features/splash/presentation/splash_body.dart` 를 함께 고친다.

- `color` 와 `kSplashColor`, `color_dark` 와 `kSplashColorDark` 에 라이트 · 다크 배경색을 적는다(킷 값 `"#FFFFFF"` · `"#000000"`).
  - 상수는 `Color(0xFF<6자리>)` 꼴로 쓴다 — 예: yaml `"#F2B134"` 는 `Color(0xFFF2B134)` 다.
  - yaml 색은 따옴표로 감싼다 — 따옴표 없는 `#` 값은 YAML 주석이 되어 빈 값이다.
- `image` 와 `kSplashImage`, `image_dark` 와 `kSplashImageDark` 에 로고 그림 경로를 적는다(킷 값 `assets/images/splash/logo.png` · `assets/images/splash/logo_dark.png`).
  - ① 처럼 같은 이름으로 덮어쓰면 고치지 않는다.
  - 다른 디렉터리로 옮기면 그 파일이나 디렉터리를 `pubspec.yaml` 의 `flutter:` → `assets:` 에 빌드를 한정하지 않은 항목(`flavors:` 가 없고, `platforms:` 는 없거나 `android` · `ios` 를 모두 담은 항목)으로 등록한다 — Flutter 스플래시는 등록된 자산만 읽고, `flavors:` · `platforms:` 로 한정한 항목은 다른 flavor · 플랫폼 빌드에 실리지 않는다.
  - 파일 이름은 대소문자까지 실제 파일과 같게 적는다 — 번들 자산 키는 대소문자를 구분한다.
- `android_12:` 블록의 `image` · `image_dark` 줄은 지우지 말고 위의 `image` · `image_dark` 와 같은 값으로 둔다.
  - Android 12 이상의 OS SplashScreen 설정이다. `image` 가 없으면 로고 대신 런처 아이콘을, `image_dark` 가 없으면 다크에서도 라이트 로고를 그린다.
- `android_12:` 블록의 `color` · `color_dark` 줄은 지우거나 위의 `color` · `color_dark` 와 같은 값으로 둔다.
  - 색 줄은 지워도 되지만 `android_12:` 블록은 남긴다 — 대조 시험이 블록을 찾는다.
- 플랫폼별 색 · 로고 키(`color_android` · `color_ios` · `color_dark_android` · `color_dark_ios` · `image_android` · `image_ios` · `image_dark_android` · `image_dark_ios`)는 지우거나 짝 키(`color` · `color_dark` · `image` · `image_dark`)와 같은 값으로 둔다.
  - Flutter 스플래시는 Android 버전 · 플랫폼을 구분하지 않는다. 짝 키와 다르면 대조 시험이 그 키 이름으로 실패한다.
- 배경 그림 키(`background_image` 로 시작하는 키)는 쓰지 않는다.
  - Flutter 스플래시는 단색 배경만 그리므로 이 키가 있으면 대조 시험이 이유와 함께 실패한다.
- 브랜딩 그림 키(`branding` 으로 시작하는 키) · `android_12:` 블록의 `icon_background_color` · `icon_background_color_dark` · `fullscreen: true` 는 네이티브 스플래시만 그린다.
  - Flutter 스플래시는 이 그림 · 로고 뒤 원 · 상태 표시줄 숨김을 그리지 않으므로, 켜면 두 화면이 넘어갈 때 그 부분이 바뀐다.
- `test/infrastructure/native_splash_yaml_test.dart` 가 두 파일의 값을 대조한다.
  - 값이 어긋나면 실패 메시지가 `splash_body.dart` 에 적을 선언(`const Color kSplashColor = Color(0xFFF2B134);` 꼴)을 보여 준다.
  - `flutter_native_splash:` · `android_12:` 와 `pubspec.yaml` 의 `flutter:` · `assets:` 는 블록 꼴(값을 키 다음 줄부터 들여 쓴 꼴)로 적는다.
  - 같은 블록의 키 · 목록 항목은 같은 들여쓰기로 적고, `flutter_native_splash:` 블록 안 다른 키의 flow 값은 한 줄로 적는다 — 대조 시험이 읽는 꼴과 그 밖의 줄을 말하며 실패하는 규칙은 그 시험 파일의 `readSplashYaml` · `readFlutterAssets` 문서 주석에 있다.
  - `assets:` 목록 항목은 `- 경로` 한 줄이나 따옴표 없는 `키: 값` 줄로 적고, `flavors:` · `platforms:` 값은 같은 줄의 `[…]` 이나 그 아래 `- 이름` 줄로 적는다 — 대조 시험이 읽는 항목 꼴과 그 밖의 줄을 말하며 실패하는 규칙은 그 시험 파일의 `readFlutterAssets` 문서 주석에 있다.
  - `assets:` 목록 항목의 값에는 `\` 를 쓰지 않고, 따옴표로 감싼 값 안에는 같은 따옴표를 쓰지 않는다.
- `android: true` · `ios: true` · `web: false` 는 그대로 둔다(웹은 킷 지원 범위 밖이다).
- 그 밖의 옵션(로고 배치 `ios_content_mode` 등)은 `flutter_native_splash` 공식 README 를 본다.
  - Flutter 스플래시의 로고 자리는 이 옵션을 따르지 않는다 — ⑥ 의 킷 파일이 정한다.

**③ 네이티브 스플래시 파일을 다시 만든다.**

```bash
fvm flutter pub get
fvm dart run flutter_native_splash:create
```

**④ ③ 이 다시 만든 파일을 알아 둔다.**
- 이 명령이 덮어쓰는 파일이다 — ⑧ 에서 함께 커밋한다.

- `android/app/src/main/res/drawable*/` 의 `launch_background.xml` · `background.png` · `splash.png` · `android12splash.png`
- `android/app/src/main/res/values*/styles.xml`(`values` · `values-night` · `values-v31` · `values-night-v31`)
- `ios/Runner/Assets.xcassets/LaunchImage.imageset/` · `ios/Runner/Assets.xcassets/LaunchBackground.imageset/`
- `ios/Runner/Base.lproj/LaunchScreen.storyboard`

**iOS LaunchImage.**
- `flutter_native_splash:create` 가 `ios/Runner/Assets.xcassets/LaunchImage.imageset/` 의 `LaunchImage.png` · `LaunchImage@2x.png` · `LaunchImage@3x.png`(라이트)와 `LaunchImageDark.png` · `LaunchImageDark@2x.png` · `LaunchImageDark@3x.png`(다크) 6개를 만든다.
- 이 파일들을 Xcode 에서 직접 덮어쓰지 않는다 — 다음 `flutter_native_splash:create` 가 다시 덮어쓴다.
- `assets/images/splash/` 원본과 `flutter_native_splash.yaml` 을 고친 뒤 ③ 으로 반영한다.
- `ios/Runner/Base.lproj/LaunchScreen.storyboard` 도 `flutter_native_splash` 가 관리한다 — 배경색 · 로고 위치는 Storyboard 를 손으로 고치지 말고 `flutter_native_splash.yaml` 의 `color` · `color_dark` · `ios_content_mode` 로 정한다.

**⑤ 문구를 바꾼다.**
- ARB 에서 준비 문구 `splashPreparing` 과 실패 대화상자 문구 `splashFailureTitle` · `splashFailureMessage` · `splashContinueOffline` · `splashErrorCodeFingerprint` 의 값을 고친다.
  - 언어마다 ARB(`lib/l10n/app_ko.arb` · `app_en.arb` · `app_ja.arb`)가 따로 있다.
  - ARB 를 고친 뒤 생성 파일을 다시 만드는 방법은 [언어별 앱 이름 넣기 · 앱 언어 추가하기](#언어별-앱-이름-넣기--앱-언어-추가하기) 를 따른다.

**⑥ 로고 아래 내용을 바꾼다.**
- `splash_body.dart` 의 `buildSplashBody(context, hasFailure: …)` 가 돌려주는 위젯을 고친다.
  - 이 위젯이 로고 아래에 놓인다. 첫 간격(`Gap(spacing.xxl)`)이 로고와의 거리다.
  - `hasFailure` 가 참이면 실패 대화상자를 띄운 뒤이므로 진행 표시를 숨긴다.
  - 글자 · 진행 표시 색은 테마(`context.colorScheme`)에서 읽는다 — 그 테마는 배경 밝기에 맞춘 테마다.
- 내용을 바꾸면 그 시험 `test/features/splash/splash_body_test.dart` 도 함께 고친다.
  - 이 시험도 내 파일이다. 가로 화면 점검은 내 로고 대신 시험용 작은 로고로 그려 아래 내용이 가로 칸에 들어가는지만 본다.
- `hasFailure` 가 참일 때도 도는 애니메이션이나 스플래시를 떠난 뒤에도 남는 타이머 · 스트림을 넣었다면 라우터로 앱 전체를 여는 킷 시험이 끝나는지 돌려 본다.
  - 이 시험들은 내 화면까지 그리고 스플래시 화면이 사라질 때까지 기다리므로, 킷 기본 진행 표시처럼 화면과 함께 사라지는 애니메이션은 괜찮다.
  - 위 두 경우는 그 기다림이 끝나지 않게 할 수 있다 — `test/core/router/app_router_nesting_test.dart` · `test/app_high_contrast_test.dart` · `test/core/router/session_ending_flow_test.dart` · `test/core/router/app_router_observers_test.dart` · `test/features/notifications/application/notification_settings_notifier_test.dart` · `test/widget_test.dart`.
- 로고 자리 · 크기를 바꾸려면 킷 파일 `lib/features/splash/presentation/splash_frame.dart` 를 고친다.
  - 배경 고르기 · 로고 그리기도 이 파일이 한다. 이 파일을 고치면 킷 업데이트 때 생기는 충돌을 직접 푼다.

**⑦ 최소 표시 시간을 정한다.**
- `config/<flavor>.json`(dev 면 `config/dev.json`)의 `splashMinDurationMs`(밀리초)를 고친다.
  - 키 설명은 [위저드가 채우는 설정 키](setup.md#위저드가-채우는-설정-키) 표에 있다.
  - 값은 빌드 때 들어가므로 바꾼 뒤 다시 빌드한다.

**⑧ 바꾼 파일을 모두 커밋한다.**
- ④ 의 파일과 ① ~ ⑥ 에서 고친 로고 · `flutter_native_splash.yaml` · `splash_body.dart` · `splash_body_test.dart` · ARB · `lib/l10n/generated/` 의 생성 파일을 함께 커밋한다.
  - 커밋하기 전 `git status` 에 ④ 의 파일이 바뀐 것으로 보이는지 본다.
  - 로고를 다른 디렉터리로 옮겼다면 `pubspec.yaml` 도 함께 커밋한다.
  - ⑦ 의 `config/<flavor>.json` 은 커밋하지 않는다 — 저장소에 올리지 않는 설정 파일이다.

### 확인 방법

- `fvm flutter test test/infrastructure/native_splash_yaml_test.dart test/features/splash/` 가 통과한다.
- 앱을 완전히 종료한 뒤 다시 실행해 스플래시를 본다.
  - 기기를 라이트 · 다크 모드로 바꿔 가며 두 화면의 배경 · 로고가 같은지 본다.
  - 로고는 움직이지 않고 그 아래 진행 표시 · 문구만 새로 나타난다.
  - Android 는 12 이상 기기와 그 아래 기기를 모두 본다.

  ```bash
  fvm flutter run --flavor dev --dart-define-from-file=config/dev.json
  ```

### 문제 해결

- **`native_splash_yaml_test.dart` 가 실패한다.**
  - 두 파일의 값이 다르거나, 로고가 번들 자산이 아니거나, yaml 을 읽지 못했다.
  - 메시지가 보여 주는 선언을 `splash_body.dart` 에 그대로 적는다(또는 yaml 을 상수 값에 맞춘다).
  - 메시지가 플랫폼별 키나 `android_12.color` · `android_12.color_dark` 를 말하면 그 줄을 지우거나 짝 키와 같은 값으로 둔다.
  - 메시지가 `android_12.image` · `android_12.image_dark` 를 말하면 그 줄을 `android_12:` 블록에 두고 `image` · `image_dark` 와 같은 값으로 적는다.
  - 메시지가 배경 그림 키를 말하면 그 키를 지운다.
  - 메시지가 `pubspec.yaml` 의 `assets:` · 빌드를 한정한 항목(`flavors:` · `platforms:`)이나 파일 이름의 대소문자를 말하면 ② 대로 로고를 등록하고 경로를 적는다.
  - 메시지가 알파를 말하면 상수를 ② 의 `Color(0xFF<6자리>)` 꼴로 고친다.
  - 메시지가 어느 줄을 읽지 못했다고 말하면(들여쓰기 · flow 꼴 · `assets:` 목록 항목의 꼴) 메시지가 보여 주는 줄을 ② 의 블록 꼴 · 들여쓰기 규칙 · 항목 꼴대로 고친다.
- **iOS 빌드가 `Distill failed for unknown reasons` 로 실패한다.**
  - 로고 원본이 너무 작다.
  - ① 의 규격 PNG 로 바꾸고 ③ 을 다시 한다.
- **스플래시에 로고가 보이지 않는다.**
  - 로고가 킷의 투명 그림 그대로다.
  - ① 대로 내 그림으로 바꾸고 ③ 을 다시 한다.
- **Android 12 이상에서 Flutter 스플래시로 넘어갈 때 로고 크기가 바뀐다.**
  - 로고 원본이 1152x1152 가 아니다 — Android 12 이상만 원본 크기와 상관없이 288 크기 상자로 그린다.
  - ① 의 1152x1152 규격으로 바꾸고 ③ 을 다시 한다.
- **Android 12 이상에서 로고 가장자리가 잘린다.**
  - 로고가 가운데 원 밖으로 나간다.
  - ① 대로 지름 약 750픽셀 원 안에 두고 ③ 을 다시 한다.
- **가로 화면에서 로고 아래 진행 표시 · 문구가 보이지 않거나 일부만 보인다.**
  - 1152 규격 로고(288)는 가로 화면 높이를 거의 다 채워 로고만 보일 수 있다 — 정상이다.
  - 로고 아래에 남은 칸이 있을 때만 아래 내용이 그 칸에서 스크롤된다.
- **스플래시에서 홈 화면으로 넘어갈 때 배경색이 바뀐다.**
  - 스플래시 두 화면의 배경은 스플래시 색(`flutter_native_splash.yaml` 의 색 = `splash_body.dart` 상수)과 기기의 라이트 · 다크 설정을 따르고, 홈 · 온보딩 등 그 뒤 화면은 앱 테마를 따른다.
  - 두 값이 다르면 색이 바뀌는 것이 정상이다. 기기는 다크 · 앱 설정은 라이트이면 검은 스플래시 뒤에 밝은 홈이 보이는 것도 같은 이유다.
  - 홈과 이어지게 하려면 ② 대로 스플래시 색을 홈 배경색과 같은 값으로 둔다.
  - 그 뒤 [디자인 토큰 바꾸기](#디자인-토큰-바꾸기) 로 테마 색을 바꾸면 스플래시 색도 함께 고친다 — 스플래시 색은 테마를 자동으로 따라가지 않는다.
- **라우터로 앱 전체를 여는 킷 시험이 끝나지 않는다.**
  - 로고 아래 내용에 `hasFailure` 가 참일 때도 도는 애니메이션이나 스플래시를 떠난 뒤에도 남는 타이머 · 스트림이 있다 — `app_router_nesting_test.dart` · `widget_test.dart` 같은 시험이 내 화면까지 그린다.
  - `hasFailure` 가 참이면 그 애니메이션을 멈추고, 타이머 · 스트림은 화면이 사라질 때 닫은 뒤 그 시험을 다시 돌린다.

### 되돌리기

- 커밋하기 전이면 `git checkout -- assets/images/splash/ flutter_native_splash.yaml lib/features/splash/presentation/splash_body.dart test/features/splash/splash_body_test.dart` 로 원본과 설정을 되돌리고 ③ 을 다시 한다.
- ⑤ 에서 고친 문구는 ARB 의 그 값을 원래대로 적은 뒤 ⑤ 처럼 생성 파일을 다시 만든다.
  - ARB 파일을 통째로 되돌리면 그 파일의 다른 문구 수정도 함께 사라진다.
- 킷 새 판을 받을 때 스플래시 설정 · 로고 · `splash_body.dart` 는 내 값이고 생성물은 다시 만들어 덮어쓴다 — [킷 업데이트 반영](#킷-업데이트-반영) 의 사용자 소유 표면 표 14행 · 15행 · 40행대로 처리한다.

## 언어별 앱 이름 넣기 · 앱 언어 추가하기

홈 화면 앱 이름(iOS · Android)과 앱 안 제목을 기기 · 앱 언어마다 다르게 보이게 하거나, 앱 언어를 하나 더하는 절차다.
- 이름은 ARB 의 `appTitle` 한 곳에서 오고 빌드가 iOS · Android 이름 파일을 만든다 — `ios/` · `android/` 파일은 고치지 않는다.
- 기본 이름은 config `appName` · xcconfig `DISPLAY_NAME` 에서 ` Dev` · ` Stg` 를 뗀 값이다(예시 `StarterKit Dev` → `StarterKit`).

**전제:** 위저드 「앱 정체성」 단계를 끝냈다([위저드 실행](setup.md#위저드-실행)).
- 위저드가 `lib/l10n/app_en.arb` 의 `appTitle` 에 기본 이름을 쓴다.

### 단계

**① 언어별 이름을 넣는다 — 위저드 「언어별 앱 이름」 단계가 묻는다.**
- `./setup.sh --flavor dev` 의 「언어별 앱 이름」 단계가 영어 아닌 ARB(`lib/l10n/app_ko.arb` · `app_ja.arb` · 더한 언어) 마다 이름을 묻는다([위저드 실행](setup.md#위저드-실행)).
  - 기본 이름 그대로 쓰려면 Enter 를 누른다 — 위저드가 그 언어 ARB 의 `appTitle` 에 같은 값을 쓰고 홈 화면 이름은 기본 이름 그대로다.
  - 접미사 없는 이름을 입력한다 — 접미사는 아래 규칙대로 빌드가 붙인다.
  - 위저드가 ARB 를 쓴 뒤 다음 `fvm flutter pub get` · 빌드가 `lib/l10n/generated/` 를 다시 만든다 — 그 변경도 함께 커밋한다(위저드 실행의 끝 요약에는 아직 보이지 않는다).
- config `appName` 이 ` Dev` · ` Stg` 로 끝나면(위저드 제안값 그대로면 그렇다) 모든 언어 이름 뒤에 같은 접미사가 붙는다.
  - 표시 이름에서 접미사를 지웠으면 붙지 않는다. 앱 안 제목도 같은 규칙을 따른다.
- prod 표시 이름에는 접미사가 없어 언어 이름에도 붙지 않는다.
- 뒤에 이름을 바꾸려면 그 언어 ARB 의 `appTitle` 값을 고친 뒤 `fvm flutter gen-l10n` 을 실행한다.
  - 값이 있는 언어는 위저드가 다시 묻지 않는다.
- 영어 이름(기본 이름)을 바꾸려면 있는 flavor 모두의 config `appName` · xcconfig `DISPLAY_NAME` 을 새 기본 이름으로 고친 뒤 `./setup.sh --flavor dev` 를 실행한다.
  - 접미사는 그대로 둔다(예: `config/dev.json` 의 `"appName": "<새 이름> Dev"` · `ios/Flutter/dev.xcconfig` 의 `DISPLAY_NAME = <새 이름> Dev`).
  - 위저드 「앱 정체성」 이 영어 `appTitle` 과, 옛 기본 이름과 같은 다른 언어 `appTitle` 을 새 기본 이름으로 맞춘다 — 표시 이름이 정해진 뒤에는 위저드가 이름을 묻지 않으므로 파일을 먼저 고친다.
- 이름을 넣은 뒤 생성 문구 파일을 다시 만든다.

  ```bash
  fvm flutter gen-l10n
  ```

- 한국어 화면의 앱 이름이 마지막 커밋과 달라지면 홈 화면 golden 2장이 AppBar 제목만큼 바뀐다.
  - 한국어 화면의 앱 이름은 `lib/l10n/app_ko.arb` 의 `appTitle` 이고, 그 키가 없으면 영어 `appTitle`(기본 이름)이다 — 「앱 정체성」 에서 기본 이름만 바꿔도 달라진다.
  - 위저드가 끝 요약에 아래 명령을 안내한다(「언어별 앱 이름」 단계가 이름을 물은 실행이면 단계 직후에도) — 테스트 파일 옆 `failures/` 의 비교 이미지로 제목만 바뀌었는지 보고 다시 만든다.

  ```bash
  fvm flutter test --update-goldens test/features/home/home_announcement_golden_test.dart
  ```

**② 새 언어를 더한다.**
- `lib/l10n/app_<언어 코드>.arb` 를 `"@@locale": "<언어 코드>"` 와 함께 만들고 그 언어로 옮긴 문구를 넣는다.
  - 옮기지 않은 키는 영어 문구로 보인다. `fvm flutter gen-l10n` 이 그 수를 `untranslated message(s)` 로 알린다.
- `./setup.sh --flavor dev` 를 다시 실행하면 「언어별 앱 이름」 단계가 그 언어 이름을 묻는다(①).
- `lib/core/l10n/locale_display_names.dart` 의 `kLocaleEndonyms` 에 그 언어로 쓴 언어 이름을 더한다(예: `'fr': 'Français'`).
  - 설정 화면의 언어 선택창이 이 이름을 보인다.
- 생성 문구 파일을 다시 만든다.
  - `fvm flutter pub get` 은 새 ARB 파일을 더한 것만으로는 생성 문구 파일을 다시 만들지 않는다.

  ```bash
  fvm flutter gen-l10n
  ```

- 설정 화면의 언어 선택창 golden 2장은 새 언어 항목만큼 바뀐다.
  - 테스트 파일 옆 `failures/` 의 비교 이미지에서 새 항목만 늘었는지 보고, 아래 명령으로 그 두 장만 다시 만든다.

  ```bash
  fvm flutter test --update-goldens --plain-name 'golden-picker: language' test/features/settings/presentation/settings_screen_golden_test.dart
  ```

- `ios/` · `android/` 파일은 더하거나 고치지 않는다 — 빌드가 새 언어의 이름 파일을 만든다.

**③ 지역 · 문자 체계 변형을 더한다.**
- 지역 변형 ARB(`app_pt_BR.arb`)는 기본 언어 ARB(`app_pt.arb`)와 짝으로 둔다 — gen-l10n 이 그 짝을 요구한다.
- 문자 체계 변형(`app_zh_Hant.arb`)도 기본 언어 ARB(`app_zh.arb`)와 짝으로 둔다.
- 앱 안 언어 선택과 문구는 언어 코드 단위라 pt-BR 기기도 앱 안에서는 `app_pt.arb` 를 쓴다.
- 홈 화면 이름은 지역마다 다를 수 있다 — `app_pt_BR.arb` 에만 이름이 있으면 pt-BR 기기는 그 이름, pt-PT 기기는 `app_pt.arb` 의 이름(없으면 기본 이름)이다.
- 같은 언어의 변형 둘(`app_pt.arb` · `app_pt_BR.arb`)을 함께 두면 언어 선택창에 같은 이름이 두 번 나와 `test/core/l10n/locale_display_names_test.dart` 가 실패한다.
  - 변형마다 다른 이름을 보이려면 `kLocaleEndonyms` 의 키와 `localeDisplayName` 이 찾는 축을 `toLanguageTag()` 로 올린다.

**④ 다시 빌드한다.**

```bash
fvm flutter run --flavor dev --dart-define-from-file=config/dev.json
```

- stg · prod 는 `--flavor` 와 config 파일 이름만 바꾼다.

### 확인 방법

- 기기 언어를 그 언어로 두고 dev 를 설치해 홈 화면 이름을 본다.
- 긴 이름은 홈 화면에서 잘린다 — 기기에서 확인한다.
- 앱 안 제목(앱 홈 화면의 AppBar · Android 최근 앱 화면)은 앱 언어를 따른다.
  - 설정 화면에서 앱 언어를 기기 언어와 다르게 고르면 앱 안 제목은 고른 언어 이름이고, 홈 화면 이름은 기기 언어 이름이다.

### 문제 해결

- **빌드가 `error: launcher_names: lib/l10n/app_en.arb 의 appTitle "…" 이 기본 앱 이름 "…"(…)과 맞지 않는다.` 로 멈춘다.**
  - 영어 `appTitle` 이 config 기본 이름과 다르다. `./setup.sh --flavor dev` 로 위저드를 다시 실행하거나 그 값을 오류가 적은 기본 이름으로 고친다.
  - 위저드는 아래 줄을 보이고 묻지 않고 ARB 를 맞춘다.

    ```text
    lib/l10n/app_en.arb 의 appTitle("…")이 표시 이름의 기본 이름("…")과 다릅니다
    ```

  - 세 flavor 의 기본 이름은 같아야 한다 — 다르면 위저드는 ARB 를 맞추지 않고 다른 기본 이름이 든 파일과 값을 적고 멈춘다. 그 파일의 표시 이름을 같은 기본 이름으로 고치고 다시 실행한다.
  - config `appName` 과 xcconfig `DISPLAY_NAME` 이 다르면 위저드가 표시 이름을 다시 묻고 두 곳과 영어 `appTitle` 에 같은 값을 쓴다.
    - 제안값은 config `appName` 이다. 다른 flavor 에 정해진 기본 이름이 있으면 그 이름에 이 flavor 접미사를 붙인 값이다.
- **Android 빌드가 `config/<flavor>.json 의 appName 이 빌드에 들어오지 않았다` 로 멈춘다.**
  - `--dart-define-from-file=config/<flavor>.json` 없이 빌드했다. 그 옵션을 붙여 다시 빌드한다.
- **빌드가 ARB 파일 경로를 적은 `error: launcher_names:` 오류로 멈춘다.**
  - 오류는 `<무엇이 틀렸나> — <파일> — <고칠 방법>` 순서다(예: `ARB 의 appTitle 가 비어 있다`).
  - 그 파일의 JSON 문법 · `appTitle` 값(빈 값 · 문자열 아님 · 앞뒤 공백이나 이어진 공백) · 파일 이름 꼴 `app_<언어>[_<문자 체계>][_<지역>].arb` 을 오류의 고칠 방법대로 고친다.
- **`fvm flutter gen-l10n` 이 `"ja": 1 untranslated message(s).` 를 낸다.**
  - 위저드 「언어별 앱 이름」 단계를 거치지 않고 손으로 더한 언어의 알림이다 — `./setup.sh --flavor dev` 를 다시 실행해 이름을 넣으면 사라지고, 그대로 둬도 된다.
- **홈 화면 이름이 그대로다.**
  - 기기가 옛 이름을 기억하고 있다. 앱을 지우고 다시 설치한다.

### 되돌리기

- 언어별 이름은 그 ARB 의 `appTitle` 줄을 지우고 `fvm flutter gen-l10n` 한 뒤 다시 빌드한다.
  - 위저드를 다시 실행하면 그 언어 이름을 다시 묻는다.
- 더한 언어는 그 ARB 파일 · `lib/l10n/generated/app_localizations_<언어 코드>.dart` · `kLocaleEndonyms` 항목을 지우고 `fvm flutter gen-l10n` 한 뒤, 언어 선택창 golden 2장을 ② 의 명령으로 다시 만든다.

## 인증 메일 발송 모드 켜고 끄기

이메일 인증 메일과 비밀번호 재설정 메일을 누가 보내는지 고르는 절차다.
- 기본값 `firebase` 는 Firebase 가 기본 템플릿으로 보낸다 — 설정할 것이 없고, 메일 언어는 앱 언어를 따른다.
- `kit` 은 앱 이름 · `brandColor` · 로고를 넣은 킷의 메일을 내 발송 서비스로 보낸다.
- Firebase Console 에서는 인증 메일 본문을 바꿀 수 없으므로, 인증 메일 본문까지 앱 브랜드로 보내려면 `kit` 을 켠다.
- 기본값 그대로 쓰면 이 절을 건너뛴다.
- `kit` 메일의 링크는 앱 이름 · 색 · 로고를 넣은 킷의 결과 페이지(인증 · 비밀번호 재설정)로 열리고, `firebase` 메일의 링크는 Firebase 기본 페이지로 열린다.

| 모드 | 보내는 쪽 | 메일 모양 | 링크가 여는 페이지 | 필요한 설정 |
|---|---|---|---|---|
| `firebase` (기본 · 빈 값) | Firebase Authentication | Firebase 기본 템플릿 — Console 에서 발신자 이름 · 제목 · 재설정 메일 본문을 고칠 수 있다 | Firebase 기본 페이지 | 없음 |
| `kit` | 킷의 메일 함수 + Trigger Email 확장 + 내 발송 서비스 | 앱 이름 · 색 · 로고 · 앱 언어 | 킷의 결과 페이지(`https://<your-project-id>.web.app/`) | 아래 「켜기」 |

**전제 (`kit`):**

- Firebase 프로젝트가 Blaze 요금제다.
  - Trigger Email 확장이 Blaze 를 요구한다.
- 메일을 보낼 도메인(또는 하위 도메인)이 있고 그 DNS 레코드를 고칠 수 있다.
- SMTP URI 를 주는 발송 서비스면 무엇이든 쓸 수 있다 — 그 서비스의 계정이 있다.
  - 아래 「켜기」 에는 Resend 예시가 있다.
- 위저드로 처음 설정을 끝내 함수가 한 번 배포돼 있다([위저드 실행](setup.md#위저드-실행)).
- Firebase Hosting 기본 사이트(`<your-project-id>.web.app`)가 있다 — `kit` 메일의 링크가 여는 결과 페이지가 여기에 올라간다.
  - 기본 사이트가 없는 프로젝트는 `firebase hosting:sites:create <your-project-id> --project <your-project-id>` 로 먼저 만든다 — 프로젝트에서 처음 만든 사이트가 기본 사이트가 되고, 사이트 ID 를 프로젝트 ID 로 정해야 주소가 `<your-project-id>.web.app` 이 된다.
  - 공식 안내: <https://firebase.google.com/docs/hosting/default-site>.
- `<your-project-id>.web.app` 은 Firebase Authentication 의 승인된 도메인에 기본으로 들어 있어 따로 더하지 않는다.
- Firebase Console → App Check 에서 Authentication 의 시행(enforcement)을 켜면 결과 페이지의 요청이 거부된다.
  - `kit` 을 쓰는 동안에는 Authentication 시행을 켜지 않는다.
- PATH 에 Firebase CLI(`firebase`) · `node` · `jq` · `gcloud` 가 있고 `firebase login` · `gcloud auth login` 이 되어 있다.
- 메일 · 결과 페이지의 앱 이름 · 색은 config 의 `appName` · `brandColor` 다([위저드가 채우는 설정 키](setup.md#위저드가-채우는-설정-키) 표).
  - 로고를 넣으려면 ④ 전에 [결과 페이지 절](#인증-결과-페이지-바꾸기) ② 대로 `hosting/public/logo.png` 를 둔다.

### 켜기

예시는 dev flavor 기준이고, stg · prod 는 `dev` 자리에 flavor 이름을 넣는다.
- `<your-project-id>` 는 `config/dev.json` 의 `firebaseProjectId` 값이다.

**① 보내는 도메인을 인증한다.**
- 발송 서비스는 받는 사람의 메일 서버까지 메일을 실제로 배달하는 SMTP 서버이고, 도메인 인증은 받는 쪽 메일 서버가 보낸 사람을 믿게 하는 단계다.
- 발송 서비스에 메일을 보낼 도메인을 추가하고, 서비스가 알려 주는 SPF · DKIM 레코드를 그 도메인의 DNS 에 등록한다.
- DMARC 는 최소 아래 값을 `_dmarc.<내 도메인>` 의 TXT 레코드로 둔다.
- 하위 도메인으로 보내도 DMARC 레코드는 루트 도메인의 `_dmarc` 하나면 된다 — 하위 도메인은 루트 도메인의 정책을 따른다.
- `rua` 는 DMARC 보고를 받을 주소이고, 보고를 받을 때만 넣는다.

```
v=DMARC1; p=none; rua=mailto:<보고 받을 주소>
```

받는 쪽의 발신자 요건은 공식 안내에 있다 — Gmail: <https://support.google.com/a/answer/81126> · Yahoo: <https://senders.yahooinc.com/best-practices/>.
- 두 곳 모두 보낸 사람 주소의 도메인이 SPF 나 DKIM 도메인과 맞기를 요구하므로, ③ 의 `DEFAULT_FROM` 은 인증한 도메인의 주소로 쓴다.

**예시 — Resend.**

1. Resend 대시보드의 Domains 에서 도메인을 추가한다.
2. 화면에 나온 DNS 레코드를 도메인의 DNS 에 등록한다.
   - DNS 화면마다 열 이름이 다르다 — Resend 의 Name 은 DNS 화면의 호스트 칸에, Content 는 값(위치) 칸에 넣는다.
   - 등록한 뒤 Resend 의 그 도메인 화면에서 인증을 시작하는 버튼을 눌러야 확인이 시작된다 — 누르기 전에는 Domains 목록의 Status 가 `Not Started` 에 머문다.
   - Status 가 `Verified` 가 될 때까지 기다린다.
   - 화면은 몇 시간 걸릴 수 있다고 안내하지만, DNS 레코드가 이미 퍼져 있으면 더 빨리 끝난다.
3. API Keys 에서 API key 를 만든다.
   - 이 key 가 SMTP 비밀번호다(④ 에서 넣는다).
4. SMTP URI 는 `smtps://resend@smtp.resend.com:465` 다 — 사용자 이름 `resend` · 포트 465.

Resend 는 도메인을 인증하기 전에는 Resend 계정의 이메일 주소로만 보낸다.

**② config 에서 모드를 켠다.**
- `config/dev.json` 의 `emailDelivery` 를 `kit` 으로 바꾼다.

```json
"emailDelivery": "kit"
```

같은 파일의 `firebaseWebApiKey` 에 **웹 API 키**(`AIza` 로 시작)를 넣는다.
- 키는 Google Cloud Console → API 및 서비스(APIs & Services) → 사용자 인증 정보(Credentials) 의 「API 키」 표에 있는 `Browser key (auto created by Firebase)` 다(Firebase 가 프로젝트를 만들 때 함께 만든다).
- 「키 표시」 로 연 창에서 값을 복사한다.
- 키 이름을 눌러 연 화면에서 애플리케이션 제한사항이 「없음」 인지 확인한다. 「없음」 이 아니면 [결과 페이지 절](#인증-결과-페이지-바꾸기) 「문제 해결」 의 「문제가 발생했습니다」 항목대로 고친다.
- 결과 페이지는 이 키로만 Firebase Authentication 을 부른다. 메일 링크에 실린 키는 쓰지 않는다.
- 비어 있거나 example 파일의 자리표시 값 그대로면 ④ 의 결과 페이지 빌드가 `FAIL:` 로 멈춘다.

**③ 확장 값 파일을 만든다.**
- 프로젝트마다 한 번, example 파일을 복사한다.
- 복사한 파일은 git 이 무시한다.

```bash
cp extensions/firestore-send-email.env.example extensions/firestore-send-email.env.<your-project-id>
```

복사한 파일의 네 줄을 내 값으로 바꾼다.
- 아래는 example 파일의 값이다.

```
DATABASE_REGION=asia-northeast3
DEFAULT_FROM="StarterKit Dev <no-reply@mail.example.com>"
SMTP_CONNECTION_URI=smtps://resend@smtp.resend.com:465
SMTP_PASSWORD=projects/<your-project-number>/secrets/firestore-send-email-SMTP_PASSWORD/versions/latest
```

- `DATABASE_REGION` — Firestore 데이터베이스 위치.
  - `gcloud firestore databases describe --project <your-project-id>` 출력의 `locationId` 값이다.
- `DEFAULT_FROM` — 보낸 사람.
  - `앱 이름 <no-reply@인증한 도메인>` 꼴로 쓴다.
- `SMTP_CONNECTION_URI` — 발송 서비스가 주는 SMTP URI.
  - 비밀번호는 넣지 않는다.
- `SMTP_PASSWORD` — SMTP 비밀번호 자체가 아니라 그 비밀번호를 담을 Secret Manager secret 의 이름이다.
  - `<your-project-number>` 만 프로젝트 번호(Firebase Console → 프로젝트 설정 → 일반)로 바꾼다.

같은 디렉터리의 `extensions/firestore-send-email.env` 는 킷이 관리하는 공통 값이라 고치지 않는다.

**④ 메일 브랜드 값 · 결과 페이지 · 확장을 배포한다.**
- 먼저 옵션 없이 실행한다.
- 이 명령은 `config/dev.json` 으로 결과 페이지를 빌드하고 계획을 출력할 뿐 Firebase 와 함수 env 파일에는 아무것도 바꾸지 않는다.

```bash
bash scripts/deploy_email.sh dev kit
```

`BUILD OK` 줄의 `logo=` 가 로고 파일 유무(`1` = 있음 · `0` = 없음)와 맞는지, `env:` 네 줄이 메일에 들어갈 앱 이름 · 색 · 로고 주소(로고 파일이 없으면 빈 값) · 결과 페이지 주소 `https://<your-project-id>.web.app/` 인지, `command:` 두 줄이 결과 페이지(`--only hosting`) → 확장(`--only extensions`) 순인지, 마지막 줄이 `DRY-RUN OK dev target=kit mode=kit` 인지 본다.
- 맞으면 `--apply` 를 붙여 실행한다.
- 이 명령은 결과 페이지를 Firebase Hosting 에 먼저 배포하고, 성공하면 `functions/.env.<your-project-id>` 의 `EMAIL_APP_NAME` · `EMAIL_BRAND_COLOR` · `EMAIL_LOGO_URL` · `EMAIL_RESULT_PAGE_URL` 네 줄을 쓰고(다른 줄은 그대로 둔다) Trigger Email 확장을 설치한다.
- 결과 페이지 배포가 실패하면 네 줄과 확장은 바꾸지 않고 `FAIL:` 로 멈춘다.
- SMTP 비밀번호 secret 이 아직 없으면 Firebase CLI 가 값을 묻는다 — 발송 서비스의 SMTP 비밀번호(Resend 는 API key)를 넣는다.
- 터미널 입력을 받을 수 있는 터미널에서 실행한다.

```bash
bash scripts/deploy_email.sh dev kit --apply
```

마지막 줄이 `DEPLOY OK dev target=kit mode=kit` 이면 끝난 것이다 — `https://<your-project-id>.web.app/` 에 결과 페이지가 올라가 있고, `kit` 메일의 링크가 이 페이지를 연다.
- `functions/.env.<your-project-id>` 의 네 줄은 이 명령이 config 로 다시 쓰므로 직접 고치지 않는다.
- `appName` 은 비어 있으면 안 되고 `"` · `\` · `$` · 백틱 · 줄바꿈을 쓸 수 없다.
- `appName` · `brandColor` · 로고를 바꾸면 ④ 와 ⑥ 을 다시 한다.
- 출력의 `next:` 세 줄은 ⑤ · ⑥ · ⑦ 에서 그 순서로 실행할 명령이다.

**⑤ 메일 문서를 지우는 TTL 정책을 켠다.**
- 프로젝트마다 한 번 실행한다.
- 확장은 보낸 메일마다 `mail` 컬렉션에 문서(받는 주소 · 링크가 들어 있다)를 남기는데, 이 정책을 켜면 하루 뒤 지워진다.
- 실제 삭제는 만료 뒤 보통 24시간 안에 일어난다.
- 이 명령은 끝날 때까지 몇 분 걸릴 수 있다.

```bash
gcloud firestore fields ttls update delivery.expireAt --collection-group=mail --enable-ttl --project <your-project-id>
```

**⑥ 메일 함수를 배포한다.**
- 아래 배포 스크립트로 배포한다.
- 옵션 없이 실행한 출력에 `mode: kit` 이 있고 `functions` 목록에 `sendVerificationMail` · `sendPasswordResetMail` 이 있는지 본 뒤 `--apply` 를 붙인다.
- ④ 의 `--apply` 를 하지 않았으면 `--apply` 가 `FAIL:` 로 멈춘다.
- 위저드 함수 단계는 이 두 함수의 공개 호출을 확인하지 않는다 — 인증 없이 보낸 POST(`curl -X POST <함수 URL> -H 'Content-Type: application/json' -d '{"data":{}}'`)가 `401` 이면 정상이고, `403` 이면 첫 배포가 도중에 끊겨 공개 호출이 빠진 것이다 — Google Cloud 콘솔 → Cloud Run 의 그 서비스(`sendverificationmail` · `sendpasswordresetmail`)의 「보안」 탭 → 「인증」 에서 「공개 액세스 허용」 을 고른다.

```bash
bash scripts/deploy_functions.sh dev
bash scripts/deploy_functions.sh dev --apply
```

배포는 배포 스크립트로만 한다 — 인자 없는 `firebase deploy` 는 `firebase.json` 의 모든 대상(확장 포함)을 배포하므로 쓰지 않는다.

**⑦ 확장 함수에 호출 권한을 준다.**
- 프로젝트마다 한 번 실행한다.
- Trigger Email 확장이 메일 문서를 받아 처리하는 함수(`ext-firestore-send-email-processqueue`)는 기본 Compute 서비스 계정으로 호출된다.
- 조직 정책 등으로 이 계정에 권한이 자동으로 붙지 않은 프로젝트에서는 호출이 거부돼 메일이 나가지 않으므로, 이 단계는 모든 프로젝트에서 실행한다 — 이미 권한이 있어도 다시 실행한 결과는 같다.
- 아래 명령은 ④ 출력의 `next:` 셋째 줄과 같고, 프로젝트 번호는 명령 안의 `gcloud projects describe` 가 채운다.

```bash
gcloud run services add-iam-policy-binding ext-firestore-send-email-processqueue --region=us-central1 --member=serviceAccount:$(gcloud projects describe <your-project-id> --format='value(projectNumber)')-compute@developer.gserviceaccount.com --role=roles/run.invoker --project <your-project-id>
```

성공하면 `Updated IAM policy for service [ext-firestore-send-email-processqueue].` 가 나온다.

**⑧ 앱을 다시 빌드해 실행한다.**
- `emailDelivery` 는 빌드 때 들어간다.

```bash
fvm flutter run --flavor dev --dart-define-from-file=config/dev.json
```

**메일 문구 · 모양 바꾸기.**
- 문구는 `functions/src/email/copy.json` 의 `mail.` 로 시작하는 키(ko · en · ja), 모양은 `functions/src/email/templates/` 의 `verify_email.hbs` · `reset_password.hbs` 다.
- 바꾼 뒤 ⑥ 으로 함수를 다시 배포한다.

### 확인 방법

- Resend 를 쓰면 Resend 대시보드의 Domains 목록에서 그 도메인의 Status 가 `Verified` 다.
- 앱에서 이메일로 가입하거나 인증 대기 화면에서 「인증 메일 재전송」 을 누른다.
  - 받은 메일의 보낸 사람이 `DEFAULT_FROM` 이고, 머리에 앱 이름(로고를 올렸으면 로고) · 버튼 색이 `brandColor` · 문구가 앱 언어다.
  - 메일의 링크를 열면 결과 페이지(`https://<your-project-id>.web.app/`)에 앱 언어로 「이메일 인증 완료」 가 보이고, 앱으로 돌아가면 인증이 반영된다(바로 반영되지 않으면 「인증 확인」 을 누른다).
- 이메일 로그인 화면의 「비밀번호를 잊으셨나요?」 로 받은 재설정 메일도 같은 모양이고, 링크를 열면 「새 비밀번호 설정」 폼이 보인다.
  - 8자 이상으로 바꾸면 「비밀번호 변경 완료」 가 보이고, 앱에서 새 비밀번호로 로그인된다.
- Firebase Console → Firestore Database 의 `mail` 컬렉션에 보낸 메일마다 문서가 생기고, 문서의 `delivery.state` 가 `SUCCESS` 가 된다.

### 문제 해결

- **메일이 오지 않는다.**
  - Firebase Console → Firestore Database 의 `mail` 컬렉션에서 최근 문서를 연다.
  - 문서가 없으면 메일 함수가 메일을 만들지 못한 것이다.
    - Firebase Console → Functions 의 로그에서 `sendVerificationMail` · `sendPasswordResetMail` 의 오류를 본다.
    - `email_brand_unset` 이나 `email_result_page_unset` 이 있으면 ④ 의 `--apply` 뒤 ⑥ 으로 함수를 다시 배포한다.
  - 문서는 있는데 `delivery` 필드가 없으면 아래 「메일 문서에 `delivery` 가 생기지 않는다」 를 본다.
  - `delivery.state` 가 `ERROR` 면 `delivery.error` 에 발송 서비스가 거부한 사유가 있다.
    - Resend 는 도메인을 인증하기 전 Resend 계정 주소가 아닌 받는 사람을 `You can only send testing emails to your own email address` 로 거부한다 — ① 의 도메인 인증을 끝내고 `DEFAULT_FROM` 을 그 도메인 주소로 바꾼 뒤 ④ 를 다시 한다.
    - `DEFAULT_FROM` 의 도메인 인증이 끝나지 않았으면 Resend 는 `550 The <내 도메인> domain is not verified` 로 거부한다 — Domains 목록의 Status 가 `Verified` 가 된 뒤 앱에서 다시 보낸다.
  - `delivery.state` 가 `SUCCESS` 인데 받은 편지함에 없으면 스팸함을 보고 ① 의 SPF · DKIM · DMARC 레코드를 확인한다.
- **메일 문서에 `delivery` 가 생기지 않는다.**
  - 확장 함수가 문서를 처리하지 못한 것이다.
  - Google Cloud Console → Cloud Run 에서 `ext-firestore-send-email-processqueue` 서비스의 로그에 HTTP 403 이 있으면 확장 함수를 부르는 서비스 계정에 호출 권한이 없다.
  - 아래 명령(「켜기」 ⑦ 과 같다)을 실행한다.
  - 권한이 생기면 기다리던 메일은 하루 안에 다시 전달된다.

```bash
gcloud run services add-iam-policy-binding ext-firestore-send-email-processqueue --region=us-central1 --member=serviceAccount:$(gcloud projects describe <your-project-id> --format='value(projectNumber)')-compute@developer.gserviceaccount.com --role=roles/run.invoker --project <your-project-id>
```

- **메일 링크를 열면 「문제가 발생했습니다」 가 뜬다.**
  - [결과 페이지 절](#인증-결과-페이지-바꾸기) 「문제 해결」 을 본다.
- **앱에 「요청이 너무 많습니다. 잠시 후 다시 시도해 주세요.」 가 뜬다.**
  - 같은 계정이나 같은 주소로 짧은 시간에 여러 번 보냈다.
  - 잠시 뒤 다시 보낸다.
  - 한도는 `functions/src/email/send_verification_mail.ts` · `functions/src/email/send_password_reset_mail.ts` 위쪽 상수다.
- **`deploy_email.sh` 가 `FAIL:` 줄을 출력하고 멈춘다.**
  - 그 줄이 고칠 것을 알려 준다 — `emailDelivery` 가 `kit` 이 아니다(②) · `firebaseWebApiKey` 가 비었거나 자리표시 값이다(②) · 확장 값 파일이 없거나 값이 빈 키 · 예시 자리표시(`<your-…>`)가 남은 키(③) · `appName` 이 비었거나 쓸 수 없는 문자 · 결과 페이지 빌드 · 배포 실패(④).
  - 고친 뒤 다시 실행한다.
- **④ 의 `--apply` 가 `Could not determine the default site for the project.` 를 출력하고 `FAIL:` 로 멈춘다.**
  - Hosting 기본 사이트가 없다.
  - 「전제」 의 안내대로 만든 뒤 ④ 를 다시 한다.
- **④ 의 `--apply` 가 secret 값을 묻지 못하고 끝난다.**
  - 터미널 입력을 받을 수 없는 환경에서 실행했다.
  - 일반 터미널에서 다시 실행한다.
- **④ 의 `--apply` 가 확장 단계에서 `Permission denied while using the Eventarc Service Agent` 를 출력하고 `FAIL:` 로 멈춘다.**
  - 프로젝트에서 Eventarc 를 처음 쓰면 권한이 퍼질 때까지 몇 분 걸린다.
  - 몇 분 뒤 ④ 의 `--apply` 를 다시 실행한다.
  - SMTP 비밀번호 secret 이 이미 만들어졌으면 값을 다시 묻지 않는다.
- **`firebase` 모드에서 재설정 메일이 앱 언어와 다른 언어로 온다.**
  - Console 에서 재설정 메일 본문을 직접 고치면 그 본문 하나가 쓰인다.
  - 앱 언어마다 다른 본문이 필요하면 `kit` 을 쓴다.

### 끄기

`config/dev.json` 의 `emailDelivery` 를 빈 값(`""`) 또는 `firebase` 로 바꾸고 앱을 다시 빌드한다.
- 그 뒤 메일은 Firebase 가 보내고, 메일 링크는 Firebase 기본 페이지로 열린다.
- `kit` 으로 이미 보낸 메일의 링크는 결과 페이지로 계속 열린다 — 결과 페이지는 지우지 않고 둔다.
- `firebase` 모드에서는 `bash scripts/deploy_functions.sh dev` 가 메일 함수를 배포하지 않고 `deploy_email.sh` 의 `kit` · `hosting` 대상은 `FAIL:` 로 멈춘다.

이미 설치한 확장과 메일 함수는 남겨 둬도 된다 — 앱이 부르지 않는다.
- 지우려면 아래 명령을 쓴다.
- 함수는 이름으로 지운다.

```bash
firebase functions:delete sendVerificationMail sendPasswordResetMail --region asia-northeast3 --project <your-project-id>
```

확장은 저장소 밖의 빈 디렉터리에서 지운다.
- 저장소 안에서 실행하면 Firebase CLI 가 `firebase.json` 의 확장 항목과 `extensions/firestore-send-email.env` 까지 지운다.
- 아래 명령은 임시 디렉터리에서 실행하고 삭제 여부를 한 번 묻는다.

```bash
( cd "$(mktemp -d)" && firebase ext:uninstall firestore-send-email --immediate --project <your-project-id> )
```

`mail` 컬렉션의 TTL 정책은 남겨 둬도 된다.

## 인증 결과 페이지 바꾸기

`kit` 발송 모드 메일의 링크를 눌렀을 때 열리는 웹 페이지(결과 페이지)의 앱 이름 · 색 · 로고 · 문구 · 모양을 바꾸는 절차다.
- 결과 페이지는 [발송 모드 절](#인증-메일-발송-모드-켜고-끄기) 「켜기」 ④ 가 함께 배포하고, 인증 · 비밀번호 재설정 링크를 메일 링크의 언어(한국어 · 영어 · 일본어)로 표시한다 — 앱이 보내는 메일의 언어는 앱 언어다.
- `firebase` 모드에서는 메일 링크가 Firebase 기본 페이지로 열리고 이 페이지를 쓰지 않으므로 이 절을 건너뛴다.
- `kit` 모드에서 이 절을 하지 않아도 페이지는 config 의 `appName` · `brandColor` 와 로고 파일대로 나온다.

**전제:**

- [발송 모드 절](#인증-메일-발송-모드-켜고-끄기) 「켜기」 를 끝내 `config/dev.json` 의 `emailDelivery` 가 `kit` 이다.
- PATH 에 Firebase CLI(`firebase`) · `node` · `jq` 가 있고 `firebase login` 이 되어 있다.

### 바꾸고 배포하기

예시는 dev flavor 기준이고, stg · prod 는 `dev` 자리에 flavor 이름을 넣는다.
- `<your-project-id>` 는 `config/dev.json` 의 `firebaseProjectId` 값이다.

**① 앱 이름 · 색을 정한다.**
- `config/dev.json` 의 `appName` 이 페이지 머리에 나오는 이름이고, `brandColor` 가 버튼 · 강조 색이다.
- `brandColor` 는 `#RRGGBB` 형식이고, 비우거나 형식이 틀리면 `#673AB7` 로 칠한다.
- 같은 `brandColor` 가 앱 테마 색에도 쓰인다([위저드가 채우는 설정 키](setup.md#위저드가-채우는-설정-키) 표).
- 아래는 example 파일의 값이다.

```json
"appName": "StarterKit Dev",
"brandColor": "#673AB7"
```

**② (선택) 로고 파일을 넣는다.**
- 로고를 PNG 로 `hosting/public/logo.png` 에 둔다.
- 높이 120px(화면에는 높이 40px 로 줄여 보인다) · 폭 480px 이하를 권장한다.
- 결과 페이지에서 로고는 흰 바탕 위에 놓이므로(다크 모드에서도 같다) 흰 바탕에서 잘 보이는 그림을 쓴다.
- SVG 는 쓸 수 없다 — 메일 앱이 SVG 를 표시하지 않는다.
- 파일이 없으면 페이지 머리에 `appName` 이 글자로 나온다.
- 같은 로고 파일이 `kit` 발송 모드 메일의 머리에도 쓰인다.
- 메일 앱은 다크 모드에서 메일 바탕을 어둡게 바꿀 수 있으므로 투명 바탕 대신 바탕을 채운 PNG 를 쓴다.

**③ 페이지를 다시 배포한다.**
- 문구 · 모양만 바꿨을 때 쓴다.
- 먼저 옵션 없이 실행한다.
- 이 명령은 `config/dev.json` 으로 페이지를 빌드하고 프로젝트 ID 와 배포 명령을 출력할 뿐 Firebase 에는 아무것도 바꾸지 않는다.

```bash
bash scripts/deploy_email.sh dev hosting
```

출력의 `project:` 가 내 프로젝트 ID 인지, `BUILD OK` 줄의 `logo=` 가 로고 파일 유무(`1` = 있음 · `0` = 없음)와 맞는지, 마지막 줄이 `DRY-RUN OK dev target=hosting` 으로 시작하는지 본다.
- 맞으면 `--apply` 를 붙여 배포한다.
- 마지막 줄이 `DEPLOY OK dev target=hosting` 으로 시작하면 `https://<your-project-id>.web.app/` 에 페이지가 올라간 것이다.

```bash
bash scripts/deploy_email.sh dev hosting --apply
```

`config/dev.json` 의 `emailDelivery` 가 `kit` 이 아니면 이 명령은 `FAIL:` 로 멈춘다.
- 앱 이름 · 색 · 로고는 `kit` 메일에도 들어가므로, 바꿨다면 ③ 대신 [발송 모드 절](#인증-메일-발송-모드-켜고-끄기) 「켜기」 ④ · ⑥ 을 다시 한다 — ④ 가 결과 페이지도 다시 배포한다.

배포는 배포 스크립트로만 한다 — 인자 없는 `firebase deploy` 는 `firebase.json` 의 모든 대상(확장 포함)을 배포하므로 쓰지 않는다.

페이지만 바꿀 때는 앱을 다시 빌드하지 않아도 된다.
- `brandColor` 를 바꿨다면 앱 테마 색도 바뀌므로 앱을 다시 빌드한다.

### 문구 · 모양 바꾸기

- **문구.**
  - `functions/src/email/copy.json` 의 `page.` 로 시작하는 키다(ko · en · ja).
  - 세 언어의 키는 같아야 한다 — `functions/` 에서 `pnpm test` 가 확인한다.
  - 같은 파일의 `mail.` 로 시작하는 키는 `kit` 발송 모드 메일 문구다.
- **앱 버튼 이름과 함께 바꾼다.**
  - 페이지 문구는 앱 버튼 이름 「인증 확인」 · 「인증 메일 재전송」 · 「비밀번호를 잊으셨나요?」 를 그대로 인용한다.
  - `lib/l10n/app_*.arb` 에서 그 버튼 이름을 바꾸면 `copy.json` 의 같은 문구도 고친다.
- **모양.**
  - `hosting/public/` 의 `index.html` · `page.css` · `page.js` 다.
- 바꾼 뒤에는 「바꾸고 배포하기」 ③ 으로 다시 배포한다.
  - `mail.` 키를 바꿨다면 [발송 모드 절](#인증-메일-발송-모드-켜고-끄기) 「켜기」 ⑥ 으로 함수도 다시 배포한다.

### 커스텀 도메인

메일 링크가 여는 결과 페이지 주소는 `https://<your-project-id>.web.app/` 다 — 배포 스크립트가 이 주소를 메일 함수 값으로 쓴다.
- Hosting 에 내 도메인을 연결해도(공식 안내: <https://firebase.google.com/docs/hosting/custom-domain>) 메일 링크 주소는 바뀌지 않는다.
- 내 도메인에서 페이지를 열려면 같은 도메인을 Firebase Console → Authentication → 설정 → 승인된 도메인에도 추가한다 — 페이지의 Authentication 요청이 그 도메인에서 나간다.

### 확인 방법

- 브라우저로 `https://<your-project-id>.web.app/?lang=ko` 를 열면 앱 이름(로고를 넣었으면 로고) 머리 아래 「이 링크는 사용할 수 없습니다」 화면이 보인다 — 메일 링크 없이 열었기 때문이다.
- 메일 링크로 여는 확인은 [발송 모드 절](#인증-메일-발송-모드-켜고-끄기) 「확인 방법」 이다.

### 문제 해결

- **링크를 열면 「문제가 발생했습니다」 가 뜬다.**
  - 페이지의 Firebase Authentication 요청이 거부된 것이다.
  - `config/dev.json` 의 `firebaseWebApiKey` 가 Google Cloud Console → API 및 서비스(APIs & Services) → 사용자 인증 정보(Credentials) 에서 `Browser key (auto created by Firebase)` 의 「키 표시」 로 본 값과 같은지 확인하고, 고쳤으면 「바꾸고 배포하기」 ③ 으로 다시 배포한다.
  - Firebase Console → App Check 에서 Authentication 시행이 켜져 있으면 끈다.
  - 결과 페이지는 요청에 Referer 를 싣지 않으므로, 웹사이트(HTTP 리퍼러) 제한이 걸린 키는 허용 목록에 무엇을 적어도 이 페이지에서 거부된다.
  - Google Cloud Console → API 및 서비스(APIs & Services) → 사용자 인증 정보(Credentials) 에서 그 키의 애플리케이션 제한사항이 「없음」 이 아니면, 그 제한을 「없음」 으로 되돌리거나 애플리케이션 제한사항이 「없음」 인 키(Firebase 가 만든 Browser key 기본값)를 따로 골라 `firebaseWebApiKey` 에 넣고 「바꾸고 배포하기」 ③ 으로 다시 배포한다.
  - 그래도 같으면 브라우저 개발자 도구의 네트워크 탭에서 `identitytoolkit.googleapis.com` 요청의 응답 코드와 메시지를 본다.
- **배포 스크립트가 `FAIL:` 줄을 출력하고 멈춘다.**
  - 그 줄이 고칠 것을 알려 준다(예: `config/dev.json` 이 없다 · `emailDelivery` 가 `kit` 이 아니다 · `appName` 이 비어 있다 · `firebaseWebApiKey` 가 비었거나 자리표시 값이다).
  - 고친 뒤 다시 실행한다.
- **`warn:` 줄이 `brandColor` 형식을 알린다.**
  - 값을 `#RRGGBB` 로 고친다.
  - 고치기 전에는 `#673AB7` 로 칠한다.
- **로고가 보이지 않는다.**
  - `BUILD OK` 줄이 `logo=0` 이면 파일 위치 · 이름(`hosting/public/logo.png`)을 확인한다.
  - 로고를 바꾼 뒤에는 [발송 모드 절](#인증-메일-발송-모드-켜고-끄기) 「켜기」 ④ · ⑥ 을 다시 한다.

### 되돌리기

로고를 빼려면 `hosting/public/logo.png` 를 지우고 [발송 모드 절](#인증-메일-발송-모드-켜고-끄기) 「켜기」 ④ · ⑥ 을 다시 한다 — 페이지와 메일 머리가 `appName` 글자로 돌아간다.
- 문구 · 모양은 바꾼 파일을 킷 판으로 되돌린 뒤 「바꾸고 배포하기」 ③ 으로 다시 배포한다.
- 결과 페이지를 쓰지 않으려면 발송 모드를 `firebase` 로 끈다([발송 모드 절](#인증-메일-발송-모드-켜고-끄기) 「끄기」) — 그 뒤 메일 링크는 Firebase 기본 페이지로 열린다.

## Firebase 서비스 쓰기

킷에 들어 있는 Firebase 서비스 — 알림(FCM) · Remote Config · Cloud Storage · Firestore · Cloud Functions — 를 내 앱에 맞게 쓰는 법이다.
- Firestore · Storage rules 배포 · 기본 버킷 · 함수 배포는 위저드가 이미 했다.
- 이 절은 그 뒤 내가 고치는 파일과 직접 하는 일만 다룬다.
- 예시는 dev flavor 기준이고, `<your-project-id>` 는 `config/dev.json` 의 `firebaseProjectId` 값이다.

### FCM 알림

앱이 포그라운드 · 백그라운드 · 종료 상태 어디에 있든 같은 모양의 시스템 알림이 뜨고, 알림을 탭하면 payload `data.route` 의 화면이 열린다.
- 알림은 내 서버나 함수가 `users/{uid}/fcmTokens` 의 기기 토큰으로 보낸다.
- 킷이 직접 보내는 알림은 [알림 시험 발송](#알림-시험-발송) 하나다.
- 앱이 보이는 동안 온 알림 가운데 띄우지 않을 것은 내 함수로 정할 수 있다(아래 「포그라운드 표시」).
- 받은 알림을 모아 보여 주는 앱 안 알림함은 없다 — 필요하면 보낼 때 사용자 문서 아래에 알림 문서를 함께 쓰고 목록 화면을 더한다.

**알림 받기 켜기:** 앱의 설정 → 「알림」 → 「알림 받기」 다.
- 게스트가 아닌 사용자에게만 이 섹션이 있다.
- 켤 때만 OS 알림 권한을 묻는다 — 앱 시작 · 홈 · 온보딩에서는 묻지 않는다.
- 허용하면 이 기기의 토큰이 `users/{uid}/fcmTokens/{token}` 에 저장되고, 거부하면 꺼짐 그대로 휴대폰 설정에서 허용하라는 안내가 뜬다.
- 끄면 이 기기의 문서만 지운다.
- 한 계정이 여러 기기를 쓰면 기기마다 문서가 하나다.

**앱이 하는 일:**

- **포그라운드 표시:** Android 는 앱이 떠 있을 때 받은 알림을 로컬 알림(`flutter_local_notifications`)으로 띄우고, iOS 는 OS 기본 모양으로 띄운다.
  - Android 알림 채널은 `general` 하나다.
  - 종류나 화면 상태에 따라 띄우지 않는 법은 [앱이 보이는 동안 온 알림 가리기](#앱이-보이는-동안-온-알림-가리기) 에 있다.
- **탭 이동:** `data.route` 문자열이 허용 목록 `kNotificationRoutableRoutes`(킷 기본 5개와 앱이 `lib/features/notifications/application/app_notification_routes.dart` 에 더한 경로)의 경로와 정확히 같을 때만 그 화면으로 가고, 목록 밖 · 없음 · 외부 URL 은 홈이다.
  - 이동은 홈 화면이 그려진 뒤에 일어난다 — 앱이 종료된 상태에서 탭해도 스플래시 → 홈 → 대상 순서다.
  - 목록과 새 화면을 더하는 법은 [④ 알림 탭으로 열 화면](#-알림-탭으로-열-화면--허용-목록) 에 있다.
- **결과 스택:** 허용 목록 가운데 홈이 아닌 경로(킷 기본의 설정 · 계정 정보 · 약관 둘과 앱이 더한 경로)는 홈 하위 route 라, 알림으로 열면 홈 → (설정) → 대상 스택이 만들어진다(앱 안 부모 화면 아래에 둔 화면은 홈 → 그 부모 → 대상) — 계정 정보 화면은 홈 · 설정 · 계정 정보 3장, 설정 · 약관은 2장이고, 앱바 ← · Android 뒤로 · iOS 스와이프 뒤로로 홈까지 돌아온다.
  - 홈이 맨 아래에 남으므로 계정 정보 화면 위에서도 다음 알림을 받아 이동한다.
  - 중간 화면(설정)도 보이지 않는 아래 장으로 그려지므로, 부모 화면에 처음 그려질 때 도는 작업을 넣으면 이 알림 경로에서도 돈다.
- **로그아웃 · 탈퇴:** 로그아웃 직전에 이 기기의 토큰 문서를 지우고 알림 받기를 꺼짐으로 돌린다 — 같은 기기에 다른 계정으로 로그인하면 알림은 꺼짐으로 시작한다.
  - OS 알림 권한은 건드리지 않는다.
  - 오프라인 등으로 정리가 끝나지 못하면 앱이 기기에 표식을 남겨 다음 기회(같은 계정으로 다시 로그인 · 다른 계정이 알림을 켤 때 · 로그아웃 상태로 앱 시작)에 문서를 지우거나 이전 토큰을 폐기한다.
  - 그 전까지는 이전 계정 앞으로 보낸 알림이 이 기기에 뜰 수 있다.
- **앱 언어 변경:** 켜진 기기 문서의 `locale` 을 바로 바꾼다(`ko` · `en` · `ja`, 그 밖은 `en`).
  - 서버는 이 값으로 알림 문구 언어를 고른다.
- **앱 밖에서 OS 알림 권한을 끔:** 앱으로 돌아오면 스위치가 꺼지고 문서가 지워진다.
  - 다시 허용하고 돌아오면 켜진다.
- **오래 열지 않은 기기:** 켜진 기기는 앱 시작 · 복귀 · 언어 변경 때마다 문서의 `expireAt` 을 지금 + 30일로 다시 쓴다.
  - 지난 문서는 Firestore TTL 정책이 지운다 — 위저드는 이 정책을 켜지 않으므로 아래 명령을 프로젝트마다 한 번 실행한다.
  - 둘째 명령의 상태가 `ACTIVE` 가 되면 켜진 것이다.
  - 실제 삭제는 만료 뒤 보통 24시간 안에 일어나고, 그 사이 남은 문서는 시험 발송 함수가 건너뛰고 지운다.

```bash
gcloud firestore fields ttls update expireAt --collection-group=fcmTokens --enable-ttl --project <your-project-id>
gcloud firestore fields ttls list --collection-group=fcmTokens --project <your-project-id>
```

**iOS 앱 쪽 설정:** APNs 인증 키는 [APNs 인증 키 올리기](setup.md#apns-인증-키-올리기) 대로 올린다.
- 앱에는 Xcode Runner 타깃 → Signing & Capabilities 의 Push Notifications capability 가 있고, `ios/Runner/Runner.entitlements` 의 `aps-environment` 는 `development` 다 — App Store · TestFlight 로 내보내는 빌드는 `production` 이어야 하고 프로비저닝 프로파일과 맞아야 한다.
- `ios/Runner/Info.plist` 의 `UIBackgroundModes` 에 `remote-notification` 이 있다.
- 번들 ID 를 바꿨으면 같은 번들 ID 의 프로비저닝 프로파일에 Push Notifications 가 켜져 있는지 본다.

**Android 빌드 요건:** `flutter_local_notifications` 는 core library desugaring 이 필요하다 — `android/app/build.gradle.kts` 의 `isCoreLibraryDesugaringEnabled = true` 와 `coreLibraryDesugaring(...)` 두 줄을 지우면 Android 빌드가 실패한다.

**백그라운드에서 할 일:** `lib/features/notifications/data/firebase_messaging_background_handler.dart` 의 함수는 지금 아무 일도 하지 않는다.
- data 전용 메시지로 백그라운드 작업을 하려면 여기에 넣는다.
- 별도 isolate 에서 돌므로 다른 Firebase 서비스를 쓰려면 `Firebase.initializeApp()` 을 먼저 부른다.

### 앱이 보이는 동안 온 알림 가리기

앱을 보는 동안 온 알림 가운데 몇 종류(예: 앱 화면이 이미 알려 주는 업적 달성)를 띄우지 않을 때 보는 절이다.
- 킷은 앱이 화면에 보이는 동안 온 푸시마다 `lib/features/notifications/application/app_foreground_notification.dart` 의 `shouldShowAppForegroundNotification` 에 띄울지 묻고, 이 파일은 내 파일이다(킷 판은 모두 띄운다).
- 함수는 푸시의 `data` 전체(`input.data`)와 내 provider 를 읽는 함수(`input.read`)를 받아, 띄우면 `true` 를, 띄우지 않으면 `false` 를 돌려준다.
- Android 와 iPhone 이 같은 함수를 쓰고, 같은 푸시면 `input.data` 도 같다.

알아 둘 동작:
- 앱이 보이는 동안 온 푸시에만 묻는다 — 앱이 뒤에 있거나 꺼져 있을 때 온 푸시는 가린 종류도 그대로 뜬다.
- 제목 · 본문 없이 `data` 만 실은 메시지에는 묻지 않는다.
- 띄우지 않은 푸시는 배너 · 소리 · 배지가 없고, 알림 목록(iPhone 알림 센터 · Android 알림 서랍)에도 남지 않는다.
- 함수는 기다리는 작업 없이 곧바로 답하고 다른 일을 하지 않는다 — iPhone 은 답이 올 때까지 배너를 띄우지 않으므로 함수가 오래 걸리면 배너가 그만큼 늦고, 1초를 넘기면 `false` 로 답해도 뜬다.
- 함수가 오류를 던지면 킷은 그 푸시를 띄우고 오류 보고(Crashlytics)에 앱 실행마다 한 번 남긴다 — 보고에는 오류 타입만 남는다.

**전제:** [FCM 알림](#fcm-알림) 대로 알림을 받을 수 있고, 알림을 내 서버나 함수가 보낸다(함수를 만드는 법은 [Cloud Functions 함수 더하기](#cloud-functions-함수-더하기)).

1. **보내는 쪽에서 푸시의 `data` 에 종류를 싣는다.**
   - 아래 조각의 키 이름 `kind` 와 값 `achievement` 는 예시이고 킷이 정한 이름이 아니다 — 보내는 쪽과 2번 함수가 같은 글자를 쓰면 된다.
   - `data` 의 값은 문자열로 넣는다.

   ```typescript
   data: {route: "/settings", kind: "achievement"},
   ```

2. **`app_foreground_notification.dart` 의 함수를 내 판정으로 바꾼다.**
   - 킷 판 함수 세 줄(`bool shouldShowAppForegroundNotification(` 부터 `) => true;` 까지)을 아래 함수로 바꾼다 — `kind` 가 `achievement` · `level_up` 인 푸시는 앱이 보이는 동안 띄우지 않는다.

   ```dart
   bool shouldShowAppForegroundNotification(AppForegroundNotificationInput input) {
     const hiddenKinds = <String>{'achievement', 'level_up'};
     return !hiddenKinds.contains(input.data['kind']);
   }
   ```

   - 화면 상태로도 가리려면 함수 첫 줄에 아래 꼴을 더한다 — `isRunningProvider` 는 예시 이름이고, 내 앱의 `bool` provider 로 바꾼 뒤 그 파일을 import 한다.

   ```dart
   if (input.read(isRunningProvider)) return false;
   ```

3. **분석 · 시험을 돌린다.**
   - 킷 시험은 이 함수 대신 시험용 함수를 넣으므로 함수를 바꿔도 그대로 통과한다.

   ```bash
   fvm dart analyze
   fvm flutter test
   ```

**확인 방법:** 앱을 화면에 띄운 채 가린 종류와 다른 종류의 푸시를 하나씩 보낸다.
- 가린 종류는 배너도 소리도 없고 알림 목록에도 없으며, 다른 종류는 뜬다.
- 앱을 홈 화면으로 내린 뒤 가린 종류를 다시 보내면 뜬다.
- 데모 화면의 「나에게 테스트 알림 보내기」 는 `data` 에 `route` 하나만 실으므로, 종류로 가리는 함수는 내 서버나 함수가 보낸 푸시로 확인한다.

**문제 해결:**
- **Android 에서는 가려지는데 iPhone 에서는 가린 종류도 뜬다.**
  - 내 `ios/Runner/AppDelegate.swift` 가 알림 delegate(`UNUserNotificationCenter.current().delegate`)를 먼저 달면, 킷은 그 자리를 건드리지 않고 iPhone 에서 이 함수를 부르지 않는다.
  - 그 줄이 필요 없으면 지우고, 필요하면 그 delegate 의 `willPresent` 에서 직접 가린다.
  - 내가 더한 플러그인이 등록되면서 그 자리를 자기 것으로 바꾸면, 킷이 단 delegate 가 밀려나 이 함수가 불리지 않을 수 있다.
  - 그 플러그인에 알림 delegate 를 달지 않는 설정이 있으면 그렇게 두고, 없으면 그 플러그인이 앱이 보이는 동안의 표시를 정하는 자리에서 가린다.
- **iPhone 에서는 함수가 `true` 를 돌려줘도 뜨지 않는다.**
  - `lib/features/notifications/data/messaging_service.dart` 의 `setForegroundPresentationOptions` 에서 `alert` · `badge` · `sound` 를 껐으면, iPhone 은 띄우라는 답에도 그 값대로 띄우지 않는다.
  - 셋을 킷 판처럼 `true` 로 돌리고, 가리는 일은 이 함수로 옮긴다.
- **가린 종류가 두 플랫폼 모두에서 뜬다.**
  - 보낸 `data` 의 키 · 값 글자가 함수가 보는 글자와 같은지 본다.
  - debug 빌드 로그에 `foreground notification decider failed: <오류 타입>` 이 보이면 함수가 오류를 던진 것이다.

**되돌리기:** 함수를 킷 판처럼 늘 `true` 를 돌려주게 되돌린다 — 앱이 보이는 동안 온 푸시가 모두 뜬다.

### Remote Config

앱을 다시 배포하지 않고 값을 바꾸는 스위치 · 문구는 `FeatureFlag` enum(`lib/core/remote_config/feature_flag.dart`)에 둔다.
- enum 이 Remote Config 키 이름과 기본값을 함께 갖고, 앱이 시작할 때 그 기본값을 넣으므로 콘솔에 키가 없어도 기본값으로 동작한다.
- 값은 `featureFlagsProvider` 로 읽는다.
- 앱이 떠 있으면 콘솔에서 게시한 값이 보통 몇 초 안에 반영되지만 몇 분 걸리기도 한다.
- 로그인 수단 버튼을 숨기는 키는 이 enum 밖에 있다 — [Kill Switch 로 로그인 수단 막기](#kill-switch-로-로그인-수단-막기).

**본보기 = 홈 공지 배너:**

| 키 | 데이터 유형 | 기본값 | 뜻 |
|---|---|---|---|
| `announcement_banner_enabled` | Boolean | `false` | 배너 스위치 |
| `announcement_message_ko` | String | `''` | 한국어 앱 문구 |
| `announcement_message_en` | String | `''` | 영어 앱 문구 · 다른 언어 칸이 비었을 때의 대체 문구 |
| `announcement_message_ja` | String | `''` | 일본어 앱 문구 |

- **보이는 조건:** 스위치가 `true` 이고, 앱 언어 칸 → 비었으면 en 칸 순서로 고른 문구가 비어 있지 않고(공백만 있는 칸도 빈 칸으로 본다), 그 문구가 사용자가 닫은 문구와 다를 때다.
  - 게스트 · 가입자 모두에게 홈 AppBar 바로 아래에 보인다.
- **닫기:** 사용자가 닫은 문구를 기기에 기억한다.
  - 같은 공지를 다시 보이려면 문구를 바꾼다 — 공백 하나만 달라도 다른 문구다.
  - 앱은 문구를 자르거나 다듬지 않고 링크 · 마크업도 해석하지 않는다.
- **문구 길이:** 360 dp 폭에서 3줄 이내(한국어 약 60자)를 권장한다.
  - 배너가 고정이라 길수록 본문을 가린다.

**콘솔에 키 만들기:** 위저드는 Remote Config 를 바꾸지 않는다.
- [Kill Switch](#kill-switch-로-로그인-수단-막기) 단계 ① ~ ③ 과 같은 화면에서 위 표의 네 키를 이름 · 데이터 유형 그대로 만들고 게시한다.
- 스위치를 `true` 로, `announcement_message_ko` 에 문구를 넣고 게시하면 실행 중인 앱에 배너가 나타난다.

**스위치 더하기:** `FeatureFlag` enum 에 `myFeatureEnabled('my_feature_enabled', false),` 꼴로 한 줄을 더하고, 쓰는 곳에서 `ref.watch(featureFlagsProvider).boolValue(FeatureFlag.myFeatureEnabled)` 로 읽는다.
- 기본값은 앱 시작 때 함께 들어간다.
- 콘솔에 같은 이름의 키를 만들어 값을 바꾼다.

### Cloud Storage · 프로필 사진

킷의 Storage 본보기는 프로필 사진이다. 사진은 `users/{uid}/profile/avatar.jpg` 하나를 덮어쓴다(`profilePhotoPath` · `lib/features/settings/data/profile_photo_repository.dart`).

- **쓰는 법(앱 사용자):** 설정 → 계정 정보 화면 「프로필」 의 첫 행(프로필 사진)을 누르면 시트가 뜬다.
  - 「갤러리에서 사진 선택」 으로 고른 사진은 올리기 전에 줄여(`maxWidth: 1024` · `imageQuality: 85`) 올리고, 설정 계정 행 · 계정 정보 화면이 다시 시작하지 않아도 새 사진을 보인다.
  - 「올린 사진 삭제」 는 확인 창 없이 지우고 소셜 계정 사진(없으면 기본 아바타)으로 돌아간다.
  - JPEG · PNG · GIF 가 아닌 파일, 끝까지 읽을 수 없는 파일, 5MB 를 넘는 파일은 올리지 않고 「이 사진은 사용할 수 없습니다. 다른 사진을 선택해 주세요.」 를 보인다.
  - 폰에 HEIC · WebP 로 저장된 사진은 `image_picker` 가 JPEG 나 PNG 로 바꿔 넘기므로 올라간다. HEIC 를 열지 못하는 옛 Android 폰에서는 바뀌지 않은 채 넘어와 올리지 않는다.
  - 게스트에게는 사진 행이 없다.
  - 지금 사진을 바꿀 수 없는 사용자에게 시트 대신 까닭을 보이는 법은 [프로필 사진 바꾸기를 막고 까닭 알리기](#프로필-사진-바꾸기를-막고-까닭-알리기) 에 있다.
- **권한 창이 없다:** Android 는 Photo Picker, iOS 는 PHPicker 를 쓴다 — 저장소 · 사진 권한 창이 뜨지 않는다.
  - 카메라 촬영은 없다.
  - iOS 의 `ios/Runner/Info.plist` `NSPhotoLibraryUsageDescription` 은 영어 한 문장이다.
- **rules:** `storage.rules` 는 본인 `users/{uid}/` 아래만 읽고 쓰게 하고, 쓰기는 게스트가 아닌 사용자 · 5MB 이하 · `image/` 형식만 허용한다.
  - 본인 경로 아래는 어떤 경로 · 몇 개든 쓸 수 있다 — 사진 한 장만 쓸 거면 match 를 `match /users/{userId}/profile/avatar.jpg` 로 좁히고 rules 시험의 경계 경우를 함께 고친다.
  - 앱도 올리기 전에 같은 상한(`kProfilePhotoMaxBytes`)으로 크기를 본다 — 상한을 바꾸면 두 곳을 함께 고친다.
- **메타데이터는 올리기 전에 지운다:** 촬영 위치 · 기종 · 촬영 시각 · 설명 글을 지우고 방향과 색 정보만 남긴다(`stripPhotoMetadata` · `lib/features/settings/data/photo_metadata_stripper.dart`).
  - 다시 압축하지 않으므로 화질은 그대로다.
  - 사진을 Storage 에 올리는 코드를 더하면 그 코드도 원본이 아니라 `stripPhotoMetadata` 가 돌려준 `bytes` 를 `putData` 로 올린다. 돌려준 값이 null 이면 올리지 않는다.
- **보이는 사진 · 이름의 순서:** 설정 계정 행 · 계정 정보 화면이 같은 규칙을 쓴다(`lib/features/auth/domain/profile_display.dart`).

| 순서 | 사진 | 이름 |
|---|---|---|
| 1 | 앱에 올린 사진(`users/{uid}.customPhotoUrl`) | 계정 이름(Auth `displayName`) |
| 2 | 계정 사진(Auth `photoURL`) | 로그인 수단 프로필 이름(가입 수단 먼저, 없으면 연결된 수단 가운데 첫 값) |
| 3 | 로그인 수단 프로필 사진(같은 순서) | 계정 정보 화면은 「-」, 설정 계정 행은 이메일(없으면 「-」) |
| 4 | 기본 아바타 | — |

- **자르기 화면은 없다:** 사진은 원형 40 dp 에 가운데를 맞춰 그린다.
  - 자르기 · 필터를 넣으려면 패키지를 고르기 전에 [iOS 의존성 관리 (SPM)](#ios-의존성-관리-spm) ③ 대로 SPM 지원부터 확인한다.
  - 고른 사진(`XFile`)을 받아 자른 사진(`XFile`)을 돌려주는 함수(예: `cropPhoto`)를 만들고, `profile_photo_repository.dart` 의 `final edited = picked;` 를 `final edited = await cropPhoto(picked);` 로 바꾼다.
  - 함수가 취소를 null 로 알리면(`XFile?`) 바로 다음 줄에 `if (edited == null) return null;` 을 더한다.
  - 이 줄은 크기 검사와 메타데이터 지우기보다 앞이다 — 자른 결과도 5MB 검사를 거치고, 자르기 패키지가 붙인 메타데이터도 지워지고, `contentType` 은 자른 결과의 형식대로 정해진다.
- **탈퇴하면:** 서버가 `users/{uid}/` 아래 Storage 파일을 계정 삭제보다 먼저 모두 지운다.
  - 본인 경로 아래 파일이 많을수록 탈퇴가 오래 걸린다.
  - Firebase 콘솔이나 Admin SDK 단건 삭제(`deleteUser`)로 계정을 지우면 계정 삭제 정리 함수가 삭제 뒤에 같은 파일을 지운다 — 지우는 길마다의 정리는 [알아 둘 동작](#알아-둘-동작) 의 「회원탈퇴」 에 있다.

### 프로필 사진 바꾸기를 막고 까닭 알리기

이용이 정지된 사용자처럼 지금 프로필 사진을 바꿀 수 없는 사람에게, 사진 메뉴 대신 까닭을 보여 줄 때 보는 절이다.
- 킷은 계정 정보 화면의 프로필 사진 행을 누르면 사진 메뉴를 열기 전에 `lib/features/settings/presentation/app_profile_photo_menu.dart` 의 `shouldOpenAppProfilePhotoMenu` 에 열지 묻고, 이 파일은 내 파일이다(킷 판은 늘 연다).
- 함수는 창을 띄울 context(`input.context`)와 내 provider 를 읽는 함수(`input.read`)를 받아, 메뉴를 열면 `true` 를, 열지 않으면 `false` 를 돌려준다.
- `false` 면 킷은 메뉴를 열지 않고 아무것도 보이지 않는다 — 까닭을 알리는 창은 이 함수 안에서 띄운다.

알아 둘 동작:
- 알려 주는 자리이고 쓰기를 막는 장치가 아니다 — 실제로 막으려면 `storage.rules` 의 쓰기 규칙과 `firestore.rules` 의 `customPhotoUrl` 규칙에 그 조건을 더한다([Firestore 저장소 · 보안 규칙](#firestore-저장소--보안-규칙)).
- 함수가 답할 때까지 행을 다시 눌러도 아무 일이 없다 — 메뉴도 내 창도 두 번 열리지 않는다.
  - 함수가 끝나지 않으면 화면을 나갔다 들어올 때까지 행이 눌리지 않으므로, 서버에 물어보는 일에는 시간 제한을 둔다.
- 함수가 오류를 던지면 킷은 `true` 로 답한 것으로 보고 오류 보고(Crashlytics)에 남긴다 — 보고에는 오류 타입만 남는다.
- `true` 여도 그때 계정 정보 화면이 맨 앞이 아니거나 로그아웃했거나 사진을 바꾸는 중이면 메뉴를 열지 않는다.
  - 다른 화면으로 옮겨 갔거나 내 창이 아직 떠 있으면 맨 앞이 아니다 — 내 창은 닫힌 뒤에 답한다.
- 계정 정보 화면의 프로필 사진 행에만 묻는다 — 내가 만든 화면에서 사진을 바꾸는 길은 그 화면에서 막는다.

1. **창 문구 키를 ARB 세 파일에 더하고 `fvm flutter gen-l10n` 을 돌린다.**
   - 넣는 자리와 설명(`@` 키) 규칙은 [⑦ ARB 세 언어](#-arb-세-언어) 와 같다.

   `lib/l10n/app_en.arb`:

   ```json
     "profilePhotoLockedTitle": "Photo can't be changed",
     "@profilePhotoLockedTitle": {
       "description": "Title of the dialog shown when the profile photo can't be changed"
     },

     "profilePhotoLockedBody": "You can't change your profile photo while your account is restricted.",
     "@profilePhotoLockedBody": {
       "description": "Body of the dialog shown when the profile photo can't be changed"
     }
   ```

   `lib/l10n/app_ko.arb`:

   ```json
     "profilePhotoLockedTitle": "사진을 바꿀 수 없습니다",
     "profilePhotoLockedBody": "이용이 제한된 동안에는 프로필 사진을 바꿀 수 없습니다."
   ```

   `lib/l10n/app_ja.arb`:

   ```json
     "profilePhotoLockedTitle": "写真を変更できません",
     "profilePhotoLockedBody": "ご利用が制限されている間は、プロフィール写真を変更できません。"
   ```

   ```bash
   fvm flutter gen-l10n
   ```

2. **`app_profile_photo_menu.dart` 의 import 와 함수를 바꾼다.**
   - 파일의 import 두 줄(`import 'dart:async';` · `import 'app_profile_photo_menu_slot.dart';`)을 아래 import 로 바꾼다.

   ```dart
   import 'package:material_ui/material_ui.dart';

   import '../../../core/l10n/l10n_extensions.dart';
   import '../../../shared/widgets/keep_hangul_words_text.dart';
   import 'app_profile_photo_menu_slot.dart';
   ```

   - 킷 판 함수 두 줄(`FutureOr<bool> shouldOpenAppProfilePhotoMenu(` 로 시작하는 줄과 `true;` 줄)을 아래 함수로 바꾼다.

   ```dart
   Future<bool> shouldOpenAppProfilePhotoMenu(
     AppProfilePhotoMenuInput input,
   ) async {
     if (!input.read(isRestrictedProvider)) return true;
     await showDialog<void>(
       context: input.context,
       builder: (context) => AlertDialog(
         title: KeepHangulWordsText(context.l10n.profilePhotoLockedTitle),
         content: KeepHangulWordsText(context.l10n.profilePhotoLockedBody),
         actions: [
           TextButton(
             onPressed: () => Navigator.of(context).pop(),
             child: KeepHangulWordsText(context.l10n.commonOk),
           ),
         ],
       ),
     );
     return false;
   }
   ```

   - `isRestrictedProvider` 는 예시 이름이고, 내 앱의 `bool` provider 로 바꾼 뒤 그 파일을 import 한다.
   - `input.read` 는 누른 순간의 값을 읽는다 — 서버에서 받아 오는 값이면 앱이 그 provider 를 미리 지켜보고 있어야 한다.
   - 창을 띄우기 전에 `await` 로 기다리는 일이 있으면 그 바로 뒤에 아래 줄을 둔다 — 기다리는 동안 화면을 떠났으면 창을 띄우지 않는다.

   ```dart
   if (!input.context.mounted) return false;
   ```

3. **분석 · 시험을 돌린다.**
   - 킷 시험은 이 함수 대신 시험용 함수를 넣으므로 함수를 바꿔도 그대로 통과한다.

   ```bash
   fvm dart analyze
   fvm flutter test
   ```

**확인 방법:** 막을 계정으로 계정 정보 화면의 프로필 사진 행을 누르면 까닭 창만 뜨고, 「확인」 으로 닫아도 사진 메뉴가 뜨지 않는다.
- 다른 계정으로 누르면 사진 메뉴가 바로 뜬다.

**문제 해결:**
- **막을 계정인데 사진 메뉴가 뜬다.**
  - debug 빌드 로그에 `profile photo menu decider failed: <오류 타입>` 이 보이면 함수가 오류를 던진 것이다.
  - 로그에 없으면 함수가 읽은 값이 누른 순간에 참이었는지 본다.
- **행을 눌러도 아무 일이 없다.**
  - 함수가 창을 띄우지 않고 `false` 를 돌려줬거나, 아직 끝나지 않은 것이다.

**되돌리기:** 함수를 킷 판처럼 늘 `true` 를 돌려주게 되돌린다 — 모든 계정에서 사진 메뉴가 바로 뜬다.

### Firestore 저장소 · 보안 규칙

**저장소 본보기:** `users/{uid}/fcmTokens` 저장소(`lib/features/notifications/data/fcm_token_repository.dart`)가 킷의 타입 고정 Firestore 저장소다 — 컬렉션 참조를 `withConverter` 로 Freezed 모델(`FcmToken`)에 묶고, 날짜는 `@TimestampConverter()`(`lib/core/firestore/timestamp_converter.dart`)로 바꾸고, 메서드는 `guardResult` 로 감싸 `Result<T>` 를 돌려준다.
- 새 컬렉션을 처음부터 만드는 과정은 튜토리얼 [③ withConverter 저장소](#-withconverter-저장소) · [⑧ Firestore rules 와 rules 시험](#-firestore-rules-와-rules-시험) 이 이 꼴을 그대로 따른다.
- 문서 전체를 앱이 가지는 서브컬렉션은 이 꼴이 맞고, 필드가 적고 서버와 한 문서를 나눠 쓰면 `set(…, SetOptions(merge: true))` 의 map 쓰기가 맞다(예: 약관 동의 기록).

**`users/{uid}` 필드 규칙(`firestore.rules`):**

| 대상 | 규칙 |
|---|---|
| 읽기 | 본인만 |
| 앱이 쓸 수 있는 키 | `clientKeys()` 의 `termsAccepted` · `signUpProviderId` · `customPhotoUrl` 셋만. 바꾸는 키만 검사하므로 사진만 바꾸는 쓰기는 다른 키를 다시 검사하지 않는다 |
| 서버만 쓰는 키 | `linkedProviders` · `providerLinkedAt` · `email` · `emailVerified` · 로그인 수단 프로필 사본 — Cloud Functions 가 쓴다 |
| `signUpProviderId` | 한 번만 쓴다 — 바꾸거나 지울 수 없다 |
| `termsAccepted` | 지울 수 없고, 버전은 줄지 않고, 필수 두 항목(`service` · `privacy`)이 `true` 이고, `acceptedAt` 은 미래일 수 없다 |
| `customPhotoUrl` | `null` 이거나 2048자 이하의 Firebase Storage 내려받기 주소(`https://firebasestorage.googleapis.com` 으로 시작) |
| 문서 삭제 | 앱은 못 한다(탈퇴는 서버가 지운다) |
| `users/{uid}/fcmTokens/{token}` | 본인만 읽고 지운다. 만들기 · 고치기는 게스트가 아닌 본인만, 키 다섯(`token` · `platform` · `locale` · `updatedAt` · `expireAt`)만, `expireAt` 은 지금 + 60일 이하 |

**새 필드를 쓰려면:** 앱이 `users/{uid}` 에 새 키를 쓰면 `firestore.rules` 의 `clientKeys()` 에 그 키를 더하고 rules 시험도 더한다 — 안 하면 앱의 쓰기가 `permission-denied` 로 거부된다.
- `FcmToken` 에 필드를 더하면 fcmTokens 규칙의 `hasOnly` 목록도 고친다.
- 규칙은 형식뿐 아니라 값의 범위도 검사하는 것이 기본이다 — 새 필드에도 길이 · 형식 상한을 둔다.
- 사진을 Storage 밖(CDN 등)에 두면 `photoOk` 의 주소 정규식을, `kFcmTokenTtl`(`lib/features/notifications/domain/fcm_token.dart`)을 60일 넘게 늘리면 fcmTokens 규칙의 `duration.value(60, 'd')` 를 함께 고친다.

**rules 시험과 배포:** rules 를 고치면 에뮬레이터에서 시험을 돌린다.
- 실제 Firebase 프로젝트에는 접속하지 않는다.
- Java 11 이상이 필요하고, 처음 한 번은 에뮬레이터 파일을 내려받는다.
- 포트 8080(Firestore) · 9199(Storage) · 9150 이 비어 있어야 한다.
- 쓰는 법은 튜토리얼 [⑧](#-firestore-rules-와-rules-시험) 에 있다.

```bash
cd functions && pnpm test:rules
```

시험이 통과하면 고친 rules 를 올린다.
- Storage rules 는 `--only storage` 로 올린다.

```bash
firebase deploy --only firestore:rules --project <your-project-id>
firebase deploy --only storage --project <your-project-id>
```

**오류 처리:** 데이터 계층과 화면 상태 계층이 예상 못 한 예외를 한 번씩 잡아 Crashlytics 에 남기고, 사용자에게는 앱 문구로 보인다.
- 킷이 분류한 오류(`AppException`)는 기록하지 않는다.

| 상황 | 쓸 것 | 하는 일 |
|---|---|---|
| 저장소 메서드 본문 | `guardResult('<저장소>_<메서드>', () async { … }, crashlytics: …)`(`lib/core/error/guard_result.dart`) | `AppException` 은 그대로 `Result.failure`, 그 밖은 기록 뒤 `UnknownException` |
| Notifier 의 비동기 작업 | `state = await guardAsyncValue(() => …, reason: '<notifier>_<메서드>', crashlytics: …)` | `AppException` 이 아닌 것만 기록 |
| 화면 안 고정 위치의 오류(폼 위 등) | `ErrorBanner(exception: e)`(`lib/shared/widgets/error_banner.dart`) | `null` 이면 높이 0 |
| 고정 위치가 없는 잠깐의 오류(버튼 동작 실패 등) | `showErrorSnackBar(context, e)`(`lib/shared/widgets/error_snack_bar.dart`) | 연달아 부르면 마지막 하나만 남는다 |
| provider 의 `AsyncValue` 를 그대로 그릴 때 | `AsyncValueView<T>(value: …, data: …, onRetry: …)`(`lib/shared/widgets/async_value_view.dart`) | 기본 로딩 · 오류(+「다시 시도」), 또는 `loading:` · `error:` builder |

- **기록 이름:** `'<저장소>_<메서드>'` 꼴의 코드 경로 이름만 쓴다.
  - 이메일 · 토큰 · URL · 파일 경로 · 서버 메시지는 넣지 않는다.
- **문구:** 세 표면 모두 `lib/core/l10n/exception_l10n.dart` 의 `resolveExceptionMessage` 를 거친다.
  - 새 `AppException` 종류를 만들면 그 파일의 switch 에 항목을 더하고 그 시험에도 항목을 더한다 — 빠지면 debug 는 assert 로 멈추고 release 는 일반 오류 문구를 보인다.
- **깨진 화면 대체 `ErrorFallback`:** release · profile 빌드에서 위젯을 그리다 예외가 나면 빨간 화면 대신 「문제가 발생했습니다」 / 「앱을 종료한 뒤 다시 실행해 주세요.」(ARB `errorWidgetFallbackTitle` · `errorWidgetFallbackBody`)를 그리고, 앱을 실행할 때마다 처음 한 번만 non-fatal 을 남긴다.
  - debug 빌드는 빨간 화면 그대로이므로 `--profile` 이나 `--release` 로 확인한다.
  - 위젯은 `lib/shared/widgets/error_fallback.dart` 다.
- **App Check 차단 안내:** callable 함수가 App Check 로 거부되면 앱은 「요청을 확인하지 못했습니다. 잠시 후 다시 시도해 주세요. 계속되면 앱을 최신 버전으로 업데이트해 주세요.」(ARB `errorAppCheckFailed`)를 보이고 다시 로그인하라고 보내지 않는다.
  - 판정은 `classifyAppCheckRejection`(`lib/core/functions/callable_rejection.dart`) 하나가 하고 non-fatal `app_check_rejected_<함수 이름>` 을 남긴다 — 내 callable 을 부르는 코드도 `FirebaseFunctionsException` 을 이 함수에 먼저 넘긴다.
  - App Check 등록은 [App Check 등록 확인](setup.md#app-check-등록-확인) 이다.
- **callable 오프라인 판정:** 기기가 오프라인이라 callable 함수가 실패하면 앱은 그 실패를 인터넷 연결 오류(`NoInternetConnection`)로 분류한다.
  - 판정은 `isOfflineCallableFailure`(`lib/core/functions/offline_callable_failure.dart`) 하나가 하고 code `unavailable` · `deadline-exceeded` 와 details 없는 `unknown`(iPhone 이 오프라인 실패를 넘기는 모양)을 오프라인으로 본다 — 내 callable 을 부르는 코드도 서버 거부(`details.reason`)와 `classifyAppCheckRejection` 을 본 뒤 이 함수로 오프라인을 가른다.
  - 내 함수가 `HttpsError` 를 code `unknown` 으로 details 없이 던지면 앱은 그 거부도 오프라인으로 안내한다 — 함수 안에서 잡지 못한 예외는 `internal` 로 가므로 여기에 들지 않는다.
- **오프라인 배너는 없다:** 요청이 실패하면 인터넷 연결 오류 문구가 위 표면으로 나간다.
  - 늘 보이는 오프라인 배너가 필요하면 연결 감지 패키지를 더하고 그 상태를 앱 화면 틀에 그린다.

### Cloud Functions 함수 더하기

내가 만든 callable 함수를 킷 배포에 더하는 절차다.

**① 함수 파일과 export.**
- `functions/src/` 에 `onCall` 함수 파일을 두고 `functions/src/index.ts` 에 export 한 줄을 더한다.
- 아래 예시는 `functions/src/my_function.ts` 로 그대로 저장해도 `pnpm run build` · `pnpm run lint` 를 통과한다.
- 로그는 메시지를 먼저 · 필드 객체를 마지막에 넘긴다(`logger.info("메시지", {event: "…", uid})`).
  - 마지막 인자 객체만 Cloud Logging `jsonPayload` 필드가 되어 `jsonPayload.event="my_function_invoked"` 로 로그를 거를 수 있고, 필드 객체를 먼저 넘긴 호출은 `pnpm run lint` 가 거부한다.
- region 은 `functions/src/index.ts` 의 전역 설정을 따른다.
- 함수에 npm 패키지가 필요하면 저장소 루트에서 `pnpm -C functions add <패키지>` 로 더하고(예: `pnpm -C functions add sharp`), 바뀐 `functions/package.json` 과 `functions/pnpm-lock.yaml` 을 함께 커밋한다.
  - 위저드의 「Cloud Functions 배포」 단계는 커밋된 `functions/pnpm-lock.yaml` 그대로 설치하므로, `functions/package.json` 만 커밋하면 그 설치가 실패한다.
  - 킷 업데이트가 두 파일과 충돌하면 [사용자 소유 표면](#사용자-소유-표면) 표의 51 · 52행대로 푼다.
- 예시처럼 callable 은 App Check 를 요구한다(`enforceAppCheck: true`) — 일부러 요구하지 않는 함수는 [App Check 를 요구하지 않는 함수 두기](#app-check-를-요구하지-않는-함수-두기) 를 본다.

```typescript
import {onCall, HttpsError} from "firebase-functions/https";
import * as logger from "firebase-functions/logger";
import {defineSecret} from "firebase-functions/params";

// secret 이 없는 함수는 이 줄과 아래 secrets 옵션을 지운다.
const MY_SECRET = defineSecret("MY_SECRET");

export const myFunction = onCall(
  {enforceAppCheck: true, secrets: [MY_SECRET]},
  (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "errorUnauthenticated");
    }
    const uid = request.auth.uid;
    logger.info("myFunction invoked", {event: "my_function_invoked", uid});
    // secret 값은 MY_SECRET.value() 로 읽는다. 로그에 남기지 않는다.
    return {ok: true};
  },
);
```

`functions/src/index.ts` 에 더할 줄:

```typescript
export {myFunction} from "./my_function";
```

**② 시험.**
- `functions/test/` 에 시험을 둔다.
- 킷의 함수 시험처럼 `firebase-functions-test` 로 함수를 감싸 부른다.

**③ secret.**
- 함수가 secret 을 쓰면 예시처럼 `defineSecret` 으로 선언해 `secrets` 옵션에 넣고, 배포 전에 값을 등록한다.

```bash
firebase functions:secrets:set MY_SECRET --project <your-project-id>
```

**④ 배포 목록에 이름을 더한다.**
- 함수 이름(예: `myFunction`)을 `scripts/functions_manifest.json` 의 `common` 배열에 더한다.
- 빠뜨리면 `functions/` 의 `pnpm test` 에서 배포 목록 대조 시험이 실패하고, 배포 스크립트가 그 함수를 배포하지 않는다.
- `common` 이 10개를 넘어도 배포 스크립트가 10개씩 나눠 배포하고 `functions/` 의 `pnpm test` 는 그대로 통과한다.
- 백그라운드 함수(Auth · Firestore · 스케줄 트리거 등)도 같은 `common` 배열에 더한다 — 위저드의 「Cloud Functions 배포」 단계는 그 함수가 배포됐는지만 보고 공개 호출을 붙이지 않는다.

**⑤ 게이트.**

```bash
cd functions
pnpm run lint
pnpm run build
pnpm test
cd ..
```

**⑥ 배포.**
- 먼저 옵션 없이 실행해 출력의 `functions` 목록에 새 함수가 있는지 보고, 맞으면 `--apply` 로 배포한다.
- 앱이 부르는 함수(`onCall` · `onRequest`)를 처음 배포했으면 공개 호출이 켜졌는지 본다 — [인증 메일 발송 모드 켜고 끄기](#인증-메일-발송-모드-켜고-끄기) 「켜기」 ⑥ 과 같은 방법으로, 인증 없이 보낸 POST 가 `401` 이면 정상이고 `403` 이면 공개 호출이 빠진 것이다(Google Cloud 콘솔 → Cloud Run 의 그 서비스에서 같은 칸을 켠다).
- 백그라운드 함수에는 공개 호출을 켜지 않는다 — 켜면 앱이 부르지 않는 함수를 누구나 부를 수 있다.

```bash
bash scripts/deploy_functions.sh dev
bash scripts/deploy_functions.sh dev --apply
```

앱에서 부를 때 거부 처리는 위 「오류 처리」 의 App Check 차단 안내와 callable 오프라인 판정을 따른다.

### App Check 를 요구하지 않는 함수 두기

App Check 토큰을 받을 수 없는 곳(예: 운영자가 쓰는 도구)에서 부르는 내 callable 이 App Check 를 일부러 요구하지 않게 할 때 보는 절이다.
- 킷의 callable 은 모두 App Check 를 요구하고, `functions/` 의 `pnpm test` 가 App Check 를 요구하지 않는 callable 을 찾으면 실패한다.
  - 판정은 소스 글자를 세므로, `onCall` · `onCallGenkit` 이름 바로 뒤에(사이에는 공백 · 주석 · 제네릭 `<…>` 만 두고, 제네릭 안에는 앞에 영문자 · 숫자 · `_` 가 붙지 않은 `onCall` 글자가 없다) `(` 가 오지 않는 호출(이름을 바꾼 import 는 실패로 본다) · 옵션을 켜고 그렇게 부른 호출(`onCall?.({enforceAppCheck: true}, h)` 등)이 가리는 같은 파일의 옵션 없는 callable(`onCall(h)` 등 · 켠 호출 하나가 하나씩 가린다) · 세어진 `enforceAppCheck: true` 글자가 그 호출의 실제 값이 아닌 호출(호출 밖 글자 · `true && isProd` · 뒤에 펼친 옵션 등) · 주석 제거가 어긋나는 자리(정규식 리터럴 속 `/*` 등)의 호출은 놓친다 — 목록은 `functions/test/app_check_sentinel.test.ts` 머리말 「한계」 · 「주석 제거의 한계」 에 있다.
- 요구하지 않는 내 함수 파일은 `functions/test/app_check_exemptions.ts` 의 `APP_CHECK_EXEMPTIONS` 에 적고, 이 파일은 내 파일이다(킷 판은 빈 목록).
- 목록에 적은 파일의 callable 만 `enforceAppCheck: false` 를 쓸 수 있고, 킷의 함수 파일은 목록에 적을 수 없다.

받아들이는 단점:
- 이 함수에는 App Check 가 막던 호출, 곧 앱이 아닌 곳(스크립트 · 변조된 앱)에서 온 호출이 닿는다.
- 함수가 하는 일(읽기 · 쓰기 · 외부 API 호출)의 비용과 남용은 함수 안에서 막는다(인증 · 권한 검사 · 횟수 제한).
- App Check 를 끄는 callable 은 따로 파일에 둔다 — 예외 파일의 callable 은 모두 꺼진다.

**전제:** [Cloud Functions 함수 더하기](#cloud-functions-함수-더하기) 로 함수를 더하는 법을 안다.

1. **App Check 를 요구하지 않는 함수를 따로 파일에 둔다.**
   - 아래 예시는 `functions/src/my_admin_function.ts` 로 그대로 저장해도 `pnpm run lint` · `pnpm run build` 를 통과한다.
   - 예시는 로그인과 운영자 권한(custom claim `admin`)을 먼저 보고, 없으면 `permission-denied` 로 거부한다.
   - custom claim 은 서버에서 Firebase Admin SDK 로 설정한다(<https://firebase.google.com/docs/auth/admin/custom-claims>).
   - 설정한 뒤 앱은 ID token 을 새로 받아야 그 값이 보인다(`getIdToken(true)` 또는 다시 로그인).
   - 거부 문구 `errorPermissionDenied` 는 내 앱의 문구 키로 바꾼다.

   ```typescript
   import {onCall, HttpsError} from "firebase-functions/https";
   import * as logger from "firebase-functions/logger";

   // App Check 를 요구하지 않는 callable — 앱이 아닌 곳에서 온 호출도 닿는다.
   // 그래서 함수 안에서 로그인과 운영자 권한(custom claim `admin`)을 먼저 본다.
   export const myAdminFunction = onCall(
     {enforceAppCheck: false},
     (request) => {
       if (!request.auth) {
         throw new HttpsError("unauthenticated", "errorUnauthenticated");
       }
       const uid = request.auth.uid;
       if (request.auth.token.admin !== true) {
         logger.warn("myAdminFunction denied", {
           event: "my_admin_function_denied",
           uid,
         });
         throw new HttpsError("permission-denied", "errorPermissionDenied");
       }
       logger.info("myAdminFunction invoked", {
         event: "my_admin_function_invoked",
         uid,
       });
       return {ok: true};
     },
   );
   ```

2. **`functions/src/index.ts` 에 export 한 줄을 더한다.**

   ```typescript
   export {myAdminFunction} from "./my_admin_function";
   ```

3. **`functions/test/app_check_exemptions.ts` 의 목록에 그 파일을 적는다.**
   - 줄 `export const APP_CHECK_EXEMPTIONS: readonly AppCheckExemption[] = [];` 을 아래 꼴로 바꾼다 — 파일이 둘 이상이면 `{…},` 항목을 더한다.
   - `file` 은 `functions/` 기준 `src/` 로 시작하는 `.ts` · `.mts` · `.cts` · `.tsx` 경로 · `reason` 은 까닭 · `compensatingControls` 는 대신 지키는 것이고, 세 칸 모두 비우지 않는다.

   ```typescript
   export const APP_CHECK_EXEMPTIONS: readonly AppCheckExemption[] = [
     {
       file: "src/my_admin_function.ts",
       reason: "운영자가 App Check 토큰을 받을 수 없는 도구에서 부른다",
       compensatingControls:
         "로그인 확인 · custom claim admin 확인(없으면 permission-denied)",
     },
   ];
   ```

4. **함수 이름 `myAdminFunction` 을 [Cloud Functions 함수 더하기](#cloud-functions-함수-더하기) ④ 대로 `scripts/functions_manifest.json` 의 `common` 배열 끝에 더한다.**
5. **시험 · 게이트 · 배포는 [Cloud Functions 함수 더하기](#cloud-functions-함수-더하기) 의 ② · ⑤ · ⑥ 대로 한다.**

**확인 방법:** `functions/` 에서 `pnpm test` 가 통과한다.
- 목록에서 항목을 지우면 `pnpm test` 가 `src/my_admin_function.ts: onCall 1 · enforceAppCheck: true 0 · false 1` 로 시작하는 위반을 보이며 실패한다.
- 배포한 뒤 운영자 권한이 없는 계정으로 부르면 함수 로그에 `my_admin_function_denied` 가 남는다.

**문제 해결:**
- **`pnpm test` 가 `예외 항목 <파일>: …` 위반을 보인다.**
  - 메시지가 말하는 조건(파일 없음 · `onCall` 호출 없음 · 빈 칸 · 같은 파일 두 번 · 경로 꼴 · 킷 파일 · 켠 callable 이나 옵션을 빠뜨린 callable 섞임)을 고친다.
- **`pnpm test` 가 `Test suite failed to run` 과 `AppCheckExemption` 칸 오류(`TS2741` · `TS2739` · `TS2561`)를 보인다.**
  - 항목의 세 칸을 이름 그대로 채운다 — `pnpm run build` 는 이 파일을 보지 않아 통과한다.
- **`pnpm test` 가 `src/index.ts` 를 위반으로 보인다.**
  - `setGlobalOptions` 에 `enforceAppCheck` 를 더하지 않고 callable 마다 적는다 — 전역 값을 더하면 `src/index.ts` 의 수가 어긋난다.
- **`pnpm test` 가 callable 이 모두 App Check 를 요구하는 내 파일을 `<파일>: onCall 2 · enforceAppCheck: true 1 · false 0 — 모든 callable 이 true 여야 한다(예외는 app_check_exemptions.ts)` 꼴 위반으로 보인다.**
  - 옵션 상수(`const OPTS = {…}`)에서 `enforceAppCheck` 를 빼고 호출마다 `{...OPTS, enforceAppCheck: true}` 처럼 바로 적는다 — 판정은 파일마다 호출 수와 `enforceAppCheck: true` 글자 수를 맞춰 보므로, 상수에 적은 글자는 한 번만 세어진다.

**되돌리기:** 목록에서 항목을 지우고 그 파일의 callable 을 `enforceAppCheck: true` 로 바꾼다.
- 목록이 빈 목록(`[]`)이면 킷 판과 같다.

### 공개 프로필 · 이름 편집 넓히기

킷에는 공개 프로필과 이름 편집이 없다 — 앱에 필요하면 아래 방향으로 더한다.
- Firebase 는 Auth 사용자 객체에 속성을 더하지 말고 다른 저장소에 두라고 안내한다 — 「You cannot add other properties to the user object directly; instead, you can store the additional properties in any other storage services, like Google Cloud Firestore.」 (<https://firebase.google.com/docs/auth/users>).

1. **공개 프로필은 별도 문서(예: `profiles/{uid}`)에 둔다.**
   - Firestore rules 는 문서 단위로 읽는다 — 「Reads in Rules are performed at the document level. You either retrieve the full document, or you retrieve nothing.」 (<https://firebase.google.com/docs/firestore/security/rules-fields>).
   - `users/{uid}` 는 비공개 필드(`email` · `linkedProviders` · `termsAccepted`)를 담고 본인만 읽으므로, 공개할 값은 별도 문서로 뺀다.
2. **편집할 값의 원본을 옮긴다.**
   - 공개 프로필을 더하면 `customPhotoUrl` 과 이름 필드(더했다면)의 원본을 공개 문서로 옮긴다.
   - 두 문서에 사본을 두지 않는다 — 사본은 어긋난다.
   - 이미 쓰는 사람이 있는 앱은 올라가 있는 사진 파일에 촬영 위치가 남아 있을 수 있다 — 서버에서 그 파일들의 메타데이터를 지운 뒤에 남에게 보인다. 업데이트하지 않은 앱은 그 뒤에도 위치가 든 사진을 올릴 수 있으므로, 새로 올라온 파일도 지운 뒤에 보인다.
   - 지운 파일을 같은 경로에 다시 저장할 때는 원래 파일의 `contentType` 과 사용자 지정 메타데이터 `firebaseStorageDownloadTokens` 를 그대로 넣는다 — token 이 빠지면 `customPhotoUrl` 의 주소가 맞지 않아 그 사진이 열리지 않는다.
3. **공개 문서 규칙:** 이메일을 넣지 않는다.
   - 공개 여부 필드를 두고 rules 에서 그 값(또는 본인)으로 읽기를 판정한다.
   - 쓰기는 본인 + 키 허용 목록(`users/{uid}` 의 `clientKeys()` 와 같은 방식)으로 한다.
4. **이름 편집은 사진과 같은 꼴이다:** 앱이 가지는 Firestore 필드(예: `customDisplayName`)를 더한다 — `firestore.rules` `clientKeys()` 에 키 하나 + rules 시험, 사용자 문서를 읽는 모델 · 파서에 필드 하나, 표시 이름 계산에서 `resolveProfileValue` 결과보다 먼저 쓴다.
   - Auth `displayName` 에는 쓰지 않는다 — 가입 수단으로 다시 로그인하면 로그인 수단 프로필로 덮어쓴다([알아 둘 동작](#알아-둘-동작) 의 프로필 갱신).

### 설정 화면에 앱 고유 묶음 · 행 더하기

release 빌드에도 보이는 내 앱 설정(예: 거리 단위 · 기능 켜고 끄기)을 설정 화면에 묶음으로 더할 때 보는 절이다.
- 묶음은 `lib/features/settings/presentation/app_settings_sections.dart` 의 `buildAppSettingsSections` 가 돌려주는 `AppSettingsSection`(제목 · 행 목록)이고, 이 파일은 내 파일이다(킷 판은 빈 목록).
- 묶음은 정식 사용자에게는 알림 섹션 뒤, 게스트에게는 「일반」 뒤에 뜨고 「개발자」 묶음보다 앞이다. 묶음마다 간격 · 제목 · 행을 설정 화면이 그리고, 행이 없는 묶음은 제목도 그리지 않는다.
- 개발 중에만 쓰는 행은 여기가 아니라 「개발자」 묶음(`developer_rows.dart`)에 둔다 — release 빌드에서는 그 묶음째 빠진다.

아래는 거리 단위(킬로미터 · 마일)를 고르는 행 하나를 「단위」 묶음으로 더하는 예다.
- 예시는 `lib/features/<내 feature>/` 의 feature 이름으로 `units` 를 쓴다.

1. **값 enum 을 `lib/features/<내 feature>/domain/` 에 만든다.**

   ```dart
   // lib/features/units/domain/distance_unit.dart
   /// 거리 단위.
   enum DistanceUnit {
     /// 킬로미터.
     kilometer,

     /// 마일.
     mile,
   }
   ```

2. **값을 읽고 바꾸는 provider 를 `lib/features/<내 feature>/application/` 에 만든다.**
   - 꼴은 [④ Riverpod provider](#-riverpod-provider) 와 같고, 설정 화면을 닫아도 값이 남도록 `keepAlive` 로 둔다.
   - 앱을 다시 켜도 값을 남기려면 킷 `lib/core/providers/theme_provider.dart` 처럼 `SharedPreferences` 에 저장한다.

   ```dart
   // lib/features/units/application/distance_unit_setting.dart
   import 'package:riverpod_annotation/riverpod_annotation.dart';

   import '../domain/distance_unit.dart';

   part 'distance_unit_setting.g.dart';

   /// 설정 화면에서 고른 거리 단위 — 처음 값은 킬로미터다.
   ///
   /// 설정 화면을 닫아도 값이 남도록 `keepAlive` 로 둔다.
   @Riverpod(keepAlive: true)
   class DistanceUnitSetting extends _$DistanceUnitSetting {
     @override
     DistanceUnit build() => DistanceUnit.kilometer;

     /// 거리 단위를 [unit] 으로 바꾼다 — 같은 값이면 그대로 둔다.
     void select(DistanceUnit unit) {
       if (unit == state) return;
       state = unit;
     }
   }
   ```

3. **행 위젯을 `lib/features/<내 feature>/presentation/` 에 만든다.**
   - 킷 선택창 `showChoiceSheet`(`lib/features/settings/presentation/_widgets/choice_sheet.dart`)는 내 행이 import 해 써도 된다 — 다른 feature 파일을 import 하지 않는 규칙의 예외다.
   - 이 행은 킷 테마 · 언어 행의 모양을 옮겨 적은 것이라, 킷이 그 행 디자인을 바꿔도 내 행은 따라 바뀌지 않는다.

   ```dart
   // lib/features/units/presentation/distance_unit_row.dart
   import 'package:flutter_riverpod/flutter_riverpod.dart';
   import 'package:material_ui/material_ui.dart';

   import '../../../core/l10n/l10n_extensions.dart';
   import '../../../core/theme/theme_extensions.dart';
   import '../../../l10n/generated/app_localizations.dart';
   import '../../settings/presentation/_widgets/choice_sheet.dart';
   import '../application/distance_unit_setting.dart';
   import '../domain/distance_unit.dart';

   /// 설정 화면의 거리 단위 행 — 탭하면 선택창을 연다.
   class DistanceUnitRow extends ConsumerWidget {
     /// [DistanceUnitRow] 를 생성한다.
     const DistanceUnitRow({super.key});

     @override
     Widget build(BuildContext context, WidgetRef ref) {
       final l10n = context.l10n;
       final unit = ref.watch(distanceUnitSettingProvider);
       return ListTile(
         leading: const Icon(Icons.straighten),
         title: Text(
           l10n.distanceUnitLabel,
           style: context.appTypography.bodySmall.copyWith(
             color: context.colorScheme.onSurfaceVariant,
           ),
         ),
         subtitle: Text(
           _formatDistanceUnit(l10n, unit),
           softWrap: true,
           style: context.appTypography.titleMedium,
         ),
         trailing: Icon(Icons.chevron_right, color: context.colorScheme.primary),
         onTap: () => _onTap(context, ref, current: unit),
       );
     }

     /// 선택창을 열고, 현재와 다른 값을 고르면 바꾼다.
     Future<void> _onTap(
       BuildContext context,
       WidgetRef ref, {
       required DistanceUnit current,
     }) async {
       final l10n = context.l10n;
       final picked = await showChoiceSheet<DistanceUnit>(
         context,
         title: l10n.distanceUnitLabel,
         options: [
           for (final unit in DistanceUnit.values)
             (unit, _formatDistanceUnit(l10n, unit)),
         ],
         selected: current,
       );
       // null = 바깥 탭 · back · 현재값 다시 탭 — 바꾸지 않는다.
       if (picked == null || picked == current || !context.mounted) return;
       ref.read(distanceUnitSettingProvider.notifier).select(picked);
     }
   }

   /// [unit] 의 화면 문구.
   String _formatDistanceUnit(AppLocalizations l10n, DistanceUnit unit) =>
       switch (unit) {
         DistanceUnit.kilometer => l10n.distanceUnitKilometer,
         DistanceUnit.mile => l10n.distanceUnitMile,
       };
   ```

4. **묶음 제목 · 행 문구 키를 ARB 세 파일에 더하고 `fvm flutter gen-l10n` 을 돌린다.**
   - 넣는 자리와 설명(`@` 키) 규칙은 [⑦ ARB 세 언어](#-arb-세-언어) 와 같다.

   `lib/l10n/app_en.arb`:

   ```json
     "unitsSectionTitle": "Units",
     "@unitsSectionTitle": {
       "description": "Settings units section heading"
     },

     "distanceUnitLabel": "Distance unit",
     "@distanceUnitLabel": {
       "description": "Settings distance unit row label and its picker title"
     },

     "distanceUnitKilometer": "Kilometers",
     "@distanceUnitKilometer": {
       "description": "Distance unit option: kilometers"
     },

     "distanceUnitMile": "Miles",
     "@distanceUnitMile": {
       "description": "Distance unit option: miles"
     }
   ```

   `lib/l10n/app_ko.arb`:

   ```json
     "unitsSectionTitle": "단위",
     "distanceUnitLabel": "거리 단위",
     "distanceUnitKilometer": "킬로미터",
     "distanceUnitMile": "마일"
   ```

   `lib/l10n/app_ja.arb`:

   ```json
     "unitsSectionTitle": "単位",
     "distanceUnitLabel": "距離の単位",
     "distanceUnitKilometer": "キロメートル",
     "distanceUnitMile": "マイル"
   ```

   ```bash
   fvm flutter gen-l10n
   ```

5. **`lib/features/settings/presentation/app_settings_sections.dart` 에 import 두 줄과 묶음 하나를 더한다.**
   - import 두 줄은 `import 'app_settings_slot.dart';` 바로 위에, 묶음은 목록의 `// 예:` 줄 아래에 넣는다.
   - 게스트(익명)에게 숨길 묶음 · 행은 앞에 `if (!isAnonymous)` 를 붙인다.

   ```dart
   import '../../../core/l10n/l10n_extensions.dart';
   import '../../units/presentation/distance_unit_row.dart';
   ```

   ```dart
     AppSettingsSection(
       title: context.l10n.unitsSectionTitle,
       rows: const <Widget>[DistanceUnitRow()],
     ),
   ```

6. **코드를 생성하고 분석 · 시험을 돌린다.**
   - 설정 화면을 직접 그리는 킷 설정 시험 · golden 은 이 목록 대신 빈 목록으로 그린다.
   - 라우터로 실제 설정 화면을 여는 킷 시험(`test/core/router/app_router_nesting_test.dart`)은 내 묶음까지 그린다. 기기 저장소 · Firebase 값을 읽는 행은 킷 테마 행처럼 provider 로 읽고, 읽는 중 · 오류에는 기본값을 보인다.
   - 앱을 실행해 설정을 열면 정해진 자리에 묶음이 보인다.

   ```bash
   fvm dart run build_runner build --delete-conflicting-outputs
   fvm dart analyze
   fvm flutter test
   ```

되돌리기: 목록에서 그 묶음 항목을 지운다.

### 약관 동의에 필수 확인 행 더하기

가입할 때 사용자가 꼭 체크해야 하는 확인 행(예: 나이 확인 「만 14세 이상입니다」)을 약관 동의 묶음에 더할 때 보는 절이다.
- 행은 `lib/features/onboarding/presentation/app_terms_confirmations.dart` 의 `buildAppTermsConfirmations` 가 돌려주는 `AppTermsConfirmation`(행 문구 · 안내 문구)이고, 이 파일은 내 파일이다(킷 판은 빈 목록).
- 행은 온보딩 마지막 화면의 약관 묶음에서 개인정보처리방침 아래 · 마케팅 위에 [필수] 배지와 함께 뜬다.
  - 행 제목은 기본으로 링크가 아니고, `detailUrl` 을 주면 킷 두 약관 행과 같은 밑줄 링크가 된다(아래 단계 4).
  - 킷의 이용약관 · 개인정보처리방침 두 행은 제목이 밑줄 링크라 제목을 누르면 약관이 열리고, 체크는 체크박스 · 배지 · 행의 빈 자리 · 「전체 동의」 로 한다.
- 행을 체크해야 「시작하기」 로 진행하고, 「전체 동의」 가 이 행도 함께 켜고 끈다.
- 체크하지 않고 「시작하기」 를 누르면 묶음 아래 공통 문구가 뜨고, 안내 문구를 준 행에는 행 문구 밑에 그 안내가 오류 색으로 뜬다.
- 이메일 · 소셜 로그인 · 게스트에서 정식 전환 등 가입 경로가 모두 이 화면에서 동의를 받는다.
- 설정 위저드는 이 행을 다루지 않는다 — 켜고 끄는 곳은 이 파일 하나다.

근거 — 이 행은 법률 자문이 아니다.
- 「개인정보 보호법」 제22조의2 ①: 「개인정보처리자는 만 14세 미만 아동의 개인정보를 처리하기 위하여 이 법에 따른 동의를 받아야 할 때에는 그 법정대리인의 동의를 받아야 하며, 법정대리인이 동의하였는지를 확인하여야 한다.」
- 개인정보보호위원회 「아동･청소년 개인정보 보호 안내서(2024. 12.) 23쪽」 은 회원가입 때 연령을 확인하는 방법으로 「(방법2) “만 14세 이상” 이라는 항목에 스스로 체크하도록 하는 방법」 을 든다.
- 14세 미만을 받는 앱은 이 행 대신 법정대리인 동의 절차를 따로 만든다.
  - 같은 안내서 28쪽: 「특히, 이용자의 연령 직접 기입 또는 ‘만 14세 이상’ 미체크 등을 통해 만 14세 미만 아동임을 인지하였음에도 불구하고 법정대리인 동의 절차를 누락하는 경우가 발생하지 않도록 주의」
- 체크는 사용자가 스스로 하는 확인이라 나이를 증명하거나 위조를 막는 장치가 아니다.
- 연령 정책 · 기준 나이 · 문구와 법적 판단은 내 앱 몫이다.

1. **행 문구 · 안내 문구 키를 ARB 세 파일에 더하고 `fvm flutter gen-l10n` 을 돌린다.**
   - 넣는 자리와 설명(`@` 키) 규칙은 [⑦ ARB 세 언어](#-arb-세-언어) 와 같다.
   - 안내가 필요 없으면 행 문구 키만 더한다 — 그 행을 체크하지 않았을 때 묶음 아래 공통 문구만 뜬다.

   `lib/l10n/app_en.arb`:

   ```json
     "signupAgeConfirmation": "I am 14 years or older",
     "@signupAgeConfirmation": {
       "description": "Required confirmation row on the onboarding terms step (age)"
     },

     "signupAgeConfirmationHint": "You must be 14 or older to sign up.",
     "@signupAgeConfirmationHint": {
       "description": "Hint under the age row when it is left unchecked"
     }
   ```

   `lib/l10n/app_ko.arb`:

   ```json
     "signupAgeConfirmation": "만 14세 이상입니다",
     "signupAgeConfirmationHint": "만 14세 미만은 가입할 수 없어요."
   ```

   `lib/l10n/app_ja.arb`:

   ```json
     "signupAgeConfirmation": "14歳以上です",
     "signupAgeConfirmationHint": "14歳未満の方は登録できません。"
   ```

   ```bash
   fvm flutter gen-l10n
   ```

2. **`lib/features/onboarding/presentation/app_terms_confirmations.dart` 에 import 한 줄과 행 하나를 더한다.**
   - import 는 `import 'app_terms_confirmation_slot.dart';` 바로 위에, 행은 목록의 `// 예:` 줄 아래에 넣는다.
   - 행이 여럿이면 목록 순서대로 뜬다. 안내 문구 키를 더하지 않았으면 행에서 `missingHint:` 줄을 뺀다.

   ```dart
   import '../../../core/l10n/l10n_extensions.dart';
   ```

   ```dart
     AppTermsConfirmation(
       label: input.context.l10n.signupAgeConfirmation,
       missingHint: input.context.l10n.signupAgeConfirmationHint,
     ),
   ```

3. **분석 · 시험을 돌리고 앱에서 확인한다.**
   - 온보딩 화면을 직접 그리는 킷 시험은 이 목록 대신 빈 목록으로 그린다.
   - 앱을 새로 설치해 마지막 화면에서 체크하지 않고 「시작하기」 를 누르면 공통 문구와 안내가 뜨고, 체크하면 진행한다.

   ```bash
   fvm dart analyze
   fvm flutter test
   ```

4. **(선택) 행 제목을 웹 문서 링크로 — `detailUrl` 을 준다.**
   - 이름에 (필수) 를 넣지 않아도 [필수] 배지가 보인다.
   - 문구 키는 단계 1 과 같은 자리 · 규칙으로 ARB 세 파일에 더하고 `fvm flutter gen-l10n` 을 돌린다.
   - 행은 단계 2 와 같은 자리에 넣고, `detailUrl:` 에 문서 주소를 준다.
   - 주소는 `http:` · `https:` 만 쓴다 — 어길 때 동작은 [약관 문서를 웹 주소로 열기](#약관-문서를-웹-주소로-열기) 의 「알아 둘 동작」 끝 줄에 있다.
   - 제목을 누르면 문서가 인앱 브라우저로 열리고, 체크는 바뀌지 않는다.
   - `detailUrl` 을 준 행은 `const` 로 만들 수 없다 — 그 행과 목록에 `const` 를 붙이지 않는다.
   - 근거 — 별도 약관에 동의를 받는 행은 본문을 열어 볼 수 있게 링크를 단다(법률 자문이 아니다).

   `lib/l10n/app_en.arb`:

   ```json
     "termsLocationConfirmation": "Location-Based Services Terms",
     "@termsLocationConfirmation": {
       "description": "Required confirmation row with a document link on the onboarding terms step"
     },

     "termsLocationConfirmationHint": "Please agree to these terms.",
     "@termsLocationConfirmationHint": {
       "description": "Hint under the document row when it is left unchecked"
     }
   ```

   `lib/l10n/app_ko.arb`:

   ```json
     "termsLocationConfirmation": "위치기반서비스 이용약관",
     "termsLocationConfirmationHint": "이 약관에 동의해 주세요."
   ```

   `lib/l10n/app_ja.arb`:

   ```json
     "termsLocationConfirmation": "位置情報サービス利用規約",
     "termsLocationConfirmationHint": "この規約に同意してください。"
   ```

   ```dart
     AppTermsConfirmation(
       label: input.context.l10n.termsLocationConfirmation,
       missingHint: input.context.l10n.termsLocationConfirmationHint,
       detailUrl: Uri.parse('https://example.com/location-terms'),
     ),
   ```

알아 둘 동작:
- 체크했다는 사실은 동의 기록(`users/{uid}.termsAccepted`)에 따로 남지 않는다 — 행을 첫 사용자를 받기 전에 켰다면, 행을 켠 앱 판에서 `termsAccepted` 가 생긴 계정이 곧 확인을 거친 계정이다.
  - 행을 켜면서 약관 버전을 올렸다면 `termsAccepted.version` 이 올린 수 이상인 계정이 확인을 거친 계정이다.
- 확인 전에는 앱을 쓸 수 없지만, 세션이 끊긴 뒤 로그인 화면에서 새로 가입한 계정은 확인 전에도 로그인 계정이 남는다.
- 행은 첫 사용자를 받기 전에 켜고, 나중에 켜면 약관 버전도 함께 올린다.
  - 나중에 켜고 약관 버전을 그대로 두면 이미 동의한 계정 · 기기(게스트 기기의 로컬 동의 포함)는 행을 보지 않는다 — 동의를 다시 받을지 보는 판정이 약관 버전만 보기 때문이다.
  - 그런 계정을 가르려면 `termsAccepted.acceptedAt` 을 행을 켠 날짜와 견준다.
  - 이미 동의한 사용자에게 행을 받으려면 [약관을 고친 뒤 동의 다시 받기](#약관을-고친-뒤-동의-다시-받기) 대로 약관 버전을 올린다.
- 행 1개(안내 문구 포함)는 360×780 dp · 3버튼 내비게이션 폰의 기본 글자 크기에서 체크하지 않고 「시작하기」 를 누른 뒤에도 약관 화면이 스크롤 없이 한 화면이고 공통 문구와 안내가 보인다.
  - 제목이 링크인 행(`detailUrl` 을 준 행)도 같다.
  - 행이 있을 때만 슬라이드 본문과 약관 묶음 사이 간격이 좁아진다(행이 없으면 그대로).
  - 행을 2개 이상 넣으면 같은 폰에서도 약관 화면이 스크롤될 수 있다 — 한 화면을 지키는 것은 행 1개까지다.
  - 예시 문구 길이로 잰 값이다 — 행 문구나 안내가 길어 줄이 늘면 스크롤될 수 있다.

되돌리기: 목록에서 그 행 항목을 지운다(킷 판처럼 빈 목록) — 약관 화면이 행이 없던 모양으로 돌아간다.

### 약관 문서를 웹 주소로 열기

이용약관 · 개인정보처리방침의 「상세 보기」 가 앱 안 임시 글 대신 내 웹 문서를 열게 할 때 보는 절이다.
- 두 약관의 주소는 `lib/features/terms/presentation/app_terms_documents.dart` 의 `buildAppTermsDocuments` 가 돌려주고, 이 파일은 내 파일이다(킷 판은 두 약관 모두 앱 안 화면).
- 두 약관은 따로 정한다 — 하나만 주소를 줘도 되고, 주소가 없는 약관은 앱 안 약관 화면이 열린다.
- 웹 문서는 앱 위에 덮이는 브라우저(iOS Safari 보기 · Android Custom Tabs)로 열리고, 닫으면 연 화면으로 돌아온다.
  - Android 기기에 `https` 주소를 열 앱이 하나도 없으면 브라우저 대신 앱 안 웹 화면으로 열린다.
- 킷의 앱 안 약관 화면은 두 약관 모두 같은 임시 글만 보인다 — 출시 전에 두 문서 URL 을 정한다.
  - 스토어와 로그인 수단 콘솔이 개인정보처리방침 주소를 요구한다.
- 설정 위저드는 이 자리를 다루지 않는다 — 켜고 끄는 곳은 이 파일 하나다.

1. **`app_terms_documents.dart` 에 import 를 더하고 함수를 두 약관의 주소를 돌려주는 함수로 바꾼다.**
   - `import 'app_terms_document_slot.dart';` 바로 위에 아래 import 세 줄(빈 줄 포함)을 더한다.
   - 킷 판 함수(`=> const AppTermsDocuments();` 로 끝나는 두 줄)를 아래 함수로 바꾼다 — 예는 앱 언어 코드와 flavor 로 주소를 고른다.

   ```dart
   import 'package:flutter/widgets.dart';

   import '../../../core/config/app_config.dart';
   ```

   ```dart
   AppTermsDocuments buildAppTermsDocuments(AppTermsDocumentsInput input) {
     final String language = Localizations.localeOf(input.context).languageCode;
     const base = AppConfig.flavor == 'prod'
         ? 'https://example.com/'
         : 'https://example.com/staging/';
     return AppTermsDocuments(
       service: Uri.parse('${base}terms/$language'),
       privacy: Uri.parse('${base}privacy/$language'),
     );
   }
   ```

2. **내 화면의 약관 진입점(예: 설정 화면의 행)은 `openTermsDocument` 를 부른다.**
   - `openTermsDocument` 는 `lib/features/terms/presentation/terms_document_opener.dart` 에, `TermsType` 은 `lib/features/terms/presentation/terms_detail_screen.dart` 에 있다 — 내 파일에서 두 파일을 import 한다.
   - 주소를 정한 약관은 웹 문서를, 정하지 않은 약관은 앱 안 약관 화면을 연다.

   ```dart
   ListTile(
     title: Text(context.l10n.termsPrivacy),
     onTap: () => openTermsDocument(context, TermsType.privacy),
   ),
   ```

3. **분석 · 시험을 돌리고 앱에서 확인한다.**
   - 약관을 그리는 킷 시험은 이 함수 대신 킷 판 함수를 넣어 그리므로 함수를 바꿔도 그대로 통과한다.
   - 앱을 새로 설치해 온보딩 마지막 화면에서 이용약관 · 개인정보처리방침 제목을 누르면 내 웹 문서가 앱 위 브라우저로 열린다.

   ```bash
   fvm dart analyze
   fvm flutter test
   ```

알아 둘 동작:
- 웹 문서 열기 자체가 실패하면 그 화면에 하단 알림 한 줄이 뜨고, 체크와 「시작하기」 는 그대로다.
- 오프라인이면 브라우저가 자기 화면으로 알린다 — 킷은 열기 자체가 실패했을 때만 하단 알림을 보인다.
- iOS 는 오프라인에서 Safari 보기 오류 화면과 함께 뒤 화면에 하단 알림이 뜰 수 있다.
- 브라우저를 닫고 돌아오면 체크는 그대로다.
  - 앱이 종료되면 체크를 다시 한다.
- 알림 탭의 `/terms/service` · `/terms/privacy` 는 그 약관에 주소를 정했으면 홈으로 간 뒤 웹 문서를 연다 — 닫으면 홈이다.
  - 주소를 정하지 않은 약관은 앱 안 약관 화면이 열린다.
- 내 화면에서 `context.push(AppRoutes.termsPrivacy)` 처럼 약관 경로를 직접 열면 주소를 정해도 앱 안 화면이 뜬다 — `openTermsDocument` 를 부른다.
- 주소는 `http:` · `https:` 만 쓴다 — 스킴이 없거나(예: `example.com/terms`) 다른 스킴이면 열리지 않고 앱 오류로 드러난다.

되돌리기: 함수를 킷 판 `=> const AppTermsDocuments();` 로 되돌리고 더한 import 를 지운다 — 두 약관 모두 앱 안 화면으로 돌아간다.

### 약관을 고친 뒤 동의 다시 받기

약관을 고친 뒤 이미 동의한 사용자에게 다시 동의를 받을 때 보는 절이다.
- 약관 버전은 `lib/features/terms/presentation/app_terms_version.dart` 의 `appTermsVersion` 이고, 이 파일은 내 파일이다(킷 판은 1).
- 앱은 저장된 동의의 버전이 이 수보다 낮으면 동의를 다시 받는다 — 로그인한 계정은 `users/{uid}.termsAccepted.version` 을, 게스트는 기기에 둔 동의의 버전을 견준다.
- 다시 받는 화면은 첫 동의와 같은 온보딩 화면이고, [약관 동의에 필수 확인 행 더하기](#약관-동의에-필수-확인-행-더하기) 로 더한 행도 다시 체크해야 진행한다.
- 약관 문서의 주소나 본문만 바꾸면 다시 묻지 않는다 — 다시 받을지는 이 수 하나로 정한다.
- 설정 위저드는 이 자리를 다루지 않는다 — 바꾸는 곳은 이 파일 하나다.

Kakao · Naver · LINE 을 켠 flavor 는 버전을 올린 앱 빌드를 내기 전에 저장소의 함수를 배포해 둔다.
- 배포해 둔 함수가 1 보다 큰 약관 버전을 받지 않으면, 버전을 올린 앱에서 그 수단으로 처음 가입한 계정에 서버가 동의 기록을 쓰지 않는다.
- 저장소의 함수를 한 번 배포해 두면 그 뒤로는 약관 버전을 올릴 때 다시 배포하지 않아도 된다.
- 옵션 없이 실행한 출력을 본 뒤 `--apply` 를 붙여 다시 실행하고, 켠 flavor 마다 `dev` 자리에 그 flavor 를 넣는다.

```bash
bash scripts/deploy_functions.sh dev
bash scripts/deploy_functions.sh dev --apply
```

1. **`app_terms_version.dart` 의 `appTermsVersion` 을 지금 값보다 1 큰 수로 바꾼다.**
   - 예는 킷 판 `1` 을 `2` 로 바꾼 줄이다.
   - 수는 1 이상이어야 한다 — 1 미만이면 킷 시험 `test/features/terms/app_terms_version_test.dart` 가 실패한다.

   ```dart
   const int appTermsVersion = 2;
   ```

2. **분석 · 시험을 돌린다.**
   - 킷 시험은 이 수를 따라가거나 시험용 버전을 넣어 보므로, 수를 바꿔도 그대로 통과한다.

   ```bash
   fvm dart analyze
   fvm flutter test
   ```

3. **앞 빌드에서 동의한 기기에 새 빌드를 설치해 확인한다.**
   - 앱을 열면 온보딩 첫 화면이 뜨고, 마지막 화면에서 약관에 다시 체크하고 「시작하기」 를 누르면 홈으로 간다.
   - 로그인한 계정이면 Firebase Console → Firestore Database 의 `users` 컬렉션에서 그 계정 문서를 열어 `termsAccepted.version` 이 새 수이고 `acceptedAt` 이 다시 동의한 시각인지 본다.

알아 둘 동작:
- 다시 받는 화면의 체크는 모두 꺼진 채로 시작한다 — 마케팅 정보 수신도 이 화면에서 고른 값으로 다시 기록된다.
- 한 번 내보낸 빌드에 쓴 수는 다시 쓰지 않는다 — 그 수로 이미 동의한 사용자는 같은 수로는 다시 묻지 않으므로, 되돌린 뒤 다시 올릴 때는 그 수보다 큰 수를 쓴다.

되돌리기: `appTermsVersion` 을 앞 수로 되돌린다 — 아직 다시 동의하지 않은 사용자에게 더 묻지 않고, 이미 다시 받은 동의 기록은 올린 수 그대로 남는다.

### 로그인 시트 · 화면 이벤트 받기

로그인 시트 · 로그인 화면에서 일어난 일(열림 · 누른 수단 · 끝난 방식 · 로그인 없이 닫힘)을 내 앱이 기록할 때 보는 절이다.
- 킷은 이 일을 `lib/features/auth/presentation/app_login_events.dart` 의 `handleAppLoginEvent` 에 넘기고, 이 파일은 내 파일이다(킷 판은 빈 함수).
- 킷은 이 일을 Analytics 에 기록하지 않는다 — 기록할지와 이벤트 이름은 이 함수 안에서 정한다.
- 함수에 기록 코드를 넣으면 앱이 모으는 사용 통계 항목이 늘어나므로 개인정보처리방침의 수집 항목에 더한다.
- 로그인 시트는 게스트가 보호 기능을 누르면 뜨는 시트이고, 로그인 화면은 `/login` 이다.

받는 값(`input.event`)은 아래 표의 고정 문자열이다.
- 이메일 · 이름 · 토큰 · 오류 원문은 실리지 않는다.
- `cancelled` 는 킷이 오류 없이 끝낸 시도다 — 동의 화면에서 취소해도 수단에 따라 `failed` 로 올 수 있다.
- 킷이 나중에 값(종류 · 묶음)을 더해도 내 함수는 그대로 컴파일된다 — 값을 가를 때는 `if` 와 그 밖 갈래로 쓴다.

| 값 | 고정 문자열 | 언제 오는가 |
|---|---|---|
| `kind.value` | `opened` · `pressed` · `finished` · `closed` | 열림 · 수단 누름 · 그 수단의 시도가 끝남 · 로그인 없이 닫힘 |
| `surface.value` | `login_sheet` · `login_screen` | 이벤트가 난 곳 — 모든 이벤트 |
| `method?.slug` | `google` · `apple` · `facebook` · `email` · `kakao` · `naver` · `line` | `pressed` · `finished` — 켠 수단만 나온다 |
| `outcome?.value` | `success` · `cancelled` · `failed` | `finished` |
| `failure?.value` | `network` · `account_exists` · `too_many_requests` · `user_disabled` · `app_check_denied` · `credential_rejected` · `service_unavailable` · `other` | `finished` 가 `failed` 일 때 |

1. **`app_login_events.dart` 의 함수를 기록 코드로 바꾼다.**
   - `import 'app_login_event_slot.dart';` 바로 위에 아래 import 한 줄을 더한다.
   - 킷 판 함수 줄 `void handleAppLoginEvent(AppLoginEventInput input) {}` 을 아래 함수로 바꾼다 — 성공은 GA4 추천 이벤트 `login`(파라미터 `method`)으로, 나머지는 예시 이름 `login_ui_<종류>` 로 남긴다.
   - 이벤트 · 파라미터 이름은 내가 정한다 — 영문자로 시작하고 영숫자와 `_` 로 40자 안이며, `firebase_` · `google_` · `ga_` 로 시작하지 않는다.

   ```dart
   import '../../../core/analytics/analytics_service.dart';
   ```

   ```dart
   Future<void> handleAppLoginEvent(AppLoginEventInput input) async {
     final event = input.event;
     final analytics = input.read(analyticsServiceProvider);
     final method = event.method;
     if (event.kind == AppLoginEventKind.finished &&
         event.outcome == AppLoginOutcome.success &&
         method != null) {
       await analytics.logEvent(
         'login',
         parameters: <String, Object>{'method': method.slug},
       );
       return;
     }
     final outcome = event.outcome;
     final failure = event.failure;
     await analytics.logEvent(
       'login_ui_${event.kind.value}',
       parameters: <String, Object>{
         'source': event.surface.value,
         if (method != null) 'method': method.slug,
         if (outcome != null) 'outcome': outcome.value,
         if (failure != null) 'failure': failure.value,
       },
     );
   }
   ```

2. **분석 · 시험을 돌리고 DebugView 로 확인한다.**
   - 로그인 시트 · 화면을 직접 그리는 킷 시험은 이 함수 대신 빈 함수를 넘겨 그리므로 함수를 바꿔도 그대로 통과한다.

   ```bash
   fvm dart analyze
   fvm flutter test
   ```

   - [Crashlytics · Analytics](#crashlytics--analytics) 의 DebugView 를 켠 기기에서 게스트로 홈 화면의 로그인 버튼을 눌러 로그인 화면을 열면 `login_ui_opened` 가 나타난다.

알아 둘 동작:
- `/login` 화면은 킷이 이미 화면 기록(`screen_view` · 화면 이름 `login`)으로 남기고, 로그인 시트는 화면 기록이 없다.
- 이메일은 「이메일로 계속」 과 로그인 화면의 가입 링크를 누른 일(`pressed` · `email`)까지만 알린다 — 그 뒤 로그인했는지는 인증 상태(게스트 → 정식)로 본다.
- 다른 수단으로 가입된 계정이면 누른 수단의 끝남이 `failed` · `account_exists` 로 오고, 계정 연결 시트에서 이어서 로그인했는지는 인증 상태로 본다.
- 계정 연결 시트에서 이메일 로그인으로 넘어가면, 출발한 곳에 따라 아래처럼 온다 — 짝이 오는 두 경우는 순서가 정해져 있지 않고, 「로그인 화면으로 넘어감」 은 짝이 올 때만 가를 수 있다.
  - 로그인 시트에서 출발하면 로그인 화면의 `opened` 와 시트의 `closed`(`login_sheet`)가 잇달아 온다.
  - `context.push` 로 연 로그인 화면(홈 · 설정의 로그인 버튼)에서 출발하면 그 화면에서 처음 넘어갈 때는 `opened` 와 `closed` 가 둘 다 `login_screen` 으로 잇달아 온다 — 그때 로그인 화면이 새로 그려져, 이메일 화면에서 돌아와 다시 이메일 로그인으로 넘어가면 아래 `context.go` 줄처럼 짝이 오지 않는다.
  - `context.go` 로 연 로그인 화면에서 출발하면 짝이 오지 않는다(화면이 그대로다).
- 진행 중에 시트 · 화면이 사라질 때 이미 정식 사용자면 그 수단의 `finished`(`success`)가 오고, 아니면 `closed` 만 온다(시트를 「이메일로 계속」 으로 떠났으면 `closed` 도 오지 않는다) — 그 뒤에 로그인이 끝났는지는 인증 상태로 본다.
- 재인증(설정에서 탈퇴 · 계정 연결 전에 하는 본인 확인)은 알리지 않는다.
- Analytics 수집을 끄면(`FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(false)`) 이 이벤트도 남지 않는다 — 끈 동안 보낸 기록은 다시 켠 뒤에도 올라가지 않는다.
- 함수 안에서는 기록만 한다 — 화면 이동 · 대화상자 · 시트를 띄우지 않는다.
- 함수 안에서 만든 Future 는 `await` 하거나 돌려준다 — 떼어 낸 Future 의 오류는 앱 오류 보고에 치명 오류로 올라간다.
- 함수가 오류를 던지거나 오래 걸려도 로그인 흐름 · 시트 닫힘 · 화면 이동은 그대로다 — 킷은 함수를 기다리지 않는다.
- debug 빌드 로그에 `app login event handler failed: <오류 타입>` 이 보이면 내 함수가 던졌거나 내 함수가 돌려준 Future 가 실패한 것이다(킷이 그 오류를 받아 이 로그만 남긴다).
  - 로그에는 오류 타입만 남는다(메시지 · 원인은 남지 않는다).
  - 타입이 `_AssertionError` 면 `AnalyticsService.logEvent` 의 assert(이벤트 이름 규칙 · 파라미터 값은 문자열 · 숫자만)일 수 있으니 이벤트 이름과 파라미터 값부터 본다 — 내 함수 안의 다른 assert 도 같은 타입이다.

되돌리기: 함수를 킷 판 줄 `void handleAppLoginEvent(AppLoginEventInput input) {}` 로 되돌리고 더한 import 를 지운다 — 기록이 멈춘다.

### 막는 화면 끼우기

옛 버전 앱을 더 쓰지 못하게 하는 일처럼, 앱의 모든 화면 위에 닫을 수 없는 화면을 덮을 때 보는 절이다.
- 킷은 `lib/features/app_block/presentation/app_block_screen.dart` 의 `buildAppBlockScreen` 이 돌려준 화면을 모든 화면 위에 덮고, 이 파일은 내 파일이다(킷 판은 막지 않는다).
- 함수는 막을 때 화면을, 막지 않을 때 null 을 돌려주고, 함수 안에서 `input.watch(<내 provider>)` 로 지켜본 값이 바뀌면 킷이 그 순간 함수를 다시 부른다.
- 로그인 전 화면(스플래시 · 온보딩 · 로그인 화면 등)도 덮이고, 로그인 상태와 상관없이 같다.
- 화면을 가리는 자리이고, 옛 버전 앱의 서버 접근을 막는 장치가 아니다 — 서버에서 막으려면 서버 쪽에서 앱 버전을 본다.
- 점검 안내처럼 다른 막는 화면도 같은 함수에서 돌려준다.

알아 둘 동작:
- 킷은 앱을 켤 때와 백그라운드에서 돌아올 때도 함수를 다시 부르므로, 함수는 화면만 돌려주고 다른 일을 하지 않는다.
- 막는 화면은 화면 이동(Navigator) 밖에서 그려진다 — 막는 화면 안에서 대화상자 · 시트 · 다른 화면을 열 수 없고(`showDialog` · `Navigator.of` · `context.go` 가 오류를 던진다), `PopScope` 는 듣지 않는다.
- 막는 화면 안에서는 버튼 · 스낵바 · 툴팁 · 글자 입력 · 링크 열기를 쓸 수 있다.
- 막힌 동안 아래 앱에는 터치 · 키보드 · 화면 읽기 기능이 닿지 않고, 열려 있던 키보드는 내려간다.
- 막힌 동안 Android 뒤로 가기는 앱을 화면에서 내린다(첫 화면에서 뒤로 간 것과 같다) — 다시 들어오면 막는 화면이 그대로 보인다.
- 막힌 동안 iPhone 에서 화면 가장자리를 쓸어도 아래 화면은 뒤로 넘어가지 않는다.
- 막힌 동안에도 아래 앱은 돈다 — 켜자마자 막혀도 아래에서 첫 화면 이동이 이어지고, 알림을 눌러 연 화면도 아래에서 열린다.
- 풀리면 아래에서 보던 화면이 그대로 돌아온다 — 떠 있던 대화상자 · 시트 · 입력 글자가 남는다.
- 미루려면(예: 기록 중에는 막지 않기) 함수 안에서 그 사정을 지켜보고 그동안 null 을 돌려준다 — 사정이 끝나 값이 바뀌면 그 순간 막힌다.
- 함수가 오류를 던지면 킷은 막지 않고 오류 보고(Crashlytics)에 한 번 남긴다 — 보고에는 오류 타입만 남는다.

**최소 지원 버전 안내 예시**
- 설치된 앱의 빌드 번호가 Remote Config 에 게시한 최소 지원 빌드 번호보다 작으면 「업데이트가 필요합니다」 화면으로 막고, 그 화면의 버튼이 스토어의 앱 페이지를 연다.
- 빌드 번호는 `pubspec.yaml` 의 `version:` 에서 `+` 뒤 숫자다(예: `1.2.0+12` 의 `12`).
- 키가 없거나 값이 0 이하 · 정수가 아니면 막지 않는다(콘솔 값 오타가 모든 사용자를 막지 않는다).
- 예시가 고치는 곳은 내 feature 폴더 lib/features/app_update/(새로 만든다) · `app_block_screen.dart` · `pubspec.yaml` 의 의존성 · ARB 세 파일이다.

1. **앱 버전을 읽는 패키지를 더한다.**

   ```bash
   fvm flutter pub add package_info_plus
   ```

   - `pubspec.lock` 에서는 Windows 전용 전이 의존인 `win32` · `flutter_secure_storage_windows` 의 판도 함께 바뀐다.

2. **판정 파일 lib/features/app_update/application/app_update_providers.dart 를 만든다.**
   - 키 `minimum_build_number` 의 값보다 설치된 빌드 번호가 작으면 막아야 한다고 판정하고, 콘솔에 새 값을 게시하면 그 값을 따라간다.
   - iPhone 의 스토어 버튼은 `appStoreId` 에 App Store 의 내 앱 ID(숫자)를 채울 때만 보인다 — Android 는 패키지 이름으로 Play 스토어의 앱 페이지를 연다.

   ```dart
   import 'dart:async';

   import 'package:firebase_remote_config/firebase_remote_config.dart';
   import 'package:flutter/foundation.dart';
   import 'package:package_info_plus/package_info_plus.dart';
   import 'package:riverpod_annotation/riverpod_annotation.dart';

   import '../../../core/providers/firebase_providers.dart';

   part 'app_update_providers.g.dart';

   /// 최소 지원 빌드 번호의 Remote Config 키(데이터 유형 「숫자」)다.
   ///
   /// 키가 없거나 값이 0 이하 · 정수가 아니면 막지 않는다.
   const String minimumBuildNumberKey = 'minimum_build_number';

   /// App Store 의 내 앱 ID(숫자)다 — 비어 있으면 iPhone 에 스토어 버튼이 없다.
   const String appStoreId = '';

   /// 설치된 앱의 패키지 정보다.
   @Riverpod(keepAlive: true)
   Future<PackageInfo> appPackageInfo(Ref ref) => PackageInfo.fromPlatform();

   /// Remote Config 의 최소 지원 빌드 번호다 — 콘솔 값이 바뀌면 바로 따라간다.
   @Riverpod(keepAlive: true)
   class MinimumBuildNumber extends _$MinimumBuildNumber {
     @override
     int build() {
       if (!ref.watch(isFirebaseInitializedProvider)) return 0;
       final rc = ref.watch(firebaseRemoteConfigProvider);
       try {
         final sub = rc.onConfigUpdated.listen(
           (update) => unawaited(_applyUpdate(rc, update)),
           onError: (Object _) {},
         );
         ref.onDispose(sub.cancel);
       } on Object {
         // 실시간 반영 없이 가져온 값으로 동작한다.
       }
       return rc.getInt(minimumBuildNumberKey);
     }

     Future<void> _applyUpdate(
       FirebaseRemoteConfig rc,
       RemoteConfigUpdate update,
     ) async {
       if (!update.updatedKeys.contains(minimumBuildNumberKey)) return;
       try {
         await rc.activate();
       } on Object {
         return;
       }
       if (!ref.mounted) return;
       state = rc.getInt(minimumBuildNumberKey);
     }
   }

   /// 지금 업데이트를 받아야 하는지 — 읽지 못하면 false(막지 않음)다.
   @riverpod
   bool isUpdateRequired(Ref ref) {
     final minimum = ref.watch(minimumBuildNumberProvider);
     if (minimum <= 0) return false;
     return ref
         .watch(appPackageInfoProvider)
         .when(
           data: (info) {
             final installed = int.tryParse(info.buildNumber);
             return installed != null && installed > 0 && installed < minimum;
           },
           loading: () => false,
           error: (_, _) => false,
         );
   }

   /// 이 앱의 스토어 주소를 돌려준다 — 열 주소가 없으면 null 이다.
   Uri? resolveStoreUri(PackageInfo info) => switch (defaultTargetPlatform) {
     TargetPlatform.android => Uri.https(
       'play.google.com',
       '/store/apps/details',
       <String, String>{'id': info.packageName},
     ),
     TargetPlatform.iOS when appStoreId.isNotEmpty => Uri.https(
       'apps.apple.com',
       '/app/id$appStoreId',
     ),
     _ => null,
   };
   ```

3. **화면 파일 lib/features/app_update/presentation/update_required_screen.dart 를 만든다.**
   - 아이콘 · 제목 · 설명 · 버튼을 킷 디자인 토큰으로 그린다 — 문구와 모양은 내 앱에 맞게 바꿔도 된다.
   - 스토어를 열지 못하면 버튼이 하단 알림 한 줄로 알린다.

   ```dart
   import 'dart:async';

   import 'package:flutter/services.dart';
   import 'package:flutter_riverpod/flutter_riverpod.dart';
   import 'package:gap/gap.dart';
   import 'package:material_ui/material_ui.dart';
   import 'package:url_launcher/url_launcher.dart';

   import '../../../core/l10n/l10n_extensions.dart';
   import '../../../core/theme/theme_extensions.dart';
   import '../../../shared/widgets/keep_hangul_words_text.dart';
   import '../application/app_update_providers.dart';

   /// 새 버전을 받아야 앱을 쓸 수 있다고 알리는 막는 화면이다.
   class UpdateRequiredScreen extends ConsumerWidget {
     /// [UpdateRequiredScreen] 을 생성한다.
     const UpdateRequiredScreen({super.key});

     @override
     Widget build(BuildContext context, WidgetRef ref) {
       final l10n = context.l10n;
       final spacing = context.appSpacing;
       final typography = context.appTypography;
       final colorScheme = context.colorScheme;
       final storeUri = ref
           .watch(appPackageInfoProvider)
           .when(
             data: resolveStoreUri,
             loading: () => null,
             error: (_, _) => null,
           );

       return Scaffold(
         body: SafeArea(
           child: Center(
             child: Padding(
               padding: EdgeInsets.all(spacing.lg),
               child: Column(
                 mainAxisSize: MainAxisSize.min,
                 children: <Widget>[
                   Icon(
                     Icons.system_update,
                     size: context.appIconSizes.xxl,
                     color: colorScheme.primary,
                   ),
                   Gap(spacing.lg),
                   KeepHangulWordsText(
                     l10n.updateRequiredTitle,
                     style: typography.titleLarge.copyWith(
                       color: colorScheme.onSurface,
                     ),
                     textAlign: TextAlign.center,
                   ),
                   Gap(spacing.sm),
                   KeepHangulWordsText(
                     l10n.updateRequiredBody,
                     style: typography.bodyMedium.copyWith(
                       color: colorScheme.onSurfaceVariant,
                     ),
                     textAlign: TextAlign.center,
                   ),
                   if (storeUri != null) ...<Widget>[
                     Gap(spacing.xl),
                     FilledButton(
                       onPressed: () => unawaited(_openStore(context, storeUri)),
                       child: Text(l10n.updateRequiredAction),
                     ),
                   ],
                 ],
               ),
             ),
           ),
         ),
       );
     }
   }

   /// 스토어의 앱 페이지를 연다 — 열지 못하면 하단 알림 한 줄을 띄운다.
   Future<void> _openStore(BuildContext context, Uri storeUri) async {
     final messenger = ScaffoldMessenger.of(context);
     final message = context.l10n.updateRequiredOpenFailed;
     try {
       if (await launchUrl(storeUri, mode: LaunchMode.externalApplication)) {
         return;
       }
     } on PlatformException {
       // 열 앱이 없다 — 아래에서 알린다.
     }
     messenger
       ..hideCurrentSnackBar()
       ..showSnackBar(SnackBar(content: KeepHangulWordsText(message)));
   }
   ```

4. **ARB 세 파일에 문구를 더한다.**
   - `lib/l10n/app_en.arb` · `app_ko.arb` · `app_ja.arb` 마다 마지막 항목 뒤에 쉼표를 붙이고 닫는 `}` 앞에 아래 줄을 차례로 넣는다.
   - 첫 블록은 `app_en.arb`, 둘째 블록은 `app_ko.arb`, 셋째 블록은 `app_ja.arb` 에 넣는다.

   ```json
     "updateRequiredTitle": "Update required",
     "@updateRequiredTitle": {
       "description": "Title of the block screen shown when the installed build is older than the minimum supported build."
     },
     "updateRequiredBody": "This version can no longer be used. Install the latest version from the store.",
     "@updateRequiredBody": {
       "description": "Body of the minimum supported version block screen."
     },
     "updateRequiredAction": "Update",
     "@updateRequiredAction": {
       "description": "Button on the minimum supported version block screen that opens the store page."
     },
     "updateRequiredOpenFailed": "Couldn't open the store. Please try again in a moment.",
     "@updateRequiredOpenFailed": {
       "description": "SnackBar shown on the minimum supported version block screen when the store page could not be opened."
     }
   ```

   ```json
     "updateRequiredTitle": "업데이트가 필요합니다",
     "updateRequiredBody": "지금 버전은 더 이상 쓸 수 없습니다. 스토어에서 최신 버전을 받아 주세요.",
     "updateRequiredAction": "업데이트",
     "updateRequiredOpenFailed": "스토어를 열 수 없습니다. 잠시 뒤 다시 시도해 주세요."
   ```

   ```json
     "updateRequiredTitle": "アップデートが必要です",
     "updateRequiredBody": "このバージョンはご利用いただけません。ストアから最新バージョンをインストールしてください。",
     "updateRequiredAction": "アップデート",
     "updateRequiredOpenFailed": "ストアを開けませんでした。しばらくしてからもう一度お試しください。"
   ```

   - 넣은 뒤 문구 코드를 다시 만든다.

   ```bash
   fvm flutter gen-l10n
   ```

5. **`app_block_screen.dart` 의 함수를 바꾼다.**
   - 파일은 `lib/features/app_block/presentation/app_block_screen.dart` 다.
   - `import 'app_block_slot.dart';` 바로 위에 아래 import 두 줄을 더한다.
   - 킷 판 함수 줄 `Widget? buildAppBlockScreen(AppBlockScreenInput input) => null;` 을 아래 함수로 바꾼다.

   ```dart
   import '../../app_update/application/app_update_providers.dart';
   import '../../app_update/presentation/update_required_screen.dart';
   ```

   ```dart
   Widget? buildAppBlockScreen(AppBlockScreenInput input) =>
       input.watch(isUpdateRequiredProvider) ? const UpdateRequiredScreen() : null;
   ```

6. **코드를 만들고 분석 · 시험을 돌린다.**
   - `App` 을 그리는 킷 시험은 이 함수 대신 막지 않는 시험용 함수를 넘겨 그리므로 함수를 채워도 그대로 돈다.

   ```bash
   fvm dart run build_runner build --delete-conflicting-outputs
   fvm flutter analyze
   fvm dart analyze
   fvm flutter test
   ```

7. **Firebase 콘솔의 Remote Config 에 키를 더하고 게시한다.**
   - 콘솔 화면 순서는 「앱 운영하기」 의 「Kill Switch 로 로그인 수단 막기」 단계와 같고, 막을 flavor 의 프로젝트에서 한다.
   - 「매개변수 이름(키)」 은 `minimum_build_number`, 「데이터 유형」 은 「숫자」, 기본값(「Default value」)은 `0` 이다.
   - 막을 때는 값을 막을 빌드 번호보다 1 큰 값으로 바꿔 게시한다(예: 빌드 번호 12 까지 막으려면 `13`).

**확인 방법:** 값을 설치한 앱의 빌드 번호보다 1 큰 값으로 게시하면 「업데이트가 필요합니다」 화면이 덮이고, `0` 으로 바꿔 게시하면 보던 화면이 그대로 돌아온다.

**언제 반영되나:** 앱은 켤 때 가져온 값으로 판정한다.
- dev 는 켤 때마다 새 값을 가져오고, stg · prod 는 마지막으로 가져온 지 12시간이 지나야 새로 가져온다.
- 예시 파일은 첫 화면부터 실시간 반영을 열어, 앱이 앞에 있는 동안 게시한 값은 다시 켜지 않아도 반영된다(12시간 간격과 상관없다). 보통 몇 초 안에 반영되지만 몇 분 걸리기도 한다.
- 백그라운드에 있는 동안은 실시간 반영이 멈추고, 앞으로 돌아오면 그 사이 게시한 값이 반영된다.
- 켤 때는 앱 버전을 읽은 뒤 판정하므로 스플래시가 잠깐 보인 뒤 막는 화면이 덮인다.

되돌리기: 함수를 킷 판 줄 `Widget? buildAppBlockScreen(AppBlockScreenInput input) => null;` 로 되돌리고 더한 import 두 줄을 지운다 — 막는 화면이 더는 뜨지 않는다.

### 바꿀 수 있는 지점

값을 바꾼 뒤에는 `fvm flutter test` 를 돌리고, 바꾼 값을 고정한 시험이 실패하면 그 시험의 기대값도 똑같이 고친다 — 모양이 달라져 golden 이 실패하면 [테스트 돌리기](#테스트-돌리기) 의 「golden 이 실패하면」 대로 기준 이미지를 다시 만든다.

| 바꾸고 싶은 것 | 고칠 곳 |
|---|---|
| Remote Config 스위치 추가 | `FeatureFlag` enum 에 한 줄 — 위 「Remote Config」 의 「스위치 더하기」. 바꾸면 `test/core/remote_config/feature_flags_provider_test.dart` 가 기대하는 스위치 목록도 똑같이 고친다 |
| 공지 언어 추가 | `FeatureFlag` enum 에 `announcementMessageXx('announcement_message_xx', '')` 한 줄 + `announcementMessageFlagFor` 의 switch 한 줄. 앱 언어 자체(ARB · supportedLocales)를 더하는 일은 따로다. 바꾸면 `test/core/remote_config/feature_flags_provider_test.dart` 가 기대하는 공지 칸도 똑같이 고친다 |
| 알림 채널 id | `kNotificationChannelId` + Android manifest 의 `default_notification_channel_id` + 시험 알림을 보내는 `functions/src/messaging/send_test_push.ts` 의 `channelId` 세 곳(시험 알림 함수를 뺐으면 앞의 두 곳). 서버 쪽은 [알림 시험 발송](#알림-시험-발송) 의 「켜기」 2번처럼 함수를 다시 배포해야 바뀐다. 이미 설치된 기기의 채널 중요도는 OS 가 사용자 설정을 앞세우므로 바꾸려면 새 id 를 쓴다. 바꾸면 `test/features/notifications/application/notification_route_test.dart` · `test/features/notifications/application/notification_tap_handler_test.dart` · `test/infrastructure/phase17_platform_config_test.dart` · `functions/test/messaging/send_test_push.test.ts` 가 기대하는 채널 id 도 똑같이 고친다 (함수 시험은 `functions/` 에서 `pnpm test`) |
| 알림 채널 이름 · 설명 | ARB `notificationChannelGeneralName` · `notificationChannelGeneralDescription`. 바꾸면 `test/core/l10n/phase17_copy_contract_test.dart` · `test/features/notifications/application/notification_tap_handler_test.dart` 가 기대하는 이름과 설명도 똑같이 고친다 |
| 알림 아이콘 | `android/app/src/main/res/drawable/ic_notification.xml` 하나 — 흰색 단색 vector 로 브랜드 실루엣을 넣는다(색을 넣어도 OS 는 투명도만 쓴다) |
| 알림 색 | config 의 `brandColor` 하나 — 앱 안 알림과, 앱이 뒤에 있거나 꺼져 있을 때 Android 가 그리는 알림이 모두 이 색이다(빌드가 리소스 `notification_color` 를 만든다). 바꾸는 법은 [디자인 토큰 바꾸기](#디자인-토큰-바꾸기) 의 1번이고, 바꾼 뒤 다시 빌드한다 |
| 앱 색 역할(버튼 · 스위치 등 Material 위젯과 킷 화면의 `primary` · `primaryContainer` 등) | `lib/core/theme/app_color_scheme.dart` 의 `buildAppColorScheme` 하나 — 기본 · 고대비 테마와 스플래시가 함께 바뀐다. 견본은 [디자인 토큰 바꾸기](#디자인-토큰-바꾸기) 의 [색 역할 직접 정하기](#색-역할-직접-정하기) |
| 알림 문구 언어 추가 | 서버 `functions/src/messaging/test_push_copy.ts` 의 `TestPushLocale` · `TEST_PUSH_COPY` + 앱 `normalizeFcmLocale` 이 받는 언어 + `firestore.rules` fcmTokens 의 `locale` 허용 목록. ARB 와 별개다. `fr` 를 더하면 `test/features/notifications/data/fcm_token_repository_test.dart` · `functions/test/rules/firestore.rules.test.ts` 가 지원하지 않는 언어의 보기로 쓰는 `fr` 를 더하지 않은 언어로 바꾼다 (rules 시험은 `functions/` 에서 `pnpm test:rules`) |
| 알림 탭으로 열 화면 | 새 화면은 홈 GoRoute 의 `routes` 안에 두고, 경로를 `lib/features/notifications/application/app_notification_routes.dart` 의 `appNotificationRoutes` 에 더한다(킷 기본 5개는 이 목록과 상관없이 열린다) — 단계 · 넣지 않는 화면 · 정식 사용자 전용 화면은 [④ 알림 탭으로 열 화면](#-알림-탭으로-열-화면--허용-목록). 경로는 문자열이 정확히 같아야 하므로 query · 경로 변수는 쓸 수 없다 |
| 앱이 보이는 동안 온 알림 가리기(예: 앱 화면이 이미 알려 주는 종류) | `lib/features/notifications/application/app_foreground_notification.dart` 의 `shouldShowAppForegroundNotification` 이 띄울지 답한다(킷 판은 모두 띄운다) — 단계와 종류로 가리는 예시는 위 [앱이 보이는 동안 온 알림 가리기](#앱이-보이는-동안-온-알림-가리기) |
| 앱 링크(딥링크)로 여는 화면 | Android 앱은 알림 data 의 `route` 를 앱 시작 경로로 받지 않도록 `lib/core/router/app_router.dart` 의 `overridePlatformDefaultLocation: true` 로 늘 스플래시에서 시작한다. MainActivity 에 App Links 를 붙이면 이 설정을 함께 다시 본다. 이 설정을 바꾸면 `test/core/router/app_router_test.dart` 가 기대하는 시작 경로도 똑같이 고친다 |
| 기기 토큰 만료 기간 | `kFcmTokenTtl`(`lib/features/notifications/domain/fcm_token.dart`) 하나. TTL 정책은 `expireAt` 필드 기준이라 다시 켜지 않아도 된다. 60일 넘게 늘리면 rules 의 `duration.value(60, 'd')` 도 고친다. 바꾸면 `test/features/notifications/data/fcm_token_repository_test.dart` 가 기대하는 기간도 똑같이 고치고, 60일 넘게 늘리면 그 시험과 `functions/test/rules/firestore.rules.test.ts` 가 기대하는 상한도 똑같이 고친다 (rules 시험은 `functions/` 에서 `pnpm test:rules`) |
| 알림 섹션 위치 | `lib/features/settings/presentation/settings_screen.dart` 의 `const NotificationsSection()` 한 줄. 바꾸면 `test/features/settings/presentation/notifications_section_test.dart` · `test/features/settings/presentation/settings_screen_test.dart` 가 기대하는 위치도 똑같이 고치고, `test/features/settings/presentation/settings_screen_golden_test.dart` 의 golden 그림도 바뀐다 |
| 설정 「개발자」 묶음에 개발용 행 더하기 | `lib/features/settings/presentation/developer_rows.dart` 의 `buildAppDeveloperRows()` 목록에 행 위젯을 더한다(행 위젯 파일은 `lib/features/<내 feature>/` 에 둔다). 행은 「개발자 · 데모 화면」 행 뒤에 뜨고 release 빌드에서는 묶음째 빠지며, flavor 처럼 행마다 다른 조건은 목록 안에 `if (AppConfig.isDev)` 꼴로 더한다. 묶음은 화면에서만 빠지고 행 코드는 release 앱에 남을 수 있으므로 비밀 값을 행에 넣지 않는다 |
| 설정에 앱 고유 묶음 · 행 더하기 | `lib/features/settings/presentation/app_settings_sections.dart` 의 `buildAppSettingsSections` 목록에 `AppSettingsSection`(제목 · 행 목록)을 더한다(행 위젯 파일은 `lib/features/<내 feature>/` 에 두고, 묶음 제목은 내 ARB 키로 만든 뒤 `fvm flutter gen-l10n`). 묶음은 알림 섹션 뒤(게스트는 「일반」 뒤) · 「개발자」 묶음 앞에 뜨고 release 빌드에서도 보이며, 게스트에게 숨길 묶음 · 행은 앞에 `if (!isAnonymous)` 를 붙인다. 단계와 킷 행 모양 예시는 위 「설정 화면에 앱 고유 묶음 · 행 더하기」 |
| 약관 동의에 필수 확인 행 더하기(예: 나이 확인) | `lib/features/onboarding/presentation/app_terms_confirmations.dart` 의 `buildAppTermsConfirmations` 목록에 `AppTermsConfirmation`(행 문구 · 안내 문구)을 더한다(문구는 내 ARB 키로 만든 뒤 `fvm flutter gen-l10n`). 행은 개인정보처리방침 아래에 [필수] 배지로 뜨고 체크해야 진행한다 — 단계는 위 [약관 동의에 필수 확인 행 더하기](#약관-동의에-필수-확인-행-더하기) |
| 약관 「상세 보기」 가 웹 문서를 열게 하기 | `lib/features/terms/presentation/app_terms_documents.dart` 의 `buildAppTermsDocuments` 가 두 약관의 주소를 돌려준다(킷 판은 두 약관 모두 앱 안 화면) — 단계는 위 [약관 문서를 웹 주소로 열기](#약관-문서를-웹-주소로-열기) |
| 약관을 고친 뒤 이미 동의한 사용자에게 다시 동의 받기 | `lib/features/terms/presentation/app_terms_version.dart` 의 `appTermsVersion` 을 1 올린다(킷 판은 1). Kakao · Naver · LINE 을 켠 flavor 는 올린 빌드를 내기 전에 저장소의 함수를 배포해 둔다 — 단계는 위 [약관을 고친 뒤 동의 다시 받기](#약관을-고친-뒤-동의-다시-받기) |
| 로그인 시트 · 화면 이벤트 받기(예: 어느 수단을 눌렀는지 기록) | `lib/features/auth/presentation/app_login_events.dart` 의 `handleAppLoginEvent` 를 기록 코드로 바꾼다(킷 판은 빈 함수). 킷은 열림 · 누른 수단 · 끝난 방식 · 로그인 없이 닫힘을 고정 문자열 값으로 넘기고 기록은 하지 않는다 — 단계는 위 [로그인 시트 · 화면 이벤트 받기](#로그인-시트--화면-이벤트-받기) |
| 모든 화면 위에 막는 화면 덮기(예: 최소 지원 버전 안내) | `lib/features/app_block/presentation/app_block_screen.dart` 의 `buildAppBlockScreen` 이 막을 화면을 돌려준다(킷 판은 막지 않는다) — 단계와 최소 지원 버전 안내 예시는 위 [막는 화면 끼우기](#막는-화면-끼우기) |
| App Check 를 요구하지 않는 내 함수 두기(예: App Check 토큰을 받을 수 없는 운영 도구에서 부르는 함수) | `functions/test/app_check_exemptions.ts` 의 `APP_CHECK_EXEMPTIONS` 에 그 함수 파일 · 까닭 · 대신 지키는 것을 적는다(킷 판은 빈 목록) — 단계와 권한 검사 예시는 위 [App Check 를 요구하지 않는 함수 두기](#app-check-를-요구하지-않는-함수-두기) |
| 프로필 사진 바꾸기를 막고 까닭 알리기(예: 이용이 정지된 사용자) | `lib/features/settings/presentation/app_profile_photo_menu.dart` 의 `shouldOpenAppProfilePhotoMenu` 가 사진 메뉴를 열지 답한다(킷 판은 늘 연다) — 단계와 까닭 창을 띄우는 예시는 위 [프로필 사진 바꾸기를 막고 까닭 알리기](#프로필-사진-바꾸기를-막고-까닭-알리기) |
| Storage 경로 · 크기 · 형식 | `storage.rules` 의 그 줄(예: 5MB = `5 * 1024 * 1024`) + rules 시험 경계 경우 → `pnpm test:rules`. 크기를 바꾸면 `kProfilePhotoMaxBytes` 도, 경로를 바꾸면 `profilePhotoPath` 도 고친다. 경로를 바꾸면 `test/features/settings/data/profile_photo_repository_test.dart` · `test/infrastructure/firebase_json_test.dart` 가 기대하는 경로도 똑같이 고친다 |
| 올리는 사진 크기 | `profile_photo_repository.dart` 의 `pickImage` 인자(`maxWidth` · `imageQuality`) — `maxWidth` 를 남기거나 `imageQuality` 를 100 보다 작게 둔다. 줄이기도 품질 낮추기도 없으면 Android 는 고른 파일을 바꾸지 않고 넘겨, HEIC · WebP 로 저장된 사진이 거부된다. 인자를 바꾸면 `test/features/settings/data/profile_photo_repository_test.dart` 가 기대하는 `pickImage` 인자도 똑같이 고친다 |
| 사진 고르는 중 앱이 종료되면 | 킷은 되찾지 않는다 — Android 는 갤러리가 떠 있는 동안 메모리가 모자라 앱이 종료되면 고른 사진이 사라진다. 필요하면 계정 정보 화면에 들어올 때 `ImagePicker.retrieveLostData()`(Android 전용)를 한 번 보고, 파일이 있으면 `ProfilePhotoRepository.pickAndUpload` 처럼 크기 검사 → `stripPhotoMetadata` → `putData` 차례로 올린다(되찾은 파일에도 촬영 위치가 남아 있을 수 있다) |
| 보이는 사진 · 이름의 순서 | `lib/features/auth/domain/profile_display.dart` 의 `resolveProfileValue` 한 곳. 바꾸면 `test/features/auth/domain/profile_display_test.dart` · `test/features/auth/data/auth_repository_current_user_test.dart` 가 기대하는 순서도 똑같이 고친다 |
| 오류 표시 모양 | `lib/shared/widgets/error_banner.dart` · `error_snack_bar.dart` · `async_value_view.dart` — 모든 화면이 이 셋을 거친다. 바꾸면 여러 시험이 실패한다 — 그 시험들이 기대하는 모양도 똑같이 고치고, `test/features/auth/presentation/auth_surfaces_golden_test.dart` 의 golden 그림도 바뀐다 |
| 아래 시트 모양(손잡이 · 위 모서리 · 배경) | `lib/core/theme/app_theme.dart` 의 `bottomSheetTheme` — [디자인 토큰 바꾸기](#디자인-토큰-바꾸기) 의 7번. 바꾸면 `test/core/theme/app_theme_test.dart` · `test/features/auth/widgets/login_prompt_sheet_overflow_test.dart` · `test/features/settings/presentation/profile_photo_tile_test.dart` 가 기대하는 시트 모양과 높이도 똑같이 고치고, `test/features/auth/presentation/auth_surfaces_golden_test.dart` · `test/features/settings/presentation/settings_screen_golden_test.dart` 의 golden 그림도 바뀐다 |
| 삭제 · 로그아웃 버튼 색 | `lib/core/theme/app_button_styles.dart` 의 도우미 — 같은 7번. 바꾸면 `test/core/theme/app_button_styles_test.dart` · `test/features/settings/presentation/withdrawal_disconnect_screen_test.dart` 가 기대하는 색도 똑같이 고치고, `test/features/settings/presentation/withdrawal_disconnect_golden_test.dart` 의 golden 그림도 바뀐다 |
| 큰 버튼 높이 | `lib/features/auth/presentation/_widgets/primary_cta.dart` 의 `kPrimaryCtaHeight` — 같은 7번. 바꾸면 `test/features/auth/presentation/_widgets/primary_cta_test.dart` 가 기대하는 버튼 높이도 똑같이 고치고, `test/features/auth/presentation/auth_surfaces_golden_test.dart` 의 golden 그림도 바뀐다 |
| 그림자 높이(elevation) 단계 | `lib/core/theme/app_elevation.dart` 의 기본값 또는 `copyWith(extensions:)` 의 `const AppElevation().copyWith(…)` — [디자인 토큰 바꾸기](#디자인-토큰-바꾸기) 의 3번. 기본값을 바꾸면 `test/core/theme/app_elevation_test.dart` 가 기대하는 그림자 높이도 똑같이 고친다 |
| 고대비 테마 | `lib/app.dart` 의 `highContrastTheme:` · `highContrastDarkTheme:` 두 줄 — 같은 1번의 「대비 단계 · 색 변형 · 고대비 테마」 소절. 바꾸면 `test/app_high_contrast_test.dart` 가 기대하는 대비도 똑같이 고친다 |
| 화면 폭 단계 | `lib/core/theme/app_breakpoint.dart` 의 `AppBreakpoint` — 같은 4번. 바꾸면 `test/core/theme/app_breakpoint_test.dart` 가 기대하는 폭 단계도 똑같이 고친다 |
| 깨진 화면 대체 문구 | ARB `errorWidgetFallbackTitle` · `errorWidgetFallbackBody`(바꾸면 그 위젯의 golden 그림이 바뀐다). 바꾸면 `test/core/l10n/phase17_copy_contract_test.dart` 가 기대하는 문구도 똑같이 고친다 |
| 시험 알림 끄기 · 함수 빼기 | [알림 시험 발송](#알림-시험-발송) 의 「끄기」 · [③ 데모 화면](#-데모-화면--위치--노출-조건--지우는-법) 의 지우는 법 |
| 사진 권한 문구 번역 | `ios/Runner/Info.plist` 의 `NSPhotoLibraryUsageDescription` 은 영어 한 문장이다. 한국어 · 일본어는 `InfoPlist.strings` 를 더해 번역한다 |
| 공개 프로필 · 이름 편집 | 위 「공개 프로필 · 이름 편집 넓히기」 |

## 빌드 · 출시

스토어에 올릴 빌드(Android App Bundle · iOS ipa)를 만들 때 이 절을 따른다.
- 예는 prod flavor 로 쓴다 — stg 는 명령의 `prod` 를 `stg` 로 바꾼다.

**전제:**

- 그 flavor 의 위저드를 끝냈다(`./setup.sh --flavor prod` — [stg · prod 설정](setup.md#stg--prod-설정)).
- 위저드 끝의 `release 빌드 전에 끝내야 할 일:` 목록을 비웠다.
  - 그 목록의 출시용 단계(Play Integrity · DeviceCheck · APNs 키)는 [알림(APNs) · App Check](setup.md#알림apns--app-check) 에서 끝낸다.
- Android 는 release 서명 키를 만들어 연결했다 — [릴리스 서명(keystore)](#릴리스-서명keystore).
- iOS 는 Team 을 정했다 — [iOS 서명](#ios-서명).
  - 크래시 기호는 빌드가 올린다 — [크래시 기호 올리기](#크래시-기호-올리기).

### 단계

1. `pubspec.yaml` 의 `version:`(예: `1.0.0+1`)을 올린다.
   - `+` 뒤 빌드 번호는 스토어에 올릴 때마다 달라야 한다.
2. Android App Bundle 을 만든다.

   ```bash
   fvm flutter build appbundle --flavor prod --dart-define-from-file=config/prod.json
   ```

   산출물은 `build/app/outputs/bundle/prodRelease/app-prod-release.aab` 다.
   - Play Console 에 이 파일을 올린다.

3. iOS 빌드를 만든다.

   ```bash
   fvm flutter build ipa --flavor prod --dart-define-from-file=config/prod.json
   ```

   `build/ios/archive/` 에 Xcode archive(`.xcarchive`), `build/ios/ipa/` 에 App Store 용 `.ipa` 가 생긴다.
   - App Store Connect 에 올리는 방법은 Flutter 공식 문서 <https://docs.flutter.dev/deployment/ios> 를 따른다.

### 릴리스 서명(keystore)

`android/app/build.gradle.kts` 의 `buildTypes.release` 는 Flutter 템플릿 그대로 debug 키로 서명한다(`signingConfig = signingConfigs.getByName("debug")` 줄과 그 위 TODO 주석).
- Play 에 올릴 빌드는 내 키로 서명해야 하므로 아래대로 바꾼다.
- 이 release 설정은 flavor 를 가리지 않는다 — 키를 바꾸면 dev · stg 의 release 빌드도 같은 키로 서명된다.
- 공식 절차: <https://docs.flutter.dev/deployment/android>

1. **키를 만든다.**
   - 이미 업로드 키가 있으면 건너뛴다.

   ```bash
   keytool -genkey -v -keystore ~/upload-keystore.jks -keyalg RSA \
           -storetype JKS -keysize 2048 -validity 10000 -alias upload
   ```

   keystore 파일은 저장소 밖에 두고 공개 저장소에 올리지 않는다.
   - `keytool` 이 PATH 에 없으면 `fvm flutter doctor -v` 의 `Java binary at:` 경로에서 `java` 를 `keytool` 로 바꿔 실행한다.

2. **`android/key.properties` 를 만든다.**
   - 값은 1 에서 정한 것이다.

   ```properties
   storePassword=<비밀번호>
   keyPassword=<비밀번호>
   keyAlias=upload
   storeFile=/Users/<사용자>/upload-keystore.jks
   ```

   `.gitignore` 가 `key.properties` · `*.jks` · `*.keystore` 를 git 밖에 두므로 이 파일은 커밋되지 않는다.
   - 비밀번호를 다른 tracked 파일에 옮겨 적지 않는다.

3. **`android/app/build.gradle.kts` 를 세 곳 고친다.**
   - 맨 위 import 두 줄(킷 파일 1행의 `import java.util.Base64` 옆), `plugins { }` 와 `android {` 사이의 `key.properties` 읽기, `android { }` 안의 `signingConfigs` 와 `buildTypes.release` 의 `signingConfig` 다.

   ```kotlin
   import java.util.Base64
   import java.util.Properties
   import java.io.FileInputStream

   plugins {
       // 킷 그대로
   }

   val keystoreProperties = Properties()
   val keystorePropertiesFile = rootProject.file("key.properties")
   if (keystorePropertiesFile.exists()) {
       keystoreProperties.load(FileInputStream(keystorePropertiesFile))
   }

   android {
       // 킷 그대로 — namespace · defaultConfig · productFlavors …

       signingConfigs {
           create("release") {
               keyAlias = keystoreProperties.getProperty("keyAlias")
               keyPassword = keystoreProperties.getProperty("keyPassword")
               storeFile = keystoreProperties.getProperty("storeFile")?.let { file(it) }
               storePassword = keystoreProperties.getProperty("storePassword")
           }
       }

       buildTypes {
           release {
               signingConfig = signingConfigs.getByName("release")
           }
       }
   }
   ```

4. **이 키의 지문 · 키 해시를 얻는다.**
   - `<keystore 경로>` · `<별칭>` 은 1 의 값이다(위 예대로면 `~/upload-keystore.jks` · `upload`).

   ```bash
   # SHA-1 · SHA-256 — 출력의 SHA1: · SHA256: 줄
   keytool -list -v -keystore <keystore 경로> -alias <별칭>

   # 키 해시(Facebook · Kakao)
   keytool -exportcert -alias <별칭> -keystore <keystore 경로> | openssl sha1 -binary | openssl base64
   ```

5. **지문 · 키 해시를 등록한다.**
   - 콘솔 단계는 각 수단 절에 있다 — 이 절은 무엇을 어디에 더하는지만 적는다.
   - 켜지 않은 수단의 행은 건너뛴다.

   | 등록할 곳 | 값 | 콘솔 단계 |
   |---|---|---|
   | Firebase 의 Android 앱 — 프로젝트 설정 → 「일반」 의 「SHA 인증서 지문」 표 아래 「디지털 지문 추가」 | SHA-1(Google 로그인) · SHA-256(App Check Play Integrity — 위저드는 dev · stg 에 디버그 키의 SHA-256 을 넣는다) | [Google 로그인 켜기](setup.md#google-로그인-켜기) · [App Check 등록 확인](setup.md#app-check-등록-확인) |
   | Facebook 앱의 `키 해시` 칸 | 키 해시 | [Facebook 로그인 켜기](setup.md#facebook-로그인-켜기) |
   | Kakao 앱의 Android 키 해시 칸 | 키 해시 | [Kakao 로그인 켜기](setup.md#kakao-로그인-켜기) |
   | LINE 채널의 `Package signatures` | SHA-1(대문자 · 콜론 꼴 — `keytool` 출력 그대로) | [LINE 로그인 켜기](setup.md#line-로그인-켜기) |

   flavor 마다 Firebase 프로젝트 · 콘솔 앱이 다르므로, 그 flavor 의 release 빌드를 쓰는 곳에 각각 더한다.

**Google Play 앱 서명.**
- Play 로 배포하면 Google 이 앱 서명 키로 다시 서명해 사용자에게 보낸다.
- 내가 만든 키는 업로드 키가 되고, 사용자 기기의 앱은 앱 서명 키로 서명돼 있다.
- 그래서 위 표의 곳에는 Play Console 의 「앱 서명」 화면에 있는 앱 서명 키의 SHA-1 · SHA-256 도 등록한다(prod 의 App Check Play Integrity 는 위저드가 이 SHA-256 을 받는다).
- 그 화면은 Play Console 에서 앱을 열고 왼쪽 「Google Play로 보호됨」 → 「Play 스토어 보호」 를 펼쳐 「앱 서명 키 보호」 의 「Play 앱 서명 관리」 를 누르면 열린다 — 「테스트 및 출시」 → 「앱 무결성」 은 「앱 무결성 설정의 위치가 변경되었습니다」 안내 뒤 같은 곳으로 보낸다.
- 앱 서명 키의 키 해시는 SHA-1 에서 만든다 — `echo <SHA-1> | tr -d ':' | xxd -r -p | openssl base64`.
- 공식 안내: <https://support.google.com/googleplay/android-developer/answer/9842756>

**키를 잃으면.**
- Play 앱 서명을 쓰면 업로드 키를 잃어도 Play Console 에서 업로드 키 재설정을 요청할 수 있다.
- Play 앱 서명 없이 앱 서명 키를 직접 관리하다 잃으면 재설정할 수 없고, 같은 앱으로 업데이트를 올릴 수 없다.
- keystore 파일과 비밀번호는 저장소 밖 안전한 곳에 따로 보관한다.

### iOS 서명

킷의 iOS 프로젝트는 자동 서명(`CODE_SIGN_STYLE = Automatic`)이고 `project.pbxproj` 에 Team 값이 없다.
- Team 은 `ios/Flutter/prod.xcconfig` 의 `DEVELOPMENT_TEAM` 에 둔다.

```
DEVELOPMENT_TEAM = <your-team-id>
```

- 비어 있으면 위저드가 Team ID 가 필요할 때 `Apple Team ID` 를 한 번 묻고 이 파일에 쓴다 — 「Apple 로그인 — Android 쪽」 · 「App Check — DeviceCheck」 단계와, iOS 실기기를 고른 「앱 실행 · 로그인 확인」 · 「소셜 로그인 확인」 단계다.
- Team 을 Xcode 의 Signing & Capabilities 에서 고르지 않는다.
  - 고르면 Xcode 가 `project.pbxproj` 에 값을 써 넣고, target 수준의 그 값이 xcconfig 의 값을 덮는다.
- `fvm flutter build ipa` 는 자동 서명으로 ipa 를 내보낸다.
  - 이때 Xcode 가 Apple Developer 계정에 배포 인증서 · 프로비저닝 프로파일을 새로 만들 수 있다.
  - 직접 만든 프로파일로 내보내려면 Xcode 의 Distribute App 이 만든 `ExportOptions.plist` 를 `--export-options-plist=<ExportOptions.plist 경로>` 로 넘긴다.

### 크래시 기호 올리기

release 빌드의 크래시 위치를 Crashlytics 에서 읽으려면 기호 파일이 필요하다.

**iOS — dSYM.**
- Runner target 의 빌드 단계 `FlutterFire: "flutterfire upload-crashlytics-symbols"` 가 빌드마다 dSYM 을 올린다.
  - release 빌드는 Dart 코드의 기호(`App.framework.dSYM`)도 함께 올린다.
- 올리는 곳은 빌드한 flavor 의 `ios/config/<flavor>/GoogleService-Info.plist` 에 적힌 Firebase iOS 앱(`GOOGLE_APP_ID`)이라 release 빌드 전에 바꿀 값이 없다.
  - 빌드가 그 flavor 의 plist 를 앱에 넣고, 크래시도 같은 앱으로 보고된다.
- 그 flavor 의 plist 가 아직 자리표시 값이면 dSYM 은 내 Firebase 앱에 올라가지 않는다.
  - 그 flavor 의 위저드를 끝낸 뒤 빌드한다 — [stg · prod 설정](setup.md#stg--prod-설정).

dSYM 이 없으면 Crashlytics 대시보드에 "Missing dSYM" 알림이 뜨고, 그 크래시는 dSYM 이 올라올 때까지 처리되지 않고 보류된다.
- 빌드 로그의 `note: Crashlytics upload script = …` 줄은 업로드 스크립트를 찾았다는 뜻일 뿐 업로드가 성공했다는 표시가 아니다 — 확인은 아래 「확인 방법」 의 콘솔 화면으로 한다.

**Android.**
- 킷의 빌드 명령은 `--obfuscate` · `--split-debug-info` 를 쓰지 않는다 — Dart 스택은 기호를 올리지 않아도 읽힌다.
- 이 두 옵션을 켜면 크래시가 보고되기 전에 Firebase CLI(11.9.0 이상)로 Dart 기호를 올린다.

```bash
firebase crashlytics:symbols:upload --app=<Firebase Android 앱 ID> <split-debug-info 디렉터리>
```

공식 안내: <https://firebase.google.com/docs/crashlytics/flutter/get-deobfuscated-reports> · 난독화 옵션: <https://docs.flutter.dev/deployment/obfuscate>.
- 네이티브(NDK) 크래시의 기호 업로드는 킷에 설정이 없다 — 네이티브 코드를 더하는 앱은 Firebase 의 Android NDK 안내 <https://firebase.google.com/docs/crashlytics/android/get-started-ndk> 를 따른다.

### 확인 방법

- **Android 서명:** App Bundle 의 서명 키가 내 키인지 본다.
  - 아래 두 출력의 SHA-256 이 같아야 한다.

  ```bash
  keytool -printcert -jarfile build/app/outputs/bundle/prodRelease/app-prod-release.aab
  keytool -list -v -keystore <keystore 경로> -alias <별칭>
  ```

- **iOS 서명:** archive 안 앱의 서명을 본다 — 출력의 `Authority=` · `TeamIdentifier=` 줄이 내 배포 인증서 · Team 이다.

  ```bash
  codesign -dvv build/ios/archive/*.xcarchive/Products/Applications/*.app
  ```

- **dSYM:** release 빌드를 실기기에 설치해 크래시를 낸 뒤 Firebase 콘솔의 Crashlytics 의 「dSYM」 탭에서 「누락된 dSYM 파일」 표를 본다.
  - 표의 경고가 「경고 0개」 이고 크래시의 스택이 함수 이름으로 보이면 된다.

### 문제 해결

- **release 빌드에서만 Google 로그인이 실패한다.**
  - release 키의 SHA-1 이 Firebase 의 Android 앱에 없는 것이다.
  - 위 표의 첫 행대로 더한다.
- **release 빌드에서 Kakao · Facebook 이 키 해시가 맞지 않는다는 오류로 끝난다.**
  - 그 빌드를 서명한 키의 키 해시를 그 콘솔 앱에 더한다 — 위 4 · 5.
- **Play 에서 받은 앱에서만 로그인이 실패한다.**
  - Play 앱 서명 키의 지문 · 키 해시가 빠진 것이다.
  - 위 「Google Play 앱 서명」 대로 앱 서명 키의 값도 더한다.
- **release 빌드에서 회원탈퇴 같은 보호된 기능이 실패한다.**
  - [App Check 등록 확인](setup.md#app-check-등록-확인) 의 문제 해결을 따른다.
- **Crashlytics 에 "Missing dSYM" 알림이 뜬다.**
  - dSYM 은 그 빌드의 flavor plist 앱으로 올라가 크래시가 보고되는 앱과 같으므로 따로 맞출 값은 없다 — 위 「크래시 기호 올리기」.
  - 그 빌드의 로그에 `Validation succeeded. Symbol uploading will proceed in the background.` 줄이 있으면 업로드 단계가 업로드를 시작한 것이다(위 `note: …` 줄만으로는 알 수 없다).
  - 그 줄이 없으면 업로드 단계가 올리지 않은 것이다 — 이 단계는 `firebase.json` 의 iOS 항목 `uploadDebugSymbols` 가 `true`(킷 값)일 때만 올린다.
  - 고친 뒤 iOS 빌드를 다시 만든다.

## 출시 전 점검

스토어에 올리기 전에 로그인 수단의 검수 · 인증, 소셜 로고의 사용 조건, iOS 추적 동의와 Facebook 로그인을 점검한다.
- release 서명 키는 [릴리스 서명(keystore)](#릴리스-서명keystore) 에서 만든다.
- 약관 「상세 보기」 가 임시 글이 아닌 실제 문서를 여는지 본다 — [약관 문서를 웹 주소로 열기](#약관-문서를-웹-주소로-열기).

### 로그인 수단 검수 · 인증

Kakao · Naver · LINE 은 콘솔 앱이 개발 상태일 때 일부 사용자만 로그인하거나 일부 정보만 받는다.
- 모든 사용자에게 열기 전에 켠 수단의 항목을 확인한다 — 끈 수단은 건너뛴다.
- 아래는 메뉴 위치 · 준비물 · 걸리는 시간이다.
- 신청 · 제출 여부는 내용을 확인한 뒤 콘솔에서 직접 판단한다.

flavor 마다 콘솔 앱이 다르면 검수 · 인증도 앱마다 따로 받는다 — [Kakao · Naver 는 flavor 마다 새 앱](setup.md#kakao--naver-는-flavor-마다-새-앱).
- 대괄호(`[ ]`) · 「」 · 영문으로 적은 메뉴 이름은 각 회사 공식 문서의 경로다.

#### Kakao

**비즈 앱 전환.**
- 비즈 앱은 비즈니스 정보를 등록한 앱이다.
- 비즈 앱이어야 동의항목 [이메일] 을 [필수 동의] 로 설정하고 테스트 앱을 만들 수 있다.
- 킷은 Kakao 에서 이메일을 받으므로, 이메일을 [필수 동의] 로 두려면 비즈 앱으로 전환한다.

- **사업자:** 앱 관리 페이지 [앱] > [일반] > [비즈니스 정보] 에서 [사업자 정보 등록] 을 고른다.
  - 앱 아이콘이 등록돼 있어야 하고, 앱의 오너만 등록할 수 있다.
  - 국내 사업자는 사업자등록번호, 해외 사업자는 D-U-N-S 번호를 넣는다.
- **번호가 없는 개인 개발자:** [앱] > [일반] > [비즈니스 정보] > [개인 개발자 비즈 앱] 에서 전환한다.
  - 조건은 앱 소유자의 본인인증(카카오디벨로퍼스 [계정 설정] > [본인인증]) · 카카오비즈니스 통합 서비스 약관 동의다.
  - 개인 개발자 비즈 앱은 비즈니스 채널을 연결할 수 없다.

서버는 카카오가 인증했다고 알려 준 이메일만 인증된 이메일로 다룬다.
- 카카오 ID 토큰에는 이메일 인증 여부가 없어, 서버는 앱이 로그인 때 함께 보낸 액세스 토큰으로 [OIDC: 사용자 정보 조회](https://developers.kakao.com/docs/ko/kakaologin/rest-api) 응답의 `email_verified` 를 확인한다.
- 응답의 회원번호 · 이메일이 로그인한 계정의 ID 토큰과 같을 때만 그 값을 쓴다.
- 값이 `true` 가 아니거나 확인에 실패하면 미인증으로 다뤄 첫 가입 때 인증 메일이 가고 인증 대기 화면을 거친다 — 로그인은 막지 않는다.
- 미인증으로 만들어진 계정은 사용자가 메일의 링크를 열어 인증한다.

**개인정보 동의항목 심사.**
- 일부 개인정보 동의항목은 추가 기능 권한이 있어야 설정할 수 있다.
- 킷이 쓰는 동의항목은 이메일([필수 동의]) · 닉네임 · 프로필 사진(둘 다 [선택 동의])이고 설정 화면은 [로그인 수단에서 이메일 받기](setup.md#로그인-수단에서-이메일-받기) 에 있다.
- 그 밖의 개인정보를 더 받을 때 아래 순서를 따른다.

1. 비즈 앱 전환 · 신청 자격 확인 · 비즈니스 정보 심사를 먼저 끝낸다.
2. [앱] > [추가 기능 신청] > [개인정보 동의항목] 에서 [신청] 을 고른다.
3. 신청 정보를 채운다 — 받을 개인정보의 동의 단계, 회원가입 링크(네이티브 앱은 앱 스토어 URL), 개인정보 처리방침 URL, 회원가입 화면 자료(수집 항목을 보여 주는 파일 하나), 항목별 수집 사유.
4. 심사는 영업일 기준 3~5일이다.
   - 결과는 앱 멤버의 이메일과 앱 알림으로 오고, 반려되면 [추가 기능 신청] 의 [심사 반려] 에서 사유와 조치 방법을 본다.

준비할 것(공식 심사 체크리스트 요지):

- 화면 캡처와 제출 자료에 개인정보가 없어야 한다 — 있으면 첨부를 지우고 반려한다.
- 실제 서비스 이름이 보이는 화면을 낸다.
- 회원가입 화면이 받는 항목과 신청한 동의항목, 필수 · 선택 구분이 서로 같아야 한다.
- 캡처는 가입 → 로그인 → 탈퇴 전체 동선을 보여 준다.
- 개인정보 처리방침에 수집 목적 · 수집 항목 · 수집 조건(필수 · 선택)을 적고, 신청 정보와 맞춘다.

공식 문서: [비즈 앱 · 비즈니스 정보](https://developers.kakao.com/docs/ko/app-setting/app) · 인증 뒤 받을 수 있는 정보(동의항목 목록과 항목별 필요한 권한): [카카오 로그인 사전 설정](https://developers.kakao.com/docs/ko/kakaologin/prerequisite)

#### Naver

**사전 검수.**
- 사전 검수를 통과하기 전에는 애플리케이션 등록자와 멤버(관리자 · 테스터)로 등록된 아이디만 네이버 로그인을 쓸 수 있다.
- 모든 아이디에 열려면 사전 검수를 통과한다.

1. 네이버 개발자센터 > Application > 내 애플리케이션 에서 앱을 고르고 「네이버 로그인 검수 상태」 탭으로 간다.
2. 제출 자료를 첨부하고 탭 하단의 「검수 요청」 으로 신청한다.
   - 검수 상태가 「검수요청」 으로 바뀐다.
3. 결과는 신청일로부터 2~3 영업일 이내에 이메일로 온다.
   - 승인되면 「네이버 로그인 검수 상태」 탭이 사라진다.
   - 반려되면 상태가 「승인거부」 로 바뀌고, 사유대로 앱 설정이나 자료를 고친 뒤 재검수를 신청한다.

준비할 것:

- **받는 정보의 활용처.**
  - 이용자 식별자 밖의 정보(메일 주소 등) 조회 권한을 골랐으면 그 정보가 서비스 화면에 쓰이는 캡처를 낸다.
  - 킷은 계정 정보 화면에 이메일 · 이름 · 프로필 사진을 보인다.
  - 통계 목적만으로 받는 정보, 활용처를 보이지 못하는 정보는 반려 사유다.
- **로그인 과정.**
  - 네이버 로그인 버튼부터 로그인 · 회원가입이 끝날 때까지의 과정을 본다.
  - 가입 때 서비스 고유의 별도 비밀번호를 요구하면 반려된다 — 킷은 요구하지 않는다.
- **앱 이름 · 로고.**
  - 로고가 없거나 네이버를 연상시키는 로고, 네이버를 연상시키거나 「로그인」 같은 앱 이름은 반려된다.
  - 이 둘은 정보 제공 동의 화면에 보인다.
- 받을 정보는 API 설정 탭에서 고른다.
  - 킷이 쓰는 정보는 연락처 이메일 주소 · 별명 · 프로필 사진이다.
  - 쓰지 않는 정보는 고르지 않는다.

공식 문서: [네이버 로그인 사전 검수 가이드](https://developers.naver.com/docs/login/verify/verify.md) · 인증 뒤 받을 수 있는 정보(회원 프로필 항목): [회원 프로필 조회 API](https://developers.naver.com/docs/login/profile/profile.md)

#### LINE

**email permission 신청.**
- 앱은 LINE 로그인 때 늘 `openid` · `profile` · `email` 을 요청한다.
- 채널에 email permission 이 없으면 로그인은 되고 이메일 없이 가입된다.
- 권한을 받으면 신청만으로 이메일이 온다 — 코드는 바꾸지 않는다.

1. LINE Developers Console 에서 채널의 `Basic settings` 탭 → `OpenID Connect` 에서 `Apply` 를 누른다.
2. 약관에 동의하고, 사용자의 이메일 주소를 모은다는 사실과 쓰는 목적을 설명하는 화면의 스크린샷을 올린다.
   - 그런 화면은 앱에 직접 만든다.
3. 신청이 받아들여지면 `Email address permission` 아래에 `Applied` 가 보인다.
   - 공식 문서는 걸리는 기간을 적지 않는다.

서버는 LINE 이 준 이메일을 검증된 이메일로 다룬다.
- 미검증으로 다루려면 `functions/src/auth/line_custom_token.ts` 의 주석대로 `userInfo.emailVerified = true` 와 `email_verified: true` 두 곳을 함께 `false` 로 바꾸고 함수를 다시 배포한다.

**채널 공개.**
- LINE 로그인 채널은 `Developing` 상태로 만들어지고, 이 상태에서는 Admin · Tester 역할의 사용자만 로그인한다.
- 다른 사용자에게 열려면 채널 페이지 위의 `Developing` 을 눌러 `Published` 로 바꾼다.
- 한 번 `Published` 로 바꾸면 `Developing` 으로 되돌릴 수 없다.

**비즈니스 인증(certified provider).**
- 인증 제공자(certified provider)가 되면 사용자가 보는 동의 화면에 「Certified」 가 표시되고 Provider page 를 둘 수 있다.
- 원칙적으로 법인만 인증받을 수 있고, 신청은 LINE 의 담당 영업 또는 Sales partners 로 한다(LINE 이 정한 신청 경로다).
- certified provider 면 채널의 Privacy policy URL 이 필수다.
- 로그인이 동작하는 데에는 필요하지 않다.

공식 문서: [Integrating LINE Login](https://developers.line.biz/en/docs/line-login/integrate-line-login/) · [Getting started with LINE Login](https://developers.line.biz/en/docs/line-login/getting-started/) · [LINE Developers Console overview](https://developers.line.biz/en/docs/line-developers-console/overview/) · 인증 뒤 받을 수 있는 정보: [LINE Login API reference](https://developers.line.biz/en/reference/line-login/)

### 소셜 로고 · 브랜드 자산

로그인 버튼 6개의 로고는 각 회사의 상표다.
- 킷은 `assets/brand/<provider>/` 에 공식 로고 자산과 출처 · 라이선스 · 사전 검수 설명(README)을 둔다.
- 출시 전에 켠 수단의 README 를 확인한다.

| 수단 | 라이선스 | 공식 BI | 라이선스 본문 | 사전 검수 |
|---|---|---|---|---|
| Apple | 동봉 라이선스 없음 — Human Interface Guidelines 범위 안에서 쓴다 | [공식 BI URL](../assets/brand/apple/README.md#공식-bi-url) | [라이선스](../assets/brand/apple/README.md#라이선스) | [사전 검수 절차](../assets/brand/apple/README.md#사전-검수-절차) |
| Facebook | Meta Brand Resource Center License | [공식 BI URL](../assets/brand/facebook/README.md#공식-bi-url) | [라이선스](../assets/brand/facebook/README.md#라이선스) | [사전 검수 절차](../assets/brand/facebook/README.md#사전-검수-절차) |
| Google | Google 브랜드 가이드(조항 원문은 `LICENSE.txt`) | [공식 BI URL](../assets/brand/google/README.md#공식-bi-url) | [라이선스](../assets/brand/google/README.md#라이선스) | [사전 검수 절차](../assets/brand/google/README.md#사전-검수-절차) |
| Kakao | Kakao Resources Terms | [공식 BI URL](../assets/brand/kakao/README.md#공식-bi-url) | [라이선스](../assets/brand/kakao/README.md#라이선스) | [사전 검수 절차](../assets/brand/kakao/README.md#사전-검수-절차) |
| LINE | LINE Branding License | [공식 BI URL](../assets/brand/line/README.md#공식-bi-url) | [라이선스](../assets/brand/line/README.md#라이선스) | [사전 검수 절차](../assets/brand/line/README.md#사전-검수-절차) |
| Naver | NAVER Brand License | [공식 BI URL](../assets/brand/naver/README.md#공식-bi-url) | [라이선스](../assets/brand/naver/README.md#라이선스) | [사전 검수 절차](../assets/brand/naver/README.md#사전-검수-절차) |

**변형 정책.**
- 6개 버튼은 `lib/features/auth/presentation/_widgets/branded_social_button.dart` 맨 위 상수로 한 골격을 쓴다 — 높이 `kBrandButtonHeight`(48) · 모서리 `kBrandButtonRadius`(12) · 라벨 크기 `kBrandLabelFontSize`(16) · 로고 상자.
- 브랜드마다 다른 것은 배경색 · 글자색 · 외곽선 · 로고 · 문구다.
- Kakao · Naver · LINE 로고는 단색 심볼 SVG 에 각 가이드의 색(Kakao 검정 · Naver · LINE 흰색)을 칠하고, Google 로고는 비트맵 PNG 라 칠하지 않으며, Apple · Facebook 로고는 SVG 를 칠하지 않고 그대로 그린다.
- 계정 정보 화면 「계정 연결」 의 원형 아이콘 버튼도 같은 스킨(배경색 · 외곽선 · 로고)을 쓰고, 크기 · 간격 · 로고 비율은 같은 파일의 `kBrandIconButtonSize` · `kBrandIconButtonGap` · `kBrandIconLogoHeightRatio`(Google · Kakao · Facebook) · `kAppleIconLogoHeightRatio` · `kNaverIconLogoHeightRatio` · `kLineIconLogoHeightRatio` 다.

- 로고 그림 · 가이드 색 · 비율을 바꾸지 않는다.
- 버튼 색을 앱 테마 색(시드 컬러)으로 바꾸지 않는다 — 버튼 색은 각 브랜드 가이드의 색이다.
- 골격 상수를 바꾸면 여섯 버튼이 함께 바뀐다.

**알고 둔 가이드와의 차이.**
- 한 화면의 버튼을 맞추느라 킷이 각 가이드 문장과 다르게 둔 곳이 아홉 있다.
- 심사에서 지적되면 아래 자리를 고친다.

| 차이 | 고치는 자리 |
|---|---|
| Apple 라벨 크기 16 은 Human Interface Guidelines 가 권하는 크기(버튼 높이의 43%)보다 작다 | `kBrandLabelFontSize` — 여섯 버튼이 함께 바뀐다 |
| LINE 로고와 글자 사이 8 은 LINE 가이드의 padding 조항(로고 말풍선 폭 이상)보다 좁다 | LINE 스킨의 `resolveLogoGap`(기본은 `kBrandButtonLogoGap`) |
| 계정 정보 화면 「계정 연결」 을 글자 버튼 모양으로 되돌렸을 때만 「○○ 연결」 버튼 문구가 Apple · LINE 가이드의 로그인 버튼 문구 조항과 다르다 | ARB `settingsLinkProviderCta` |
| 「계정 연결」 의 Facebook 아이콘 버튼은 행동 유도 문구 없이 'f' 로고만 쓴다 — Facebook 로그인 가이드는 「적절한 행동 유도(예: 'Facebook으로 계속하기' 또는 'Facebook으로 로그인') 없이 버튼에 'f' 로고를 사용하지 마세요」 라고 적는다(아래 「Facebook 검수 전」) | `lib/features/settings/presentation/account_screen.dart` 의 `AccountLinkingSection(leadingGap: true)` 에 `shape: AccountLinkingShape.button` 을 더한다 |
| 「계정 연결」 의 Kakao 아이콘 버튼 — Kakao 디자인 가이드 본문에는 아이콘 단독형 정의가 없고, 공식 리소스 「전체 다운로드」 ZIP 에 원형 아이콘 자산(`kakao_login_light.svg` · rx 24 · 심볼 `#191919`)이 있다 · 킷 심볼 색은 가이드 색 표의 `#000000` 이다 | `lib/features/settings/presentation/account_screen.dart` 의 `AccountLinkingSection(leadingGap: true)` 에 `shape: AccountLinkingShape.button` 을 더한다 |
| 「계정 연결」 의 LINE 아이콘은 원이다 — LINE 사용 가이드라인은 글자 없이 쓸 때 LINE Login Button Image 의 「LINE Icon」(둥근 사각 칸 + 말풍선)을 버튼으로 쓰게 한다 | `lib/features/settings/presentation/account_screen.dart` 의 `AccountLinkingSection(leadingGap: true)` 에 `shape: AccountLinkingShape.button` 을 더한다 |
| 「계정 연결」 의 Apple 아이콘은 글자 버튼용 로고 파일(Apple Design Resources 의 Left-aligned Medium)을 쓴다 — Human Interface Guidelines 의 logo-only 아트워크와 사과 폭(약 3%) · 세로 위치(약 0.5dp)가 다르다 | `lib/features/settings/presentation/account_screen.dart` 의 `AccountLinkingSection(leadingGap: true)` 에 `shape: AccountLinkingShape.button` 을 더한다 |
| 「계정 연결」 의 Apple 아이콘은 사과가 logo-only 아트워크 비율보다 약 20% 크다(로고 상자 높이 = 아이콘 지름 × 1.2) | `kAppleIconLogoHeightRatio` 를 1 로(아이콘 모양 유지) 또는 위 모양 인자 `shape: AccountLinkingShape.button` |
| 「계정 연결」 의 LINE 아이콘은 말풍선이 공식 「LINE Icon」 비율(지름의 0.683)보다 약 14% 작다 | `kLineIconLogoHeightRatio` 를 0.683 으로(아이콘 모양 유지) 또는 위 모양 인자 `shape: AccountLinkingShape.button` |

**Facebook 검수 전.**
- Facebook 로그인을 켠 앱은 Facebook 앱 검수를 신청하기 전에 `lib/features/settings/presentation/account_screen.dart` 의 `AccountLinkingSection(leadingGap: true)` 에 `shape: AccountLinkingShape.button` 을 더한다.
  - Facebook 로그인 가이드는 행동 유도 문구 없는 'f' 로고 버튼을 금지한다.
  - 계정 연결 절이 「Facebook 연결」 같은 글자 버튼 목록으로 돌아가고, 위 표의 「○○ 연결」 문구 행이 다시 해당한다.
  - 바꾼 뒤 `fvm flutter test --update-goldens test/features/settings/presentation/account_screen_golden_test.dart test/features/auth/presentation/auth_surfaces_golden_test.dart` 로 계정 화면 golden 을 다시 만들고, 눈으로 본 뒤 커밋한다.
  - Facebook 로그인을 끈 앱이면 할 일이 없다.

**사용 전 확인:**

1. 켠 수단마다 위 표의 「라이선스」 · 「사전 검수 절차」 를 읽는다.
   - 사전 검수 신청 절차를 둔 회사는 그 절차를 따른다.
2. 로고를 로그인 버튼 밖(마케팅 자료 · 비교 자료 · 눈에 띄는 배치 등)에서 쓰면, 쓰기 전에 각 회사 브랜드 페이지의 조건을 다시 확인한다 — 로그인 버튼과 조건이 다를 수 있고 별도 허가가 필요할 수 있다.
3. 위 「알고 둔 가이드와의 차이」 아홉을 내 앱에 그대로 둘지 정한다.

자산을 다시 받거나 바꾸는 절차는 [유지보수자 문서](maintainer/brand-assets.md) 에 있다.

### ATT 와 iOS Facebook 로그인

ATT(App Tracking Transparency)는 iOS 앱이 다른 회사의 앱 · 웹사이트에 걸쳐 사용자를 추적할 때 받는 동의다.
- 킷은 ATT 요청을 하지 않는다 — `ios/Runner/Info.plist` 에 `NSUserTrackingUsageDescription` 이 없고 `pubspec.yaml` 에 `app_tracking_transparency` 같은 패키지가 없다.
- ATT 요청과 목적 문구는 킷 위에 만드는 앱이 정한다.
- 다만 ATT 허용 여부가 iOS 의 Facebook 로그인 방식을 바꾸므로 그 경계를 적는다.

**킷이 보장하는 것 · 보장하지 않는 것:**

| 구분 | 내용 |
|---|---|
| 보장 | ATT 가 없는 기본 설정 그대로 iOS Facebook 로그인이 동작한다 |
| 보장 | ATT 를 허용한 경우의 분기(Classic 토큰)를 인증 코드에 둔다 — ATT 를 붙이는 앱도 인증 코드를 바꾸지 않는다 |
| 보장하지 않음 | ATT 요청 창 · 목적 문구 · 추적 동의 UX |
| 보장하지 않음 | App Store 개인정보 라벨 · privacy manifest · 심사 대응 |
| 보장하지 않음 | 광고 · 어트리뷰션 기능 — 킷의 의존성에 광고 패키지가 없다 |
| 보장하지 않음 | ATT 를 허용한 상태의 로그인(Classic 경로) — 킷이 실기기로 확인하지 않은 경로다. ATT 를 붙이는 앱이 실기기에서 직접 확인한다 |

**ATT 상태에 따른 Facebook 로그인:**

| 상태 | 로그인 방식 | Firebase 로 보내는 credential | 가입 때 프로필 사진 | Facebook 앱 전환 |
|---|---|---|---|---|
| iOS · ATT 요청 안 함(킷 기본) | Limited Login — OIDC 토큰 | `OAuthProvider('facebook.com')` (ID 토큰 · nonce) | 가져오지 않는다 | 넘어가지 않는다 — 웹 인증 세션 |
| iOS · ATT 거부 | Limited Login — OIDC 토큰 | 위와 같다 | 가져오지 않는다 | 넘어가지 않는다 — 웹 인증 세션 |
| iOS · ATT 허용 | Classic — access token | `FacebookAuthProvider` | Graph API 로 가져온다 | 앱이 실기기에서 확인한다 |
| Android(ATT 와 무관) | Classic — access token | `FacebookAuthProvider` | Graph API 로 가져온다 | SDK 기본 동작 |

킷의 로그인 호출(`lib/features/auth/data/auth_repository.dart` 의 `_facebookAuth.login`)은 `LoginTracking.enabled` 와 해시한 nonce 를 넘긴다.
- iOS 에서 ATT 가 허용 상태가 아니면 Facebook SDK 가 이 요청을 Limited Login 으로 바꾼다.
- Limited Login 의 토큰으로는 Graph API 의 추가 데이터를 요청할 수 없다 — Facebook 원문 "The ID token cannot be used to request additional data using the Graph API, such as friends, photos, or pages".
- 그래서 iOS 에서는 가입 때 Facebook 프로필 사진을 가져오는 단계를 건너뛴다.
- 공식 문서: [Limited Login](https://developers.facebook.com/docs/facebook-login/limited-login/)

**추적하는 앱이 할 일:**

1. ATT 요청 패키지(예: `app_tracking_transparency`)를 더하고 요청 시점을 정한다.
   - 요청 창은 앱이 활성 상태일 때만 뜨고, 설정에서 추적 요청을 끈 사용자에게는 뜨지 않는다.
2. `ios/Runner/Info.plist` 에 `NSUserTrackingUsageDescription`(목적 문구)을 넣는다.
   - 필수 키다 — 이 키 없이 ATT 프레임워크를 쓰면 앱이 종료된다.
   - 공식 문서: [App Tracking Transparency](https://developer.apple.com/documentation/apptrackingtransparency) · [NSUserTrackingUsageDescription](https://developer.apple.com/documentation/bundleresources/information-property-list/nsusertrackingusagedescription)
3. 순서를 정한다.
   - Facebook 로그인 뒤에 ATT 를 허용받으면 그 전의 로그인은 이미 Limited Login 으로 끝났다.
   - Classic 로그인을 쓰려면 로그인 전에 요청한다.
4. Facebook SDK for iOS 17.0.0 이상은 iOS 17 이상 기기에서 Apple 의 ATT 상태로 추적 허용을 판단한다.
   - 킷의 Facebook iOS SDK 는 18 판이라 그 기기에서는 SDK 쪽 설정을 따로 하지 않는다.
   - 킷의 최소 iOS 는 15.6 이다 — iOS 17 미만 기기의 설정은 [Facebook 문서](https://developers.facebook.com/docs/app-events/guides/advertising-tracking-enabled/)를 따른다.
5. App Store 개인정보 라벨 · privacy manifest 를 앱이 하는 추적에 맞춘다.
6. ATT 를 허용한 상태로 iOS Facebook 로그인 · 가입 · 프로필 사진을 실기기에서 확인한다.

**흔한 실수:**

- **iOS 에서 Facebook 으로 가입했는데 프로필 사진이 비어 있다.**
  - ATT 가 없는 기본 설정의 정상 동작이다 — 킷은 Limited Login 에서 사진을 가져오는 단계를 건너뛴다(`auth_repository.dart`).
- **Limited 토큰으로 Graph API 의 추가 데이터를 기대한다.**
  - 친구 · 사진 · 페이지 같은 데이터는 Limited 토큰으로 요청할 수 없다.
- **Facebook 앱으로 넘어가지 않는 것을 오류로 본다.**
  - Limited Login 은 웹 인증 세션을 쓰므로 Facebook 앱으로 넘어가지 않는 것이 정상이다.
- **`LoginTracking.enabled` 를 넘겼으니 Classic 이라고 가정한다.**
  - iOS 는 ATT 가 허용 상태가 아니면 그 요청과 무관하게 Limited Login 으로 간다.
- **ATT 를 붙이면서 인증 코드를 갈아엎는다.**
  - Classic 분기는 이미 있다.
  - 바꿀 것은 ATT 요청 · 목적 문구 쪽이고, 허용 상태의 로그인은 앱이 실기기에서 확인한다.

## 앱 운영하기

출시한 앱을 운영하면서 하는 일 — 로그인 수단 버튼을 급히 숨기기, 오류 보고 · 사용 통계 확인, 시험 알림 보내기, 게스트 계정 정리, 호출 횟수 제한 기록 정리 — 을 모은다.
- 예시는 dev flavor 기준이다.
- flavor 마다 Firebase 프로젝트가 다르므로 콘솔 작업은 그 flavor 의 프로젝트에서 한다.
- 최소 지원 버전을 올려 옛 앱을 막는 일은 [막는 화면 끼우기](#막는-화면-끼우기) 를 본다.

### Kill Switch 로 로그인 수단 막기

출시 뒤 한 로그인 수단을 급히 막아야 할 때(그 수단의 장애 · 키 유출 등), 또는 가입자가 있어 로그인 수단 목록에서 뺄 수 없는 수단의 버튼을 숨길 때 쓴다.
- 앱을 다시 빌드하거나 배포하지 않고 Firebase Remote Config 값 하나로 버튼을 숨긴다.
- 위저드는 Remote Config 를 바꾸지 않으므로 이 절차는 직접 한다.

**키:** 수단마다 `auth_provider_<토큰>_enabled` 하나다.
- `<토큰>` 은 `enabledAuthProviders` 에 쓰는 토큰(`google` · `apple` · `facebook` · `kakao` · `naver` · `line`)이다 — 예: `auth_provider_kakao_enabled`.

| 로그인 수단 목록(`enabledAuthProviders`) | Remote Config 키 | 버튼 |
|---|---|---|
| 있음 | 키가 없거나 `true` | 보인다 |
| 있음 | `false` | 숨긴다 |
| 없음 | 무엇이든 | 숨긴다 — Remote Config 로는 켤 수 없다 |

콘솔에 키가 없어도 앱은 목록에 있는 수단을 보인다 — 앱이 목록대로 기본값을 넣는다.
- 그래서 키는 막을 때만 만든다.

**단계:**

1. Firebase 콘솔(<https://console.firebase.google.com>)에서 막을 flavor 의 프로젝트를 열고 Remote Config 화면으로 간다 — 왼쪽 메뉴 「DevOps 및 사용자 참여」 → 「Remote Config」.
2. 매개변수를 더한다 — 매개변수가 하나도 없는 프로젝트는 첫 화면의 「구성 만들기」 가 「첫 번째 매개변수 만들기」 창을 연다.
   - 창의 「매개변수 이름(키)」 은 위 키(예: `auth_provider_kakao_enabled`), 「데이터 유형」 은 「부울」, 「Default value」 는 `false` 다.
   - 같은 이름의 매개변수가 이미 있으면 그 값을 `false` 로 바꾼다.
3. 변경사항을 게시한다.
   - 게시하기 전의 값은 앱에 가지 않는다.

**언제 반영되나:** 앱은 시작할 때 Remote Config 를 가져와 적용한다.
- dev 는 시작할 때마다 새 값을 가져오고, stg · prod 는 마지막으로 가져온 지 12시간이 지난 뒤에 새 값을 가져온다.
- 앱이 떠 있는 동안(홈 화면을 한 번 연 뒤)에는 게시한 값이 다시 시작하지 않아도 곧 반영될 수 있다.

**확인 방법:** 앱을 다시 시작한 뒤 로그인 화면 · 게스트에게 뜨는 로그인 권유 시트 · 계정 정보 화면의 「계정 연결」 에서 그 수단의 버튼이 없다.
- 버튼만 숨기므로 그 수단으로 가입한 계정은 그대로 남는다.

**문제 해결:**

- **게시했는데 버튼이 그대로 보인다.**
  - 매개변수 이름이 위 키와 글자까지 같은지(토큰은 소문자), 데이터 유형이 「부울」 인지, 막을 flavor 의 프로젝트에 게시했는지 본다.
  - stg · prod 는 마지막으로 가져온 지 12시간이 지나야 새 값을 가져온다 — 바로 확인하려면 앱을 지웠다가 다시 설치한다.
- **목록에 없는 수단을 `true` 로 게시했는데 버튼이 없다.**
  - Remote Config 는 목록에 있는 수단만 숨길 수 있다.
  - 수단을 켜는 일은 [로그인 수단 켜기](setup.md#로그인-수단-켜기) 다.

**되돌리기:** 그 매개변수를 `true` 로 바꾸거나 매개변수를 지우고 게시한다 — 키가 없으면 버튼이 보인다.
- 반영 시점은 위 「언제 반영되나」 와 같다.
- 수단을 목록에서 아예 빼는 법은 [로그인 수단 끄기](setup.md#로그인-수단-끄기) 다 — 가입자가 있는 수단은 목록에서 빼지 않는다.

### Crashlytics · Analytics

오류 보고(Crashlytics)와 사용 통계(Analytics) 코드는 모든 flavor 에서 켜져 있다.
- 할 일은 받는 쪽 확인이다 — 아래 시험으로 오류 보고와 이벤트가 콘솔에 들어오는지 본다.

**첫 화면 확인:** 콘솔에서 켤 것은 없다 — 앱이 첫 보고를 보내면 Crashlytics 의 「대시보드」 탭이 열린다.
- 그 전에는 「SDK 추가」 안내 화면이나 「앱이 감지되었으며 비정상 종료를 기다리는 중입니다.」 가 보이고, 누르지 않아도 된다.

**오류 보고 시험(dev):**

1. debug 빌드로 실행한다.

   ```bash
   fvm flutter run --flavor dev --dart-define-from-file=config/dev.json
   ```

2. 데모 화면의 Dev Tools 에서 「테스트 에러 전송」 을 누른다.
   - Dev Tools 는 debug 빌드에만 있다 — 데모 화면 위치는 [③ 데모 화면](#-데모-화면--위치--노출-조건--지우는-법).
3. Firebase 콘솔의 Crashlytics 에 non-fatal 오류 `Dev Tools test error` 가 나타난다.
   - 나타나기까지 시간이 걸릴 수 있다.
   - 「대시보드」 탭 맨 위 필터 칩이 기본으로 「이벤트 유형 = "비정상 종료"」 라 이 오류는 가려진다 — 칩에서 「심각하지 않음」 을 고른다.

**사용 통계 확인(DebugView):** Analytics 의 일반 보고서는 늦게 반영되고, DebugView 는 디버그 모드로 켠 기기의 이벤트를 바로 보여 준다.
- 킷은 디버그 모드를 저절로 켜지 않으므로 기기에서 켠다.

```bash
# Android 에뮬레이터 · 실기기 (dev flavor 의 패키지 이름)
adb shell setprop debug.firebase.analytics.app com.slimpumpkin.flutter_starter_kit.dev

# Android 디버그 모드 끄기
adb shell setprop debug.firebase.analytics.app .none.
```

패키지 이름을 바꿨으면 `com.slimpumpkin.flutter_starter_kit` 자리에 내 패키지 이름을 쓴다(dev flavor 는 끝에 `.dev`).
- iOS 는 Xcode → Product → Scheme → Edit Scheme → Run → Arguments 의 Arguments Passed On Launch 에 `-FIRDebugEnabled` 를 더한다.
- 켠 뒤 Dev Tools 의 「Analytics 이벤트 전송」 을 누르면 왼쪽 메뉴 「애널리틱스」 → 「DebugView」 에 이벤트 `dev_tools_test_event` 가 나타난다.
- 로그인 시트 · 화면의 열림 · 누른 수단 · 끝난 방식을 기록하려면 [로그인 시트 · 화면 이벤트 받기](#로그인-시트--화면-이벤트-받기) 를 본다.

**출시 빌드:** release 빌드의 크래시 위치를 읽는 기호 파일은 [크래시 기호 올리기](#크래시-기호-올리기) 에 있다 — iOS dSYM 은 빌드가 올린다.

**문제 해결:**

- **오류 보고가 들어오지 않는다.**
  - 「대시보드」 맨 위 필터 칩 「이벤트 유형 = "비정상 종료"」 가 기본이라 「테스트 에러 전송」 의 심각하지 않은 오류가 가려진다 — 칩에서 「심각하지 않음」 을 고른다.
  - `android/app/src/main/AndroidManifest.xml` 에 `firebase_crashlytics_collection_enabled` 를 `false` 로 넣었다면 지운다 — 킷은 이 값을 넣지 않는다.
- **DebugView 에 이벤트가 없다.**
  - 위 명령의 패키지 이름이 실행한 flavor 의 패키지 이름과 같은지 본다.
  - 명령을 실행한 뒤 앱을 다시 시작한다.

### 알림 시험 발송

알림이 내 기기까지 오는지, 탭하면 화면이 열리는지 볼 때 쓴다.
- 데모 화면 Dev Tools 의 「나에게 테스트 알림 보내기」 가 내 계정에서 알림 받기를 켠 모든 기기로 시험 알림을 보낸다.
- 서버의 보내기 스위치 `SEND_TEST_PUSH_ENABLED` 는 기본으로 꺼져 있다 — 개발 프로젝트에서만 켜고, 시험을 마치면 끈다.

**전제:**

- [FCM 알림](#fcm-알림) 대로 알림을 받을 수 있다(iOS 는 [APNs 인증 키 올리기](setup.md#apns-인증-키-올리기)).
- debug 빌드에 게스트가 아닌 계정으로 로그인했고, 설정 → 「알림」 → 「알림 받기」 를 켰다.

**켜기:**

1. `functions/.env.<your-project-id>` 에 아래 한 줄을 넣는다.
   - `<your-project-id>` 는 `config/dev.json` 의 `firebaseProjectId` 값이다.
   - 파일이 없으면 새로 만든다.
   - 이 파일은 git 이 무시하므로 커밋하지 않는다.

   ```
   SEND_TEST_PUSH_ENABLED=true
   ```

2. 함수를 다시 배포한다.
   - 옵션 없이 실행한 출력의 `functions` 목록에 `sendTestPush` 가 있는지 본 뒤 `--apply` 를 붙인다.

   ```bash
   bash scripts/deploy_functions.sh dev
   bash scripts/deploy_functions.sh dev --apply
   ```

3. 앱의 데모 화면 Dev Tools 에서 「나에게 테스트 알림 보내기」 를 누른다.

**확인 방법:** 누른 뒤 아래 안내 가운데 하나가 뜬다.
- 앱을 홈 화면으로 내린 상태에서도 알림이 오고, 알림을 탭하면 설정 화면이 열린다.

| 안내 | 뜻 |
|---|---|
| 「기기 N대에 테스트 알림을 보냈어요.」 | 보냈다 — N 은 알림을 받아 간 기기 수다 |
| 「알림을 받을 기기가 없어요. 설정에서 알림 받기를 켜 주세요.」 | 내 계정에 알림 받기를 켠 기기가 없다 |
| 「이 환경에서는 테스트 알림을 보낼 수 없어요.」 | 스위치가 꺼져 있다 — 「켜기」 ① · ② 를 본다 |
| 「게스트 상태에서는 테스트 알림을 보낼 수 없어요. 로그인한 뒤 설정에서 알림 받기를 켜 주세요.」 | 게스트로 눌렀다 — 게스트는 알림을 받지 않는다 |
| 그 밖의 오류 안내 | 네트워크 · App Check 등으로 실패했다. 같은 계정으로 1분에 10번을 넘게 누르면 잠시 거부한다 |

**끄기(운영 필수):** 그 줄을 지우거나 값을 `false` 로 바꾸고 「켜기」 ② 로 다시 배포한다.
- 값이 정확히 `true` 가 아니면 꺼져 있다.
- stg · prod 의 파일에는 이 줄을 넣지 않는다.
- [인증 메일 발송 모드](#인증-메일-발송-모드-켜고-끄기) 의 배포 스크립트는 같은 파일의 메일 줄만 고치고 이 줄은 그대로 둔다.
- 함수 자체를 앱에서 빼는 법은 [③ 데모 화면](#-데모-화면--위치--노출-조건--지우는-법) 의 지우는 법에 있다.

### 익명 계정 정리

게스트(익명) 계정이 쌓이는 것을 정리하고 싶을 때나, 자동 정리가 켜져 있는지 확인하고 끄고 싶을 때 쓴다.
- 앱은 로그인하지 않은 사용자를 익명(게스트) 계정으로 두므로, 앱을 처음 연 기기와 로그아웃한 뒤 온보딩을 다시 마친 기기마다 익명 계정이 하나 생긴다.
  - 게스트가 이메일로 로그인하거나 Kakao · Naver · LINE 으로 로그인 · 가입하면 그 익명 계정은 빈 채로 남는다.
  - Google · Apple · Facebook 으로 처음 가입하거나 이메일로 가입하면 익명 계정을 그 계정으로 이어 쓰고, 그 수단으로 이미 가입한 계정으로 로그인하면 앱이 익명 계정을 지운다.
  - 같은 이메일로 다른 수단에 가입된 계정이 있어 안내를 거쳐 로그인하면 익명 계정이 남을 수 있다.
- Firebase 는 만든 지 30일이 지난 익명 계정을 자동으로 지우는 기능을 준다.
- 이 기능을 켜려면 프로젝트를 Identity Platform 으로 업그레이드해야 한다.
- 위저드의 「로그인 수단 (이메일 · 익명)」 단계가 로그인 설정이 아직 없는 프로젝트를 초기화하면, 그때 Firebase 가 프로젝트를 Identity Platform 으로 업그레이드하고 익명 계정 자동 정리를 켠다.
  - 위저드로 새로 만든 프로젝트가 여기에 들고, 위저드에서 고른 기존 프로젝트도 로그인 설정이 아직 없으면 같다.
  - firebase-tools 15.29.0 의 동작이고, Firebase 서버 쪽에서 일어나는 일이라 CLI 판이나 서버가 바뀌면 달라질 수 있다.
  - 로그인 설정이 이미 있는 프로젝트에서는 위저드가 이메일/비밀번호 로그인과 익명 로그인만 켜고, 업그레이드 · 자동 정리 설정은 건드리지 않는다.

공식 문서 「Automatic clean-up」(<https://firebase.google.com/docs/auth/web/anonymous-auth>):

> "If you've upgraded your project to Firebase Authentication with Identity Platform, you can enable automatic clean-up in the Firebase console."
> "…automatically delete anonymous accounts older than 30 days."
> "If you 'upgrade' an anonymous account by linking it to any sign-in method, the account will not get automatically deleted."
> "In projects with automatic clean-up enabled, anonymous authentication will not count toward usage limits or billing quotas."

**지금 상태 확인:** 위저드로 프로젝트를 만들거나 고른 뒤 Firebase 콘솔의 Authentication 에서 업그레이드 · 자동 정리 상태를 확인한다.
- Authentication 머리에 「Authentication with Identity Platform」 이 보이면 Identity Platform 으로 업그레이드된 프로젝트다.
- 자동 정리 상태는 「로그인 방법」 탭에서 로그인 제공업체 「익명」 행을 수정하면 보이는 「자동 정리 사용 설정」 체크 상자에 있다.
- 위저드를 다시 실행하면 점검표의 「로그인 수단 (이메일 · 익명)」 ✓ 줄 끝에도 업그레이드 여부가 보이고, 업그레이드된 프로젝트면 익명 자동 정리 켜짐 · 꺼짐도 함께 보인다.
- 「자동 정리 사용 설정」 이 켜져 있으면 아래 「켜기」 는 건너뛰고, 「알아 둘 것」 을 읽은 뒤 그대로 둘지 「끄기」 로 끌지 정한다.
- 업그레이드된 프로젝트의 요금 · MAU 한도 · 되돌릴 수 있는지는 「켜기」 의 공식 문서 링크로 확인한다.

**켜기:**

1. Firebase 콘솔의 Authentication 에서 프로젝트를 Identity Platform 으로 업그레이드한다.
   - 업그레이드된 프로젝트는 Authentication 머리에 「Authentication with Identity Platform」 이 보인다.
   - 앱 코드는 바꾸지 않아도 된다(「You do not need to change your apps when upgrading from Firebase Authentication to Identity Platform…」 — <https://docs.cloud.google.com/identity-platform/docs/product-comparison>).
   - 요금 · MAU 한도 · 되돌릴 수 있는지는 공식 문서(<https://firebase.google.com/pricing> · 위 product-comparison 페이지)로 확인한다.
2. 익명 계정 자동 정리를 켠다 — Authentication 의 「로그인 방법」 탭에서 로그인 제공업체 「익명」 행을 수정하면 「자동 정리 사용 설정」 체크 상자가 있다(「설정」 탭에는 없다).

**알아 둘 것:**

- **기준은 만든 시점이다(쓰지 않은 기간이 아니다).**
  - 만든 지 30일이 지난 익명 계정이 지워진다.
  - 켜기 전에 만든 계정은 켠 때부터 30일 뒤가 대상이다.
  - 로그인 수단을 연결해 정식 계정이 된 계정은 지워지지 않는다.
    - Kakao · Naver · LINE 으로 가입하면 익명 계정을 이어 쓰지 않고 서버가 새 계정을 만든다.
    - 공식 문서의 자동 정리 설명은 서버가 만들어 Custom Token 으로 로그인하는 이 계정이 정리 대상인지 따로 말하지 않는다.
- **자동 정리가 계정을 지울 때 데이터도 지워지는지는 확인되지 않았다.**
  - 계정 삭제 정리 함수(`cleanupDeletedAccount`)는 Auth 계정 삭제 이벤트로 돌고, 자동 정리가 이 계정 삭제 이벤트를 내는지는 공식 문서가 말하지 않는다.
  - 그래서 킷은 익명 사용자에게 데이터를 만들지 않는다 — 기기 알림 토큰과 프로필 사진은 rules(`firestore.rules` · `storage.rules`)가 익명의 쓰기를 막고 앱도 정식 사용자에게만 그 메뉴를 보이며, `users/{uid}` 문서도 익명에게는 만들지 않는다.
    - 호출 횟수 제한 기록은 익명 uid 로도 생기며, [호출 횟수 제한 기록 정리](#호출-횟수-제한-기록-정리) 의 TTL 정책이 지운다.
- **로그인 수단이 이메일을 주지 않은 Kakao · Naver · LINE 계정은 아래 두 가지가 모두 참이면 데이터까지 지워진다.**
  - Kakao · Naver · LINE 으로 가입할 때 로그인 수단이 이메일을 주지 않으면 서버가 이메일도 Firebase 로그인 수단도 없는 계정을 만든다.
  - 자동 정리가 이 계정을 지우는지와, 지울 때 계정 삭제 이벤트를 내는지는 공식 문서가 말하지 않는다.
  - 둘 다 그렇다면 계정 삭제 정리 함수가 그 계정의 `users/{uid}` 문서 · 로그인 수단 묶음 기록 · Storage 파일 · 기기 알림 토큰까지 지운다.
- **익명(게스트) 사용자에게는 유지해야 하는 데이터를 남기지 않는다.**
  - 게스트 uid 가 가입한 계정으로 이어지는 것은 Google · Apple · Facebook · 이메일로 처음 가입할 때뿐이고, Kakao · Naver · LINE 가입과 이미 있는 계정으로의 로그인은 다른 uid 로 바뀌며 게스트 데이터를 옮기지 않는다.
  - 익명 사용자에게 데이터를 저장하는 기능을 더하면 그 데이터를 정리하는 수단(예: 예약 실행 함수)도 함께 만든다.
- **30일 넘게 게스트로만 쓰는 사용자도 지워진다.**
  - 지워진 계정은 다음 ID 토큰 갱신 때 로그아웃처럼 나타나고, 앱은 새 익명 계정으로 온보딩 · 약관 동의를 다시 보여 준다.
  - 게스트 기간을 보장해야 하는 앱은 자동 정리를 끄거나 게스트에게 가입을 권한다.

**끄기:** 같은 설정에서 익명 계정 자동 정리를 끈다.
- 이미 지워진 계정은 되살아나지 않는다.

### 호출 횟수 제한 기록 정리

서버 함수가 남기는 호출 횟수 제한 기록(`rate_limits` 컬렉션)을 기한 안에 지우고 싶을 때 쓴다.
- 기록마다 만료 시각 `expireAt` 이 있다 — 그 함수의 제한 창이 끝나는 시각이고, 창 길이는 각 함수 파일의 `*_WINDOW_SEC` 다.
- 만료 시각이 지난 기록은 Firestore TTL 정책이 지운다 — 위저드는 이 정책을 켜지 않으므로 아래 단계를 프로젝트마다 한 번 한다.
- 회원탈퇴와 콘솔 · Admin SDK 단건 삭제는 그 계정 uid 로 센 기록을 바로 지우고, 나머지는 이 정책이 지운다([알아 둘 동작](#알아-둘-동작) 의 「회원탈퇴」).

**켜기:**

1. functions 를 다시 배포한다 — `bash scripts/deploy_functions.sh dev --apply`.
   - 다시 배포하기 전의 함수는 만료 시각 없이 기록을 만들고, 만료 시각이 없는 기록은 TTL 정책이 지우지 않는다.
   - 배포 목록 밖에 남은 함수(예: 메일 모드를 끈 뒤 남은 메일 함수)가 있으면 「인증 메일 발송 모드 켜고 끄기」 의 [끄기](#끄기) 명령으로 먼저 지운다.
2. TTL 정책을 켠다 — 아래 첫째 명령을 실행하고 둘째 명령으로 상태를 본다.
   - 둘째 명령의 상태가 `ACTIVE` 가 되면 켜진 것이다.
   - 켜는 데 10분 넘게 걸릴 수 있고, 그동안 상태는 `CREATING` 이다.

```bash
gcloud firestore fields ttls update expireAt --collection-group=rate_limits --enable-ttl --project <your-project-id>
gcloud firestore fields ttls list --collection-group=rate_limits --project <your-project-id>
```

3. 1 의 배포가 끝난 뒤 `rate_limits` 컬렉션을 한 번 통째로 지운다 — 만료 시각이 없는 옛 기록을 정리한다.
   - 지워져도 진행 중인 제한 창이 처음부터 다시 열릴 뿐이다.
   - 배포 전에 지우면 옛 함수가 만료 시각 없는 기록을 다시 만들고, 그 기록은 TTL 정책이 지우지 않는다.
   - 명령이 확인 질문을 하므로 터미널에서 직접 실행한다 — Claude Code 같은 AI 도구 안에서는 질문 없이 「Command aborted.」 로 멈춘다.

```bash
firebase firestore:delete rate_limits --recursive --project <your-project-id>
```

**확인 방법:** 둘째 명령이 `rate_limits` 의 `expireAt` 정책 상태를 `ACTIVE` 로 보여 준다.
- Firebase 콘솔의 Firestore 에서 그 뒤 새로 생긴 `rate_limits` 문서에 `expireAt`(timestamp) 필드가 있다.

**알아 둘 것:**

- 실제 삭제는 만료 뒤 보통 24시간 안에 일어난다.
  - 보장된 상한이 아니므로, 삭제 안내에 적을 보존 기간은 여유를 두고 정한다.
  - TTL 정책을 켜지 않은 프로젝트에서는 기록이 기한 없이 남는다.

공식 문서 「Manage data retention with TTL policies」(<https://firebase.google.com/docs/firestore/ttl>):

> "Data is typically deleted within 24 hours after its expiration date."
> "Deletion through TTL is not an instantaneous process. Expired documents continue to appear in queries and lookup requests until the TTL process actually deletes them."

**끄기:** 첫째 명령의 `--enable-ttl` 을 `--disable-ttl` 로 바꿔 실행한다.
- 끈 뒤에는 기록이 다시 기한 없이 남는다.

## 킷 업데이트 반영

킷의 새 판을 내 앱 저장소에 받는 절차다.
- 앱 저장소를 만들 때 기준점을 한 번 만들고, 새 판이 나오면 그 판의 태그를 `git merge` 한다.
- 판마다 태그(`v1.0.0-rc.1` 꼴) · `KIT_VERSION` · `CHANGELOG.md` 의 그 판 절이 함께 나온다.

**전제:** git 과 GitHub 계정이 있다.
- 앱 저장소는 private 으로 만든다.
- 킷 저장소를 **fork 하지 않는다** — 공개 저장소의 fork 는 공개로만 만들어져 앱 코드가 공개된다.

### 시작하기 — template 로 앱 저장소 만들기

**① 저장소 만들기.**
- 킷 저장소 페이지에서 **Use this template** → **Create a new repository** 를 누르고 **Private** 을 고른다.
- 새 저장소의 이력은 커밋 1개로 시작하고 킷 이력과 이어져 있지 않다.

**② clone.**
- `git clone <your-repo-url>` 로 받은 뒤 그 디렉터리로 들어간다.

**③ 킷 저장소를 upstream 으로 더하고 기준점을 만든다.**
- 처음 한 번만 한다.
- 기준점 merge 는 파일을 바꾸지 않고 「이 판까지 받았다」 는 표시만 남긴다.

```bash
git remote add upstream https://github.com/woodkill/flutter-firebase-starter-kit.git
git fetch upstream --tags
git merge -s ours --allow-unrelated-histories "v$(cat KIT_VERSION)" -m "킷 기준점 v$(cat KIT_VERSION)"
git push
```

### 시작하기 — clone 으로 시작한 경우

킷 저장소를 그대로 clone 해 시작했다면 내 저장소의 이력이 킷 이력과 이어져 있어 기준점 merge 가 필요 없다.
- 킷 저장소를 `upstream` 으로 바꾸고, GitHub 에 내 private 저장소를 만들어 `origin` 으로 둔다.

```bash
git remote rename origin upstream
git remote add origin <your-private-repo-url>
git push -u origin main
```

새 판은 「새 판 받기」 그대로 받는다.

### 새 판 받기

**① 새 판 확인.**
- 킷 저장소 페이지에서 **Watch → Custom → Releases** 를 켜 두면 새 판이 나올 때 알림이 온다.
- 지금 받아 둔 판은 `cat KIT_VERSION` 으로 본다.

**② 그 판의 CHANGELOG 절을 읽는다.**
- 판 절 맨 앞에 `### 사용자 조치` 가 있으면 merge 뒤 그 조치를 한다.
- 판 번호 첫 자리(MAJOR)가 올라간 판에는 늘 이 절이 있다.
- `### 사용자 조치` 가 없는 판은 merge 만으로 끝난다.
- 여러 판을 건너뛰어 받을 때는 그 사이 판의 절도 모두 읽는다.

**③ 받기.**
- `TAG` 에 받을 판의 태그를 넣는다.

```bash
TAG=v1.0.0-rc.2
git fetch upstream --tags
git merge "$TAG" -m "킷 $TAG 반영"
```

**④ 충돌이 없으면** 의존성과 생성 코드를 맞춘다.
- 충돌이 나면 「충돌 풀기」 를 먼저 한다.

```bash
fvm flutter pub get
fvm dart run build_runner build --delete-conflicting-outputs
```

**⑤ 올리기.**
- 「확인 방법」 을 마친 뒤 `git push` 한다.

### 충돌 풀기

merge 가 `CONFLICT` 줄을 출력하고 멈추면 `git status` 로 충돌 파일을 보고 아래 규칙대로 푼다.
- 모두 풀었으면 merge 를 끝낸다.

```bash
git commit --no-edit
```

**규칙 1 — 내가 지운 파일을 킷이 고쳤다.**
- merge 가 `CONFLICT (modify/delete)` 를 출력하고 `git status` 에 그 파일이 `deleted by us` 로 보인다.
- 지운 상태를 그대로 둔다.

```bash
git rm <파일>
```

**규칙 2 — 사용자 소유 표면의 같은 줄을 둘 다 고쳤다.**
- merge 가 `CONFLICT (content)` 를 출력하고 `git status` 에 그 파일이 `both modified` 로 보인다.
- 「사용자 소유 표면」 표에 있는 파일이면 그 행의 「충돌 시 조치」 를 따른다.
- 파일 전체를 내 판으로 남길 때는 아래처럼 한다 — 이렇게 하면 그 파일에서 킷이 바꾼 다른 줄도 받지 않으므로, 다른 줄을 받아야 하면 파일을 열어 `<<<<<<<` · `>>>>>>>` 표시 사이를 직접 합친 뒤 `git add <파일>` 한다.
- 표에 없는 파일도 같은 방법으로 직접 합친다.

```bash
git checkout --ours -- <파일>
git add <파일>
```

**규칙 3 — 데모를 지웠다면 매번 같은 조치.**
- [홈 화면 바꾸기](#홈-화면-바꾸기) 의 ③ 「지우는 법」 으로 데모를 지웠다면, 킷이 데모 파일을 고친 판마다 규칙 1 의 충돌이 난다.
- 데모 파일(`lib/features/demo/` · `test/features/demo/`)은 같은 `git rm <파일>` 로 푼다.
- ③ 에서 일부를 지우거나 고친 테스트는 킷이 그 자리의 줄을 고친 판마다 `CONFLICT (content)` 가 난다.
  - 킷 쪽(`=======` 와 `>>>>>>>` 사이)이 ③ 에서 지운 자리의 줄뿐인 충돌 블록은 `<<<<<<<` 와 `=======` 사이의 내 쪽(지운 상태)만 남기고 표시 줄 셋과 킷 쪽 줄을 지운다.
  - 그 밖의 충돌 블록은 규칙 2 처럼 직접 합치되, ③ 에서 지운 줄은 다시 넣지 않는다.
  - 충돌 블록을 모두 풀었으면 `git add <파일>` 한다.
- 충돌이 날 데모 파일 · 테스트는 그 판 CHANGELOG 절의 `### 사용자 조치` 에 적힌다.

**규칙 4 — skip-worktree 파일 때문에 merge 가 시작되지 않는다.**
- `scripts/firebase-configure.sh` 는 실 값으로 덮어쓴 저장소 파일(dev 는 `lib/core/firebase/firebase_options_dev.dart` · `ios/config/dev/GoogleService-Info.plist`)에 `--skip-worktree` 를 걸어 git 이 그 변경을 보지 않게 한다.
- 킷이 그 파일을 고친 판을 받으면 merge 가 시작되지 않고 아래 메시지로 멈춘다.

```
error: Your local changes to the following files would be overwritten by merge:
	lib/core/firebase/firebase_options_dev.dart
Please commit your changes or stash them before you merge.
Aborting
```

한국어 git 은 같은 자리에 `병합하기 전에 변경 사항을 커밋하거나 스태시하십시오.` 를 출력한다.
- skip-worktree 가 걸린 파일은 `git ls-files -v | grep '^S'` 로 본다.
- 목록에 그 밖의 파일이 있으면 그 변경을 먼저 커밋한다.
- skip-worktree 파일은 아래 순서로 푼다 — 실 값 파일을 저장소 밖에 복사해 두고, skip-worktree 를 풀고, 그 파일을 저장소 판으로 되돌린 뒤 merge 하고, 복사본을 되돌려 놓고, skip-worktree 를 다시 건다.

```bash
mkdir -p ../kit-merge-backup
cp lib/core/firebase/firebase_options_dev.dart ios/config/dev/GoogleService-Info.plist ../kit-merge-backup/
git update-index --no-skip-worktree lib/core/firebase/firebase_options_dev.dart ios/config/dev/GoogleService-Info.plist
git checkout -- lib/core/firebase/firebase_options_dev.dart ios/config/dev/GoogleService-Info.plist
git merge "$TAG" -m "킷 $TAG 반영"
cp ../kit-merge-backup/firebase_options_dev.dart lib/core/firebase/firebase_options_dev.dart
cp ../kit-merge-backup/GoogleService-Info.plist ios/config/dev/GoogleService-Info.plist
git update-index --skip-worktree lib/core/firebase/firebase_options_dev.dart ios/config/dev/GoogleService-Info.plist
```

블록의 `git merge` 가 다른 충돌로 멈추면 규칙 1 · 2 로 풀고 `git commit --no-edit` 한 뒤 남은 세 줄을 실행한다.
- stg · prod 에도 `scripts/firebase-configure.sh` 를 실행했다면 그 flavor 의 파일도 같은 줄에 더한다.

**규칙 5 — 킷이 새로 더한 파일이 내 저장소에도 같은 경로에 있다.**
- merge 가 `CONFLICT (add/add)` 를 출력하고 `git status` 에 그 파일이 `both added` 로 보인다.
- 「사용자 소유 표면」 표에 있는 파일이면 그 행의 「충돌 시 조치」 를 따르고, 표에 없는 파일은 규칙 2 처럼 직접 합친다.

### 바꾸지 않는 것

**Dart 패키지명 `flutter_starter_kit` 은 그대로 둔다.**
- 킷의 import 는 모두 `package:flutter_starter_kit/` 로 시작한다.
- 패키지명을 바꾸면 킷이 고친 파일마다 import 줄이 충돌한다.
- 앱 이름 · 번들 ID · Android 앱 ID 는 config · xcconfig 와 아래 도구로 바꾼다.

**앱 ID 는 `bin/rename.dart` 로 바꾼다.**
- 이 도구는 Android `applicationId` · `namespace` · Kotlin 소스 디렉터리, iOS 번들 ID, `scripts/firebase-configure.sh` 의 `PROJECT_ID_PREFIX` · `IOS_BUNDLE_ID_PREFIX` · `ANDROID_PACKAGE_PREFIX`, 내 config 파일(`config/dev.json` · `config/stg.json` · `config/prod.json`)의 `appName` 을 바꾼다.
  - 이 도구는 iOS `DISPLAY_NAME` 과 영어 ARB `appTitle` 은 바꾸지 않는다 — 단독으로 실행했으면 [언어별 앱 이름 넣기 · 앱 언어 추가하기](#언어별-앱-이름-넣기--앱-언어-추가하기) ① 의 영어 이름 바꾸기대로 `DISPLAY_NAME` 을 `appName` 과 같게 고치고 `./setup.sh` 를 실행한다(그 전 Android 빌드는 이름 불일치로 멈춘다).
- iOS 번들 ID 는 `ios/Runner.xcodeproj/project.pbxproj` 와 내 xcconfig 파일(`ios/Flutter/dev.xcconfig` · `ios/Flutter/stg.xcconfig` · `ios/Flutter/prod.xcconfig`)의 `PRODUCT_BUNDLE_IDENTIFIER` 에서 바뀌고, 킷의 `*.example.xcconfig` 는 바꾸지 않는다.
- 키 없이 빌드하기 위한 Firebase placeholder 파일(`android/app/src/stg/google-services.json` · `android/app/src/prod/google-services.json` 의 `package_name`, `ios/config/dev/GoogleService-Info.plist` · `ios/config/stg/GoogleService-Info.plist` · `ios/config/prod/GoogleService-Info.plist` 의 `BUNDLE_ID`)도 새 앱 ID 로 바뀌어 rename 뒤에도 `--flavor stg` · `--flavor prod` 빌드가 그대로 된다.
- `scripts/firebase-configure.sh` 가 실 값으로 바꾼 파일은 건드리지 않는다.
- Dart 패키지명과 import 는 그대로다.

rename 은 위저드가 config example 을 복사한 뒤 실행한다 — 도구는 내 config 파일의 `appName` 만 바꾸고 `config/*.example.json` 은 바꾸지 않는다.
- xcconfig 도 같다 — 위저드가 xcconfig 예시를 복사한 뒤에 실행해야 flavor 빌드의 iOS 번들 ID 가 바뀐다.

먼저 바뀔 목록만 보고, 맞으면 `--apply` 를 붙여 다시 실행한다(묻는 말에 `y` 로 답한다).

```bash
fvm dart run bin/rename.dart --org com.mycompany --name my_app --project-prefix my-company-app
fvm dart run bin/rename.dart --org com.mycompany --name my_app --project-prefix my-company-app --apply
```

`--project-prefix` 는 Firebase 프로젝트 ID 의 앞부분이다. `scripts/firebase-configure.sh` 가 `<prefix>-dev` · `<prefix>-stg` · `<prefix>-prod` 를 Firebase 프로젝트 ID 로 쓴다. 생략하면 `--name` 의 `_` 를 `-` 로 바꾼 값을 쓴다.

**`pubspec.yaml` 의 `version:` 은 내 앱 버전이다.**
- 킷은 이 줄을 고치지 않는다.
- 킷 판 번호는 `KIT_VERSION` 에 있다.

**`fvm flutter pub upgrade` 는 킷 업데이트와 별개다.**
- 킷 판은 그 판으로 테스트한 `pubspec.lock` 과 함께 나온다.
- 의존성을 올리려면 킷 업데이트 merge 와 따로 실행해 따로 커밋한다.

### 사용자 소유 표면

merge 뒤 사용자가 손봐야 하는 판은 MAJOR 다 — 사용자 소유 표면 표에서 킷이 고칠 가능성이 `낮음` 인 파일의 변경 · 표의 「충돌 시 조치」 칸 밖의 손질이 필요한 변경 · 콘솔 재설정 · 데이터 마이그레이션.
- 아래 표는 앱마다 바꾸는 자리와, 킷이 그 파일을 고칠 가능성 · 충돌이 났을 때의 조치를 적는다.
- MAJOR 판은 CHANGELOG 판 절 맨 앞 `### 사용자 조치` 에 할 일과 충돌이 날 파일이 적힌다.
- 표에 없는 파일(`lib/core/` · `lib/features/auth/` · `functions/src/auth/` · `scripts/` 본문 등)을 고쳤다면 그 충돌은 직접 푼다.

「킷이 고칠 가능성」 칸: `높음` · `중간` 은 킷이 판마다 고칠 수 있는 파일이고 충돌은 「충돌 시 조치」 칸대로 푼다.
- `낮음` 은 킷이 고치지 않는 파일이고, 고치면 그 판은 MAJOR 다.
- `없음` 은 킷이 손대지 않는다.

| # | 파일 | 사용자가 바꾸는 것 | 킷이 고칠 가능성 | 충돌 시 조치 |
|---|---|---|---|---|
| 1 | `config/dev.json` · `config/stg.json` · `config/prod.json` (git 밖 · 예시는 `config/*.example.json`) | 키 값 전부(`appName` · `firebaseProjectId` · 로그인 수단 키 · `enabledAuthProviders` · `brandColor` · `emailDelivery` 등) | 높음 (새 키 추가 · 내 파일은 git 밖) | 충돌 없음. merge 뒤 `diff config/dev.example.json config/dev.json` 으로 새 키를 내 파일에 옮겨 적는다 |
| 2 | `ios/Flutter/dev.xcconfig` · `stg.xcconfig` · `prod.xcconfig` (git 밖 · 예시는 `*.example.xcconfig`) | 변수 값 전부 · `DEVELOPMENT_TEAM` | 높음 (새 변수 추가 · 내 파일은 git 밖) | 충돌 없음. merge 뒤 `diff ios/Flutter/dev.example.xcconfig ios/Flutter/dev.xcconfig` 로 새 변수를 내 파일에 옮겨 적는다 |
| 3 | `lib/core/firebase/firebase_options_dev.dart` · `_stg.dart` · `_prod.dart` · `ios/config/<flavor>/GoogleService-Info.plist` · `android/app/src/stg/google-services.json` · `android/app/src/prod/google-services.json` (저장소 값은 자리표시 · 실 값은 skip-worktree) | `scripts/firebase-configure.sh` 가 실 값으로 덮어쓴다 | 낮음 | 「충돌 풀기」 규칙 4 |
| 4 | `scripts/firebase-configure.sh` 의 `PROJECT_ID_PREFIX` · `IOS_BUNDLE_ID_PREFIX` · `ANDROID_PACKAGE_PREFIX` | 내 프로젝트 식별자 3개(`bin/rename.dart` 가 바꾼다) — 프로젝트 ID 는 `config/<flavor>.json` 의 `firebaseProjectId` 가 있으면 그 값을 먼저 쓰고, 상수는 그 값이 없을 때만 쓴다 | 중간 (스크립트 개선) | 같은 줄이 충돌하면 파일을 열어 상수 3줄만 내 값으로 남기고 나머지는 킷 값을 받는다 |
| 5 | `.firebaserc` | 내 Firebase 프로젝트 ID | 낮음 | 내 값 |
| 6 | `firebase.json` 의 `flutter.platforms` 프로젝트 ID · 앱 ID | 고치지 않는다(위저드는 이 값을 채우지 않아 킷 값이 남는다 — 빌드는 iOS 항목에서 `uploadDebugSymbols` 가 `true` 인지와 두 ID 가 있는지만 보고, dSYM 은 「크래시 기호 올리기」 대로 빌드한 flavor 의 plist 앱으로 올라간다) | 중간 (`functions` · `emulators` · `hosting` · `extensions` 설정) | 다른 줄은 자동 병합 · 프로젝트 ID · 앱 ID 줄이 충돌하면 킷 값을 받는다(어느 값이든 빌드 동작은 같고, 킷 값이면 그 줄은 다음 판부터 자동 병합된다) |
| 7 | `android/app/build.gradle.kts` 의 `namespace` · `applicationId` · flavor 접미사 · `release` 서명 설정 | 앱 ID(`bin/rename.dart`) · 릴리스 서명 | 중간 (Android Gradle Plugin · Flutter 상향) | 앱 ID · 서명 줄은 내 값 · 나머지(홈 화면 앱 이름을 만드는 task 블록 · `app_name` 리소스 줄 · 알림 색 `notification_color` 리소스 줄 포함)는 킷 값 |
| 8 | `android/app/src/main/kotlin/` 아래 앱 패키지 디렉터리의 `*.kt` | 패키지 경로(`bin/rename.dart` 가 디렉터리를 옮긴다) | 낮음 | 킷이 옛 경로의 파일을 고쳐 규칙 1 의 충돌이 나면 옛 경로를 `git rm` 하고 그 변경을 새 경로 파일에 옮겨 적는다 |
| 9 | `ios/Runner.xcodeproj/project.pbxproj` | 번들 ID(`bin/rename.dart`) · Xcode 가 저장하는 설정 | 중간 (Flutter · Xcode 상향 · 플러그인) | 충돌이 잦다. 번들 ID 줄은 내 값 · 나머지(Runner 의 「Localize Launcher Name」 빌드 단계 포함)는 킷 값을 받고 Xcode 로 열어 확인한다 |
| 10 | `ios/Flutter/*.example.xcconfig` · `config/*.example.json` | 고치지 않는다(복사 원본) | 높음 | 충돌 없음(고치지 않았다면) |
| 11 | `pubspec.yaml` 의 `version:` | 앱 버전 · 빌드 번호 | 없음 (킷은 이 줄을 고치지 않는다) | 충돌 없음 |
| 12 | `pubspec.yaml` 의 `description:` · `dependencies` · `flutter:` 아래 `assets` · `fonts` · `config` | 앱 설명 · 의존성 추가 · 앱 자산 · 글꼴 추가 · 빌드 대상 켜기 | 높음 (의존성 상향 · 자산 추가) | 다른 줄은 자동 병합 · 같은 줄은 내 값 · 같은 자리에 양쪽이 서로 다른 항목을 더해 충돌하면 양쪽 줄을 모두 남긴다 |
| 13 | `pubspec.lock` | `fvm flutter pub upgrade` 결과 | 높음 | 충돌하면 킷 판(`git checkout --theirs -- pubspec.lock` · `git add pubspec.lock`)을 받고 `fvm flutter pub get` |
| 14 | `flutter_native_splash.yaml` · `assets/images/splash/logo.png` · `logo_dark.png` | 스플래시 색 · 로고 | 낮음 | 내 값 · `fvm dart run flutter_native_splash:create` 로 다시 만든다 |
| 15 | 스플래시 생성물(`android/app/src/main/res/drawable*/launch_background.xml` · `values*/styles.xml` · `ios/Runner/Assets.xcassets/LaunchImage.imageset/` · `ios/Runner/Base.lproj/LaunchScreen.storyboard`) | 14 를 다시 만든 결과 | 낮음 | 다시 만들어 덮어쓴다 |
| 16 | 앱 아이콘(`android/app/src/main/res/mipmap-*/ic_launcher.png` · `ios/Runner/Assets.xcassets/AppIcon.appiconset/` · 위저드가 만든 adaptive `android/app/src/main/res/mipmap-*/ic_launcher_foreground.png` · `android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml` · `android/app/src/main/res/values/ic_launcher_background.xml`) | 내 아이콘 — 위저드가 원본 이미지로 다시 만든다(`./setup.sh --app-icon`) | 낮음 | 내 파일(`git checkout --ours -- <파일>`) |
| 17 | `lib/l10n/app_en.arb` · `app_ko.arb` · `app_ja.arb` (+ `lib/l10n/generated/`) | 앱 제목 · 문구 · 언어별 앱 이름(`appTitle` — 영어 값은 앱 정체성이 · 다른 언어 값은 언어별 앱 이름 단계가 쓴다) | 높음 (기능마다 키 추가) | 다른 줄은 자동 병합 · 같은 키는 내 값 · merge 뒤 `fvm flutter gen-l10n` 으로 다시 만들어 커밋 |
| 18 | `lib/features/home/presentation/home_body.dart` | 홈 본문 | 중간 | 내 값 · 「홈 화면 바꾸기」 의 배선 체크리스트는 지킨다 |
| 19 | `lib/features/home/presentation/home_screen.dart` · `lib/core/router/app_router.dart` 의 홈 라우트 | 화면 교체 · 라우트 추가 | 높음 (라우트 · 리스너) | 자동 병합을 먼저 보고, 충돌은 직접 합친다 · 구조 테스트가 결과를 검사한다 |
| 20 | `lib/features/demo/` · `test/features/demo/` · 데모를 지우며 고친 테스트 | 데모 삭제(「홈 화면 바꾸기」 ③ 지우는 법) | 중간 | 데모 파일은 규칙 1(`git rm`) · 고친 테스트는 「데모를 지웠다면」 규칙 3 대로 충돌 블록을 푼다 |
| 21 | `lib/core/theme/` 토큰 (브랜드 색 · 알림 색은 `config/*.json` 의 `brandColor` · 색 역할 자리 `lib/core/theme/app_color_scheme.dart` 는 41행) | 테마 토큰 | 중간 | 내 값 · 단 `lib/core/theme/app_theme.dart` 의 색 역할 자리 배선(`app_color_scheme.dart` · `app_color_scheme_slot.dart` import 두 줄, `_resolveColorScheme` 정의, `light()` · `dark()` 의 `colorSchemeBuilder` 인자 · `final seedScheme = ColorScheme.fromSeed(` 줄 · `_resolveColorScheme(…)` 호출)은 킷 값 — 배선과 충돌하면 킷 쪽 줄을 모두 받고, 내 쪽에서 새로 더한 줄만 그 옆에 다시 남긴다 · 킷 파일 `lib/core/theme/app_color_scheme_slot.dart` 는 킷 값 |
| 22 | `android/app/src/main/res/drawable/ic_notification.xml` | 알림 아이콘 | 낮음 | 내 값 |
| 23 | `ios/Runner/Info.plist` · `InfoPlist.strings` | 권한 문구 · 추적 허용 문구 | 중간 (새 로그인 수단 키 · URL scheme) | 다른 키는 자동 병합 · 같은 키는 내 값 · 언어별 `CFBundleDisplayName` 은 빌드가 ARB `appTitle` 로 `<언어>.lproj/InfoPlist.strings` 에 얹는다(내 다른 키는 남는다) |
| 24 | `android/app/src/main/AndroidManifest.xml` | 권한 · 메타데이터 | 중간 | 자동 병합을 먼저 보고, 충돌은 직접 합친다 |
| 25 | `firestore.rules` · `storage.rules` · `firestore.indexes.json` (+ `functions/test/rules/`) | 허용 필드 · 크기 제한 · 인덱스 | 중간 | 직접 합친 뒤 `functions/` 에서 `pnpm test:rules` |
| 26 | `functions/src/shared/region.ts` 의 `REGION` · `lib/core/config/app_config.dart` 의 `defaultFunctionsRegion` | 리전(`./setup.sh` 가 두 곳과 `config/dev.json` 의 `functionsRegion` 을 함께 바꾼다) | 중간 (`app_config.dart` 는 새 config 키마다 바뀐다) | 같은 줄이 충돌하면 리전 상수 줄만 내 값으로 남기고 나머지는 킷 값을 받는다 |
| 27 | `functions/src/messaging/test_push_copy.ts` 등 알림 문구 서버 파일 | 알림 문구 · 언어 | 중간 | 직접 합친다 |
| 28 | `ios/Runner/Runner.entitlements` | capability 추가 | 낮음 | 자동 병합을 먼저 보고, 충돌은 직접 합친다 |
| 29 | `README.md` | 내 앱 소개로 교체 | 중간 (킷이 안내를 고친다) | 내 값 |
| 30 | `.gitignore` · `.fvmrc` · `.vscode/settings.json` | 항목 추가 · Flutter SDK 버전 | 중간 (SDK 상향) | `.gitignore` 는 자동 병합 · SDK 버전은 킷 값을 받은 뒤 `fvm install` |
| 31 | `lib/features/<내 feature>/` · `test/features/<내 feature>/` | 사용자 전용 | 없음 | 충돌 없음 |
| 32 | `KIT_VERSION` · `CHANGELOG.md` · `LICENSE` · `CONTRIBUTING.md` · `.github/` · `setup.sh` · `bin/setup.dart` · `tool/setup/` · `tool/launcher_names.dart` | 고치지 않는다(킷 전용) | 높음 | 충돌 없음(고치지 않았다면) |
| 33 | `hosting/public/logo.png` | 결과 페이지 · 메일 로고 (킷 기본은 파일 없음) | 없음 | 충돌 없음 |
| 34 | `hosting/public/index.html` · `page.css` · `page.js` | 결과 페이지 모양 | 중간 | 직접 합친 뒤 `kit` 모드에서 `bash scripts/deploy_email.sh dev hosting` 으로 빌드를 확인한다 |
| 35 | `functions/src/email/copy.json` · `functions/src/email/templates/*.hbs` | 메일 · 결과 페이지 문구 · 메일 본문 | 중간 | 직접 합친 뒤 `functions/` 에서 `pnpm test` |
| 36 | `extensions/firestore-send-email.env.<projectId>` (git 밖 · 예시는 `extensions/firestore-send-email.env.example`) | 발송 서비스 값(`DATABASE_REGION` · `DEFAULT_FROM` · `SMTP_CONNECTION_URI` · `SMTP_PASSWORD`) | 높음 (새 파라미터 추가 · 내 파일은 git 밖) | 충돌 없음. merge 뒤 `diff extensions/firestore-send-email.env.example extensions/firestore-send-email.env.<projectId>` 로 새 키를 내 파일에 옮겨 적는다 |
| 37 | `functions/.env.<projectId>` (git 밖) | 함수 환경 값(`SEND_TEST_PUSH_ENABLED` 등) — `EMAIL_APP_NAME` · `EMAIL_BRAND_COLOR` · `EMAIL_LOGO_URL` · `EMAIL_RESULT_PAGE_URL` 네 줄은 `scripts/deploy_email.sh` 가 쓴다 | 없음 | 충돌 없음 |
| 38 | `lib/features/settings/presentation/developer_rows.dart` | 설정 「개발자」 묶음에 더하는 개발용 행 목록(`buildAppDeveloperRows()`) | 없음 | 충돌 없음(킷 판은 빈 목록) |
| 39 | `lib/features/settings/presentation/app_settings_sections.dart` | 설정 화면에 더하는 앱 고유 묶음 목록(`buildAppSettingsSections`) | 없음 | 충돌 없음(킷 판은 빈 목록) |
| 40 | `lib/features/splash/presentation/splash_body.dart` · `test/features/splash/splash_body_test.dart` | Flutter 스플래시의 배경색 · 로고 그림 경로 상수와 로고 아래 내용(`buildSplashBody`) | 낮음 | 내 값 |
| 41 | `lib/core/theme/app_color_scheme.dart` | 시드 팔레트에서 바꾸는 색 역할(`buildAppColorScheme`) | 없음 | 충돌 없음(킷 판은 받은 팔레트를 그대로 돌려준다) |
| 42 | `lib/features/onboarding/presentation/app_terms_confirmations.dart` | 약관 동의 묶음의 필수 확인 행(`buildAppTermsConfirmations`) | 없음 | 충돌 없음(킷 판은 빈 목록) |
| 43 | `lib/features/auth/presentation/app_login_events.dart` | 로그인 시트 · 화면 이벤트를 받는 함수(`handleAppLoginEvent`) | 없음 | 충돌 없음(킷 판은 빈 함수) |
| 44 | `lib/features/terms/presentation/app_terms_documents.dart` | 약관 「상세 보기」 가 여는 문서(`buildAppTermsDocuments` — 이용약관 · 개인정보처리방침 주소) | 없음 | 충돌 없음(킷 판은 두 약관 모두 앱 안 화면) |
| 45 | `android/app/src/main/res/xml/backup_rules.xml` · `android/app/src/main/res/xml/data_extraction_rules.xml` | 백업 · 기기 간 이동에서 뺄 내 앱 파일(각 절의 `<exclude>` 줄) | 중간 (킷이 뺄 경로를 더한다) | 같은 이름의 내 파일이 있어 merge 가 `CONFLICT (add/add)` 를 출력하면 파일마다 `git checkout --ours -- <파일>` 로 내 파일을 남기고, 세 절(`<full-backup-content>` · `<cloud-backup>` · `<device-transfer>`)마다 그 절의 마지막 `<exclude` 줄 다음에 같은 들여쓰기로 `<exclude domain="sharedpref" path="." />` 를 한 줄씩 더한 뒤 `git add <파일>` 한다 · `AndroidManifest.xml` 이 다른 이름의 내 규칙 파일을 가리켜 그 두 속성 줄이 충돌하면 내 두 줄만 남기고 내 규칙 파일 두 개의 세 절에 같은 줄을 더한 뒤 `git add android/app/src/main/AndroidManifest.xml <내 규칙 파일 두 개>` 한다(킷이 더한 두 파일은 쓰이지 않고 남는다) |
| 46 | `lib/features/terms/presentation/app_terms_version.dart` | 약관 버전(`appTermsVersion` — 올리면 이미 동의한 사용자에게 다시 동의를 받는다) | 없음 | 충돌 없음(킷 판은 1) |
| 47 | `lib/features/notifications/application/app_notification_routes.dart` | 알림 탭으로 열 화면에 더하는 경로 목록(`appNotificationRoutes` — 킷 기본 다섯 경로는 이 목록과 상관없이 열린다) | 없음 | 충돌 없음(킷 판은 빈 목록) |
| 48 | `lib/features/app_block/presentation/app_block_screen.dart` | 모든 화면 위에 덮을 막는 화면(`buildAppBlockScreen` — 지금 막을 화면을 돌려주고, 막지 않으면 null) | 없음 | 충돌 없음(킷 판은 막지 않는다) |
| 49 | `functions/test/app_check_exemptions.ts` | App Check 를 요구하지 않는 내 callable 파일 목록(`APP_CHECK_EXEMPTIONS` — 파일 · 이유 · 대신 지키는 것) | 없음 | 충돌 없음(킷 판은 빈 목록) |
| 50 | `lib/features/notifications/application/app_foreground_notification.dart` | 앱이 보이는 동안 온 푸시를 띄울지 정하는 함수(`shouldShowAppForegroundNotification` — 띄우면 true, 띄우지 않으면 false) | 없음 | 충돌 없음(킷 판은 모두 띄운다) |
| 51 | `functions/package.json` 의 `dependencies` · `devDependencies` | 내 함수가 쓰는 npm 패키지 추가 | 중간 (의존성 상향) | 다른 줄은 자동 병합 · 충돌하면 내가 더한 패키지 줄은 남기고 킷이 더하거나 올린 줄은 킷 값을 받는다(목록의 마지막 줄만 끝에 쉼표가 없다) · 이어서 52행 |
| 52 | `functions/pnpm-lock.yaml` | `pnpm -C functions add` 결과 | 중간 (의존성 상향) | 51행의 충돌을 먼저 푼다 · 이 파일도 충돌했으면 킷 판(`git checkout --theirs -- functions/pnpm-lock.yaml`)을 받는다 · 두 파일 가운데 하나라도 충돌했으면 `pnpm -C functions install` 로 내 패키지를 다시 넣고 `git add functions/package.json functions/pnpm-lock.yaml` |
| 53 | `lib/features/settings/presentation/app_profile_photo_menu.dart` | 계정 정보 화면의 프로필 사진 행을 누르면 사진 메뉴를 열지 정하는 함수(`shouldOpenAppProfilePhotoMenu` — 열면 true, 열지 않으면 false) | 없음 | 충돌 없음(킷 판은 늘 연다) |

### 확인 방법

`cat KIT_VERSION` 이 받은 판(`TAG` 에서 앞의 `v` 를 뺀 값)을 보여 주고, `git log -1 --format=%s` 가 merge 커밋 메시지(`킷 v1.0.0-rc.2 반영` 꼴)를 보여 주면 merge 가 끝난 것이다.
- 이어서 분석과 테스트를 돌린다.

```bash
fvm dart analyze
fvm flutter test
```

`No issues found!` 와 `All tests passed!` 가 나오면 된다.
- macOS 에서 iOS golden 이미지가 없다는 실패가 나오면 「문제 해결」 을 본다.

### 문제 해결

- **`fatal: refusing to merge unrelated histories`.**
  - template 로 만든 저장소에서 기준점 없이 새 판을 merge 했다.
  - 「시작하기 — template 로 앱 저장소 만들기」 ③ 의 기준점 merge 를 먼저 한다.
- **merge 가 「Your local changes … would be overwritten by merge」 로 시작되지 않는다.**
  - 「충돌 풀기」 규칙 4 를 따른다.
  - 목록에 skip-worktree 파일이 아닌 파일이 있으면 그 변경을 먼저 커밋한다.
- **macOS 에서 `goldens/*_ios.png` 가 없다는 테스트 실패 12건.**
  - iOS 변형 golden 이미지는 폰트 라이선스 때문에 저장소에 없다.
  - 내 Mac 에서 한 번 만든다.

```bash
fvm flutter test --update-goldens --plain-name '(iOS)' test/features/auth/presentation/_widgets/branded_social_button_golden_test.dart
```

- **패치 파일이나 `git apply -3` 으로 받지 않는다.**
  - 내가 지운 파일이 하나라도 있으면 패치 전체가 적용되지 않는다.
  - 판은 `git merge` 로만 받는다.

### 되돌리기

merge 도중이면(충돌을 풀다가 그만두려면) merge 전 상태로 돌아간다.

```bash
git merge --abort
```

「충돌 풀기」 규칙 4 의 블록 도중이었다면 이어서 블록의 마지막 세 줄로 복사본을 되돌려 놓고 skip-worktree 를 다시 건다.

merge 를 끝낸 뒤라면 그 merge 를 되돌리는 커밋을 더한다.
- 기록을 지우지 않고 반대 커밋을 더하는 방식이다.
- `<merge 커밋>` 에는 `git log --merges -1 --format=%H` 가 보여 주는 값을 넣는다.

```bash
git revert -m 1 <merge 커밋>
```

되돌린 판을 다시 받으려면 그 revert 커밋을 `git revert` 한다.

자세한 배경: 킷이 판을 내는 방법과 판 번호 규칙은 [유지보수자 문서](maintainer/kit-release-publishing.md)에 있다.

## 정적 분석 — woody_lints · riverpod_lint

킷의 analyze 규칙은 `woody_lints` 패키지에서 온다. 규칙이나 riverpod_lint
진단을 끄거나 woody_lints 판을 올릴 때 이 절을 본다.

### 구성

`pubspec.yaml` 의 `dev_dependencies` 가 woody_lints 를 공개 GitHub 저장소의
tag 로 받는다.

```yaml
dev_dependencies:
  woody_lints:
    git:
      url: https://github.com/woodkill/woody_lints.git
      ref: v2.0.0
```

`analysis_options.yaml` 은 묶음 프리셋 하나를 include 한다. 기본 규칙 ·
riverpod_lint plugin · 코드 생성(freezed · json_serializable) 설정이 함께
들어온다.

```yaml
include: package:woody_lints/recommended.yaml
```

- 킷 옵션 파일의 `analyzer: exclude:` 목록(생성 파일 `**/*.g.dart` · `**/*.freezed.dart`, `functions/**`, 플랫폼 폴더)은 지우지 않는다.
  - 프리셋에도 생성 파일 제외가 있지만 riverpod_lint 진단에는 닿지 않아, 프로젝트의 옵션 파일에 직접 적어야 막힌다.
- riverpod_lint 는 프리셋의 `plugins:` 가 `^3.1.9` 범위로 선언하고, 분석할 때 pub.dev 에서 받는다.
  - 그래서 분석에는 네트워크가 필요하고, `pubspec.yaml` · `pubspec.lock` 에는 riverpod_lint 를 따로 적지 않는다.
  - woody_lints 를 tag 로 고정해도 plugin 은 그 범위 안의 최신 판으로 풀린다.
- woody_lints 2.0.0 은 Dart 3.13 이상이 필요하다.
  - 킷의 `.fvmrc` 가 고정한 Flutter 가 이를 충족한다.

### 확인 방법

저장소 루트에서 두 명령을 모두 실행하고, 둘 다 `No issues found!` 인지 본다.

```bash
fvm flutter analyze
fvm dart analyze
```

- `fvm flutter analyze` 는 info 진단도 실패로 친다.
- `fvm dart analyze` 는 info 진단이 있어도 종료 코드가 0 이다 — 출력의 `No issues found!` 로 판정한다.
- riverpod_lint 진단은 Flutter 3.50 부터 두 명령에 모두 나온다.

plugin 준비가 실패하면 출력에 `An error occurred while executing an analyzer plugin:`
머리말이 보인다(첫 줄이 아닐 수 있다). 이때도 종료 코드는 남은 진단대로 나오므로
종료 코드만으로는 알 수 없다.

### 진단 고치기

```bash
fvm dart fix --dry-run
fvm dart fix --apply
```

`--dry-run` 으로 자동으로 고칠 것을 보고 `--apply` 로 고친다.
- 한 규칙만 고치려면 `--code=<규칙>` 을 붙인다.
- riverpod_lint 진단은 `dart fix` 가 고치지 않으므로, 자동으로 고쳐지지 않은 진단과 함께 손으로 고친다.

### 한 줄 · 파일 단위로 끄기

- 한 줄: 진단이 시작하는 줄 바로 위에 `// ignore: <규칙>` 을 적는다.
- 파일: 파일 맨 위에 `// ignore_for_file: <규칙>` 을 적는다.
- riverpod_lint 진단은 `riverpod_lint/<규칙>` 처럼 접두사를 붙인다.
  - 접두사가 없으면 꺼지지 않는다.
- 무시 주석 바로 윗줄에는 끄는 까닭을 적은 주석을 둔다.
  - 없으면 그 무시 주석에 `document_ignores` info 가 붙는다.
- `///` 문서 주석이 있는 멤버는 진단이 `///` 첫 줄에서 시작하므로, 이유 주석 →
  무시 주석 → `///` 블록 순서로 적는다.

```dart
// 서버가 보낸 표기를 그대로 보여 주는 진단 화면이라 큰따옴표를 둔다.
// ignore: prefer_single_quotes
const String serverSample = "ok";

// 이 자리에서는 <규칙> 이 맞지 않는 까닭을 적는다.
// ignore: riverpod_lint/<규칙>
final items = ref.watch(itemsProvider);
```

### 프로젝트 전체에서 끄기

- 규칙: 킷 `analysis_options.yaml` 에 이미 있는 `linter:` → `rules:` 아래에 `<규칙>: false` 를 맵 꼴로 더한다.
  - 같은 `rules:` 에 목록 꼴(`- 이름`)을 섞으면 YAML 이 깨져 `fvm dart analyze` 가 진단 없이 종료 코드 3 으로 끝난다.
- riverpod_lint 진단: 파일 끝에 최상위 `plugins:` → `riverpod_lint:` 를 두고, 그
  아래에 `version: ^3.1.9` 와 `diagnostics:` → `<규칙>: false` 를 적는다.
  - `version` 없이 `diagnostics:` 만 적으면 경고 없이 무시된다.
  - 이 블록이 프리셋의 plugin 선언을 대신하므로 `version` 값은 프리셋 선언과
    같게 적는다.
  - `analyzer: errors:` 로는 riverpod_lint 진단을 끌 수 없다.

```yaml
linter:
  rules:
    prefer_final_locals: false

plugins:
  riverpod_lint:
    version: ^3.1.9
    diagnostics:
      avoid_public_notifier_properties: false
```

바꾼 뒤에는 IDE 의 Analysis Server 를 재시작한다 — VS Code 는 명령 팔레트의
`Dart: Restart Analysis Server`.

### woody_lints 판 올리기

1. 새 tag 의 woody_lints `CHANGELOG.md` 에서 「새로 생기는 경고」 와 요구 SDK 를
   본다.
2. `pubspec.yaml` 의 `ref:` 를 새 tag 로 고친다.
3. `fvm flutter pub get`
4. `pubspec.yaml` 과 `pubspec.lock` 을 함께 커밋한다 — `ref:` 만 바꾸고 lock 을
   그대로 두면 `fvm flutter pub get --enforce-lockfile` 이 실패한다.
5. `fvm flutter analyze` · `fvm dart analyze` 로 새 진단을 본다.
6. `fvm dart fix --apply` 로 고칠 수 있는 것을 고치고, 남은 것은 손으로 고친다.
7. IDE 의 Analysis Server 를 재시작한다.

### 테스트 작성 규칙

- generator provider 를 override 하는 `ProviderScope` 는 `await tester.pumpWidget(ProviderScope(...))` 처럼 **pumpWidget 의 직접 인자**로 넘긴다.
  - helper 가 `ProviderScope` 위젯을 반환하거나 다른 위젯으로 감싸면 규칙이 root scope 로 보지 않아 `scoped_providers_should_specify_dependencies` 가 난다 → helper 는 `WidgetTester` 를 받아 직접 pump 한다 (예: `Future<void> _pumpApp(WidgetTester tester, {...})`).
- fake Notifier 에 public 카운터 · 기록 필드 · getter 를 두지 않는다 (`avoid_public_notifier_properties`).
  - 호출 기록은 생성자로 받은 **외부 recorder** 객체에 남기고, 테스트는 recorder 를 단언한다.

### 새 코드를 쓸 때의 규칙

1. **Notifier 는 불변 state 만 노출한다.**
   - public 필드 · getter 를 두지 말고 값을 `state` 에 담는다.
   - 값이 여러 개면 record 나 freezed 값 객체로 묶고, 파생값은 notifier 밖 순수 함수 · extension 으로 뺀다.
   - 킷의 `TermsState` 가 그 예다 — 약관 동의 스냅샷 JSON 은 `buildAcceptanceSnapshotJson()` 이 만들고, `lastReloadedUid` 는 `ref.read(termsProvider).lastReloadedUid` 로 읽는다.
2. **provider 는 `Listenable` 같은 가변 객체를 값으로 반환하지 않는다.**
   - 필요하면 **소비하는 쪽**이 만들어 소유하고 `ref.listen` 으로 값을 받아 올린다 — 그 객체는 소비자의 구현 세부이고, 정리(`ref.onDispose`)도 소비자 책임이다.
   - `AuthRefresh` notifier 는 인증 상태를 불변 state 로만 내고, GoRouter 가 요구하는 `Listenable` 은 `appRouter` 의 `RouterRefreshListenable` 이 만들어 소유한다.

킷 코드(lib · test · tool · bin)에는 riverpod_lint 무시 주석이 없다.

### 문제 해결

- riverpod_lint 진단이 보이지 않는다:
  - 3.50 보다 낮은 Flutter 의 `flutter analyze` 로 보고 있다 → `fvm dart analyze` 로 본다.
  - 출력에 `An error occurred while executing an analyzer plugin:` 이 있다 →
    pub.dev 에 닿는지 네트워크를 확인하고 다시 분석한다.
  - 끄는 설정이 듣지 않는다 → `plugins:` 의 `riverpod_lint:` 아래에 `version`
    을 적었는지 본다.
- Analysis Server 를 재시작해도 plugin 준비가 계속 실패하면 woody_lints README 의
  「문제 해결」 을 본다 — <https://github.com/woodkill/woody_lints#문제-해결>.

### 되돌리기

- 끈 줄(`linter: rules:` 의 `<규칙>: false` · `diagnostics:` 아래 줄 · 무시 주석)을 지우면 다시 켜진다.
  - `plugins:` 블록을 통째로 지우면 프리셋의 plugin 선언으로 돌아간다.
- 판을 되돌리려면 `pubspec.yaml` 의 `ref:` 를 전 tag 로 고치고
  `fvm flutter pub get` 을 한 뒤 `pubspec.yaml` 과 `pubspec.lock` 을 함께
  커밋한다.

## Git Hooks 활성화 (선택)

실제 Firebase 키가 저장소에 커밋되지 않게 커밋 때마다 검사하고 싶을 때 켠다. 켜지
않아도 빌드 · 시험에는 영향이 없다.

hook(`scripts/git-hooks/pre-commit`)은 커밋할 때 stage 된 파일에 가드 넷을 돌린다.
- 1 ~ 3 은 **실제 Firebase 키가 저장소에 커밋되는 것을 막는다** — 아래 설정 파일은 자리표시 값으로 tracked 되어 있어, 실제 키로 다시 만든 파일이 그대로 커밋 대상이 되기 때문이다.
- 4 는 코드 주석의 phase 참조 · `TODO` 주석 검사로, 킷 유지보수자 저장소에서만 돈다 — 킷 사용자 저장소에서는 `[SKIP]` 을 출력하고 커밋을 막지 않는다(규칙과 예시: [유지보수자 문서](maintainer/code-comment-refs.md)).

| 가드 | 대상 | 막는 조건 |
|------|------|-----------|
| 1 | `lib/core/firebase/firebase_options_{dev,stg,prod}.dart` | index 내용에 FlutterFire CLI 생성 마커가 있음 |
| 2 | `android/app/src/{stg,prod}/google-services.json` | Google API 키 접두사가 있거나 placeholder `project_number` 가 사라짐 |
| 3 | `ios/config/dev/GoogleService-Info.plist` · `ios/config/stg/GoogleService-Info.plist` · `ios/config/prod/GoogleService-Info.plist` | Google API 키 접두사가 있거나 placeholder `GCM_SENDER_ID` 가 사라짐 |
| 4 | 코드 주석의 phase 참조 · `TODO` 주석 | 킷 유지보수자 저장소에서만 검사 — 킷 사용자 저장소에서는 건너뜀 |

**켜기** (clone 직후 1회):

```bash
# scripts/git-hooks/pre-commit 을 .git/hooks/pre-commit 으로 symlink.
# .git/hooks/ 디렉토리 자체는 git tracked 불가 — scripts/git-hooks/pre-commit
# 만 tracked 상태로 두고 symlink 로 활성화한다.
ln -s ../../scripts/git-hooks/pre-commit .git/hooks/pre-commit
chmod +x .git/hooks/pre-commit
```

이후 커밋할 때마다 hook 이 돈다.
- 가드 1 ~ 3 에 걸리면 커밋이 막히고, 걸린 파일과 해제 절차(`git restore --staged` → `git update-index --skip-worktree`)가 함께 출력된다.
- 자리표시 파일 자체를 일부러 고치려면 자리표시 값을 남긴 채 실제 키만 지우고 커밋한다.

**끄기:** `rm .git/hooks/pre-commit`.

> ⚠ hook 은 **dart format · analyze · test 를 돌리지 않는다** — 커밋 전 `fvm dart format --output=none --set-exit-if-changed lib test bin tool` 를 따로 돌린다(나머지 검사는 [테스트 돌리기](#테스트-돌리기)).

## Flutter SDK 상향 (FVM)

**내 프로젝트의 Flutter 를 올릴 때** 보는 절이다 — 절차 · 도구가 자동으로 고치는
파일 · 함정을 정리한다. 킷의 지금 Flutter 는 **3.50.4(Dart 3.14.4)** 다.

### ① 버전 pin 의 진실원

| 대상 | 값 | 비고 |
|---|---|---|
| `.fvmrc` | `{"flutter": "3.50.4"}` | **유일한 추적 pin.** 여기만 바꾸면 된다 |
| `.fvm/flutter_sdk` | `~/fvm/versions/<버전>` 심볼릭 링크 | 추적하지 않는다 |
| `.vscode/settings.json` | `"dart.flutterSdkPath": ".fvm/flutter_sdk"` | **심볼릭 링크 경로로 고정** |
| `.mcp.json` dart 서버 | `.fvm/flutter_sdk/bin/dart` | 링크를 따라가므로 수정 불필요 |

- `fvm use <버전>` 은 `.vscode/settings.json` 을 `.fvm/versions/<버전>` 같은 **버전 박힌 경로**로 바꿔 버린다.
  - 그대로 커밋하면 다음 상향마다 이 파일이 또 바뀐다 → **`git checkout -- .vscode/settings.json` 으로 되돌린다.**
- `fvm use` 뒤 dart MCP 서버 · IDE 의 Analysis Server 는 옛 SDK 프로세스를 물고
  있을 수 있다 → 세션/IDE 재시작을 권한다.

### ② 상향 절차

1. **같은 HEAD 에서 현재 SDK 기준선을 먼저 잰다** — `pub get` → `build_runner` → `flutter analyze` → `dart analyze` → `dart format --output=none --set-exit-if-changed lib test bin tool` → **전체 test**.
   - 이 수치가 유일한 비교 기준이다.
   - 여기서 이미 실패가 있으면 상향하지 말고 그것부터 해결한다.
2. **iOS 네이티브 SDK 의 고정 상태를 먼저 확인한다** — 두 `Package.resolved` 가
   같은 내용인지(`cmp -s`) 보고, 상향 뒤 그대로인지 대조할 기준으로 삼는다
   (「iOS 의존성 관리 (SPM)」 ②).
3. `fvm install <버전> --skip-pub-get` → `fvm use <버전> --skip-pub-get`
4. `.vscode/settings.json` 복원 · `fvm flutter --version --machine` 으로
   framework/dart 버전 확인
5. `fvm flutter pub get` — **`pub upgrade` 는 쓰지 않는다.** 원인 분리가 깨진다
   (SDK 변화와 패키지 변화가 섞여 실패 원인을 좁힐 수 없게 된다)
6. `fvm dart run build_runner build --delete-conflicting-outputs`
7. `fvm flutter analyze` **그리고** `fvm dart analyze` — 둘 다 `No issues found!` 인지 본다.
   `dart analyze` 는 info 진단이 있어도 종료 코드가 0 이므로 출력 줄로 판정한다
   (「정적 분석」 절 참고)
8. `fvm dart format --output=none --set-exit-if-changed lib test bin tool`
9. 전체 `fvm flutter test` — 기준선과 pass/skip/fail 수를 비교
10. iOS `fvm flutter build ios --no-codesign --flavor dev
    --dart-define-from-file=config/dev.json` · Android `fvm flutter build apk
    --debug --flavor dev --dart-define-from-file=config/dev.json`
11. 실기기 smoke — 기동 · 대표 provider 로그인 · 콜드 재기동 세션 복원

### ③ 도구가 자동으로 고치는 tracked 파일 (되돌리지 말고 함께 커밋)

3.41.9 → 3.47.5 에서 실제로 바뀐 것은 다음 3개다.
- **손으로 되돌려도 다음 `pub get` · 빌드에서 다시 생긴다.**

| 파일 | 원인 | 실제 diff |
|---|---|---|
| `analysis_options.yaml` | 3.47 `AnalysisOptionsMigration`(`flutter pub get` 이 호출) | `analyzer.exclude` 에 `build/**` · `android/**` · `ios/**` · `web/**` · `windows/**` · `macos/**` · `linux/**` **7줄 append**(+7/-0, 기존 주석 보존). stdout 에 `Upgrading analysis_options.yaml …` |
| `android/gradle.properties` | 3.47 `DisableBuiltInKotlin` · `DisableNewDsl` migrator(**모든 Android 빌드 직전** 실행) | `android.builtInKotlin=false` · `android.newDsl=false` + 각 설명 주석 **4줄 append** |
| `pubspec.lock` | SDK 가 고정하는 pub 핀 변화 | 직접 의존성은 `test` · `intl` 둘뿐, transitive 5건(`matcher` · `meta` · `test_api` · `test_core` · `vector_math`). codegen 스택은 불변 |

3.47.5 → 3.50.4 에서는 2개가 바뀐다.

| 파일 | 원인 | 실제 diff |
|---|---|---|
| `lib/l10n/generated/app_localizations.dart` | `gen-l10n` 템플릿 변화(`flutter pub get` 이 호출) | 번역 대리자 세 줄이 `...GlobalMaterialLocalizations.delegates,` 한 줄이 된다 |
| `pubspec.lock` | SDK 가 고정하는 pub 핀 변화 | 직접 의존성은 `test` 하나, transitive 4건(`clock` · `stack_trace` · `test_api` · `test_core`) |

- `lib/l10n/generated/*.dart`(tracked) 는 SDK 템플릿이 바뀌면 재생성된다 — 재생성되면 함께 커밋한다.
- SPM 통합은 **이미 적용돼 있다.**
  - `ios/Runner.xcodeproj/project.pbxproj` · `ios/Runner.xcodeproj/xcshareddata/xcschemes/*.xcscheme` · `Package.resolved` 가 바뀌면 **diff 를 읽고 원인을 확인한다** — 도구의 새 migration, 아직 빌드한 적 없는 scheme 의 첫 빌드, 또는 **SPM 미지원 플러그인의 유입**(「iOS 의존성 관리 (SPM)」 ④) 셋 중 하나다.

### ④ iOS Swift Package Manager — 기본값(on)을 그대로 쓴다

- `pubspec.yaml` 에 SPM 스위치 키를 **두지 않는다.**
  - Flutter 3.44+ 는 SPM 이 기본 on 이고 `flutter create` 산출물에도 그 키가 없다 — 킷은 표준 모양을 따른다.
- **실효 증거 3종**(설정값이 아니라 결과로 판정한다): `project.pbxproj` 의
  `FlutterGeneratedPluginSwiftPackage` 참조 ≥ 1 · `ios/Flutter/ephemeral/Packages`
  존재 · `ios/Podfile` 부재.
- 해석 우선순위는 **pubspec `flutter: config:` → 전역 `flutter config` → 환경변수** 다.
  - `flutter config --list` 는 전역 설정이라 이 프로젝트의 판정 근거가 못 된다.
- 옛 키 `disable-swift-package-manager: true` 는 3.47 이상에서 **manifest 오류**다.
- iOS 네이티브 의존성의 운영(버전 고정 · 새 플러그인 확인 · 배포 타겟 · 미지원
  플러그인 증상)은 **「iOS 의존성 관리 (SPM)」**(`#ios-의존성-관리-spm`) 절에 있다.

### ⑤ Android 빌드 도구 — 지금 값과 정상 출력

Flutter 를 올렸거나 킷 업데이트를 merge 한 뒤 Android 빌드 로그에서 경고 · 오류를
볼 때 이 항목을 본다. 어떤 출력이 정상인지와 지우면 안 되는 줄을 적는다.

**지금 값**

| 항목 | 킷 값 | 어디에 있나 | 3.50.4 오류 하한 | 3.50.4 경고 하한 |
|---|---|---|---|---|
| Gradle | `9.5.0` | `android/gradle/wrapper/gradle-wrapper.properties` 의 `distributionUrl` | 9.3.1 | 9.5.0 |
| Android Gradle Plugin (AGP) | `9.3.3` | `android/settings.gradle.kts` 의 `id("com.android.application")` | 9.1.1 | 9.3.1 |
| Kotlin Gradle Plugin (KGP) | `2.4.20` | `android/settings.gradle.kts` 의 `id("org.jetbrains.kotlin.android")` | 2.4.10 | 2.4.20 |
| google-services Gradle 플러그인 | `4.5.0` | `android/settings.gradle.kts` 의 `id("com.google.gms.google-services")` | 없음 | 없음 |
| Crashlytics Gradle 플러그인 | `3.0.8` | `android/settings.gradle.kts` 의 `id("com.google.firebase.crashlytics")` | 없음 | 없음 |

- Flutter 는 Gradle · AGP 가 오류 하한보다 낮으면 빌드를 멈추고, 경고 하한보다 낮으면 지원 종료 경고를 낸다.
  - KGP 하한은 앱이 내장 Kotlin 을 쓰지 않을 때만 검사한다. 킷은 내장 Kotlin 을 쓴다.
  - 킷 값은 셋 모두 경고 하한 이상이다.

**정상 출력**

- 지원 종료 경고(`Warning: Flutter support for your project's … will soon be dropped`)는
  나오지 않는다.
- Kotlin Gradle Plugin 적용 경고(`WARNING: Your app uses the following plugins that apply Kotlin Gradle Plugin (KGP): …`)도 나오지 않는다.
  - 이 줄이 보이면 목록에 적힌 플러그인이 아직 내장 Kotlin 으로 옮기지 않은 것이다.
  - 빌드를 멈추지는 않는다 — 그 플러그인의 새 판이 있는지 본다.
- `--verbose` 를 붙인 release 빌드 로그에는 플러그인 소스에서 온 `w:` 줄이 여럿 보이는데 정상이다.

**지우지 말 것**

| 줄 | 파일 | 이유 |
|---|---|---|
| `android.builtInKotlin=true` | `android/gradle.properties` | 앱 모듈이 AGP 의 내장 Kotlin 을 쓴다. `false` 로 되돌리지 않는다 — 끄는 옵션은 AGP 10.0 에서 사라진다 |
| `android.newDsl=true` | `android/gradle.properties` | AGP 의 새 DSL 을 쓴다. 지우면 다음 Android 빌드 때 Flutter 도구가 `android.newDsl=false` 를 다시 넣는다 |
| `id("org.jetbrains.kotlin.android") version "2.4.20" apply false` | `android/settings.gradle.kts` | 내장 Kotlin 이 쓸 컴파일러 판을 정한다. 지우면 Flutter 가 함께 가져오는 판(3.50.4 는 2.4.10)으로 컴파일된다 |
| `resValues = true` | `android/app/build.gradle.kts` | AGP 9 는 리소스 값 기능이 기본으로 꺼져 있다. 지우면 그 아래 `resValue(...)` 7곳 때문에 설정 단계에서 빌드가 멈춘다(아래 「문제 해결」 첫 항목) |

Android 빌드 설비 계약 시험은 `android/app/build.gradle.kts` 에 Kotlin Gradle Plugin 적용 줄이
없음과 `android.builtInKotlin=true` · `android.newDsl=true` 를 고정한다.

**플러그인을 더할 때 — 새 DSL 검사**

새 DSL 에는 옛 variant API(`applicationVariants` 등)가 없다 — 앱이나 플러그인의 빌드 스크립트가 그 API 를 쓰면 Android 빌드가 멈춘다.
`fvm flutter pub get` 을 돌린 뒤 저장소 루트에서 찾는다.

```bash
OLD='applicationVariants|libraryVariants|testVariants|unitTestVariants|variantFilter|BaseExtension|AppExtension|BaseAppModuleExtension|TestedExtension|com\.android\.build\.gradle\.(internal|api)|versionCodeOverride|outputFileName'
SCRIPTS=$({ echo android; jq -r '.plugins.android[] | select(.native_build) | "\(.path)android"' .flutter-plugins-dependencies; } \
  | while IFS= read -r d; do find "$d" -maxdepth 2 -type f \( -name '*.gradle' -o -name '*.gradle.kts' \); done)
printf '%s\n' "$SCRIPTS" | tr '\n' '\0' | xargs -0 grep -nE "$OLD" /dev/null | grep -vE ':[0-9]+:[[:space:]]*(//|\*|/\*)'
echo "읽은 빌드 스크립트: $(printf '%s\n' "$SCRIPTS" | grep -c .)개"
```

- 마지막 줄만 나오고 개수가 1 이상이면 옛 API 를 쓰는 곳이 없다.
  - 0개면 검사가 되지 않은 것이다.
- 파일 이름과 줄이 나오면 그 플러그인을 새 DSL 을 지원하는 판으로 올린다.
  - 내 앱의 스크립트면 `androidComponents` 로 옮긴다(https://docs.flutter.dev/release/breaking-changes/flutter-gradle-plugin-variant-api).
- 글자로 찾는 검사라 최종 판정은 Android 빌드다.

**확인 방법**

파일을 남기지 않는 한 줄로 본다(새 clone 처럼 `build/` 가 없어도 된다).

```bash
fvm flutter build apk --debug --flavor dev --dart-define-from-file=config/dev.json 2>&1 | grep -E 'will soon be dropped|WARNING: Your |✓ Built'
```

- `✓ Built` 줄 1개만 나오면 정상이다.
- `WARNING: Your ` 로 시작하는 줄이 보이면 위 「정상 출력」 의 둘째 항목을 본다.
- `will soon be dropped` 가 든 줄이 보이면 위 표의 값이 경고 하한 아래다.
- `✓ Built` 줄이 없으면 빌드가 실패한 것이다.
  - 같은 빌드 명령을 파이프 없이 다시 돌려 오류를 본다.

**문제 해결**

- `defaultConfig contains custom resource values, but the feature is disabled.` 로 설정 단계에서 빌드가 멈춘다 → `android/app/build.gradle.kts` 의 `android { buildFeatures { resValues = true } }` 가 빠졌다(merge 등).
  - 되살린다 — 그 아래 `resValue(...)` 7곳이 Facebook · Naver 값과 앱 이름(`app_name`) · 알림 색(`notification_color`)을 리소스로 넣는데, AGP 9 는 이 기능이 기본으로 꺼져 있다.
- 스크립트 컴파일 오류 `'var jvmTarget: String' is deprecated. Please migrate to the compilerOptions DSL.` → 옛 Kotlin 옵션 블록(`kotlinOptions { jvmTarget = … }`)이 들어왔다.
  - 지우고 `flutter {}` 앞에 `kotlin { compilerOptions { jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17 } }` 를 둔다.
- Android Studio 로 `android/` 를 열 때 AGP 9.3 을 지원하지 않는다는 안내가 나온다 →
  Android Studio 2026.1.2 이상으로 올린다.

### ⑥ iOS 환경 요구치

- 최소 deployment target: Flutter 3.50 은 **iOS 15.0** 이다.
  - 킷은 15.6 이라 여유가 있다.
- Xcode: **26.2 이상**이 필요하다.
  - Flutter 가 아니라 킷이 쓰는 Firebase iOS SDK 13 의 요구다 — 그보다 낮은 Xcode 는 이 SDK 의 패키지를 해석하지 못한다(https://firebase.google.com/support/release-notes/ios).
  - Xcode 27 대응 핫픽스(흰 화면 hang · iOS 27 실기기 디버깅 간헐 크래시)가 Flutter 3.47.4 · 3.47.5 에 들어 있다 — Flutter 를 그보다 낮은 판으로 내리지 않는다.
- 실기기 debug 실행은 **USB 연결이 필수**다(무선은 디버거 미부착 → JIT 불가).
- **CocoaPods 는 iOS 빌드에 필요하지 않다**(iOS 네이티브 의존성은 SPM 이 관리한다 — [iOS 의존성 관리 (SPM)](#ios-의존성-관리-spm)).
  - 이 킷에는 `macos/` 디렉터리가 없다.
  - `flutter doctor` 의 CocoaPods 항목은 **설치 여부와 무관하게 계속 표시된다** — Xcode 워크플로에 조건 없이 등록된 검사라 그렇다.

### ⑦ golden test — SDK 상향은 렌더를 바꾼다

- SDK 를 올리면 **golden 이 실패할 수 있다** — 엔진 래스터가 바뀌면 버튼 둥근 모서리 안티에일리어싱 같은 작은 차이가 생긴다.
  - 상향 전 같은 커밋의 기준선이 green 이면 원인은 SDK 쪽이다.
- 절차: **같은 HEAD 기준선이 green 인지 먼저 확인** → 실패 golden 의
  `failures/*_isolatedDiff.png` · `*_maskedDiff.png` 를 **눈으로 확인** → 그 뒤에만
  실패한 test 파일만 대상으로 `--update-goldens` → 전체 test 재실행 → 별도 `test:` 커밋.
- 일괄 `--update-goldens` 는 하지 않는다(진짜 회귀를 덮어쓴다).
- iOS 변형 `*_ios.png` 는 Apple Font License 때문에 **gitignore** 라 로컬에서만
  재생성된다 — git 으로 복원할 수 없으니 재생성 전 디렉터리 백업을 권한다.

### ⑧ `environment: sdk` 하한은 별개 작업이다

`pubspec.yaml` 의 `environment: sdk: ^3.11.1` 은 SDK 를 올릴 때 **함께 올리지 않는다.**
- Dart 3.13 포매터의 스타일 변경 중 상당수(import 섹션 분리 · 호출 체인 split · 파라미터 block formatting)는 **language version 3.13 이상에서만** 켜지기 때문에, 하한을 올리면 대량 재포맷과 언어 규칙 변화가 한꺼번에 들어온다.
- SDK 상향과 **분리해서** 별도 작업으로 다뤄라.

> 단, **language version 과 무관한** 포매터 수정은 하한을 안 올려도 적용된다.
> - 그래서 SDK 를 올리면 하한을 그대로 두어도 일부 파일이 재포맷될 수 있다 — 재포맷은 `style:` 커밋으로 따로 둔다.
> - `dart format --set-exit-if-changed` 를 analyze · test 와 동급 게이트로 두면(`.claude/rules/dart-format.md`) 이런 drift 가 누적되지 않는다.

### ⑨ web · 데스크톱 대상 — `pubspec.yaml` 에서 꺼 둔다

킷은 Android · iOS 앱만 만들므로 `pubspec.yaml` 의 `flutter: config:` 가 web · macOS · Linux · Windows 네 대상을 끈다.
- 그래서 `fvm flutter devices` 에는 Android · iOS 기기만 보이고, 기기를 지정하지 않은 `fvm flutter run` 도 web · 데스크톱용 Flutter 파일을 내려받지 않는다.
- `fvm flutter config --list` 는 전역 설정만 보여 이 네 줄을 반영하지 않는다 — 해석 우선순위는 ④ 다.

web 이나 데스크톱 대상을 쓰려면 `pubspec.yaml` 의 `flutter: config:` 에서 그 대상의 줄(예: `enable-web: false`)을 지운다.
- `test/infrastructure/pubspec_flutter_config_test.dart` 의 기대값(`_expectedFlutterConfig`)에서도 같은 줄을 지운다 — 지우지 않으면 그 시험이 실패한다.
- 네 줄을 모두 지우면 `config:` 줄도 지운다.
- 킷의 코드 · 설정 · 시험은 Android · iOS 만 다루므로, 그 대상의 플랫폼 디렉터리와 빌드 확인은 직접 한다.

## iOS 의존성 관리 (SPM)

**iOS 네이티브 의존성을 다룰 때** 보는 절이다 — 이 킷의 iOS 네이티브 의존성 관리자는
**Swift Package Manager(SPM)** 이고, 이 절은 개념 · 버전 고정 · 새 플러그인 사전
확인 · 배포 타겟 변경 절차를 정리한다.

### ① SPM 이 무엇이고 이 킷이 왜 SPM 인가

**Swift Package Manager(SPM)** 는 Apple 이 Swift 도구체인과 Xcode 에 내장한 의존성 관리자다.
- CocoaPods 가 하던 일(네이티브 SDK 선언 · 버전 해석 · 내려받기 · Xcode 프로젝트 연결)을 **별도 도구 설치 없이** Xcode 와 Flutter 도구가 직접 수행한다.
- Flutter 3.44+ 는 SPM 이 **기본 on** 이고 `flutter create` 는 `ios/Podfile` 을 만들지 않는다 — 이 킷도 그 표준 모양(별도 스위치 없이 기본값)을 따른다.

| 항목 | CocoaPods | SPM (이 킷) |
|---|---|---|
| 의존성 선언 | `ios/Podfile` + 각 플러그인의 `<name>.podspec` | 각 플러그인의 `Package.swift` + Flutter 가 매 빌드마다 생성하는 `FlutterGeneratedPluginSwiftPackage` |
| 잠금 파일 | `ios/Podfile.lock` (1개) | `Package.resolved` (**2곳** — ② 참고) |
| 내려받은 산출물 | `ios/Pods/` · `ios/.symlinks/` (프로젝트 안, gitignored) | `build/ios/SourcePackages/checkouts/` (빌드 디렉터리 안, gitignored) |
| 설치 요구 | ruby gem `cocoapods` 를 개발자가 따로 설치 | **없다** — Xcode · Flutter 도구에 내장 |

**왜 SPM 인가 (공식 공지 2건):**

- Firebase 는 CocoaPods 로 **신규 버전 배포를 멈춘다**고 공지했다 — 배포를 멈춘 뒤의
  Firebase 새 판은 SPM 으로만 받는다
  (https://firebase.google.com/docs/ios/cocoapods-deprecation).
- CocoaPods 레지스트리는 영구 **read-only** 가 된다고 공지됐다 — 레지스트리가 읽기
  전용이 된 뒤에는 CocoaPods 로 새 SDK 판을 받을 수 없다
  (https://docs.flutter.dev/packages-and-plugins/swift-package-manager/for-app-developers).

**Flutter 가 「SPM 비활성화」 와 CocoaPods fallback 을 막는 시점은 미공개다.**
- 도구는 예고만 한다 — 아래 두 문장이 Flutter 3.50.4 소스의 원문이다.

- `Enabling Swift Package Manager will be required in a future version of Flutter.`
- `This will become an error in a future version of Flutter. Please contact the plugin maintainers to request Swift Package Manager adoption.`

- 특정 Flutter 버전 · 날짜를 추정해 계획을 세우지 않는다.
  - 위 두 예고에는 버전도 날짜도 없다.
- **범위:** SPM 은 `ios/` 에만 해당한다.
  - 이 킷은 모바일 전용이라 `macos/` 디렉터리가 없다.

### ② 네이티브 SDK 버전은 어디에 고정돼 있나

**진실원 표**

| 대상 | 값 | 비고 |
|---|---|---|
| `ios/Runner.xcworkspace/xcshareddata/swiftpm/Package.resolved` | 20개 핀의 `version` · `revision` | **빌드가 존중하는 쪽.** 실제 빌드가 `-workspace Runner.xcworkspace` 로 돌기 때문 |
| `ios/Runner.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved` | 위와 **바이트 동일**해야 한다 | Flutter 의 사전 해석(prefetch)이 이 컨테이너를 쓴다. 지우면 **핀을 무시한 최신값으로 자동 재생성**된다 |

- 두 파일 모두 tracked 다.
  - 한쪽만 추적하면 fresh clone 의 첫 빌드에서 다른 쪽이 최신값으로 생기고 `git status` 가 더러워진다.
- 같은지 확인: `cmp -s ios/Runner.xcworkspace/xcshareddata/swiftpm/Package.resolved ios/Runner.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved && echo SAME`
- **이 불변식은 `fvm flutter test` 가 지킨다** — 두 파일이 다르면 시험이 실패한다.
  - Xcode 는 **해석한 컨테이너 한쪽만** 갱신하므로(`.xcodeproj` 를 직접 열면 project 쪽, `Runner.xcworkspace` 를 열면 workspace 쪽) 한쪽만 바뀌는 것이 **정상 동작**이다.
  - 이 시험이 실패하면 아래 ⚠ 박스가 말하는 핀 drift 가 이미 시작된 것이다 — 의도한 쪽을 다른 쪽으로 복사해 같은 커밋에 담는다.

**Firebase · 소셜 로그인 SDK 의 현재 고정값** (Google 로그인 SDK 가 끌어오는 전이 의존 `appauth-ios` 도 함께 싣는다 · 표에 없는 핀은 해석 결과를 그대로 수용한다)

| Swift package identity | 고정 버전 | 비고 |
|---|---|---|
| `firebase-ios-sdk` | 13.3.0 | `firebase_core` 가 `exact` 로 고정 — 값을 손댈 필요가 없다 |
| `appauth-ios` | 3.1.0 | `GoogleSignIn-iOS` · `GTMAppAuth` 의 전이 의존 — 두 패키지가 `3.0.0 ..< 4.0.0` 을 요구해 핀이 유지된다 |
| `googlesignin-ios` | 10.1.0 | **명시 고정.** 그래프가 우연히 준 값이다 — 상향 시 `GoogleSignIn-iOS` 가 요구하는 AppAuth 범위와 함께 확인한다 |
| `facebook-ios-sdk` | 18.0.2 | 선언이 `"18.0.2" ..< "19.0.0"` 이라 고정하지 않으면 18.1.1 로 올라간다 |
| `line-sdk-ios-swift` | **5.17.0** | `flutter_line_sdk` 3.0.0 의 선언이 `from: "5.17.0"` 이라 고정하지 않으면 5.18 이상으로 올라간다 · 아래 경고 박스 참고 |
| `naveridlogin-sdk-ios-swift` | 5.2.1 | 선언이 `.upToNextMinor(from: "5.2.0")` |

**상향 절차** — 값 문자열만 고치는 편집이다.

1. 두 `Package.resolved` 에서 대상 핀의 `version` · `revision` **문자열만** 고친다.
2. 두 파일을 **같은 내용**으로 맞춘다(`cmp -s`).
3. `revision` 은 추측하지 말고 태그에서 얻는다 — annotated 태그는 **peeled sha** 를 쓴다.
   ```bash
   git ls-remote --tags <repo-url> | grep -E 'refs/tags/<tag>(\^\{\})?$'
   ```
   - `--refs` 를 붙이면 `^{}` 줄이 **버려져** annotated 태그에서 태그 객체 sha(틀린 값)를 집는다.
4. 재빌드한 뒤 실제 checkout 으로 확인한다.
   ```bash
   ls build/ios/SourcePackages/checkouts          # 디렉터리 이름을 먼저 확인
   git -C build/ios/SourcePackages/checkouts/<디렉터리> describe --tags
   ```
   - **디렉터리 이름은 identity 가 아니라 repo 이름이다.**
     - 위 표의 열 제목이 「Swift package identity」(소문자)라 헷갈리기 쉬운데, SPM 은 checkout 디렉터리를 저장소 URL 의 **마지막 경로 요소에서 `.git` 접미사를 뗀 이름**으로 만든다 (`https://github.com/google/GoogleUtilities.git` → `GoogleUtilities`).
     - 핀 20개 가운데 **대부분의 `location` 이 `.git` 으로 끝나므로 URL 의 마지막 경로 요소를 그대로 쓰면 안 된다** — `.git` 이 붙은 이름으로 `git -C` 를 걸면 `No such file or directory` 가 난다. 재현:
     ```bash
     R=ios/Runner.xcworkspace/xcshareddata/swiftpm/Package.resolved
     jq '.pins | length' "$R"                             # 20
     jq -r '.pins[].location' "$R" | grep -c '\.git$'      # .git 으로 끝나는 수
     ```
     identity(소문자)와도 20개 중 6개가 어긋난다 —
     `appauth-ios` → `AppAuth-iOS`, `googlesignin-ios` → `GoogleSignIn-iOS`,
     `googleappmeasurement` → `GoogleAppMeasurement`, `googledatatransport` →
     `GoogleDataTransport`, `googleutilities` → `GoogleUtilities`, `gtmappauth` →
     `GTMAppAuth`.
   - macOS 기본 APFS 는 대소문자를 무시하므로 소문자 identity 로도
     **통한다**. 대소문자 구분 볼륨이나 Linux CI 에서는
     `No such file or directory` 가 난다 — 그래서 `ls` 를 먼저 둔다.
5. 두 파일을 **같은 커밋**에 함께 담는다.

- FlutterFire 계열(`firebase_*` · `cloud_*`)은 `firebase_core` 가 네이티브 SDK 를 `exact` 로 고정하고 나머지는 하한(`from:`)만 적는다.
  - 그래서 **pub 패키지를 올리면 네이티브 SDK 가 따라 올라간다** — `Package.resolved` 는 손으로 고치지 않는다.

> ⚠ **`Package.resolved` 를 지우지 말고, Xcode 의 *Update to Latest Package Versions* 를 누르지 말 것.**
>
> 핀이 풀리면 위 표의 SDK 6개가 같은 조작 한 번에 함께 다시 해석된다.
> - `exact` 로 선언된 `firebase-ios-sdk` 는 값이 그대로다.
> - 범위로 선언된 4개(`googlesignin-ios` · `facebook-ios-sdk` · `line-sdk-ios-swift` · `naveridlogin-sdk-ios-swift`)는 각자 선언 범위 안에서, 전이 의존인 `appauth-ios` 는 그것을 쓰는 패키지가 요구하는 범위 안에서 다시 해석된다.
> - LINE 은 `flutter_line_sdk` 3.0.0 이 `from: "5.17.0"` 으로 선언하므로 **5.17.0** 을 벗어나 5.18 이상으로 올라간다.
>
> 지금 킷은 `flutter_line_sdk` 3.0.0(iOS 15.0 이상 · LineSDK 5.17 이상 요구)과 핀 **5.17.0** 을 함께 쓴다.
> - LINE 핀을 올리려면 위 「상향 절차」 를 따른다.

- **SPM 경로에서는 `firebase_app_check` 가 `RecaptchaEnterprise`(바이너리 XCFramework, `recaptcha-enterprise-mobile-sdk` 18.9.1)를 함께 링크한다** — CocoaPods 경로에는 없던 SDK 다.
  - 앱 크기 · privacy manifest · 심사 신고 대상 판단에 넣을 것.
- **`flutter clean` 은 SPM checkout(`build/ios/SourcePackages`)까지 지운다** — 다음 빌드가 수백 MB 를 다시 받아 수 분이 걸린다.
  - 캐시 문제를 풀려는 목적이라면 ⑥ 을 먼저 볼 것.

### ③ 새 플러그인을 넣기 전에 확인할 것

**(가) `Package.swift` 가 있는가** — native 코드를 가진 iOS 플러그인 전수 검사.

```bash
jq -r '.plugins.ios[] | select(.native_build) | "\(.name)\t\(.path)"' .flutter-plugins-dependencies \
  | while IFS=$'\t' read -r n p; do
      if [ -f "${p}ios/$n/Package.swift" ] || [ -f "${p}darwin/$n/Package.swift" ]; then
        echo "SPM-OK $n"; else echo "SPM-MISSING $n"; fi
    done | sort
```

- `select(.native_build)` 필터를 빼면 `path_provider_foundation` 같은 **Dart 전용
  플러그인**(`dartPluginClass` 만 있고 네이티브 패키지가 아예 없다)이 `SPM-MISSING` 으로
  오탐된다.
- `SPM-MISSING` 이 0줄인 것만으로 끝내지 말고 **대상 개수가 0 이 아닌지** 함께 본다 —
  0개를 검사하고 통과한 것과 구분되지 않는다.

**(나) 플러그인과 그 의존 SDK 의 `platforms` 하한을 대조한다.**

- 플러그인 `Package.swift` 의 `platforms: [.iOS(...)]` 와, 그 플러그인이 `.package(url:)` 로 끌어오는 SDK 의 같은 값을 비교한다.
  - **의존 SDK 의 하한이 더 높으면 SPM 이 타깃 그래프 구성 단계에서 빌드를 막는다.**
- 예: LineSDK 5.17.0 의 하한은 iOS 15.0 이고 `flutter_line_sdk` 3.0.0 의 `Package.swift` 도 15.0 이라 맞는다.
  - 플러그인 하한이 의존 SDK 하한보다 낮으면 이 불일치는 **앱의 배포 타겟을 올려도 해소되지 않는다** — Flutter 는 자기가 생성하는 패키지의 하한만 끌어올리고 플러그인 자신의 `Package.swift` 는 건드리지 않기 때문이다.

**(다) FlutterFire 계열은 요구하는 `firebase-ios-sdk` 판이 모두 같은지 본다.**

`fvm flutter pub get` 을 먼저 돌린 뒤 실행한다 — `.flutter-plugins-dependencies` 는
gitignored 생성물이라 fresh clone 에는 없다.

```bash
EXPECTED=$(jq -r '[.plugins.ios[] | select(.native_build)
                   | select(.name | startswith("firebase_") or startswith("cloud_"))]
                  | length' .flutter-plugins-dependencies)
jq -r '.plugins.ios[] | select(.native_build) | "\(.name)\t\(.path)"' .flutter-plugins-dependencies \
  | while IFS=$'\t' read -r n p; do
      f="${p}ios/$n/Package.swift"; [ -f "$f" ] || f="${p}darwin/$n/Package.swift"
      [ -f "$f" ] && sed -nE 's/^let firebaseSdkVersion: Version = "([0-9.]+)".*/\1/p; s/.*firebase-ios-sdk", *(from|exact): "([0-9.]+)".*/\2/p' "$f"
    done | sort | uniq -c
echo "기대 FlutterFire 플러그인 수: $EXPECTED"
```

- **합격 기준: 판이 적힌 줄이 정확히 1줄이고, 그 줄의 맨 앞 개수가 `$EXPECTED` 와 같다.**
  - 현재 킷의 실제 출력은 아래 2줄이다.
  ```
    10 13.3.0
  기대 FlutterFire 플러그인 수: 10
  ```
- **개수가 `$EXPECTED` 보다 작으면 합격이 아니다.**
  - 이 명령은 플러그인마다 `<path>ios/<name>/Package.swift` 와 `<path>darwin/<name>/Package.swift` **두 경로만** 본다.
  - 어느 쪽에도 없는 플러그인은 **조용히 건너뛴다** — 10개 중 3개만 읽혀도 출력은 여전히 1줄이라, 「1줄」 조건만으로는 **읽히지 않은 플러그인이 다른 값을 선언하고 있어도 통과한다.**
  - 이 명령의 존재 이유가 바로 그 값 불일치 검출이므로, 표본이 빠지면 검출력이 그만큼 조용히 줄어든다.
  - 그래서 「1줄」 과 「개수 = `$EXPECTED`」 를 **함께** 본다.
- **0줄이면 합격이 아니라 공허한 통과다** — 플러그인을 하나도 읽지 못한 것이다 (`pub get` 미실행, 또는 `.flutter-plugins-dependencies` 의 구조가 바뀌었다).
  - 그래서 `sort -u` 가 아니라 `sort | uniq -c` 로 **개수까지 함께** 본다.
  - 0줄은 위 개수 대조에도 걸리지만 원인이 다르므로 따로 적는다.
- `$EXPECTED` 는 `firebase_` · `cloud_` **접두사**로 센다.
  - 이 접두사를 쓰지 않는 FlutterFire 플러그인을 넣거나, 판을 다른 꼴로 적는 `firebase_*` 플러그인이 생기면 개수가 어긋난다 — 둘 다 **시끄럽게 실패하는 방향**이므로 그때 필터를 함께 고친다.
- **2줄 이상이면 판이 섞인 것이다.**
  - 킷이 쓰는 `firebase_core` 5.3.0 은 firebase-ios-sdk 를 `exact` 로 고정하고, 나머지 플러그인은 `from:` 으로 하한만 적는다.
  - 하한이 `firebase_core` 의 판보다 **높은** 플러그인이 있으면 **해석 단계에서 즉시 실패**한다.
  - 하한이 더 **낮은** 플러그인은 해석되지만 옛 판에 머문 것이다 — `pubspec.yaml` 에서 그 패키지를 올린다.
- ⚠ `grep -h 'firebaseSdkVersion' ~/.pub-cache/…/Package.swift | sort -u` 형태로 pub-cache 를 직접 훑지 말 것.
  - 패턴이 **선언 줄과 사용 줄 양쪽**에 매칭돼 정상 트리에서도 2줄이 나오고(정상 상태를 충돌로 오판한다), 해석되지 않은 옛 버전까지 함께 읽는다.

**최종 판정은 iOS 빌드다.**
- 위 세 검사는 사전 선별일 뿐이고, 전이 의존성의 하한 문제는 실제 빌드에서만 드러난다.

### ④ SPM 을 지원하지 않는 플러그인을 넣으면 생기는 일

Flutter 는 **에러가 아니라 경고**를 내고 CocoaPods 로 되돌아간다. 빌드 로그의 문구는
다음과 같다.

```
The following plugins do not support Swift Package Manager for ios: <플러그인 이름>
```

이어서 일어나는 일:

1. **`ios/Podfile` 이 조용히 재생성된다** — 그리고 **빌드는 성공할 수도 있다.**
   - 이것이 이 절이 존재하는 이유다(조용한 실패).
2. 도구가 되돌리는 xcconfig 는 **`ios/Flutter/Debug.xcconfig` · `ios/Flutter/Release.xcconfig` 두 개뿐**이다.
   - 나머지 flavor xcconfig 9개는 복구되지 않아 **flavor 빌드만 링크 에러**가 날 수 있다.
3. **`ios/Podfile` 이 없어야 한다는 시험이 실패한다** — `fvm flutter test` 가 이
   이유로 red 면 위 1·2 가 이미 벌어진 것이다.

**대응:** 그 플러그인의 SPM 지원 버전을 찾거나, 넣지 않는다.
- 재생성된 `ios/Podfile` 을 지우는 것만으로는 원인이 사라지지 않는다 — 다음 해석에서 다시 생긴다.

### ⑤ iOS 최소 배포 타겟을 바꾸려면

| 대상 | 값 | 비고 |
|---|---|---|
| `ios/Runner.xcodeproj/project.pbxproj` 의 `IPHONEOS_DEPLOYMENT_TARGET` | **12개** (현재 전부 15.6) | **유일한 진실원.** 12 build configuration 각각에 하나씩 있다 |

- Xcode 의 **PROJECT > Runner > Build Settings > iOS Deployment Target** 을 한 번 바꾸면 12개가 함께 바뀐다.
  - 손으로 고칠 때는 12개를 **전부 같은 값**으로 맞춘다 — `fvm flutter test` 가 「12개가 전부 같은 값」 을 강제한다.
- ⚠ **하한은 15.0 이다 — 그 아래로는 내릴 수 없다.**
  - 같은 test 가 「12개 일치」와 함께 **15.0 미만을 금지**한다(`_minSupportedIosTarget`).
  - 14.0 으로 내리려 하면 빌드가 아니라 `fvm flutter test` 가 먼저 red 가 된다.
  - 근거는 진실원의 복제가 아니라 **외부 의존이 부과하는 독립 제약**이다 —
    Flutter 3.50 이 지원하는 iOS 최소 버전이자 킷이 고정한 LineSDK 5.17.0 의
    `platforms` 하한이 둘 다 15.0 이다. 그래서 15.6 → 15.7 같은 정상 상향은
    그대로 통과한다.
  - 하한 자체를 올리거나 내리려면 test 의 `_minSupportedIosTarget` 과 이 bullet 을
    **함께** 고친다.
- Flutter 는 **빌드 때마다 이 값을 읽어** 자기가 생성하는 패키지의 `platforms` 를 끌어올린다.
  - CocoaPods 시절의 `post_install` 하한 보정 루프 같은 장치는 필요 없다.
- 의존 SDK 의 하한보다 **낮게** 내리면 SPM 이 빌드를 막는다(③ (나)).

### ⑥ 흔한 실수

SPM 빌드에서 **자주 겪는** 증상과, 킷이 **손으로 넣은 패치**의 취급을 적는다.

- **`project.pbxproj` 의 Crashlytics 업로드 단계는 upstream 템플릿에 없는 킷의 패치다.**
  - `flutterfire_cli` 1.3.2 가 생성하는 원본은 DerivedData 경로 한 줄을 무조건 대입하는데, Flutter 는 모든 iOS `xcodebuild` 호출에 `-clonedSourcePackagesDirPath <project>/build/ios/SourcePackages` 를 붙이므로 SPM checkout 은 **DerivedData 밑에 없다.**
  - 그래서 킷은 이 단계에 Flutter 경로를 먼저 보는 **probe 루프**와, 두 후보가 모두 없을 때 probe 한 경로를 찍으며 `exit 1` 하는 분기가 들어 있다.
  - ⚠ **알려진 제약 — Xcode 를 직접 열어 빌드하면 stale `build/ios/SourcePackages` 가 우선한다.**
    - probe 순서(Flutter 경로 먼저)는 `fvm flutter build` · `fvm flutter run` 경로에서만 옳다.
    - **Xcode IDE 빌드에는 `-clonedSourcePackagesDirPath` 가 붙지 않아** 권위 있는 checkout 은 DerivedData 쪽인데, 직전 `flutter build` 가 남긴 **오래된** `build/ios/SourcePackages` 가 있으면 후보 1이 먼저 히트해 **실제로 링크된 SDK 와 다른 버전의 업로드 스크립트**가 쓰인다.
    - 두 경로 모두 gitignored 빌드 산출물이라 버전이 갈라지는 것은 흔한 상태다.
    - `exit 1` 분기는 「둘 다 없음」만 막고 이 경우는 막지 못한다.
    - **순서를 자동으로 뒤집지 않는 이유:** 두 호출을 구분하는 build setting 이 없다.
      - `BUILD_DIR` 은 archive 가 아닐 때만 Flutter 가 덮어쓰고 (`flutter_tools/lib/src/ios/mac.dart:426-427`), `-clonedSourcePackagesDirPath` 는 archive 를 포함한 **모든** 호출에 붙는다(`:333-338` → `xcodeproj.dart:214-228`).
      - 「DerivedData 쪽 checkout 이 존재하면 그쪽 우선」 같은 조건은 Xcode 를 한 번이라도 연 머신에서 **`flutter build` 를 거꾸로 망가뜨린다** — 같은 결함을 방향만 바꿔 옮기는 셈이다.
    - **대신 어느 후보를 골랐는지 빌드 로그에 남긴다.**
      - 이 단계는 `note: Crashlytics upload script = <경로>` 를 출력한다.
      - Xcode 에서 직접 빌드한 뒤 심볼이 엉뚱해 보이면 이 줄의 경로를 확인하고, `build/ios/SourcePackages` 를 가리키고 있다면 그 디렉터리를 지운 뒤 다시 빌드한다(다음 `flutter build` 가 다시 받는다).
  - **수동으로 `fff configure` 를 돌리면 이 build phase 가 upstream 모양으로 재생성되어 패치가 조용히 사라진다.**
    - 돌린 뒤에는 이 build phase 의 diff 를 반드시 확인하고 복원할 것.
    - `scripts/firebase-configure.sh` 경로는 이 파일을 스냅샷·복원하므로 안전하다.
  - `fvm flutter test` 가 이 패치를 지킨다 — 패치가 사라지면 시험이 red 가 된다.
  - 빌드 로그에 `error: firebase-ios-sdk Crashlytics/run not found. Probed: …` 이 찍히면 두 후보 경로가 모두 없다는 뜻이다.
    - Xcode 의 build location 을 custom/relative 로 바꿔 `BUILD_ROOT` 에 `DerivedData` 문자열이 없는 머신에서 일어난다 — 한 번 `fvm flutter build ios` 를 돌려 `build/ios/SourcePackages` 를 채우거나, build location 을 기본값으로 되돌린다.
- **Flutter 나 네이티브 SDK 판을 바꾼 뒤 첫 빌드가 헤더 불일치로 실패한다** — 에러는 `A precompiled file has been changed since last built. Please run "flutter clean --include-xcode-workspace" to clear the cache.` 이고 직전 줄이 `File '…/FBSDKCoreKit.framework/Headers/….h' has been modified since the module file '…/SwiftExplicitPrecompiledModules/….pcm' was built` 다.
  - Xcode 의 explicit module 캐시(`.pcm`)가 **옛 버전 헤더로** 만들어져 있어서 그렇다.
  - 도구가 권하는 명령을 그대로 따르지 말고 **에러가 지목한 그 프로젝트의 DerivedData 디렉터리 하나만** 지운다.
    - 그 명령은 `build/ios/SourcePackages` (수백 MB)까지 함께 지운다.
    - checkout 은 DerivedData 밑에 없다 — Flutter 가 `-clonedSourcePackagesDirPath build/ios/SourcePackages` 를 붙이기 때문이다.
- **`Xcode build done` 은 성공 마커가 아니다** — `** BUILD FAILED **` 로 끝난 로그에도 `Xcode build done. 84.1s` 가 찍힌다(Flutter 가 경과 시간 status 를 성패와 무관하게 닫는다).
  - 빌드 성패는 **`✓ Built` 와 종료 코드**로 판정한다.

## 테스트 돌리기

코드를 바꾼 뒤 · 커밋 전 · 킷 새 판을 받은 뒤에 돌린다.
- 명령은 저장소 루트에서 실행한다.

- **앱 전체 시험:** `fvm flutter test`.
  - 생성 코드(`*.g.dart` · `*.freezed.dart`)가 없으면(clone 직후 등) 먼저 `fvm dart run build_runner build --delete-conflicting-outputs` 를 돌린다.
- **Cloud Functions 시험:** `cd functions && pnpm test`.
- **golden 이 실패하면:** `failures/` 의 비교 이미지를 보고, 의도한 변화일 때만 실패한 golden 시험 파일 하나를 대상으로 `fvm flutter test --update-goldens <파일>` 로 기준 이미지를 다시 만든다.
  - 모든 시험에 한꺼번에 `--update-goldens` 를 쓰지 않는다.
- **커밋 전 검사:** format 검사 · `fvm flutter analyze` · `fvm dart analyze` ·
  `fvm flutter test` 넷이 오류 없이 끝나야 한다.

자세한 것(디렉터리 구조 · 이름 짓기 · 기능을 바꾸거나 지울 때 시험 다루기 · macOS 의
iOS 변형 golden)은 [테스트 안내](../test/README.md) 에 있다.

## 알아 둘 동작

앱 사용자가 로그인 · 계정 화면과 시스템 바, 앱 재설치 · 새 폰 복원 뒤에 보게 되는 동작을 짧게 모은다. 항목 끝의 「바꾸려면」 이 고칠 파일이다.

**로그인 화면.**
- 켠 소셜 로그인 수단의 버튼이 위에서부터 놓이고(수단이 적어도 위 정렬 그대로다), 그 아래 「또는」 구분선 · 「이메일로 계속」 · 가입 링크가 있다.
- 로그인 화면에는 이메일 입력 칸이 없다 — 「이메일로 계속」 이 이메일 로그인 화면(`/login/email`)을 열고, 가입 링크가 이메일 가입 화면(`/signup`)을 연다.
- 게스트가 로그인이 필요한 동작을 누르면 같은 버튼과 「이메일로 계속」 이 든 로그인 권유 시트가 뜬다.
- Kill Switch 로 숨긴 수단은 두 곳 모두에 없다([Kill Switch 로 로그인 수단 막기](#kill-switch-로-로그인-수단-막기)).
- 바꾸려면: `lib/features/auth/presentation/login_screen.dart` · `lib/features/auth/presentation/email_login_screen.dart` · `lib/features/auth/presentation/_widgets/login_prompt_sheet.dart` · 「이메일로 계속」 버튼 `lib/features/auth/presentation/_widgets/email_auth_cta.dart`(로그인 화면과 시트가 함께 쓴다).

**같은 이메일로 다른 수단 로그인.**
- 이미 가입한 이메일로 다른 소셜 수단 로그인을 하면 새 계정이 생기지 않고 안내 시트가 뜬다.
- 시트는 그 이메일이 가입한 수단의 이름과 그 수단의 버튼 하나를 보인다.
- 버튼을 누르면 기존 수단으로 로그인한다(1단계).
- 처음 누른 수단의 로그인 정보가 남아 있고 시트의 수단이 Google · Apple · Facebook 이면, 같은 버튼이 처음 누른 수단도 그 계정에 연결하고 안내 없이 홈으로 간다.
  - 예를 들어 처음 누른 수단이 Google 이거나 iPhone 에서 추적 허용(ATT)을 하지 않은 Facebook 이면 그 로그인 정보가 남는다.
  - 로그인한 계정의 이메일이 처음 누른 수단의 이메일과 다르면(다른 Apple ID · Google 계정을 고르면) 연결하지 않는다.
- 연결하지 않았거나 연결이 실패했으면 홈에 「{수단} 계정으로 로그인했습니다. 다른 로그인 수단은 설정 > 내 계정 > 계정 연결에서 추가할 수 있습니다.」 가 잠깐 뜨고, 다른 수단은 그 뒤 계정 정보 화면의 「계정 연결」 에서 연결한다(2단계).
- 시트를 닫거나 로그인이 실패하면 계정 상태는 바뀌지 않는다.
- 바꾸려면: `lib/features/auth/presentation/_widgets/account_linking_sheet.dart` · 문구 ARB `errorAccountExistsWithProvider` · `accountLinkingSignInThenLinkHint`.

**계정 연결.**
- 설정 → 계정 정보 화면의 「계정 연결」 에 아직 붙이지 않은 수단의 버튼이 있다.
- 누르면 그 수단으로 로그인해 지금 계정에 붙인다.
- 그 수단 계정이 이미 다른 앱 계정에 묶여 있으면 「이 로그인 정보는 이미 다른 계정에 연결되어 있습니다. 기존 연결을 해제한 뒤 다시 시도해 주세요.」 가 뜬다.
- 바꾸려면: `lib/features/settings/presentation/_widgets/account_linking_section.dart` · 화면 `lib/features/settings/presentation/account_screen.dart`.

**연결 해제.**
- 계정 정보 화면 「연결된 계정」 의 수단 이름 가운데 밑줄이 있는 이름이 해제 버튼이다.
- 가입한 수단과 하나 남은 로그인 수단은 해제할 수 없다 — 가입 수단을 없애는 방법은 회원탈퇴뿐이다.
- 이름을 누르면 확인 창이 뜨고, 「해제」 를 누르면 그 수단 쪽 앱 연결을 먼저 끊은 뒤(아래 「로그인 수단 쪽 연결 끊기」) 계정에서 뗀다.
- 이메일/비밀번호는 해제하면 앱에서 다시 붙이는 버튼이 없다.

- **해제한 뒤 같은 수단으로 다시 로그인하면:** 결과는 그 수단이 알려 주는 이메일로 갈린다.
  - 해제해도 계정의 이메일은 남기 때문이다.
  - 이메일이 남은 계정의 이메일과 같으면 새 계정 없이 위 「같은 이메일로 다른 수단 로그인」 의 안내 시트가 뜬다 — 해제했던 수단은 그 절의 조건에 맞을 때만 시트 버튼이 다시 연결하고, 아니면 「계정 연결」 에서 다시 연결한다.
  - 이메일이 다르거나 없으면 그 수단으로 가입한 새 계정이 생기고, 그 수단은 새 계정에 묶여 원래 계정에서 다시 연결할 수 없다 — 다시 연결하려면 새 계정으로 로그인해 회원탈퇴한 뒤 원래 계정에서 연결한다.
  - 해제한 수단과 계정을 완전히 떼는 방법은 회원탈퇴뿐이다.
- 바꾸려면: 해제할 수 있는지 정하는 규칙은 `lib/features/settings/application/unlink_eligibility.dart` 한 곳이다.

**로그인 수단 쪽 연결 끊기.**
- 연결 해제와 회원탈퇴는 앱 계정뿐 아니라 로그인 수단 쪽 앱 연결(사용자가 이 앱에 준 권한)도 끊는다.
- 카카오 · Facebook 은 서버가 로그인 없이 끊고, Google · Apple · 네이버 · 라인은 그 수단으로 한 번 로그인해 끊는다.
- 카카오는 끊을 때 앱 계정과 카카오 계정의 묶음도 지우므로, 같은 카카오 계정을 다른 앱 계정에 다시 연결할 수 있다.
- 사용자가 로그인 수단 쪽에서 먼저 연결을 끊었다는 알림은 받지 않는다 — 그때 앱의 데이터는 그대로 남는다.
- iOS 에서 Facebook 제한된 로그인(Limited Login)으로 들어온 사용자는 Facebook 끊기가 실패할 수 있다 — 그 행을 건너뛰고 Facebook 설정에서 이 앱을 직접 해제하라는 안내가 뜬다.
- 바꾸려면: 끊을 수단 목록은 `lib/features/settings/data/disconnect/disconnect_steps.dart`(수단마다 한 줄)다.

**회원탈퇴.**
- 계정 정보 화면의 「회원탈퇴」 → 경고 세 줄(영구 삭제 · 복구 불가 · 다시 가입하려면 새로 등록) → 확인 칸에 「탈퇴」 를 그대로 입력해야 확인 버튼이 켜진다.
- 끊을 로그인 수단 연결이 있으면 탈퇴 진행 화면에서 수단마다 연결을 끊는다 — 서버가 끊는 행은 저절로 끊기고, 로그인이 필요한 행은 한 번에 하나씩 로그인을 기다린다.
- 어떤 행이든 건너뛸 수 있고(건너뛴 수단은 그 수단의 계정 설정에서 직접 해제하라는 안내가 붙는다), 모든 행이 끝나야 「탈퇴」 가 켜진다.
- 서버는 마지막 로그인 뒤 5분 안에만 계정을 지운다 — 지났으면 다시 로그인하라고 한다.

- **지워지는 것:** Firebase Auth 계정 · `users/{uid}` 문서 · 기기 알림 토큰(`users/{uid}/fcmTokens`) · Storage 의 `users/{uid}/` 아래 파일 · 앱 계정과 카카오 · 네이버 · 라인 계정의 묶음 기록 · 호출 횟수 제한 기록 가운데 이 계정 uid 로 센 것.
  - 지운 계정은 되살릴 수 없다.
- **남는 것:** 호출 횟수 제한 기록 가운데 탈퇴 · 단건 삭제 때 지우지 않는 것과 삭제 뒤 다시 생긴 것(아래 표의 「그 밖」) · 건너뛴 수단 쪽 앱 연결.
  - 기록에는 호출 수 · 창 시작 · 만료 시각만 있고, 앱은 읽을 수 없다.
  - 만료 시각은 그 함수의 제한 창이 끝나는 시각이다 — 창 길이는 각 함수 파일의 `*_WINDOW_SEC` 다.
  - TTL 정책을 켜지 않으면 기한 없이 남는다 — 켜는 법은 [호출 횟수 제한 기록 정리](#호출-횟수-제한-기록-정리) 다.

| 기록 | 문서 ID 에 든 것 | 탈퇴 · 단건 삭제 때 | 그 밖 |
|---|---|---|---|
| uid 축 (4종) | 계정 uid | 지움 | 삭제 뒤 다시 생긴 것은 만료 뒤 TTL |
| IP 축 (2종) | 접속 IP 해시 | - | 만료 뒤 TTL |
| 이메일 축 (2종) | 이메일 해시 | - | 만료 뒤 TTL |

- **지우는 길마다 정리는 아래와 같다.**
  - 정리는 계정 삭제 정리 함수 `cleanupDeletedAccount` 가 Auth 계정 삭제 이벤트를 받아 위 「지워지는 것」 에서 Auth 계정을 뺀 나머지를 지우는 일이다.

| 지우는 길 | 정리 |
|---|---|
| 앱의 「회원탈퇴」 | 서버 탈퇴 함수가 지우고, 계정 삭제 정리 함수가 한 번 더 돌아도 결과는 같다 |
| Firebase 콘솔 · Admin SDK 단건 삭제(`deleteUser`) | 계정 삭제 정리 함수가 지운다 |
| Admin SDK 일괄 삭제(`deleteUsers`) | 정리하지 않는다 — 삭제 이벤트가 나지 않는다 |
| 익명 계정 자동 정리 | 삭제 이벤트를 내는지 공식 문서가 말하지 않는다 — [익명 계정 정리](#익명-계정-정리) |

공식 문서 「Trigger a function on user deletion」(<https://firebase.google.com/docs/functions/1st-gen/auth-events>):

> "Deleting multiple users at once using the Firebase Admin SDK (for example, `admin.auth().deleteUsers([uid1, uid2])` in Node.js) doesn't fire user deletion events, so event handlers set up using `functions.auth.user().onDelete()` *will not be triggered*."

- **계정은 앱의 「회원탈퇴」 나 같은 단계를 도는 도구로 지운다.**
  - 일괄 삭제를 쓰는 운영자 도구는 계정마다 단건 삭제를 부르거나, 정리 단계 함수 셋(`functions/src/auth/account_cleanup_steps.ts`)과 uid 축 기록 삭제 함수 `deleteUidRateLimitDocs`(`functions/src/shared/rate_limit.ts`)를 차례로 부른다.
- **콘솔 · 단건 삭제 직후 정리 함수가 돌기까지 몇 초가 걸린다.**
  - 그 사이 같은 로그인 수단(Kakao · Naver · LINE)으로 로그인하면 지운 계정의 uid 로 다시 들어가고, 곧 정리 함수가 그 uid 의 데이터를 지운다.
  - 정리 함수는 로그인 수단 묶음 기록까지 지운다 — 그래서 다시 들어간 그 계정은 자동으로 정리되지 않고, 그 뒤 같은 수단의 다음 로그인은 새 계정이 된다. 지운 uid 의 계정이 Auth 에 다시 있으면 그 계정을 단건 삭제로 다시 지운다 — 정리 함수가 다시 돌아 그 uid 에 그 뒤 생긴 데이터까지 지운다.
- **정리 함수는 실패한 단계를 다시 시도하지 않는다.**
  - 단계가 실패하면 함수 로그에 `cleanup_deleted_account_` 로 시작하고 `_orphan` 으로 끝나는 이벤트가 남고, 남은 데이터는 그 uid 로 손으로 지운다.
  - 조직(Google Workspace) 계정으로 만든 프로젝트는 정리 함수의 실행 계정에 역할이 있어야 한다 — [조직 계정 프로젝트에서 함수 배포가 막히면](setup.md#조직-계정-프로젝트에서-함수-배포가-막히면).
- **정리 함수를 배포하기 전에 콘솔 · 단건 삭제로 지운 계정은 데이터가 그대로 남아 있다.**
  - Kakao · Naver · LINE 으로 가입했거나 그 수단을 연결한 계정은 그 수단으로 로그인하면 지운 계정의 uid 로 Auth 계정만 새로 생기고 남아 있던 데이터가 다시 붙으며, 다른 계정에 그 수단을 연결하면 거부된다.
  - 정리하려면 그 로그인 수단으로 로그인한 뒤 앱의 「회원탈퇴」 를 한다 — 다음 로그인부터는 새 계정으로 가입한다.
  - Google · Apple · Facebook · 이메일만 쓴 계정은 다시 로그인해도 지운 uid 로 돌아가지 않는다 — Google · Apple · Facebook 로그인은 새 uid 의 새 계정이 되고, 이메일 로그인은 실패하고, 다시 가입하면 새 uid 가 된다.
  - 이때 옛 uid 의 데이터는 남는다 — 그 uid 를 알면 정리 단계 함수 셋과 `deleteUidRateLimitDocs` 를 그 uid 로 부른다.

- 바꾸려면: 진행 화면 `lib/features/settings/presentation/withdrawal_disconnect_screen.dart` · 확인 단어 ARB `withdrawalConfirmFieldHint` · 경고 문구 ARB `withdrawalDialogBodyLine1` ~ `withdrawalDialogBodyLine3` · 서버의 삭제 범위 `functions/src/auth/delete_user_account.ts` · 정리 단계 `functions/src/auth/account_cleanup_steps.ts` · 계정 삭제 정리 함수 `functions/src/auth/cleanup_deleted_account.ts` — 사용자마다 데이터를 남기는 컬렉션을 더하면 정리 단계에 그 삭제를 더하고 두 함수가 모두 부르게 한다.
  - 운영자 도구는 단건 삭제(`deleteUser`)를 쓰면 정리 함수가 정리하고, 일괄 삭제(`deleteUsers`)를 쓰면 정리 단계 함수 셋과 `deleteUidRateLimitDocs` 를 직접 부른다.
  - 경고 문구는 앱이 서비스되는 곳의 법 요구에 맞는지 직접 확인한다.

**로그아웃.**
- 계정 정보 화면의 「로그아웃」 을 확인하면 「로그아웃 처리 중…」 오버레이가 화면을 덮고 입력을 막은 뒤 온보딩 화면으로 간다.
- 회원탈퇴도 서버 삭제가 끝나면 「탈퇴 처리 중…」 오버레이 뒤 온보딩으로 간다.
- 오버레이는 온보딩 화면이 뜨면 걷히고, 로그아웃이 오류로 끝나면 바로, 30초가 지나면 저절로 걷힌다.
- 로그아웃은 Google · Facebook · 카카오 · 네이버 · 라인 로그인 SDK 를 모두 해제한 뒤 Firebase 에서 로그아웃한다 — 하나가 실패해도 나머지는 계속한다.
- 이 기기의 알림 토큰 정리는 [FCM 알림](#fcm-알림) 의 「로그아웃 · 탈퇴」 다.
- 바꾸려면: 로그아웃 뒤 목적지는 `lib/core/router/app_router.dart` 의 온보딩 route 이고, 그 route 의 `builder` 가 `SessionEndingArrival`(`lib/features/auth/presentation/_widgets/session_ending_arrival.dart`)로 감싸여 있다.
- 목적지를 다른 화면으로 바꾸면 그 화면 route 의 `builder` 를 `SessionEndingArrival` 로 감싼다 — 감싸지 않으면 오버레이가 30초 동안 남고, 회원탈퇴 뒤에는 앱을 다시 시작할 때까지 「탈퇴」 버튼이 눌리지 않는다.

**가입 수단으로 로그인할 때 프로필 갱신.**
- 카카오 · 네이버 · 라인으로 가입한 계정이 같은 수단으로 다시 로그인하면 계정의 이름 · 사진을 그 수단의 지금 값으로 바꾼다 — 사용자가 그 수단 쪽에서 이름 · 사진을 지웠으면 앱에서도 비운다.
- 이메일은 그 수단이 주면 그 값으로 바꾸고, 주지 않으면 비우지 않는다.
- 연결한 다른 수단으로 로그인하면 아무것도 바꾸지 않는다.
- Apple 은 처음 가입할 때만 이름을 주므로, 앱이 가입할 때 그 이름을 계정 이름에 한 번 옮겨 둔다.
- 바꾸려면: `functions/src/auth/identity_index.ts` 의 `PROFILE_REFRESH_POLICY` 한 줄 — `"truth-of-source"`(기본 · 수단이 주지 않은 값은 비운다) 또는 `"preserve"`(수단이 주지 않은 값은 남긴다).
- 바꾼 뒤 [Cloud Functions 함수 더하기](#cloud-functions-함수-더하기) ⑥ 의 배포 스크립트로 함수를 다시 배포한다.

**네이버 프로필 조회.**
- 네이버 로그인 플러그인은 로그인이 끝나면 기기에서 곧바로 네이버 프로필 API 를 부른다 — 이 호출은 끌 수 없다.
- 앱은 그 결과에서 access token 만 쓰고 나머지 프로필은 버린다.
- 프로필 값은 서버가 그 토큰으로 네이버에 직접 확인한 값만 쓴다.
- 기기에 오는 항목은 네이버 개발자 센터의 동의 항목 설정이 정한다 — 쓰지 않는 항목은 동의 항목에서 켜지 않는다.

**시스템 바 · 화면 아래 여백.**
- Android 10 이상에서 앱이 내비게이션 바 뒤까지 그려진다(Android 15 이상은 OS 가 늘 그렇게 그린다).
- Android 9 이하는 내비게이션 바 뒤로 그리지 않고 아래 여백이 그대로다 — Flutter 의 이 기능이 Android 10 미만에서 동작하지 않는다.
- 상태 표시줄은 투명하고 그 뒤는 Android 버전과 무관하게 그려진다. 내비게이션 바 막은 Android 15 이상이면 OS 가 3버튼 내비게이션에 까는 반투명 막이다.
- Android 에서 AppBar 없는 화면의 상태 표시줄은 앱 기본값(투명 바탕 · 아이콘은 앱 바탕 `colorScheme.surface` 밝기의 반대)을 받는다.
  - AppBar 가 있는 화면은 AppBar 의 상태 표시줄 값을 쓴다.
  - 바탕이 다른 화면(예: 어두운 그림이 위까지 차는 화면)은 그 화면을 `AnnotatedRegion<SystemUiOverlayStyle>` 로 감싸 `statusBarColor` · `statusBarIconBrightness` 를 직접 정한다 — 화면 전체를 감싼 영역은 앱 기본값의 내비게이션 바 값까지 대신하므로, 아래 「내 화면에서 내비게이션 바 값을 바꾸려면」 의 세 필드도 함께 적는다.
  - `SystemChrome.setSystemUIOverlayStyle` 로 건 값은 다음 화면 그리기 때 앱 기본값에 덮인다 — 화면 값은 `AnnotatedRegion` 으로 둔다.
- Android 10 ~ 14 의 3버튼 내비게이션은 앱 기본값(라이트 흰색 · 다크 검정 반투명 · 대비 강제 켬 · 아이콘은 OS 밝기의 반대)이 Android 15 이상의 3버튼 막과 같은 모습으로 내비게이션 바를 칠한다.
  - 제스처 내비게이션(화면 양옆에 뒤로 가기 제스처 영역이 있는 방식)에서는 앱 기본값이 바 색을 투명으로 보낸다. 그래서 Android 10 ~ 14 에서도 Android 15 이상처럼 제스처 띠가 투명하고 화면이 띠 뒤까지 그려진다.
- Android 8 ~ 9 는 내비게이션 바 뒤로 그리지 않지만 그 바의 색 · 아이콘은 앱이 정한 값을 따른다.
- 내 화면의 아래 버튼 · 시트 · 목록 끝은 `SafeArea`(또는 `MediaQuery.paddingOf(context).bottom`)로 바 높이만큼 띄운다 — 띄우지 않으면 바에 가린다.
  - Android 10 ~ 14 에서도 두 값이 내비게이션 바 높이를 받는다.
- 스플래시 화면은 Android 10 이상의 3버튼 내비게이션에서 막 없이 스플래시 배경색이 바 아래까지 이어지고, 다음 화면부터 위 막이 깔린다.
- 내 화면에서 내비게이션 바 값을 바꾸려면 그 화면을 `AnnotatedRegion<SystemUiOverlayStyle>` 로 감싸고 `systemNavigationBarColor` · `systemNavigationBarContrastEnforced` · `systemNavigationBarIconBrightness` 세 필드를 모두 적는다.
  - 화면을 떠나면 앱 기본값으로 돌아가고, 일부만 적으면 나머지는 앞 화면 값으로 남는다.
  - AppBar 없는 화면을 감쌀 때는 `statusBarColor` · `statusBarIconBrightness` 도 함께 적는다 — 화면 전체를 감싼 영역은 앱 기본값의 상태 표시줄 값까지 대신한다.
  - AppBar 의 `systemOverlayStyle` 에 적은 내비게이션 바 필드는 쓰이지 않는다 — 앱 기본값이 화면 아래를 맡기 때문이다. 내비게이션 바 값은 화면 전체를 감싼 `AnnotatedRegion` 에 적는다.
  - 색은 Android 8 ~ 14 에서만 적용되고 Android 15 이상은 OS 가 정한다. 대비 강제 · 아이콘 밝기는 Android 15 이상에서도 적용된다.
- 켜는 코드는 `lib/core/bootstrap.dart` 의 `SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge)` 이고, Android 에서만 `runApp` 전에 부른다.
- 한계:
  - Android 7 ~ 7.1 은 앱이 내비게이션 바 색 · 아이콘 밝기를 바꿀 수 없어 OS 기본 모습 그대로이고, 스플래시 바도 투명이 되지 않는다.
  - Android 8 ~ 9 는 Flutter 스플래시 동안 내비게이션 바가 스플래시 배경색이 아니라 창 바탕색(라이트 흰색 · 다크 검정)이다.
  - Android 10 ~ 11 은 네이티브 스플래시의 내비게이션 바가 검정이라 Flutter 스플래시로 넘어갈 때 스플래시 배경색으로 바뀐다.
  - 다크 모드 · 3버튼 내비게이션에서는 스플래시가 끝나는 순간 내비게이션 바 자리가 한두 프레임 앱 바탕색으로 보였다가 막으로 바뀔 수 있다.
- 바꾸려면: `lib/core/theme/app_system_bars.dart`(앱 기본값) · `lib/features/splash/presentation/splash_frame.dart`(스플래시) · `lib/core/bootstrap.dart`(켜는 코드).

**앱 데이터 백업 · 복원.**
- Android 의 Google 백업과 기기 간 이동은 앱의 `shared_prefs` 폴더를 옮기지 않는다 — 앱을 지웠다가 다시 설치하거나 새 폰으로 옮긴 앱은 온보딩 · 약관 동의부터 다시 시작하고, 사용자는 다시 로그인한다.
  - 킷이 이 폴더에 두는 값은 약관 동의 · 온보딩 · 테마 · 언어 · 알림 처리 기록이고, 내 앱이 SharedPreferences 에 둔 값도 복원되지 않는다.
- 이 폴더를 빼는 까닭은 Firebase 로그인의 키 파일이다 — 백업은 그 파일만 옮기고 파일을 잠근 Android Keystore 열쇠는 옮기지 않아, 그대로 두면 복원된 앱에서 Apple 로그인 · 연결 · 재인증이 Apple 화면을 열기 전에 실패한다.
- 이 규칙이 든 빌드는 그 전 빌드가 만든 백업을 복원할 때도 `shared_prefs` 를 받지 않는다.
  - 이미 Apple 로그인이 곧바로 실패하는 설치는 앱을 새 빌드로 업데이트하는 것만으로는 풀리지 않는다. 앱 데이터를 지우거나 앱을 지우고 새 빌드를 다시 설치하면 풀린다.
- 내 앱 파일을 백업에서 더 빼려면 `android/app/src/main/res/xml/backup_rules.xml`(Android 11 이하)과 `android/app/src/main/res/xml/data_extraction_rules.xml`(Android 12 이상 · `<cloud-backup>` · `<device-transfer>` 두 절)의 각 절에 `<exclude>` 줄을 더한다.
  - `<include>` 를 하나라도 두면 적은 것만 백업되므로 `<exclude>` 만 쓴다.
- 바꾸려면: 두 규칙 파일과 그 파일을 가리키는 `android/app/src/main/AndroidManifest.xml` 의 `<application>` 속성 두 줄.
