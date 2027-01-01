// 막는 화면 덮개의 감쌈 · 막는 화면 안 위젯 · 시스템 바를 고정한다.
//
// - 막는 화면 함수가 던지면 막지 않고, 던진 값 없이 한 번만 기록한다.
// - 덮개 자리(Navigator 밖)에서도 막는 화면 안의 툴팁 · 글자 입력 · 스낵바가
//   동작하고, 막는 화면 안 PopScope 는 뒤로 가기를 받지 않는다.
// - 막는 화면이 덮으면 상태 표시줄 아이콘이 막는 화면 바탕에 맞춰진다.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter_kit/core/providers/firebase_providers.dart';
import 'package:flutter_starter_kit/features/app_block/presentation/app_block_overlay.dart';
import 'package:flutter_starter_kit/features/app_block/presentation/app_block_slot.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'app_block_harness.dart';

/// 막는 화면 안 글자 입력 칸의 key.
const _blockFieldKey = ValueKey<String>('block_field');

/// 켜져 있는 동안 [_throwingProvider] 가 던지게 하는 스위치.
class _ThrowSwitch extends Notifier<bool> {
  @override
  bool build() => true;

  /// 던지기를 멈춘다.
  void recover() => state = false;
}

/// [_ThrowSwitch] 의 provider.
final _throwSwitchProvider = NotifierProvider<_ThrowSwitch, bool>(
  _ThrowSwitch.new,
);

/// 스위치가 켜져 있으면 던지고, 꺼지면 막음 값 true 를 돌려주는 provider.
final _throwingProvider = Provider<bool>((ref) {
  if (ref.watch(_throwSwitchProvider)) throw StateError('secret-38');
  return true;
});

/// 막는 화면 안 보통 위젯 — 툴팁 · 글자 입력 칸 · 스낵바 버튼.
class _EnvBlockScreen extends StatelessWidget {
  const _EnvBlockScreen();

  @override
  Widget build(BuildContext context) => Scaffold(
    key: kBlockScreenKey,
    body: SafeArea(
      child: Column(
        children: <Widget>[
          const Tooltip(message: 'BLOCK_TIP', child: Text('TIP_TARGET')),
          const SizedBox(width: 200, child: TextField(key: _blockFieldKey)),
          Builder(
            builder: (context) => TextButton(
              onPressed: () => ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('BLOCK_SNACK'))),
              child: const Text('SNACK_BUTTON'),
            ),
          ),
        ],
      ),
    ),
  );
}

/// 스위치가 켜지면 [_EnvBlockScreen] 을 돌려주는 막는 화면 함수.
Widget? _envBlockWhenSwitchOn(AppBlockScreenInput input) =>
    input.watch(appBlockSwitchProvider) ? const _EnvBlockScreen() : null;

void main() {
  group('막는 화면 덮개 — 감쌈', () {
    testWidgets('T-38-THROW-01: 함수가 던지면 막지 않고 던진 값 없이 한 번만 '
        '기록한다', (tester) async {
      var calls = 0;
      Widget? throwingBlock(AppBlockScreenInput input) {
        calls++;
        throw StateError('secret-38 1.2.3');
      }

      final harness = await pumpAppBlockHarness(
        tester,
        screenBuilder: throwingBlock,
      );
      expect(tester.takeException(), isNull);
      expect(find.text('UNDER_HOME').hitTestable(), findsOneWidget);
      expect(find.byKey(kBlockScreenKey), findsNothing);

      await tester.pump();
      expect(harness.crashlytics.reasons, <String?>[
        'app_block_screen_builder',
      ]);
      final recorded = harness.crashlytics.errors.single;
      expect(recorded, isA<StateError>());
      expect(recorded.toString(), contains('StateError'));
      expect(recorded.toString(), isNot(contains('secret-38')));

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(calls, greaterThanOrEqualTo(2));
      expect(harness.crashlytics.reasons, hasLength(1));
    });

    testWidgets('T-38-THROW-02: 지켜본 provider 가 던지다 회복하면 다시 판정해 '
        '막힌다', (tester) async {
      Widget? watchThrowing(AppBlockScreenInput input) =>
          input.watch(_throwingProvider) ? const TestBlockScreen() : null;

      final harness = await pumpAppBlockHarness(
        tester,
        screenBuilder: watchThrowing,
      );
      expect(find.byKey(kBlockScreenKey), findsNothing);
      expect(harness.crashlytics.reasons, hasLength(1));
      // provider 가 감싼 ProviderException 이 아니라 가장 안쪽 원인 타입을 남긴다.
      final recorded = harness.crashlytics.errors.single.toString();
      expect(recorded, contains('StateError'));
      expect(recorded, isNot(contains('ProviderException')));
      expect(recorded, isNot(contains('secret-38')));

      harness.container.read(_throwSwitchProvider.notifier).recover();
      await tester.pumpAndSettle();
      expect(find.byKey(kBlockScreenKey), findsOneWidget);
    });

    testWidgets('T-38-THROW-03: Firebase 미초기화 기본 오류 보고로도 던지는 함수가 '
        '예외를 남기지 않는다', (tester) async {
      final container = ProviderContainer(
        overrides: [isFirebaseInitializedProvider.overrideWithValue(false)],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            builder: (context, child) => AppBlockOverlay(
              screenBuilder: (_) => throw StateError('secret-38'),
              child: child!,
            ),
            home: const Text('HOME'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('HOME'), findsOneWidget);
    });
  });

  group('막는 화면 덮개 — 막는 화면 안 위젯', () {
    testWidgets('T-38-ENV-01: 막는 화면 안 툴팁과 글자 선택 막대가 예외 없이 '
        '뜬다', (tester) async {
      final harness = await pumpAppBlockHarness(
        tester,
        screenBuilder: _envBlockWhenSwitchOn,
      );
      harness.setBlocked(true);
      await tester.pump();

      await tester.longPress(find.text('TIP_TARGET'));
      await tester.pump();
      expect(find.text('BLOCK_TIP'), findsOneWidget);

      await tester.tap(find.byKey(_blockFieldKey));
      await tester.pump();
      await tester.enterText(find.byKey(_blockFieldKey), 'ab');
      await tester.longPress(find.byKey(_blockFieldKey));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(AdaptiveTextSelectionToolbar), findsAtLeast(1));
    });

    testWidgets('T-38-ENV-02: 막는 화면의 스낵바는 한 장이고 막는 화면 안에만 '
        '있다', (tester) async {
      final harness = await pumpAppBlockHarness(
        tester,
        screenBuilder: _envBlockWhenSwitchOn,
      );
      harness.setBlocked(true);
      await tester.pump();

      await tester.tap(find.text('SNACK_BUTTON'));
      await tester.pump();
      await tester.pump();

      expect(find.text('BLOCK_SNACK'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(kBlockScreenKey),
          matching: find.text('BLOCK_SNACK'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('T-38-ENV-03: 막는 화면 안 PopScope 는 뒤로 가기를 받지 않고 앱 '
        '밖으로 나가는 호출이 1번이다', (tester) async {
      var popInvoked = 0;
      Widget? popScopeBlock(AppBlockScreenInput input) =>
          input.watch(appBlockSwitchProvider)
          ? PopScope(
              canPop: false,
              onPopInvokedWithResult: (_, _) => popInvoked++,
              child: const TestBlockScreen(),
            )
          : null;

      final harness = await pumpAppBlockHarness(
        tester,
        screenBuilder: popScopeBlock,
      );
      unawaited(harness.router.push('/detail'));
      await tester.pumpAndSettle();
      harness.setBlocked(true);
      await tester.pumpAndSettle();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(popInvoked, 0);
      expect(harness.systemPops, 1);
      expect(find.text('UNDER_DETAIL'), findsOneWidget);
    });
  });

  group('막는 화면 덮개 — 시스템 바', () {
    testWidgets('T-38-BARS-01: 어두운 AppBar 위에서 막히면 상태 표시줄 아이콘이 '
        '막는 화면 바탕에 맞는 dark 다', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        final harness = await pumpAppBlockHarness(tester);
        harness.router.go('/dark');
        await tester.pumpAndSettle();
        expect(
          SystemChrome.latestStyle?.statusBarIconBrightness,
          Brightness.light,
        );

        harness.setBlocked(true);
        await tester.pumpAndSettle();
        expect(
          SystemChrome.latestStyle?.statusBarIconBrightness,
          Brightness.dark,
        );
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  });
}
