// Phase 16 Plan 16-06 Task 6.1 — SettingsRepository.requestAccountDeletion
// 단위 테스트.
//
// 검증 surface:
// - S1 happy path: fresh ID Token 발급 → deleteUserAccount callable invoke
//   → return void
// - S2 no current user: FirebaseAuth.instance.currentUser == null →
//   UnauthenticatedException throw
// - S3 callable unauthenticated (reauth required) →
//   ReauthenticationRequiredException throw
// - S4 callable internal → UnknownException throw
// - S5 PII redaction sentinel — idToken/email 본문 logger 미포함
//
// Phase 16 G-16-A6-2 추가 (_mapDeleteError taxonomy 정렬 —
// auth_repository._mapFunctionsException 과 동일 분류):
// - S6 unavailable → NoInternetConnection
// - S7 deadline-exceeded → NoInternetConnection
// - S8 resource-exhausted → TooManyRequests (Cloud Run 할당량 차단 실측)
//
// Phase 17 (D-24 정정 · D-43 · D-40 · D-44) 추가:
// - T-17-WD-01 SDK 계층 거부(App Check 차단) → AppCheckFailedException ·
//   Crashlytics 1회 (reason app_check_rejected_deleteUserAccount)
// - T-17-WD-02 reason reauthentication_required · permission-denied · reason
//   없는 errorUnauthenticated → ReauthenticationRequiredException (기록 0)
// - T-17-WD-03 unavailable + storage_cleanup_failed → ServiceUnavailable,
//   reason 없는 unavailable → NoInternetConnection (기존)

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/foundation.dart';
import 'package:flutter_starter_kit/core/crashlytics/crashlytics_service.dart';
import 'package:flutter_starter_kit/core/error/app_exception.dart';
import 'package:flutter_starter_kit/features/settings/data/settings_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockFirebaseAuth extends Mock implements fb.FirebaseAuth {}

class _MockFirebaseUser extends Mock implements fb.User {}

class _MockFirebaseFunctions extends Mock implements FirebaseFunctions {}

class _MockHttpsCallable extends Mock implements HttpsCallable {}

class _MockHttpsCallableResult extends Mock
    implements HttpsCallableResult<Object?> {}

class _FakeHttpsCallableOptions extends Fake implements HttpsCallableOptions {}

class _MockCrashlyticsService extends Mock implements CrashlyticsService {}

void main() {
  late _MockFirebaseAuth mockAuth;
  late _MockFirebaseUser mockUser;
  late _MockFirebaseFunctions mockFunctions;
  late _MockHttpsCallable mockDeleteCallable;
  late SettingsRepository repository;

  // S5 sentinel — fresh ID Token (의도적 distinct token 패턴 — 본문이
  // logger payload 에 포함되면 즉시 grep detect 가능).
  const freshIdToken = 'eyPII_SENTINEL_TOKEN_DO_NOT_LOG_THIS_PAYLOAD.body.sig';
  const collisionEmail = 's5-sensitive@example.com';

  setUpAll(() {
    registerFallbackValue(<String, dynamic>{});
    registerFallbackValue(_FakeHttpsCallableOptions());
  });

  setUp(() {
    mockAuth = _MockFirebaseAuth();
    mockUser = _MockFirebaseUser();
    mockFunctions = _MockFirebaseFunctions();
    mockDeleteCallable = _MockHttpsCallable();

    repository = SettingsRepository(auth: mockAuth, functions: mockFunctions);

    when(
      () => mockFunctions.httpsCallable(
        'deleteUserAccount',
        options: any(named: 'options'),
      ),
    ).thenReturn(mockDeleteCallable);
  });

  void stubCurrentUserWithFreshToken({String token = freshIdToken}) {
    when(() => mockAuth.currentUser).thenReturn(mockUser);
    when(() => mockUser.uid).thenReturn('uid-s5');
    when(() => mockUser.email).thenReturn(collisionEmail);
    when(() => mockUser.getIdToken(any())).thenAnswer((_) async => token);
  }

  void stubCallableSuccess() {
    final mockResult = _MockHttpsCallableResult();
    when(() => mockResult.data).thenReturn(<String, dynamic>{'ok': true});
    when(
      () => mockDeleteCallable.call<Object?>(any()),
    ).thenAnswer((_) async => mockResult);
  }

  group('Phase 16 D-06 — SettingsRepository.requestAccountDeletion', () {
    test(
      'S1 happy path — fresh ID Token + callable success → return void',
      () async {
        stubCurrentUserWithFreshToken();
        stubCallableSuccess();

        await repository.requestAccountDeletion();

        // fresh ID Token 발급 (forceRefresh=true) 검증.
        verify(() => mockUser.getIdToken(true)).called(1);
        // deleteUserAccount callable 호출 검증 (idToken payload 전달).
        verify(
          () => mockDeleteCallable.call<Object?>(<String, dynamic>{
            'idToken': freshIdToken,
          }),
        ).called(1);
      },
    );

    test(
      'S2 no current user — currentUser==null → UnauthenticatedException',
      () async {
        when(() => mockAuth.currentUser).thenReturn(null);

        await expectLater(
          repository.requestAccountDeletion(),
          throwsA(isA<UnauthenticatedException>()),
        );

        // callable 호출 안 됨.
        verifyNever(() => mockDeleteCallable.call<Object?>(any()));
      },
    );

    test('S3 callable unauthenticated (reauth required) → '
        'ReauthenticationRequiredException', () async {
      stubCurrentUserWithFreshToken();
      when(() => mockDeleteCallable.call<Object?>(any())).thenThrow(
        FirebaseFunctionsException(
          code: 'unauthenticated',
          message: 'errorReauthenticationRequired',
        ),
      );

      await expectLater(
        repository.requestAccountDeletion(),
        throwsA(isA<ReauthenticationRequiredException>()),
      );
    });

    test('S4 callable internal (server fail) → UnknownException', () async {
      stubCurrentUserWithFreshToken();
      when(() => mockDeleteCallable.call<Object?>(any())).thenThrow(
        FirebaseFunctionsException(code: 'internal', message: 'errorUnknown'),
      );

      await expectLater(
        repository.requestAccountDeletion(),
        throwsA(isA<UnknownException>()),
      );
    });

    test(
      'S5 PII invariant — debugPrint payload 가 idToken / email 본문 미포함',
      () async {
        stubCurrentUserWithFreshToken();
        when(() => mockDeleteCallable.call<Object?>(any())).thenThrow(
          FirebaseFunctionsException(code: 'internal', message: 'server boom'),
        );

        final logs = <String>[];
        final originalPrint = debugPrint;
        debugPrint = (String? message, {int? wrapWidth}) {
          if (message != null) logs.add(message);
        };

        try {
          try {
            await repository.requestAccountDeletion();
          } on UnknownException {
            // expected
          }

          for (final log in logs) {
            // idToken 본문 fragment 미노출 (S5 sentinel).
            expect(log, isNot(contains('PII_SENTINEL_TOKEN')));
            expect(log, isNot(contains(freshIdToken)));
            // email 본문 fragment 미노출 (local-part / 전체 모두).
            expect(log, isNot(contains('s5-sensitive')));
            expect(log, isNot(contains(collisionEmail)));
          }
        } finally {
          debugPrint = originalPrint;
        }
      },
    );
  });

  group('Phase 16 G-16-A6-2 — _mapDeleteError taxonomy 정렬', () {
    /// [code] 로 실패하는 deleteUserAccount callable 을 스텁한다.
    void stubCallableFailure(String code) {
      stubCurrentUserWithFreshToken();
      when(
        () => mockDeleteCallable.call<Object?>(any()),
      ).thenThrow(FirebaseFunctionsException(code: code, message: code));
    }

    test('S6 unavailable → NoInternetConnection', () async {
      stubCallableFailure('unavailable');

      await expectLater(
        repository.requestAccountDeletion(),
        throwsA(isA<NoInternetConnection>()),
      );
    });

    test('S7 deadline-exceeded → NoInternetConnection', () async {
      stubCallableFailure('deadline-exceeded');

      await expectLater(
        repository.requestAccountDeletion(),
        throwsA(isA<NoInternetConnection>()),
      );
    });

    test(
      'S8 resource-exhausted → TooManyRequests (Cloud Run 할당량 차단)',
      () async {
        // 2026-09-07 실측: 할당량 차단이 UnknownException 으로 뭉개져
        // "회원탈퇴에 실패했습니다" 로 표시되었다 — 재시도 가능 오류로 분리.
        stubCallableFailure('resource-exhausted');

        await expectLater(
          repository.requestAccountDeletion(),
          throwsA(isA<TooManyRequests>()),
        );
      },
    );
  });

  group('10-REVIEW WR-03/WR-20 — ID Token 발급 실패 매핑', () {
    void stubCurrentUser() {
      when(() => mockAuth.currentUser).thenReturn(mockUser);
      when(() => mockUser.uid).thenReturn('uid-s5');
      when(() => mockUser.email).thenReturn(collisionEmail);
    }

    test(
      'S9 WR-03 — getIdToken 네트워크 실패 → NoInternetConnection (raw 누출 없음)',
      () async {
        stubCurrentUser();
        when(
          () => mockUser.getIdToken(any()),
        ).thenThrow(fb.FirebaseAuthException(code: 'network-request-failed'));

        await expectLater(
          repository.requestAccountDeletion(),
          throwsA(isA<NoInternetConnection>()),
        );
        verifyNever(() => mockDeleteCallable.call<Object?>(any()));
      },
    );

    test(
      'S10 WR-03 — getIdToken 토큰 만료 → ReauthenticationRequiredException',
      () async {
        stubCurrentUser();
        when(
          () => mockUser.getIdToken(any()),
        ).thenThrow(fb.FirebaseAuthException(code: 'user-token-expired'));

        await expectLater(
          repository.requestAccountDeletion(),
          throwsA(isA<ReauthenticationRequiredException>()),
        );
        verifyNever(() => mockDeleteCallable.call<Object?>(any()));
      },
    );

    test('S11 WR-20 — getIdToken 이 null → 재인증 필요 (callable 미호출)', () async {
      // null 을 payload 에 실어 보내면 서버가 invalid-argument 로 거절하고
      // UnknownException 으로 뭉개져 원인과 반대 안내가 나간다.
      stubCurrentUser();
      when(() => mockUser.getIdToken(any())).thenAnswer((_) async => null);
      stubCallableSuccess();

      await expectLater(
        repository.requestAccountDeletion(),
        throwsA(isA<ReauthenticationRequiredException>()),
      );
      verifyNever(() => mockDeleteCallable.call<Object?>(any()));
    });

    test('S12 WR-20 — getIdToken 이 빈 문자열 → 재인증 필요 (callable 미호출)', () async {
      stubCurrentUser();
      when(() => mockUser.getIdToken(any())).thenAnswer((_) async => '');
      stubCallableSuccess();

      await expectLater(
        repository.requestAccountDeletion(),
        throwsA(isA<ReauthenticationRequiredException>()),
      );
      verifyNever(() => mockDeleteCallable.call<Object?>(any()));
    });
  });

  group('Phase 17 D-24 정정 · D-43 · D-40 — _mapDeleteError 원인별 분기', () {
    late _MockCrashlyticsService crashlytics;
    late SettingsRepository appCheckRepository;

    setUpAll(() {
      registerFallbackValue(StackTrace.empty);
    });

    setUp(() {
      crashlytics = _MockCrashlyticsService();
      when(
        () => crashlytics.recordError(
          any(),
          any(),
          reason: any(named: 'reason'),
          fatal: any(named: 'fatal'),
        ),
      ).thenAnswer((_) async {});
      appCheckRepository = SettingsRepository(
        auth: mockAuth,
        functions: mockFunctions,
        crashlytics: crashlytics,
      );
    });

    /// deleteUserAccount callable 이 [code] · [message] · [details] 로
    /// 거부하도록 스텁한다.
    void stubRejection(String code, {String? message, Object? details}) {
      stubCurrentUserWithFreshToken();
      when(() => mockDeleteCallable.call<Object?>(any())).thenThrow(
        FirebaseFunctionsException(
          code: code,
          message: message ?? code,
          details: details,
        ),
      );
    }

    /// Crashlytics 기록이 한 번도 없었음을 단언한다.
    void expectNoRecord() {
      verifyNever(
        () => crashlytics.recordError(
          any(),
          any(),
          reason: any(named: 'reason'),
          fatal: any(named: 'fatal'),
        ),
      );
    }

    test(
      'T-17-WD-01 SDK 계층 거부(App Check) → AppCheckFailedException · 기록 1회',
      () async {
        stubRejection('unauthenticated', message: 'Unauthenticated');

        await expectLater(
          appCheckRepository.requestAccountDeletion(),
          throwsA(
            allOf(
              isA<AppCheckFailedException>(),
              isNot(isA<ReauthenticationRequiredException>()),
            ),
          ),
        );
        verify(
          () => crashlytics.recordError(
            any(that: isA<FirebaseFunctionsException>()),
            any(),
            reason: 'app_check_rejected_deleteUserAccount',
          ),
        ).called(1);
      },
    );

    test(
      'T-17-WD-02 reason reauthentication_required 가 먼저 — 재인증 · 기록 0',
      () async {
        stubRejection(
          'unauthenticated',
          message: 'Unauthenticated',
          details: const <String, Object?>{
            'reason': 'reauthentication_required',
          },
        );

        await expectLater(
          appCheckRepository.requestAccountDeletion(),
          throwsA(isA<ReauthenticationRequiredException>()),
        );
        expectNoRecord();
      },
    );

    test('T-17-WD-02 permission-denied → 재인증 (기존) · 기록 0', () async {
      stubRejection('permission-denied', message: 'errorUnauthenticated');

      await expectLater(
        appCheckRepository.requestAccountDeletion(),
        throwsA(isA<ReauthenticationRequiredException>()),
      );
      expectNoRecord();
    });

    test(
      'T-17-WD-02 reason 없는 unauthenticated(errorUnauthenticated) → 재인증 (기존) · 기록 0',
      () async {
        stubRejection('unauthenticated', message: 'errorUnauthenticated');

        await expectLater(
          appCheckRepository.requestAccountDeletion(),
          throwsA(isA<ReauthenticationRequiredException>()),
        );
        expectNoRecord();
      },
    );

    test(
      'T-17-WD-03 unavailable + storage_cleanup_failed → ServiceUnavailable · 기록 0',
      () async {
        stubRejection(
          'unavailable',
          message: 'errorServiceUnavailable',
          details: const <String, Object?>{'reason': 'storage_cleanup_failed'},
        );

        await expectLater(
          appCheckRepository.requestAccountDeletion(),
          throwsA(isA<ServiceUnavailable>()),
        );
        expectNoRecord();
      },
    );

    test(
      'T-17-WD-03 reason 없는 unavailable → NoInternetConnection (기존)',
      () async {
        stubRejection('unavailable', message: 'errorServiceUnavailable');

        await expectLater(
          appCheckRepository.requestAccountDeletion(),
          throwsA(isA<NoInternetConnection>()),
        );
        expectNoRecord();
      },
    );

    test('OFFLINE-DELETE-01: unknown(details 없음 · iOS 오프라인) → '
        'NoInternetConnection · 기록 0', () async {
      stubRejection(
        'unknown',
        message: 'The Internet connection appears to be offline.',
      );

      await expectLater(
        appCheckRepository.requestAccountDeletion(),
        throwsA(isA<NoInternetConnection>()),
      );
      expectNoRecord();
    });

    test(
      'OFFLINE-DELETE-02: unknown(details 있음) → UnknownException(기본 갈래) · 기록 0',
      () async {
        stubRejection(
          'unknown',
          details: const <String, Object?>{'source': 'server'},
        );

        await expectLater(
          appCheckRepository.requestAccountDeletion(),
          throwsA(isA<UnknownException>()),
        );
        expectNoRecord();
      },
    );
  });
}
