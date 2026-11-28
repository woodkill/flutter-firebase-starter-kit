// 로그인 시트 · 화면 이벤트 시험이 함께 쓰는 기록용 함수 · mock · finder.
//
// 시트 시험과 화면 시험은 같은 대칭 계약을 고정하므로, 기록 방식 · 기본
// repository · 사용자 mock 을 한 곳에 둔다 — 한쪽만 고쳐 두 시험이 조용히
// 갈라지지 않게 한다. 두 시험의 harness 와, 다른 킷 시험의 격리용 빈
// 이벤트 함수는 파일마다 그대로 둔다.

import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/widgets.dart';
import 'package:flutter_starter_kit/core/error/result.dart';
import 'package:flutter_starter_kit/features/auth/data/auth_repository.dart';
import 'package:flutter_starter_kit/features/auth/domain/user.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/social_button.dart';
import 'package:flutter_starter_kit/features/auth/presentation/app_login_event_slot.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'auth_mocks.dart';

/// [AuthRepository] mock.
class _MockAuthRepository extends Mock implements AuthRepository {}

/// [fb.User] mock.
class _MockFirebaseUser extends Mock implements fb.User {}

/// 넘어온 로그인 이벤트 입력을 순서대로 모으는 기록용 함수 묶음.
class LoginEventRecorder {
  /// 넘어온 입력 — 넘어온 순서다.
  final List<AppLoginEventInput> inputs = <AppLoginEventInput>[];

  /// 넘어온 이벤트 — 넘어온 순서다.
  List<AppLoginEvent> get events =>
      inputs.map((AppLoginEventInput input) => input.event).toList();

  /// 시트 · 화면에 넣는 기록용 함수.
  void record(AppLoginEventInput input) => inputs.add(input);
}

/// 소셜 수단 3개를 모두 취소(`null`)로 끝내는 기본 repository mock 을 만든다.
///
/// [shouldStubReloadUser] 가 참이면 `reloadUser` 도 성공으로 끝낸다 — 로그인
/// 화면의 재인증 모드는 열릴 때 사용자 정보를 다시 읽는다.
AuthRepository createCancellingAuthRepository({
  bool shouldStubReloadUser = false,
}) {
  final repository = _MockAuthRepository();
  when(repository.signInWithGoogle).thenAnswer((_) async => null);
  when(repository.signInWithApple).thenAnswer((_) async => null);
  when(repository.signInWithFacebook).thenAnswer((_) async => null);
  if (shouldStubReloadUser) {
    when(
      repository.reloadUser,
    ).thenAnswer((_) async => const Result<void>.success(null));
  }
  return repository;
}

/// `currentUser` 가 null 인 Firebase Auth mock 을 만든다.
fb.FirebaseAuth createSignedOutFirebaseAuth() {
  final auth = MockFirebaseAuth();
  when(() => auth.currentUser).thenReturn(null);
  when(auth.authStateChanges).thenAnswer((_) => const Stream<fb.User?>.empty());
  when(auth.userChanges).thenAnswer((_) => const Stream<fb.User?>.empty());
  return auth;
}

/// 정식(익명 아님) Firebase 사용자 mock 을 만든다.
fb.User createSignedInFirebaseUser() {
  final user = _MockFirebaseUser();
  when(() => user.isAnonymous).thenReturn(false);
  when(() => user.uid).thenReturn('signed-in-uid');
  return user;
}

/// 익명(게스트) Firebase 사용자 mock 을 만든다.
fb.User createAnonymousFirebaseUser() {
  final user = _MockFirebaseUser();
  when(() => user.isAnonymous).thenReturn(true);
  when(() => user.uid).thenReturn('guest-uid');
  return user;
}

/// 성공 결과로 돌려줄 킷 사용자 값을 만든다.
Result<User> createSignInSuccess() => Result<User>.success(
  User(
    uid: 'signed-in-uid',
    email: 'signed-in@example.com',
    emailVerified: true,
    createdAt: DateTime.utc(2026),
  ),
);

/// [repository] 의 Google 로그인이 [firebaseAuth] 의 사용자를 정식으로 바꾸고
/// 성공을 돌려주게 한다.
void stubGoogleSuccess(
  AuthRepository repository,
  fb.FirebaseAuth firebaseAuth,
) {
  final fb.User signedInUser = createSignedInFirebaseUser();
  when(repository.signInWithGoogle).thenAnswer((_) async {
    when(() => firebaseAuth.currentUser).thenReturn(signedInUser);
    return createSignInSuccess();
  });
}

/// [providerId] 수단의 소셜 버튼 finder.
Finder findSocialButton(String providerId) => find.byWidgetPredicate(
  (Widget widget) =>
      widget is SocialButton && widget.strategy.providerId == providerId,
);
