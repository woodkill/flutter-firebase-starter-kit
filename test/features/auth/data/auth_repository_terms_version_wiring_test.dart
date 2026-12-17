// 약관 버전 → Custom Token payload 배선 시험.
//
// 실제 `authRepositoryProvider` 와 실제 `termsProvider` 를 만들고, factory 가
// watch 하는 SDK 경계만 mock 으로 바꾼다. `readTermsAcceptanceSnapshot` 을
// 주입하지 않는다 — 주입한 map 은 `termsVersionProvider` 를 거치지 않아 버전을
// 올린 앱의 payload 를 아무것도 증명하지 못한다.
//
// 흐름: `termsVersionProvider` 를 「지금 값 + 1」 로 override → 실제
// `accept()` → Kakao · Naver · LINE 로그인 → callable 에 실제로 넘어간
// `termsAcceptanceSnapshot.version` 이 올린 값이다. 대조 시험은 override 없이
// 같은 흐름이 지금 값을 보낸다 — override 가 값을 바꾸는 유일한 손잡이다.
//
// 시험 값은 `TermsNotifier.currentVersion` 기준이라 사용자 파일의 약관 버전을
// 올린 트리에서도 그대로 통과한다.

import 'package:cloud_functions/cloud_functions.dart' hide Result;
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter_kit/core/crashlytics/crashlytics_service.dart';
import 'package:flutter_starter_kit/core/error/result.dart';
import 'package:flutter_starter_kit/core/providers/firebase_providers.dart';
import 'package:flutter_starter_kit/features/auth/data/auth_repository.dart';
import 'package:flutter_starter_kit/features/auth/data/kakao_sdk_client.dart';
import 'package:flutter_starter_kit/features/auth/data/line_sdk_client.dart';
import 'package:flutter_starter_kit/features/auth/data/naver_sdk_client.dart';
import 'package:flutter_starter_kit/features/auth/data/naver_sign_in_result.dart';
import 'package:flutter_starter_kit/features/terms/presentation/terms_notifier.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/auth_mocks.dart';

class _MockFbUser extends Mock implements fb.User {}

class _MockUserMetadata extends Mock implements fb.UserMetadata {}

class _MockUserCredential extends Mock implements fb.UserCredential {}

class _MockHttpsCallable extends Mock implements HttpsCallable {}

class _MockHttpsCallableResult extends Mock
    implements HttpsCallableResult<Map<String, dynamic>> {}

void main() {
  late MockFirebaseAuth mockAuth;
  late MockKakaoSdkClient mockKakaoSdkClient;
  late MockNaverSdkClient mockNaverSdkClient;
  late MockLineSdkClient mockLineSdkClient;
  late MockFirebaseFunctions mockFunctions;
  late _MockHttpsCallable mockCallable;

  setUpAll(() {
    registerFallbackValue(<String, dynamic>{});
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});

    mockAuth = MockFirebaseAuth();
    mockKakaoSdkClient = MockKakaoSdkClient();
    mockNaverSdkClient = MockNaverSdkClient();
    mockLineSdkClient = MockLineSdkClient();
    mockFunctions = MockFirebaseFunctions();
    mockCallable = _MockHttpsCallable();
    final mockCredential = _MockUserCredential();
    final mockFbUser = _MockFbUser();
    final mockMetadata = _MockUserMetadata();

    // Custom Token 세 흐름 공통 — SDK 1회성 토큰 finally logout.
    when(() => mockKakaoSdkClient.logout()).thenAnswer((_) async {});
    when(() => mockNaverSdkClient.logout()).thenAnswer((_) async {});
    when(() => mockLineSdkClient.logout()).thenAnswer((_) async {});

    // callable 기본 배선 — customToken 응답.
    when(
      () => mockFunctions.httpsCallable(any(), options: any(named: 'options')),
    ).thenReturn(mockCallable);
    final callableResult = _MockHttpsCallableResult();
    when(
      () => callableResult.data,
    ).thenReturn(<String, dynamic>{'customToken': 'CT'});
    when(
      () => mockCallable.call<Map<String, dynamic>>(any()),
    ).thenAnswer((_) async => callableResult);

    // signInWithCustomToken → 정식 사용자 credential.
    when(() => mockFbUser.uid).thenReturn('ct-uid');
    when(() => mockFbUser.email).thenReturn('user@example.com');
    // emailVerified=true 로 인증 메일 자동 발송이 일어나지 않는다.
    when(() => mockFbUser.emailVerified).thenReturn(true);
    when(() => mockFbUser.displayName).thenReturn('User');
    when(() => mockFbUser.photoURL).thenReturn(null);
    when(() => mockFbUser.isAnonymous).thenReturn(false);
    when(() => mockFbUser.metadata).thenReturn(mockMetadata);
    when(() => mockMetadata.creationTime).thenReturn(DateTime.utc(2026));
    when(() => mockFbUser.providerData).thenReturn(const <fb.UserInfo>[]);
    when(() => mockCredential.user).thenReturn(mockFbUser);
    when(
      () => mockAuth.signInWithCustomToken('CT'),
    ).thenAnswer((_) async => mockCredential);

    // 세 수단 SDK 성공 fixture.
    when(() => mockKakaoSdkClient.signIn()).thenAnswer(
      (_) async => const KakaoSignInResult(idToken: 'KIDT', nonce: 'KNONCE'),
    );
    when(
      () => mockNaverSdkClient.signIn(),
    ).thenAnswer((_) async => const NaverAppSignIn(accessToken: 'NAT'));
    when(() => mockLineSdkClient.signIn()).thenAnswer(
      (_) async => const LineSignInResult(
        idToken: 'LIDT',
        nonce: 'LNONCE',
        accessToken: 'line-at',
      ),
    );
  });

  /// 실제 `authRepositoryProvider` · `termsProvider` 를 쓰는 container 를
  /// 만든다 — SDK 경계만 mock 으로 바꾸고, [termsVersion] 이 null 이 아니면
  /// `termsVersionProvider` 를 그 값으로 바꾼다.
  ProviderContainer createContainer({int? termsVersion}) {
    final container = ProviderContainer(
      overrides: [
        firebaseAuthProvider.overrideWithValue(mockAuth),
        googleSignInProvider.overrideWithValue(MockGoogleSignIn()),
        facebookAuthProvider.overrideWithValue(MockFacebookAuth()),
        kakaoSdkClientProvider.overrideWithValue(mockKakaoSdkClient),
        firebaseFunctionsProvider.overrideWithValue(mockFunctions),
        naverSdkClientProvider.overrideWithValue(mockNaverSdkClient),
        lineSdkClientProvider.overrideWithValue(mockLineSdkClient),
        crashlyticsServiceProvider.overrideWithValue(
          CrashlyticsService.disabled,
        ),
        if (termsVersion != null)
          termsVersionProvider.overrideWithValue(termsVersion),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  /// 실제 notifier 로 필수 약관에 동의한다.
  Future<void> acceptTerms(ProviderContainer container) async {
    final result = await container
        .read(termsProvider.notifier)
        .accept(service: true, privacy: true, marketing: false);
    expect(result, isA<Success<void>>());
  }

  /// callable 에 실제로 넘어간 payload 의 약관 snapshot `version` 을 돌려준다.
  Object? capturedSnapshotVersion() {
    final payload = verify(
      () => mockCallable.call<Map<String, dynamic>>(captureAny()),
    ).captured.cast<Map<String, dynamic>>().single;
    final snapshot = payload['termsAcceptanceSnapshot'];
    expect(snapshot, isA<Map<String, dynamic>>());
    return (snapshot! as Map<String, dynamic>)['version'];
  }

  group('약관 버전을 올린 앱의 Custom Token payload', () {
    test('NUU-WIRE-01 Kakao 로그인 payload 의 약관 버전이 올린 값이다', () async {
      const raised = TermsNotifier.currentVersion + 1;
      final container = createContainer(termsVersion: raised);
      await acceptTerms(container);

      final result = await container
          .read(authRepositoryProvider)
          .signInWithKakao();

      expect(result, isA<Success<dynamic>>());
      expect(capturedSnapshotVersion(), raised);
    });

    test('NUU-WIRE-02 Naver 로그인 payload 의 약관 버전이 올린 값이다', () async {
      const raised = TermsNotifier.currentVersion + 1;
      final container = createContainer(termsVersion: raised);
      await acceptTerms(container);

      final result = await container
          .read(authRepositoryProvider)
          .signInWithNaver();

      expect(result, isA<Success<dynamic>>());
      expect(capturedSnapshotVersion(), raised);
    });

    test('NUU-WIRE-03 LINE 로그인 payload 의 약관 버전이 올린 값이다', () async {
      const raised = TermsNotifier.currentVersion + 1;
      final container = createContainer(termsVersion: raised);
      await acceptTerms(container);

      final result = await container
          .read(authRepositoryProvider)
          .signInWithLine();

      expect(result, isA<Success<dynamic>>());
      expect(capturedSnapshotVersion(), raised);
    });

    test('NUU-WIRE-04 override 가 없으면 같은 흐름의 약관 버전이 지금 값이다', () async {
      final container = createContainer();
      await acceptTerms(container);

      final result = await container
          .read(authRepositoryProvider)
          .signInWithKakao();

      expect(result, isA<Success<dynamic>>());
      expect(capturedSnapshotVersion(), TermsNotifier.currentVersion);
    });
  });
}
