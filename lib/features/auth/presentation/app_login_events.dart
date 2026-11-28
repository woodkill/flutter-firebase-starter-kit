// 로그인 시트 · 화면 이벤트를 받는 함수 — 내 앱의 파일이다(킷 판은 빈 함수).
import 'app_login_event_slot.dart';

/// 로그인 시트 · 화면에서 난 일을 받는다.
///
/// - 킷은 열림 · 누른 수단 · 끝난 방식 · 로그인 없이 닫힘을
///   [AppLoginEventInput.event] 로 넘기고, Analytics 에 기록하지 않는다.
/// - 기록할지 · 어떤 이름으로 기록할지는 이 함수가 정한다. 내 provider 는
///   `input.read` 로 읽는다.
/// - 기록 코드를 넣으면 개인정보처리방침의 수집 항목이 늘어난다.
/// - 킷은 이 파일을 고치지 않는다. 로그인 시트 · 화면을 직접 그리는 킷 시험은
///   이 함수 대신 빈 함수를 넘긴다(`showLoginPromptSheet(onLoginEvent:)` ·
///   `AuthRequired.onLoginEvent` · `LoginScreen.onLoginEvent`).
/// - 안내: `docs/guide.md` 「로그인 시트 · 화면 이벤트 받기」.
void handleAppLoginEvent(AppLoginEventInput input) {}
