// 로그인 이벤트 자리의 값 · 실패 묶음 · 앱 함수 가드 · 정식 사용자 판정을 고정한다.
// 값의 고정 문자열은 앱이 Analytics 파라미터에 그대로 쓰는 계약이라 문자열
// 그대로 단언한다.
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter_kit/core/auth/provider_id.dart';
import 'package:flutter_starter_kit/core/error/app_exception.dart';
import 'package:flutter_starter_kit/core/providers/firebase_providers.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_helpers/app_login_event_dispatch.dart';
import 'package:flutter_starter_kit/features/auth/presentation/app_login_event_slot.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart'
    show ProviderListenable;

/// [fb.FirebaseAuth] mock.
class _MockFirebaseAuth extends Mock implements fb.FirebaseAuth {}

/// [fb.User] mock.
class _MockFirebaseUser extends Mock implements fb.User {}

/// GA4 파라미터 값으로 쓸 수 있는 고정 문자열 꼴.
final RegExp _snakeCaseValue = RegExp(r'^[a-z][a-z0-9_]*$');

/// 시험용 입력 — 읽기 함수는 부르면 실패한다.
AppLoginEventInput _inputOf(AppLoginEvent event) => AppLoginEventInput(
  event: event,
  read: <T>(ProviderListenable<T> provider) =>
      throw StateError('read is not expected'),
);

/// 시험용 이벤트 하나.
const AppLoginEvent _openedOnSheet = AppLoginEvent(
  kind: AppLoginEventKind.opened,
  surface: AppLoginSurface.loginSheet,
);

/// 마이크로태스크를 비운다(시간을 기다리지 않는다).
Future<void> _drainMicrotasks() => Future<void>.delayed(Duration.zero);

void main() {
  group('로그인 이벤트 킷 파일', () {
    test('T-34-VALUE-01: 네 enum 의 값이 정한 고정 snake_case 문자열이다', () {
      expect(
        AppLoginEventKind.values.map((AppLoginEventKind v) => v.value),
        <String>['opened', 'pressed', 'finished', 'closed'],
      );
      expect(
        AppLoginSurface.values.map((AppLoginSurface v) => v.value),
        <String>['login_sheet', 'login_screen'],
      );
      expect(
        AppLoginOutcome.values.map((AppLoginOutcome v) => v.value),
        <String>['success', 'cancelled', 'failed'],
      );
      expect(
        AppLoginFailure.values.map((AppLoginFailure v) => v.value),
        <String>[
          'network',
          'account_exists',
          'too_many_requests',
          'user_disabled',
          'app_check_denied',
          'credential_rejected',
          'service_unavailable',
          'other',
        ],
      );
      final all = <String>[
        ...AppLoginEventKind.values.map((AppLoginEventKind v) => v.value),
        ...AppLoginSurface.values.map((AppLoginSurface v) => v.value),
        ...AppLoginOutcome.values.map((AppLoginOutcome v) => v.value),
        ...AppLoginFailure.values.map((AppLoginFailure v) => v.value),
        ...AccountProvider.values.map((AccountProvider v) => v.slug),
      ];
      expect(all, hasLength(4 + 2 + 3 + 8 + 7));
      for (final value in all) {
        expect(value, matches(_snakeCaseValue), reason: value);
        expect(value.length, lessThanOrEqualTo(100), reason: value);
      }
    });

    test('T-34-FAILURE-01: 킷 오류 하나하나가 정한 실패 묶음으로 나뉜다', () {
      final rows = <(AppException, AppLoginFailure)>[
        (const ConnectionTimeout(), AppLoginFailure.network),
        (const NoInternetConnection(), AppLoginFailure.network),
        (const RequestTimeout(), AppLoginFailure.network),
        (const InvalidCredentials(), AppLoginFailure.credentialRejected),
        (const UserNotFound(), AppLoginFailure.other),
        (const EmailAlreadyInUse(), AppLoginFailure.other),
        (const WeakPassword(), AppLoginFailure.other),
        (const SessionExpired(), AppLoginFailure.other),
        (const InvalidEmail(), AppLoginFailure.other),
        (const UserDisabled(), AppLoginFailure.userDisabled),
        (const TooManyRequests(), AppLoginFailure.tooManyRequests),
        (
          const AccountExistsWithDifferentCredential(
            email: 'pii-34@example.com',
          ),
          AppLoginFailure.accountExists,
        ),
        (
          const AccountExistsWithDifferentCredential(
            email: 'pii-34@example.com',
            existingProvider: AccountProvider.kakao,
          ),
          AppLoginFailure.accountExists,
        ),
        (const AccountAlreadyLinked(), AppLoginFailure.other),
        (const ProviderAlreadyLinkedToThisAccount(), AppLoginFailure.other),
        (const ProviderNotLinked(), AppLoginFailure.other),
        (const UnlinkLastCredentialRejected(), AppLoginFailure.other),
        (const ReauthenticationRequiredException(), AppLoginFailure.other),
        (const UnauthenticatedException(), AppLoginFailure.other),
        (const ReauthUserMismatch(), AppLoginFailure.other),
        (const ReauthMethodUnavailable(), AppLoginFailure.other),
        (const InternalServerError(), AppLoginFailure.serviceUnavailable),
        (const ServiceUnavailable(), AppLoginFailure.serviceUnavailable),
        (const AppCheckFailedException(), AppLoginFailure.appCheckDenied),
        (const ProviderMisconfigured(), AppLoginFailure.other),
        (const InvalidInput(), AppLoginFailure.other),
        (const NotificationSettingsUpdateException(), AppLoginFailure.other),
        (const ProfilePhotoUploadException(), AppLoginFailure.other),
        (const ProfilePhotoRejectedException(), AppLoginFailure.other),
        (const ProfilePhotoRemoveException(), AppLoginFailure.other),
        (const UnknownException(), AppLoginFailure.credentialRejected),
      ];
      // 킷 오류 30종 + 계정 충돌의 기존 수단 있음 1행.
      expect(rows, hasLength(31));
      for (final (AppException error, AppLoginFailure expected) in rows) {
        expect(
          classifyAppLoginFailure(error),
          expected,
          reason: error.runtimeType.toString(),
        );
      }
    });

    test('T-34-FAILURE-02: 킷 오류 계층이 아닌 오류는 서비스 문제 묶음이다', () {
      expect(
        classifyAppLoginFailure(StateError('raw')),
        AppLoginFailure.serviceUnavailable,
      );
      expect(
        classifyAppLoginFailure(Exception('raw')),
        AppLoginFailure.serviceUnavailable,
      );
    });

    test('T-34-GUARD-01: 앱 함수가 던지거나 실패한 Future 를 돌려주거나 끝나지 '
        '않아도 곧바로 돌아오고 잡히지 않은 오류가 없다', () async {
      final uncaught = <Object>[];
      final neverEnding = Completer<void>();
      final handlers = <AppLoginEventHandler>[
        (AppLoginEventInput input) => throw StateError('sync'),
        (AppLoginEventInput input) => Future<void>.error(StateError('async')),
        (AppLoginEventInput input) async => throw StateError('async body'),
        (AppLoginEventInput input) => Future<bool>.error(StateError('typed')),
        (AppLoginEventInput input) => neverEnding.future,
      ];
      await runZonedGuarded(() async {
        for (final handler in handlers) {
          expect(
            () => dispatchAppLoginEvent(handler, _inputOf(_openedOnSheet)),
            returnsNormally,
          );
        }
        await _drainMicrotasks();
      }, (Object error, StackTrace stack) => uncaught.add(error));
      await _drainMicrotasks();

      expect(uncaught, isEmpty);
      expect(neverEnding.isCompleted, isFalse);
    });

    test('T-34-GUARD-02: 앱 함수의 오류는 debug 로그에 타입만 남고 메시지가 '
        '남지 않는다', () async {
      final logs = <String>[];
      final DebugPrintCallback originalPrint = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) {
        if (message != null) logs.add(message);
      };
      addTearDown(() => debugPrint = originalPrint);

      dispatchAppLoginEvent(
        (AppLoginEventInput input) =>
            throw StateError('pii-34@example.com secret-cause-34'),
        _inputOf(_openedOnSheet),
      );
      dispatchAppLoginEvent(
        (AppLoginEventInput input) => Future<void>.error(
          StateError('pii-34@example.com secret-cause-34'),
        ),
        _inputOf(_openedOnSheet),
      );
      await _drainMicrotasks();

      expect(logs, hasLength(2));
      for (final log in logs) {
        expect(log, contains('StateError'));
        expect(log, isNot(contains('pii-34')));
        expect(log, isNot(contains('secret-cause-34')));
        expect(log, isNot(contains('@')));
      }
    });

    test('T-34-SIGNED-01: 정식 사용자일 때만 로그인한 것으로 판정한다', () {
      ProviderContainer containerWith({
        required bool isInitialized,
        fb.FirebaseAuth? auth,
      }) {
        final container = ProviderContainer(
          overrides: [
            isFirebaseInitializedProvider.overrideWithValue(isInitialized),
            if (auth != null) firebaseAuthProvider.overrideWithValue(auth),
          ],
        );
        addTearDown(container.dispose);
        return container;
      }

      fb.FirebaseAuth authWith(fb.User? user) {
        final auth = _MockFirebaseAuth();
        when(() => auth.currentUser).thenReturn(user);
        return auth;
      }

      fb.User userWith({required bool isAnonymous}) {
        final user = _MockFirebaseUser();
        when(() => user.isAnonymous).thenReturn(isAnonymous);
        return user;
      }

      final fb.FirebaseAuth signedIn = authWith(userWith(isAnonymous: false));
      expect(
        readLoginSignedIn(containerWith(isInitialized: false, auth: signedIn)),
        isFalse,
      );
      expect(
        readLoginSignedIn(
          containerWith(isInitialized: true, auth: authWith(null)),
        ),
        isFalse,
      );
      expect(
        readLoginSignedIn(
          containerWith(
            isInitialized: true,
            auth: authWith(userWith(isAnonymous: true)),
          ),
        ),
        isFalse,
      );
      expect(
        readLoginSignedIn(containerWith(isInitialized: true, auth: signedIn)),
        isTrue,
      );
      // 인증 provider 를 덮지 않으면 읽기가 실패한다 — 거짓이다.
      expect(readLoginSignedIn(containerWith(isInitialized: true)), isFalse);
    });

    test('T-34-EVENT-01: 이벤트는 값으로 같고 문자열은 고정 문자열만 싣는다', () {
      const event = AppLoginEvent(
        kind: AppLoginEventKind.finished,
        surface: AppLoginSurface.loginSheet,
        method: AccountProvider.google,
        outcome: AppLoginOutcome.failed,
        failure: AppLoginFailure.accountExists,
      );
      // const 정규화를 피해 다른 인스턴스로 만든다.
      final same = AppLoginEvent(
        kind: AppLoginEventKind.values.byName('finished'),
        surface: AppLoginSurface.loginSheet,
        method: AccountProvider.google,
        outcome: AppLoginOutcome.failed,
        failure: AppLoginFailure.accountExists,
      );
      expect(identical(event, same), isFalse);
      expect(same, event);
      expect(same.hashCode, event.hashCode);
      expect(
        event,
        isNot(
          const AppLoginEvent(
            kind: AppLoginEventKind.finished,
            surface: AppLoginSurface.loginSheet,
            method: AccountProvider.google,
            outcome: AppLoginOutcome.failed,
            failure: AppLoginFailure.network,
          ),
        ),
      );
      expect(
        event,
        isNot(
          const AppLoginEvent(
            kind: AppLoginEventKind.finished,
            surface: AppLoginSurface.loginScreen,
            method: AccountProvider.google,
            outcome: AppLoginOutcome.failed,
            failure: AppLoginFailure.accountExists,
          ),
        ),
      );
      expect(
        event.toString(),
        'AppLoginEvent(finished, login_sheet, google, failed, account_exists)',
      );
    });

    test('T-34-EVENT-02: 다섯 필드 중 하나만 달라도 이벤트는 서로 다르다', () {
      const base = AppLoginEvent(
        kind: AppLoginEventKind.finished,
        surface: AppLoginSurface.loginSheet,
        method: AccountProvider.google,
        outcome: AppLoginOutcome.failed,
        failure: AppLoginFailure.accountExists,
      );
      const differByKind = AppLoginEvent(
        kind: AppLoginEventKind.pressed,
        surface: AppLoginSurface.loginSheet,
        method: AccountProvider.google,
        outcome: AppLoginOutcome.failed,
        failure: AppLoginFailure.accountExists,
      );
      const differBySurface = AppLoginEvent(
        kind: AppLoginEventKind.finished,
        surface: AppLoginSurface.loginScreen,
        method: AccountProvider.google,
        outcome: AppLoginOutcome.failed,
        failure: AppLoginFailure.accountExists,
      );
      const differByMethod = AppLoginEvent(
        kind: AppLoginEventKind.finished,
        surface: AppLoginSurface.loginSheet,
        method: AccountProvider.apple,
        outcome: AppLoginOutcome.failed,
        failure: AppLoginFailure.accountExists,
      );
      const differByOutcome = AppLoginEvent(
        kind: AppLoginEventKind.finished,
        surface: AppLoginSurface.loginSheet,
        method: AccountProvider.google,
        outcome: AppLoginOutcome.cancelled,
        failure: AppLoginFailure.accountExists,
      );
      const differByFailure = AppLoginEvent(
        kind: AppLoginEventKind.finished,
        surface: AppLoginSurface.loginSheet,
        method: AccountProvider.google,
        outcome: AppLoginOutcome.failed,
        failure: AppLoginFailure.network,
      );
      expect(base == differByKind, isFalse);
      expect(base == differBySurface, isFalse);
      expect(base == differByMethod, isFalse);
      expect(base == differByOutcome, isFalse);
      expect(base == differByFailure, isFalse);
    });
  });
}
