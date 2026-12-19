// 막는 화면 함수 실패 기록을 고정한다 — 겹 감싼 오류도 가장 안쪽 원인 타입만
// 기록 · 콘솔에 남기고, 원인 스택을 쓰며, 프레임이 끝난 뒤에 기록한다.
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter_kit/features/app_block/presentation/app_block_slot.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_block_harness.dart';

const String _kPrefix = 'app_block screen builder failed';

/// 안쪽 provider 가 [StateError] 를 던지는 두 단 사슬의 막는 화면 함수를 만든다.
AppBlockScreenBuilder _chainedBuilder([StackTrace? thrownStack]) {
  final inner = Provider<int>((ref) {
    final error = StateError('secret-38');
    if (thrownStack == null) throw error;
    Error.throwWithStackTrace(error, thrownStack);
  });
  final outer = Provider<bool>((ref) => ref.watch(inner) > 0);
  return (input) => input.watch(outer) ? const TestBlockScreen() : null;
}

/// [body] 동안 전역 debugPrint 를 가로채 줄을 모아 돌려주고 반드시 되돌린다.
Future<List<String>> _captureDebugPrint(Future<void> Function() body) async {
  final lines = <String>[];
  final DebugPrintCallback saved = debugPrint;
  debugPrint = (String? message, {int? wrapWidth}) => lines.add(message ?? '');
  try {
    await body();
  } finally {
    debugPrint = saved;
  }
  return lines;
}

void main() {
  group('막는 화면 함수 실패 기록', () {
    testWidgets('T-38-RECORD-01: 두 단 provider 사슬이 던져도 기록은 한 번이고 '
        '가장 안쪽 StateError 타입만 담는다', (tester) async {
      final harness = await pumpAppBlockHarness(
        tester,
        screenBuilder: _chainedBuilder(),
      );
      await tester.pumpAndSettle();

      expect(harness.crashlytics.errors, hasLength(1));
      final text = harness.crashlytics.errors.single.toString();
      expect(text, contains('StateError'));
      expect(text, isNot(contains('ProviderException')));
      expect(text, isNot(contains('secret-38')));
    });

    testWidgets('T-38-RECORD-02: debug 콘솔 줄은 원인 타입만 싣고 '
        '메시지 · ProviderException 은 싣지 않는다', (tester) async {
      final direct = await _captureDebugPrint(() async {
        await pumpAppBlockHarness(
          tester,
          screenBuilder: (_) => throw StateError('secret-38'),
        );
        await tester.pumpAndSettle();
      });
      final chained = await _captureDebugPrint(() async {
        await pumpAppBlockHarness(tester, screenBuilder: _chainedBuilder());
        await tester.pumpAndSettle();
      });

      for (final lines in <List<String>>[direct, chained]) {
        final printed = lines
            .where((line) => line.startsWith(_kPrefix))
            .toList();
        expect(printed, isNotEmpty);
        expect(printed, everyElement('$_kPrefix: StateError'));
        expect(lines.where((line) => line.contains('secret-38')), isEmpty);
        expect(
          lines.where((line) => line.contains('ProviderException')),
          isEmpty,
        );
      }
    });

    testWidgets('T-38-RECORD-03: 두 겹 사슬에서도 기록한 스택은 안쪽 오류를 '
        '던진 스택과 같은 객체다', (tester) async {
      final knownStack = StackTrace.current;
      final harness = await pumpAppBlockHarness(
        tester,
        screenBuilder: _chainedBuilder(knownStack),
      );
      await tester.pumpAndSettle();

      expect(harness.crashlytics.stacks, hasLength(1));
      expect(identical(harness.crashlytics.stacks.single, knownStack), isTrue);
    });

    testWidgets('T-38-RECORD-04: 오류 보고는 프레임 build 중이 아니라 '
        'post-frame 단계에서 불린다', (tester) async {
      final harness = await pumpAppBlockHarness(
        tester,
        screenBuilder: (_) => throw StateError('secret-38'),
      );
      await tester.pumpAndSettle();

      expect(harness.crashlytics.phases, <SchedulerPhase>[
        SchedulerPhase.postFrameCallbacks,
      ]);
    });
  });
}
