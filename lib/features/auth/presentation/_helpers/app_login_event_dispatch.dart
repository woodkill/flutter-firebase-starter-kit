// 로그인 시트 · 화면이 앱 로그인 이벤트 함수를 부르는 킷 내부 함수 — 킷 파일이다(내 앱에서 부르지 않는다).
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/providers/firebase_providers.dart';
import '../app_login_event_slot.dart';

/// 로그인 시트 · 화면이 앱 로그인 이벤트 함수 [handler] 에 [input] 을 넘긴다.
///
/// - 시트 · 화면이 쓰는 킷 내부 함수다.
/// - 내 함수가 던지거나 돌려준 Future 가 실패해도 로그인 흐름 · 시트 닫힘 ·
///   화면 이동은 그대로다 — 오류는 여기서 멈추고, 앱 오류 보고로 올리지
///   않으며, 다시 던지지 않는다.
/// - 내 함수를 기다리지 않는다.
/// - debug 빌드 로그에는 오류의 타입만 남긴다(메시지 · 원인을 남기지 않는다).
void dispatchAppLoginEvent(
  AppLoginEventHandler handler,
  AppLoginEventInput input,
) {
  try {
    final FutureOr<void> result = handler(input);
    if (result is Future<void>) {
      unawaited(result.then<void>((_) {}, onError: _logHandlerFailure));
    }
  } on Object catch (error) {
    _logHandlerFailure(error);
  }
}

/// 앱 로그인 이벤트 함수의 실패를 debug 빌드에서만 타입으로 남긴다.
void _logHandlerFailure(Object error) {
  if (kDebugMode) {
    debugPrint('app login event handler failed: ${error.runtimeType}');
  }
}

/// 로그인 시도의 실패 [error] 를 실패 묶음으로 나눈다.
///
/// 타입만 보고 나눈다 — 예외 안의 값(이메일 · 원인)을 읽지 않는다. 킷 오류
/// 계층이 아닌 오류는 서비스 문제 묶음이다(시트 · 화면이 배너에 쓰는
/// fallback 과 같다).
AppLoginFailure classifyAppLoginFailure(Object error) => error is AppException
    ? _classifyAppException(error)
    : AppLoginFailure.serviceUnavailable;

/// 킷 오류 계층을 하나씩 실패 묶음으로 나눈다.
///
/// 와일드카드 갈래가 없다 — 킷이 하위 타입을 더하면 이 switch 가 컴파일
/// 오류로 빈 갈래를 알린다. 다른 갈래의 하위 타입은 그 갈래의 묶음이다.
AppLoginFailure _classifyAppException(AppException error) => switch (error) {
  ConnectionTimeout() => AppLoginFailure.network,
  NoInternetConnection() => AppLoginFailure.network,
  RequestTimeout() => AppLoginFailure.network,
  InvalidCredentials() => AppLoginFailure.credentialRejected,
  UserNotFound() => AppLoginFailure.other,
  EmailAlreadyInUse() => AppLoginFailure.other,
  WeakPassword() => AppLoginFailure.other,
  SessionExpired() => AppLoginFailure.other,
  InvalidEmail() => AppLoginFailure.other,
  UserDisabled() => AppLoginFailure.userDisabled,
  TooManyRequests() => AppLoginFailure.tooManyRequests,
  AccountExistsWithDifferentCredential() => AppLoginFailure.accountExists,
  AccountAlreadyLinked() => AppLoginFailure.other,
  ProviderAlreadyLinkedToThisAccount() => AppLoginFailure.other,
  ProviderNotLinked() => AppLoginFailure.other,
  UnlinkLastCredentialRejected() => AppLoginFailure.other,
  ReauthenticationRequiredException() => AppLoginFailure.other,
  UnauthenticatedException() => AppLoginFailure.other,
  ReauthUserMismatch() => AppLoginFailure.other,
  ReauthMethodUnavailable() => AppLoginFailure.other,
  InternalServerError() => AppLoginFailure.serviceUnavailable,
  ServiceUnavailable() => AppLoginFailure.serviceUnavailable,
  AppCheckFailedException() => AppLoginFailure.appCheckDenied,
  ProviderMisconfigured() => AppLoginFailure.other,
  InvalidInput() => AppLoginFailure.other,
  NotificationSettingsUpdateException() => AppLoginFailure.other,
  ProfilePhotoUploadException() => AppLoginFailure.other,
  ProfilePhotoRemoveException() => AppLoginFailure.other,
  UnknownException() => AppLoginFailure.credentialRejected,
};

/// [container] 로 지금 사용자가 정식(익명 아님) 사용자인지 읽는다.
///
/// - 시트 닫힘 · 화면 떠남을 판정하는 킷 내부 함수다.
/// - Firebase 초기화 플래그가 거짓이면 인증 상태를 읽지 않고 거짓이다.
/// - 읽다가 실패하면 거짓이다.
bool readLoginSignedIn(ProviderContainer container) {
  try {
    if (!container.read(isFirebaseInitializedProvider)) return false;
    final user = container.read(firebaseAuthProvider).currentUser;
    return user != null && !user.isAnonymous;
  } on Object {
    return false;
  }
}
