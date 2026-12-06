// debug fb-limited-sheet-user-mismatch — 계정 연결 시트 경로 A
// (`linkPendingNativeCredential`) 의 「기존 수단으로 로그인 → 보류 자격증명
// 1회 연결」 계약.
//
// **실기기 근거 (2026-12-06 iPhone Air · 킷 dev):** 익명 caller 가 Facebook
// Limited 로그인 → 같은 email 기존 계정(첫 native = apple) 충돌 → 시트 「Apple로
// 로그인」 → 옛 경로 A 가 **익명 User 에** `reauthenticateWithProvider` 를 걸어
// `AuthRepository: ServiceUnavailable 폴백 — 매핑되지 않은 코드 (default
// fallback): code=user-mismatch` 로 끝났고 currentUser 는 익명으로 남았다(로그
// 17928행 · 원장 09). 시트 진입 caller 는 구조적으로 익명(Limited D7 b ·
// Google email arm) 또는 null 이므로, 시험은 두 진입을 모두 실제 충돌 흐름으로
// 만든다 — 정식 사용자 fixture 를 쓰면 옛 결함이 보이지 않는다.
//
// **mock 분리:** 익명 User 와 로그인 뒤 User 를 서로 다른 mock 으로 둬, 재인증
// · 보류 자격증명 link 가 익명 쪽에 한 번도 가지 않았음을 따로 단언한다.
//
// **한계:** 서버가 보류 자격증명(Limited 는 updatedCredential · pendingToken
// 기반)을 정식 사용자에게 link 해 주는지는 단위 시험으로 알 수 없다 — 실기기
// 검증 몫이다. 여기서는 호출 순서 · 횟수 · 조건 ① ② 판정만 고정한다.

import 'package:cloud_functions/cloud_functions.dart' hide Result;
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/foundation.dart' show DebugPrintCallback, debugPrint;
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:flutter_starter_kit/core/auth/provider_id.dart';
import 'package:flutter_starter_kit/core/error/app_exception.dart';
import 'package:flutter_starter_kit/core/error/result.dart';
import 'package:flutter_starter_kit/features/auth/data/auth_repository.dart';
import 'package:flutter_starter_kit/features/auth/data/pending_link_outcome.dart';
import 'package:flutter_starter_kit/features/auth/domain/user.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/auth_mocks.dart';
import 'auth_test_fakes.dart';

class _MockFbUser extends Mock implements fb.User {}

class _MockUserCredential extends Mock implements fb.UserCredential {}

class _MockUserMetadata extends Mock implements fb.UserMetadata {}

class _MockGoogleSignInAccount extends Mock implements GoogleSignInAccount {}

class _MockHttpsCallable extends Mock implements HttpsCallable {}

class _MockHttpsCallableResult extends Mock
    implements HttpsCallableResult<Map<String, dynamic>> {}

class _FakeAuthCredential extends Fake implements fb.AuthCredential {}

class _FakeHttpsCallableOptions extends Fake implements HttpsCallableOptions {}

/// 충돌 email 픽스처 — 시트가 지목한 기존 계정의 최상위 email 과 같다.
const _conflictEmail = 'overlap-fixture@example.com';

/// 다른 계정의 email 픽스처 (조건 ② — 사용자가 다른 계정을 고른 경우).
const _otherEmail = 'other-account-fixture@example.com';

/// 서버가 충돌 응답에 실어 보내는 updatedCredential 모양의 보류 자격증명을
/// 만든다 (idToken · rawNonce 없음 — `auth_repository_facebook_limited_conflict
/// _test.dart` 의 `_updatedCredentialFromServer` 와 같은 근거).
///
/// 호출마다 다른 객체다 — repository 는 보류 자격증명을 객체 identity 로
/// 대조하므로 시험도 identity 를 단언한다(`token` 을 바꿔 const 정규화를 막는다).
fb.AuthCredential _pendingFacebookCredential() => fb.AuthCredential(
  providerId: 'facebook.com',
  signInMethod: 'facebook.com',
  token: _nextNativeId++,
);

/// [_pendingFacebookCredential] 가 쓰는 native 보관 id 자리 (고유값).
int _nextNativeId = 4242;

/// [expected] 결과를 실은 경로 A 성공인지 본다.
Matcher _isOutcome(PendingLinkOutcome expected) =>
    isA<Success<PendingLinkOutcome>>().having((s) => s.data, 'data', expected);

void main() {
  late MockFirebaseAuth mockAuth;
  late MockGoogleSignIn mockGoogleSignIn;
  late MockFacebookAuth mockFacebookAuth;
  late MockSocialLinkInProgress mockLinkFlag;
  late MockKakaoSdkClient mockKakaoSdkClient;
  late MockFirebaseFunctions mockFunctions;
  late _MockHttpsCallable mockLookupCallable;
  late _MockFbUser anonymous;
  late _MockFbUser existing;
  late AuthRepository repository;
  late List<String> logs;
  late DebugPrintCallback originalDebugPrint;

  /// SDK 의 현재 사용자 — 로그인 stub 이 바꾼다.
  fb.User? current;

  /// `signInWithCredential` 의 응답 — 단계마다 시험이 바꾼다.
  late Future<fb.UserCredential> Function(Object? credential)
  onSignInWithCredential;

  setUpAll(() {
    registerFallbackValue(_FakeAuthCredential());
    registerFallbackValue(fb.AppleAuthProvider());
    registerFallbackValue(LoginTracking.enabled);
    registerFallbackValue(LoginBehavior.nativeWithFallback);
    registerFallbackValue(const <String>[]);
    registerFallbackValue(<String, dynamic>{});
    registerFallbackValue(_FakeHttpsCallableOptions());
  });

  /// [_mapFirebaseUser] 가 읽는 getter 를 채운 [fb.User] mock 을 만든다.
  _MockFbUser buildUser({
    required String uid,
    required String? email,
    bool isAnonymous = false,
  }) {
    final user = _MockFbUser();
    final metadata = _MockUserMetadata();
    when(() => user.uid).thenReturn(uid);
    when(() => user.email).thenReturn(email);
    when(() => user.emailVerified).thenReturn(!isAnonymous);
    when(() => user.displayName).thenReturn(null);
    when(() => user.photoURL).thenReturn(null);
    when(() => user.isAnonymous).thenReturn(isAnonymous);
    when(() => user.metadata).thenReturn(metadata);
    when(() => metadata.creationTime).thenReturn(DateTime.utc(2026));
    when(() => user.providerData).thenReturn(const []);
    return user;
  }

  /// [user] 를 돌려주는 [fb.UserCredential] mock (가입 아님).
  _MockUserCredential credentialOf(fb.User user) {
    final credential = _MockUserCredential();
    when(() => credential.user).thenReturn(user);
    when(() => credential.additionalUserInfo).thenReturn(null);
    return credential;
  }

  setUp(() {
    mockAuth = MockFirebaseAuth();
    mockGoogleSignIn = MockGoogleSignIn();
    mockFacebookAuth = MockFacebookAuth();
    mockLinkFlag = MockSocialLinkInProgress();
    mockKakaoSdkClient = MockKakaoSdkClient();
    mockFunctions = MockFirebaseFunctions();
    mockLookupCallable = _MockHttpsCallable();
    repository = buildAuthRepository(
      auth: mockAuth,
      googleSignIn: mockGoogleSignIn,
      facebookAuth: mockFacebookAuth,
      socialLinkInProgress: mockLinkFlag,
      kakaoSdkClient: mockKakaoSdkClient,
      functions: mockFunctions,
    );

    anonymous = buildUser(uid: 'anon-uid', email: null, isAnonymous: true);
    when(() => anonymous.delete()).thenAnswer((_) async {});
    // 옛 경로 A 가 익명 User 에 Apple 재인증을 걸면 SDK 는 uid 대조에서
    // user-mismatch 를 던진다 (firebase-ios-sdk User.swift:390-395 · 실기기
    // 17928행). 새 경로 A 는 이 호출을 하지 않아야 한다.
    when(
      () => anonymous.reauthenticateWithProvider(any()),
    ).thenThrow(fb.FirebaseAuthException(code: 'user-mismatch'));
    existing = buildUser(uid: 'existing-uid', email: _conflictEmail);

    current = null;
    when(() => mockAuth.currentUser).thenAnswer((_) => current);
    onSignInWithCredential = (_) async =>
        throw StateError('예상 밖 signInWithCredential');
    when(
      () => mockAuth.signInWithCredential(any()),
    ).thenAnswer((inv) => onSignInWithCredential(inv.positionalArguments[0]));
    when(
      () => mockFunctions.httpsCallable(
        'lookupSignInMethods',
        options: any(named: 'options'),
      ),
    ).thenReturn(mockLookupCallable);

    logs = <String>[];
    originalDebugPrint = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) {
      if (message != null) logs.add(message);
    };
  });

  tearDown(() {
    debugPrint = originalDebugPrint;
  });

  /// `lookupSignInMethods` 응답의 existingProvider slug 를 stub 한다.
  void stubLookup(String slug) {
    final lookupResult = _MockHttpsCallableResult();
    when(
      () => lookupResult.data,
    ).thenReturn(<String, dynamic>{'existingProvider': slug});
    when(
      () => mockLookupCallable.call<Map<String, dynamic>>(any()),
    ).thenAnswer((_) async => lookupResult);
  }

  /// Facebook 로그인이 Classic 토큰으로 성공하도록 stub 한다.
  void stubFacebookLogin() {
    when(
      () => mockFacebookAuth.login(
        permissions: any(named: 'permissions'),
        loginTracking: any(named: 'loginTracking'),
        loginBehavior: any(named: 'loginBehavior'),
        nonce: any(named: 'nonce'),
      ),
    ).thenAnswer(
      (_) async => LoginResult(
        status: LoginStatus.success,
        accessToken: FakeClassicToken(tokenString: 'fb-classic-fixture'),
      ),
    );
  }

  /// Google 계정 선택이 [email] 계정으로 성공하도록 stub 한다.
  void stubGoogleAccount(String email) {
    final account = _MockGoogleSignInAccount();
    when(
      () => account.authentication,
    ).thenReturn(const GoogleSignInAuthentication(idToken: 'google-id-token'));
    when(() => account.email).thenReturn(email);
    when(
      () => mockGoogleSignIn.authenticate(scopeHint: any(named: 'scopeHint')),
    ).thenAnswer((_) async => account);
  }

  /// Facebook 로그인 → 같은 email 기존 계정 충돌 → 시트 입력을 실제 흐름으로
  /// 만든다. caller 가 익명이면 link 가 email-already-in-use 로 거부된 뒤 익명을
  /// 유지한 채 재시도 signIn 이 account-exists(+ [pending]) 로 거부되고,
  /// caller 가 null 이면 첫 signIn 이 곧바로 거부된다 — 두 경우 모두 서버가
  /// 충돌 응답에 보류 자격증명을 싣는다.
  Future<AccountExistsWithDifferentCredential> primeFacebookConflict({
    required fb.AuthCredential pending,
    required String existingSlug,
  }) async {
    stubFacebookLogin();
    stubLookup(existingSlug);
    when(
      () => anonymous.linkWithCredential(any()),
    ).thenThrow(fb.FirebaseAuthException(code: 'email-already-in-use'));
    onSignInWithCredential = (_) async => throw fb.FirebaseAuthException(
      code: 'account-exists-with-different-credential',
      email: _conflictEmail,
      credential: pending,
    );

    final result = await repository.signInWithFacebook();

    expect(result, isA<Failure<User>>());
    final exception = (result! as Failure<User>).exception;
    expect(exception, isA<AccountExistsWithDifferentCredential>());
    final conflict = exception as AccountExistsWithDifferentCredential;
    expect(conflict.existingProvider, AccountProvider.tryParse(existingSlug));
    expect(conflict.pendingCredential, same(pending));
    return conflict;
  }

  /// 익명 caller 의 Google 로그인 → email-already-in-use (Google email arm —
  /// 익명 유지 + 로컬 Google credential 을 보류 자격증명으로 실음) → 시트 입력.
  Future<AccountExistsWithDifferentCredential> primeGoogleEmailConflict({
    required String existingSlug,
  }) async {
    stubGoogleAccount(_conflictEmail);
    stubLookup(existingSlug);
    when(
      () => anonymous.linkWithCredential(any()),
    ).thenThrow(fb.FirebaseAuthException(code: 'email-already-in-use'));

    final result = await repository.signInWithGoogle();

    expect(result, isA<Failure<User>>());
    final conflict =
        (result! as Failure<User>).exception
            as AccountExistsWithDifferentCredential;
    expect(conflict.existingProvider, AccountProvider.tryParse(existingSlug));
    expect(
      conflict.pendingCredential,
      isA<fb.OAuthCredential>().having(
        (c) => c.providerId,
        'providerId',
        'google.com',
      ),
    );
    return conflict;
  }

  /// 충돌 흐름이 남긴 호출 기록을 지운다 — 시트 버튼 단계만 단언하기 위함.
  void clearPrimingInteractions() {
    clearInteractions(mockAuth);
    clearInteractions(anonymous);
    clearInteractions(existing);
    clearInteractions(mockLinkFlag);
    clearInteractions(mockFacebookAuth);
    clearInteractions(mockGoogleSignIn);
    logs.clear();
  }

  /// 익명 caller 의 Apple 로그인 SDK 모양 — 익명 link 가
  /// credential-already-in-use(updatedCredential) 로 거부 → 익명 폐기 → 그
  /// credential 로 [signedIn] 계정 로그인 (실기기 Evidence 11:07:37 경로).
  void stubAppleSignInFromAnonymous(fb.User signedIn) {
    final appleUpdated = fb.AuthCredential(
      providerId: 'apple.com',
      signInMethod: 'apple.com',
      token: _nextNativeId++,
    );
    when(() => anonymous.linkWithProvider(any())).thenThrow(
      fb.FirebaseAuthException(
        code: 'credential-already-in-use',
        credential: appleUpdated,
      ),
    );
    onSignInWithCredential = (credential) async {
      if (!identical(credential, appleUpdated)) {
        throw StateError('예상 밖 signInWithCredential');
      }
      current = signedIn;
      return credentialOf(signedIn);
    };
  }

  /// 미로그인 caller 의 Apple 로그인 — `signInWithProvider` 로 [signedIn].
  void stubAppleSignInFromSignedOut(fb.User signedIn) {
    when(() => mockAuth.signInWithProvider(any())).thenAnswer((_) async {
      current = signedIn;
      return credentialOf(signedIn);
    });
  }

  /// [user] 의 보류 자격증명 link 가 성공하도록 stub 한다.
  void stubLinkSucceeds(_MockFbUser user) {
    when(
      () => user.linkWithCredential(any()),
    ).thenAnswer((_) async => credentialOf(user));
  }

  /// 경로 A 를 부른다. 반환 타입은 단언으로만 다룬다.
  Future<Object?> pressSheetButton(AccountProvider provider, Object? pending) =>
      repository.linkPendingNativeCredential(
        existingProvider: provider,
        pendingCredential: pending,
      );

  group('익명 진입 — 기존 수단 로그인 뒤 보류 자격증명 1회 연결 (재인증 0)', () {
    test('실기기 모양: Facebook 보류 + 기존 Apple → 익명 재인증 0 · 기존 계정 '
        '로그인 · 그 계정에 link 1회 → linked', () async {
      current = anonymous;
      final pending = _pendingFacebookCredential();
      await primeFacebookConflict(pending: pending, existingSlug: 'apple');
      clearPrimingInteractions();
      stubAppleSignInFromAnonymous(existing);
      stubLinkSucceeds(existing);

      final result = await pressSheetButton(AccountProvider.apple, pending);

      expect(result, _isOutcome(PendingLinkOutcome.linked));
      verifyNever(() => anonymous.reauthenticateWithProvider(any()));
      verifyNever(() => anonymous.linkWithCredential(any()));
      verify(() => existing.linkWithCredential(pending)).called(1);
      // 익명은 Apple 로그인 분기(credential-already-in-use)가 폐기한다.
      verify(() => anonymous.delete()).called(1);
      // 시트 단계에서 Facebook 창은 다시 열리지 않는다.
      verifyNever(
        () => mockFacebookAuth.login(
          permissions: any(named: 'permissions'),
          loginTracking: any(named: 'loginTracking'),
          loginBehavior: any(named: 'loginBehavior'),
          nonce: any(named: 'nonce'),
        ),
      );
      expect(logs.where((l) => l.contains('user-mismatch')), isEmpty);
    });

    test('Google email arm 보류 + 기존 Apple → linked', () async {
      current = anonymous;
      final conflict = await primeGoogleEmailConflict(existingSlug: 'apple');
      clearPrimingInteractions();
      stubAppleSignInFromAnonymous(existing);
      stubLinkSucceeds(existing);

      final result = await pressSheetButton(
        AccountProvider.apple,
        conflict.pendingCredential,
      );

      expect(result, _isOutcome(PendingLinkOutcome.linked));
      verifyNever(() => anonymous.reauthenticateWithProvider(any()));
      verifyNever(() => anonymous.linkWithCredential(any()));
      verify(
        () => existing.linkWithCredential(
          any(that: same(conflict.pendingCredential)),
        ),
      ).called(1);
    });

    test('Facebook 보류 + 기존 Google → Google 로그인 뒤 그 계정에 link', () async {
      current = anonymous;
      final pending = _pendingFacebookCredential();
      await primeFacebookConflict(pending: pending, existingSlug: 'google');
      clearPrimingInteractions();
      stubGoogleAccount('existing-google-fixture@example.com');
      when(
        () => anonymous.linkWithCredential(any()),
      ).thenThrow(fb.FirebaseAuthException(code: 'credential-already-in-use'));
      onSignInWithCredential = (_) async {
        current = existing;
        return credentialOf(existing);
      };
      stubLinkSucceeds(existing);

      final result = await pressSheetButton(AccountProvider.google, pending);

      expect(result, _isOutcome(PendingLinkOutcome.linked));
      // 익명에 간 link 는 Google 로그인 분기의 Google credential 1회뿐 —
      // 보류 자격증명은 익명에 가지 않는다.
      verifyNever(() => anonymous.linkWithCredential(pending));
      verify(() => existing.linkWithCredential(pending)).called(1);
    });

    test('Google email arm 보류 + 기존 Facebook → Facebook 로그인 뒤 link', () async {
      current = anonymous;
      final conflict = await primeGoogleEmailConflict(existingSlug: 'facebook');
      clearPrimingInteractions();
      stubFacebookLogin();
      when(
        () => anonymous.linkWithCredential(any()),
      ).thenThrow(fb.FirebaseAuthException(code: 'credential-already-in-use'));
      onSignInWithCredential = (_) async {
        current = existing;
        return credentialOf(existing);
      };
      stubLinkSucceeds(existing);

      final result = await pressSheetButton(
        AccountProvider.facebook,
        conflict.pendingCredential,
      );

      expect(result, _isOutcome(PendingLinkOutcome.linked));
      verifyNever(
        () => anonymous.linkWithCredential(
          any(that: same(conflict.pendingCredential)),
        ),
      );
      verify(
        () => existing.linkWithCredential(
          any(that: same(conflict.pendingCredential)),
        ),
      ).called(1);
    });
  });

  group('미로그인(null) 진입', () {
    test('Facebook 보류 + 기존 Apple → signInWithProvider 로그인 뒤 link 1회 → '
        'linked', () async {
      final pending = _pendingFacebookCredential();
      await primeFacebookConflict(pending: pending, existingSlug: 'apple');
      clearPrimingInteractions();
      stubAppleSignInFromSignedOut(existing);
      stubLinkSucceeds(existing);

      final result = await pressSheetButton(AccountProvider.apple, pending);

      expect(result, _isOutcome(PendingLinkOutcome.linked));
      verify(() => mockAuth.signInWithProvider(any())).called(1);
      verify(() => existing.linkWithCredential(pending)).called(1);
    });
  });

  group('조건 ① — 로그인 성공 + 연결 실패는 오류가 아니다 (1회 · 재시도 0)', () {
    for (final code in <String>[
      'credential-already-in-use',
      'invalid-credential',
      'network-request-failed',
    ]) {
      test('link $code → signedInOnly · link 정확히 1회 · Facebook 창 0', () async {
        current = anonymous;
        final pending = _pendingFacebookCredential();
        await primeFacebookConflict(pending: pending, existingSlug: 'apple');
        clearPrimingInteractions();
        stubAppleSignInFromAnonymous(existing);
        when(
          () => existing.linkWithCredential(any()),
        ).thenThrow(fb.FirebaseAuthException(code: code));

        final result = await pressSheetButton(AccountProvider.apple, pending);

        expect(result, _isOutcome(PendingLinkOutcome.signedInOnly));
        verify(() => existing.linkWithCredential(pending)).called(1);
        verifyNever(
          () => mockFacebookAuth.login(
            permissions: any(named: 'permissions'),
            loginTracking: any(named: 'loginTracking'),
            loginBehavior: any(named: 'loginBehavior'),
            nonce: any(named: 'nonce'),
          ),
        );
        // 로그인은 정확히 한 번 (재시도로 로그인 · 창을 다시 열지 않는다).
        verify(() => mockAuth.signInWithCredential(any())).called(1);
      });
    }
  });

  group('조건 ② — 지목한 계정과 같음을 증명하지 못하면 link 0 (fail closed)', () {
    /// 미로그인 진입에서 [signedIn] 으로 Apple 로그인한 뒤 결과를 돌려준다.
    Future<Object?> signInAs(
      fb.User signedIn, {
      fb.AuthCredential? pending,
    }) async {
      final primed = pending ?? _pendingFacebookCredential();
      if (pending == null) {
        await primeFacebookConflict(pending: primed, existingSlug: 'apple');
      }
      clearPrimingInteractions();
      stubAppleSignInFromSignedOut(signedIn);
      return await pressSheetButton(AccountProvider.apple, primed);
    }

    final cases = <String, String?>{
      '다른 email (다른 Apple ID 로 새 계정 · 다른 기존 계정)': _otherEmail,
      'email 없음 (가린 이메일 미수신 등)': null,
      '빈 email': '',
      '대소문자만 다른 email (정확 일치가 아니면 증명 불가)': 'Overlap-Fixture@example.com',
    };
    for (final entry in cases.entries) {
      test('${entry.key} → link 0 · signedInOnly', () async {
        final other = buildUser(uid: 'other-uid', email: entry.value);
        stubLinkSucceeds(other);

        final result = await signInAs(other);

        expect(result, _isOutcome(PendingLinkOutcome.signedInOnly));
        verifyNever(() => other.linkWithCredential(any()));
      });
    }

    test('충돌 기록이 없는 보류 자격증명 (시트 입력이 충돌 흐름에서 오지 않음) → '
        'link 0', () async {
      stubLinkSucceeds(existing);

      final result = await signInAs(
        existing,
        pending: _pendingFacebookCredential(),
      );

      expect(result, _isOutcome(PendingLinkOutcome.signedInOnly));
      verifyNever(() => existing.linkWithCredential(any()));
    });

    test('로그인 결과 uid ≠ 현재 사용자 uid → link 0 (로그인한 그 사용자에게만)', () async {
      final pending = _pendingFacebookCredential();
      await primeFacebookConflict(pending: pending, existingSlug: 'apple');
      clearPrimingInteractions();
      final someoneElse = buildUser(uid: 'swapped-uid', email: _conflictEmail);
      stubLinkSucceeds(someoneElse);
      stubLinkSucceeds(existing);
      when(() => mockAuth.signInWithProvider(any())).thenAnswer((_) async {
        current = someoneElse;
        return credentialOf(existing);
      });

      final result = await pressSheetButton(AccountProvider.apple, pending);

      expect(result, _isOutcome(PendingLinkOutcome.signedInOnly));
      verifyNever(() => someoneElse.linkWithCredential(any()));
      verifyNever(() => existing.linkWithCredential(any()));
    });

    test('같은 계정 경계 — 정확히 같은 email · 같은 uid 면 link 1회', () async {
      stubLinkSucceeds(existing);

      final result = await signInAs(existing);

      expect(result, _isOutcome(PendingLinkOutcome.linked));
      verify(() => existing.linkWithCredential(any())).called(1);
    });

    test('판정 로그는 bool · code 만 — email 값 0', () async {
      final other = buildUser(uid: 'other-uid', email: _otherEmail);

      await signInAs(other);

      expect(logs, isNotEmpty);
      for (final line in logs) {
        expect(line, isNot(contains(_conflictEmail)));
        expect(line, isNot(contains(_otherEmail)));
        expect(line, isNot(contains('overlap-fixture')));
      }
    });
  });

  group('로그인 단계 취소 · 실패', () {
    test('Apple 창 취소 → null · link 0', () async {
      final pending = _pendingFacebookCredential();
      await primeFacebookConflict(pending: pending, existingSlug: 'apple');
      clearPrimingInteractions();
      when(
        () => mockAuth.signInWithProvider(any()),
      ).thenThrow(fb.FirebaseAuthException(code: 'canceled'));

      final result = await pressSheetButton(AccountProvider.apple, pending);

      expect(result, isNull);
      verifyNever(() => existing.linkWithCredential(any()));
    });

    test('Apple 로그인 실패 → 그 실패를 그대로 · link 0', () async {
      final pending = _pendingFacebookCredential();
      await primeFacebookConflict(pending: pending, existingSlug: 'apple');
      clearPrimingInteractions();
      when(
        () => mockAuth.signInWithProvider(any()),
      ).thenThrow(fb.FirebaseAuthException(code: 'network-request-failed'));

      final result = await pressSheetButton(AccountProvider.apple, pending);

      expect(
        result,
        isA<Failure<PendingLinkOutcome>>().having(
          (f) => f.exception,
          'exception',
          isA<NoInternetConnection>(),
        ),
      );
      verifyNever(() => existing.linkWithCredential(any()));
    });
  });

  group('race-fix 플래그 — 로그인 구간과 연결 구간이 겹치지 않는다', () {
    // SocialLinkInProgress 는 카운터가 아니라 bool 이다. 로그인(signInWith*)이
    // 자체 begin/end 를 하므로 바깥에서 한 겹 더 감싸면 안쪽 end 가 바깥 구간을
    // 먼저 꺼 버린다 — 두 구간은 이어서(begin · end · begin · end) 와야 한다.
    test('begin · end · begin · end 순서 · 각 2회', () async {
      current = anonymous;
      final pending = _pendingFacebookCredential();
      await primeFacebookConflict(pending: pending, existingSlug: 'apple');
      clearPrimingInteractions();
      stubAppleSignInFromAnonymous(existing);
      stubLinkSucceeds(existing);

      await pressSheetButton(AccountProvider.apple, pending);

      verifyInOrder(<void Function()>[
        mockLinkFlag.begin,
        mockLinkFlag.end,
        mockLinkFlag.begin,
        mockLinkFlag.end,
      ]);
      verifyNoMoreInteractions(mockLinkFlag);
    });
  });

  group('사전 판정 — 로그인(IdP 창) 전에 끝낸다', () {
    test('기존 수단 email → ServiceUnavailable · 로그인 0', () async {
      final result = await pressSheetButton(
        AccountProvider.email,
        _pendingFacebookCredential(),
      );

      expect(
        result,
        isA<Failure<PendingLinkOutcome>>().having(
          (f) => f.exception,
          'exception',
          isA<ServiceUnavailable>(),
        ),
      );
      verifyNever(() => mockAuth.signInWithProvider(any()));
      verifyNever(() => mockAuth.signInWithCredential(any()));
    });

    test('Custom Token 수단(kakao) → UnknownException · 로그인 0', () async {
      final result = await pressSheetButton(
        AccountProvider.kakao,
        _pendingFacebookCredential(),
      );

      expect(
        result,
        isA<Failure<PendingLinkOutcome>>().having(
          (f) => f.exception,
          'exception',
          isA<UnknownException>(),
        ),
      );
      verifyNever(() => mockKakaoSdkClient.signIn());
    });
  });
}
