// Phase 16 Plan 16-08 Task 1 — native reactive account linking.
//
// pendingCredential 보존 (`_mapAuthException` arm) + `linkPendingNativeCredential`
// 사전 판정. 경로 A 의 「기존 provider 로그인 → 보류 자격증명 1회 연결」 계약
// (익명 · null 진입 · 조건 ① ② · race-fix 순서)은
// `auth_repository_pending_link_test.dart` 가 고정한다 (debug
// fb-limited-sheet-user-mismatch — 예전의 「정식 사용자 재인증 → link」 계약
// T2 · T4 · T4b · T5 · T6 은 그 파일로 대체).
//
// 3 behavior:
//   T1: account-exists FirebaseAuthException(credential != null) → pendingCredential 보존
//   T3: pendingCredential == null → Result.failure(ServiceUnavailable) (재로그인 유도)
//   T3 IN-04: AuthCredential 이 아닌 pendingCredential → UnknownException · 로그인 0

import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:flutter_starter_kit/core/auth/provider_id.dart';
import 'package:flutter_starter_kit/core/error/app_exception.dart';
import 'package:flutter_starter_kit/core/error/result.dart';
import 'package:flutter_starter_kit/features/auth/data/auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/auth_mocks.dart';

class _MockUserCredential extends Mock implements fb.UserCredential {}

class _MockFbUser extends Mock implements fb.User {}

class _MockUserMetadata extends Mock implements fb.UserMetadata {}

class _FakeAuthCredential extends Fake implements fb.AuthCredential {}

class _FakeAppleAuthProvider extends Fake implements fb.AppleAuthProvider {}

/// 테스트가 직접 인스턴스화 가능한 pendingCredential 토큰 — `Object?` 보유
/// 경계 검증용 (실제 cast 는 repository boundary 에서만).
class _FakePendingCredential extends Fake implements fb.AuthCredential {}

void main() {
  late MockFirebaseAuth mockAuth;
  late MockGoogleSignIn mockGoogleSignIn;
  late MockFacebookAuth mockFacebookAuth;
  late MockSocialLinkInProgress mockSocialLinkInProgress;
  late MockKakaoSdkClient mockKakaoSdkClient;
  late MockNaverSdkClient mockNaverSdkClient;
  late MockLineSdkClient mockLineSdkClient;
  late MockFirebaseFunctions mockFunctions;
  late _MockFbUser mockCurrentUser;
  late _MockUserCredential mockLinkResult;
  late _MockUserMetadata mockMetadata;
  late AuthRepository repository;

  setUpAll(() {
    registerFallbackValue(_FakeAuthCredential());
    registerFallbackValue(_FakeAppleAuthProvider());
    registerFallbackValue(fb.AppleAuthProvider());
    registerFallbackValue(LoginTracking.enabled);
    registerFallbackValue(LoginBehavior.nativeWithFallback);
    registerFallbackValue(const <String>[]);
  });

  setUp(() {
    mockAuth = MockFirebaseAuth();
    mockGoogleSignIn = MockGoogleSignIn();
    mockFacebookAuth = MockFacebookAuth();
    mockSocialLinkInProgress = MockSocialLinkInProgress();
    mockKakaoSdkClient = MockKakaoSdkClient();
    mockNaverSdkClient = MockNaverSdkClient();
    mockLineSdkClient = MockLineSdkClient();
    mockFunctions = MockFirebaseFunctions();
    mockCurrentUser = _MockFbUser();
    mockLinkResult = _MockUserCredential();
    mockMetadata = _MockUserMetadata();

    repository = buildAuthRepository(
      auth: mockAuth,
      googleSignIn: mockGoogleSignIn,
      facebookAuth: mockFacebookAuth,
      socialLinkInProgress: mockSocialLinkInProgress,
      kakaoSdkClient: mockKakaoSdkClient,
      functions: mockFunctions,
      naverSdkClient: mockNaverSdkClient,
      lineSdkClient: mockLineSdkClient,
    );

    // _mapFirebaseUser 가 참조하는 fb.User getter default stub.
    when(() => mockCurrentUser.uid).thenReturn('linked-uid');
    when(() => mockCurrentUser.email).thenReturn('user@example.com');
    when(() => mockCurrentUser.emailVerified).thenReturn(true);
    when(() => mockCurrentUser.displayName).thenReturn('User');
    when(() => mockCurrentUser.photoURL).thenReturn(null);
    when(() => mockCurrentUser.isAnonymous).thenReturn(false);
    when(() => mockCurrentUser.metadata).thenReturn(mockMetadata);
    when(() => mockMetadata.creationTime).thenReturn(DateTime.utc(2026));
    when(() => mockCurrentUser.providerData).thenReturn(const []);

    when(() => mockLinkResult.user).thenReturn(mockCurrentUser);
  });

  group('T1 — pendingCredential 보존 (_mapAuthException arm)', () {
    test(
      'account-exists FirebaseAuthException(credential != null) → '
      'AccountExistsWithDifferentCredential.pendingCredential == 원본 e.credential',
      () async {
        final pending = _FakePendingCredential();
        when(
          () => mockAuth.signInWithEmailAndPassword(
            email: any(named: 'email'),
            password: any(named: 'password'),
          ),
        ).thenThrow(
          fb.FirebaseAuthException(
            code: 'account-exists-with-different-credential',
            email: 'collide@example.com',
            credential: pending,
          ),
        );
        // lookupSignInMethods enrichment 은 본 테스트 scope 밖 — callable 미stub
        // 시 graceful null fallback 이지만, enrichment 가 pendingCredential 을
        // carry-forward 하는지 검증한다.
        when(
          () => mockFunctions.httpsCallable(
            any(),
            options: any(named: 'options'),
          ),
        ).thenThrow(Exception('callable unavailable'));

        final result = await repository.signInWithEmail(
          email: 'collide@example.com',
          password: 'pw12345678',
        );

        final failure = result as Failure<dynamic>;
        final ex = failure.exception as AccountExistsWithDifferentCredential;
        expect(ex.pendingCredential, same(pending));
      },
    );
  });

  group('T3 — pendingCredential == null → ServiceUnavailable', () {
    test(
      'null pendingCredential → Result.failure(ServiceUnavailable)',
      () async {
        final result = await repository.linkPendingNativeCredential(
          existingProvider: AccountProvider.google,
          pendingCredential: null,
        );

        expect(result, isA<Failure<dynamic>>());
        final failure = result! as Failure<dynamic>;
        expect(failure.exception, isA<ServiceUnavailable>());
      },
    );

    // IN-04 (Phase 7 review): pendingCredential 은 `Object?` 이므로 null 이
    // 아니면서 AuthCredential 도 아닌 값이 도달할 수 있다. 이전 구현의
    // 무검사 `as` 캐스트는 TypeError 를 `on Object` 로 흘려보내
    // ServiceUnavailable ("잠시 후 다시 시도") 로 뭉갰다 — 재시도로 해소
    // 되지 않는 결정적 실패이므로 UnknownException 이어야 한다.
    test('IN-04: AuthCredential 이 아닌 pendingCredential → UnknownException '
        '(무검사 캐스트 제거) + 재인증 미수행', () async {
      when(() => mockAuth.currentUser).thenReturn(mockCurrentUser);

      final result = await repository.linkPendingNativeCredential(
        existingProvider: AccountProvider.google,
        pendingCredential: Object(),
      );

      expect(result, isA<Failure<dynamic>>());
      final failure = result! as Failure<dynamic>;
      expect(failure.exception, isA<UnknownException>());
      expect(failure.exception, isNot(isA<ServiceUnavailable>()));
      // 재인증 이전에 판정 — 무의미한 SDK OAuth 왕복 0.
      verifyNever(() => mockGoogleSignIn.authenticate());
      verifyNever(() => mockCurrentUser.linkWithCredential(any()));
    });
  });
}
