// 로그인 시트 · 화면 이벤트 자리의 값 · 입력 객체 · 함수 꼴 — 킷 파일이다
// (내 함수는 app_login_events.dart 에 둔다).
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart'
    show ProviderListenable;

import '../../../core/auth/provider_id.dart';

/// 로그인 시트 · 화면에서 난 일의 종류다.
///
/// - [opened] — 시트가 뜨거나 로그인 화면이 열렸다.
/// - [pressed] — 로그인 수단 하나를 눌렀다.
/// - [finished] — 그 수단의 시도가 끝났다(성공 · 취소 · 실패).
/// - [closed] — 로그인하지 않고 시트를 닫거나 화면을 떠났다.
///
/// 킷이 나중에 종류 · 묶음 값을 더할 수 있다 — 값을 가를 때는 `if` 와 그 밖
/// 갈래로 쓴다.
enum AppLoginEventKind {
  /// 시트가 뜨거나 로그인 화면이 열렸다.
  opened('opened'),

  /// 로그인 수단 하나를 눌렀다.
  pressed('pressed'),

  /// 누른 수단의 시도가 끝났다.
  finished('finished'),

  /// 로그인하지 않고 시트를 닫거나 화면을 떠났다.
  closed('closed');

  /// [AppLoginEventKind] 를 생성한다.
  const AppLoginEventKind(this.value);

  /// Analytics 파라미터에 그대로 쓸 수 있는 고정 snake_case 문자열이다.
  ///
  /// 킷이 enum 이름을 바꿔도 이 값은 그대로다.
  final String value;
}

/// 이벤트가 난 곳이다.
enum AppLoginSurface {
  /// 보호 기능을 누를 때 뜨는 로그인 시트.
  loginSheet('login_sheet'),

  /// `/login` 일반 모드 로그인 화면.
  loginScreen('login_screen');

  /// [AppLoginSurface] 를 생성한다.
  const AppLoginSurface(this.value);

  /// Analytics 파라미터에 그대로 쓸 수 있는 고정 snake_case 문자열이다.
  ///
  /// 킷이 enum 이름을 바꿔도 이 값은 그대로다.
  final String value;
}

/// 누른 수단의 시도가 끝난 방식이다.
enum AppLoginOutcome {
  /// 로그인했다(정식 사용자가 됐다).
  success('success'),

  /// 킷이 오류 없이 끝냈지만 로그인하지 않았다.
  cancelled('cancelled'),

  /// 오류로 끝났다 — 묶음은 [AppLoginEvent.failure] 에 있다.
  failed('failed');

  /// [AppLoginOutcome] 을 생성한다.
  const AppLoginOutcome(this.value);

  /// Analytics 파라미터에 그대로 쓸 수 있는 고정 snake_case 문자열이다.
  ///
  /// 킷이 enum 이름을 바꿔도 이 값은 그대로다.
  final String value;
}

/// 실패로 끝난 시도의 묶음이다.
///
/// 킷 오류 종류를 그대로 넘기지 않고 몇 개 묶음으로 넘긴다 — 킷이 내부 오류
/// 이름을 바꿔도 이 값은 그대로다.
enum AppLoginFailure {
  /// 연결 시간 초과 · 인터넷 없음 · 요청 시간 초과.
  network('network'),

  /// 같은 이메일이 다른 로그인 수단으로 가입돼 있다.
  accountExists('account_exists'),

  /// 짧은 시간에 시도가 너무 많다.
  tooManyRequests('too_many_requests'),

  /// 사용 중지된 계정이다.
  userDisabled('user_disabled'),

  /// 앱 인증(App Check)이 요청을 막았다.
  appCheckDenied('app_check_denied'),

  /// 로그인 수단이 넘긴 자격 증명을 받아들이지 않았다.
  credentialRejected('credential_rejected'),

  /// 서버 · 서비스 문제이거나 원인을 가를 수 없는 오류다.
  serviceUnavailable('service_unavailable'),

  /// 그 밖의 오류다.
  other('other');

  /// [AppLoginFailure] 를 생성한다.
  const AppLoginFailure(this.value);

  /// Analytics 파라미터에 그대로 쓸 수 있는 고정 snake_case 문자열이다.
  ///
  /// 킷이 enum 이름을 바꿔도 이 값은 그대로다.
  final String value;
}

/// 로그인 시트 · 화면에서 난 일 하나다.
///
/// - 값은 킷 enum 과 로그인 수단뿐이다 — 이메일 · 이름 · 토큰 · 오류 원문이
///   실리지 않는다.
/// - 킷이 나중에 필드를 더할 때는 기본값 있는 선택 인자로 더한다 — 이 값을
///   읽는 내 코드는 그대로 컴파일된다.
@immutable
class AppLoginEvent {
  /// [AppLoginEvent] 를 생성한다.
  const AppLoginEvent({
    required this.kind,
    required this.surface,
    this.method,
    this.outcome,
    this.failure,
  });

  /// 난 일의 종류.
  final AppLoginEventKind kind;

  /// 이벤트가 난 곳.
  final AppLoginSurface surface;

  /// 누른 로그인 수단 — 누름 · 끝남에만 있다.
  ///
  /// 고정 문자열은 `method.slug`(`google` · `apple` · `facebook` · `email` ·
  /// `kakao` · `naver` · `line`)다.
  final AccountProvider? method;

  /// 끝난 방식 — 끝남에만 있다.
  final AppLoginOutcome? outcome;

  /// 실패 묶음 — 끝남이 실패일 때만 있다.
  final AppLoginFailure? failure;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppLoginEvent &&
          other.kind == kind &&
          other.surface == surface &&
          other.method == method &&
          other.outcome == outcome &&
          other.failure == failure;

  @override
  int get hashCode => Object.hash(kind, surface, method, outcome, failure);

  @override
  String toString() =>
      'AppLoginEvent(${kind.value}, ${surface.value}, ${method?.slug}, '
      '${outcome?.value}, ${failure?.value})';
}

/// 앱의 provider 를 읽는 함수 꼴이다.
///
/// 시트가 닫힌 뒤에도 읽을 수 있다.
typedef AppLoginProviderReader = T Function<T>(ProviderListenable<T> provider);

/// 로그인 이벤트를 받는 함수가 받는 값이다.
///
/// 지금은 [event] 와 [read] 둘이다. 킷이 나중에 더하는 값은 기본값이 있는
/// 선택 인자로 더한다 — 이 객체를 받는 내 함수는 그대로 컴파일된다.
@immutable
class AppLoginEventInput {
  /// [AppLoginEventInput] 을 생성한다.
  const AppLoginEventInput({required this.event, required this.read});

  /// 로그인 시트 · 화면에서 난 일.
  final AppLoginEvent event;

  /// 내 provider 를 읽는 함수 — `input.read(analyticsServiceProvider)` 꼴로
  /// 쓴다.
  final AppLoginProviderReader read;
}

/// 로그인 시트 · 화면 이벤트를 받는 함수 꼴이다.
///
/// 동기 함수 · `async` 함수 모두 된다. 킷은 이 함수를 기다리지 않는다.
typedef AppLoginEventHandler =
    FutureOr<void> Function(AppLoginEventInput input);
