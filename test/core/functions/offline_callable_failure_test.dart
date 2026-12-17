// callable 오프라인 판정 isOfflineCallableFailure 의 참 · 거짓 모양.
//
//   OFFLINE-PRED-01: 참 — unavailable · deadline-exceeded · details 없는 unknown
//                    (message 와 무관)
//   OFFLINE-PRED-02: 참 — unavailable 은 details 가 있어도 참이다
//   OFFLINE-PRED-03: 거짓 — details 있는 unknown · 그 밖 code
//
// 네 매퍼가 이 판정을 쓰는지는 매퍼 시험의 OFFLINE-AUTH · OFFLINE-DELETE ·
// OFFLINE-DISCONNECT · OFFLINE-PUSH 가 본다. 시험은 Dart 쪽 예외 모양만 만든다.

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_starter_kit/core/functions/offline_callable_failure.dart';
import 'package:flutter_test/flutter_test.dart';

/// [code] · [details] · [message] 로 callable 실패를 만든다.
FirebaseFunctionsException _failure(
  String code, {
  Object? details,
  String message = 'x',
}) =>
    FirebaseFunctionsException(code: code, message: message, details: details);

void main() {
  group('callable 오프라인 판정 isOfflineCallableFailure', () {
    test('OFFLINE-PRED-01: 참 — unavailable · deadline-exceeded · details 없는 '
        'unknown', () {
      expect(isOfflineCallableFailure(_failure('unavailable')), isTrue);
      expect(isOfflineCallableFailure(_failure('deadline-exceeded')), isTrue);
      // iOS 오프라인 모양 — message 는 기기 언어로 바뀌므로 보지 않는다.
      expect(
        isOfflineCallableFailure(
          _failure(
            'unknown',
            message: 'The Internet connection appears to be offline.',
          ),
        ),
        isTrue,
      );
      expect(
        isOfflineCallableFailure(_failure('unknown', message: '')),
        isTrue,
      );
    });

    test('OFFLINE-PRED-02: 참 — unavailable 은 details 가 있어도 참이다', () {
      expect(
        isOfflineCallableFailure(
          _failure(
            'unavailable',
            details: const <String, Object?>{
              'reason': 'storage_cleanup_failed',
            },
          ),
        ),
        isTrue,
      );
    });

    test('OFFLINE-PRED-03: 거짓 — details 있는 unknown · 그 밖 code', () {
      expect(
        isOfflineCallableFailure(
          _failure(
            'unknown',
            details: const <String, Object?>{'source': 'server'},
          ),
        ),
        isFalse,
      );
      for (final code in <String>[
        'internal',
        'unauthenticated',
        'resource-exhausted',
        'permission-denied',
        'failed-precondition',
        'already-exists',
        'not-found',
        'cancelled',
      ]) {
        expect(isOfflineCallableFailure(_failure(code)), isFalse, reason: code);
      }
    });
  });
}
