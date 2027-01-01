// 막는 화면 덮개의 막힘 · 풀림을 고정한다 — 함수가 화면을 돌려주면 모든 화면
// 위에 덮이고, 「없음」 을 돌려주면 덮개만 사라져 아래 앱의 State · 입력 글자 ·
// 열린 대화상자 · 위치가 그대로 드러난다.
import 'dart:async';

import 'package:flutter_starter_kit/features/app_block/presentation/app_block_slot.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'app_block_harness.dart';

void main() {
  testWidgets('T-38-BLOCK-01: 함수가 화면을 돌려주면 덮이고 「없음」 이면 사라지며 '
      '아래 State · 입력 글자 · 대화상자 · 위치가 그대로다', (tester) async {
    final harness = await pumpAppBlockHarness(tester);
    unawaited(harness.router.push('/detail'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('UNDER_INCREMENT'));
      await tester.pump();
    }
    await tester.enterText(find.byKey(kDetailFieldKey), 'typed');
    await tester.tap(find.byKey(kOpenDialogKey));
    await tester.pumpAndSettle();
    final before = detailStateKey.currentState;

    harness.setBlocked(true);
    await tester.pump();
    expect(find.byKey(kBlockScreenKey).hitTestable(), findsOneWidget);
    expect(find.text('UNDER_DIALOG').hitTestable(), findsNothing);

    harness.setBlocked(false);
    await tester.pump();
    expect(find.byKey(kBlockScreenKey), findsNothing);
    expect(identical(detailStateKey.currentState, before), isTrue);
    expect(detailStateKey.currentState!.count, 3);
    final editable = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(kDetailFieldKey),
        matching: find.byType(EditableText),
      ),
    );
    expect(editable.controller.text, 'typed');
    expect(find.text('UNDER_DIALOG').hitTestable(), findsOneWidget);
    expect(harness.router.state.matchedLocation, '/detail');
    expect(tester.takeException(), isNull);
  });

  testWidgets('T-38-INPUT-01: 막는 화면이 아래 버튼을 덮지 않아도 막힌 동안 아래 '
      '버튼은 눌리지 않고 막는 화면 버튼은 눌린다', (tester) async {
    final harness = await pumpAppBlockHarness(
      tester,
      screenBuilder: cornerBlockWhenSwitchOn,
    );
    await tester.tap(find.byKey(kUnderButtonKey));
    await tester.pump();
    expect(harness.underTaps, 1);
    expect(find.byKey(kUnderButtonKey).hitTestable(), findsOneWidget);

    harness.setBlocked(true);
    await tester.pump();
    final underCenter = tester.getCenter(find.byKey(kUnderButtonKey));
    expectBlockScreenPassesHit(tester, underCenter);
    expect(find.byKey(kUnderButtonKey).hitTestable(), findsNothing);
    await tester.tapAt(underCenter);
    await tester.pump();
    expect(harness.underTaps, 1);
    await tester.tap(find.text('BLOCK_BUTTON'));
    await tester.pump();
    expect(harness.blockTaps, 1);

    harness.setBlocked(false);
    await tester.pump();
    expect(find.byKey(kUnderButtonKey).hitTestable(), findsOneWidget);
  });

  testWidgets('T-38-INPUT-02: 막힌 동안 화면 읽기에는 아래 앱이 없고 막는 화면만 '
      '있으며 풀리면 아래 앱이 돌아온다', (tester) async {
    final semantics = tester.ensureSemantics();
    final harness = await pumpAppBlockHarness(tester);
    expect(find.semantics.byLabel('UNDER_BUTTON'), findsOne);

    harness.setBlocked(true);
    await tester.pump();
    expect(find.semantics.byLabel('UNDER_BUTTON'), findsNothing);
    expect(find.semantics.byLabel('BLOCK'), findsOne);

    harness.setBlocked(false);
    await tester.pump();
    expect(find.semantics.byLabel('UNDER_BUTTON'), findsOne);
    semantics.dispose();
  });

  testWidgets('T-38-INPUT-03: 막히면 열려 있던 키보드가 내려가고 아래 입력 칸의 '
      '포커스가 풀린다', (tester) async {
    final harness = await pumpAppBlockHarness(tester);
    await tester.showKeyboard(find.byKey(kUnderFieldKey));
    expect(tester.testTextInput.isVisible, isTrue);

    harness.setBlocked(true);
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
    final editable = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(kUnderFieldKey),
        matching: find.byType(EditableText),
      ),
    );
    expect(editable.focusNode.hasFocus, isFalse);
  });

  testWidgets('T-38-LIFE-01: 지켜본 값이 바뀌면 다음 프레임 한 번에 막히고 '
      '풀린다', (tester) async {
    final harness = await pumpAppBlockHarness(tester);

    harness.setBlocked(true);
    await tester.pump();
    expect(find.byKey(kBlockScreenKey), findsOneWidget);

    harness.setBlocked(false);
    await tester.pump();
    expect(find.byKey(kBlockScreenKey), findsNothing);
  });

  testWidgets('T-38-LIFE-02: 읽기만 하는 함수는 값이 바뀌어도 그대로이다가 '
      '백그라운드에서 돌아오면 다시 불려 막힌다', (tester) async {
    var shouldBlock = false;
    var calls = 0;
    Widget? readOnlyBlock(AppBlockScreenInput input) {
      calls++;
      return shouldBlock ? const TestBlockScreen() : null;
    }

    await pumpAppBlockHarness(tester, screenBuilder: readOnlyBlock);
    final callsBefore = calls;

    shouldBlock = true;
    await tester.pump();
    expect(find.byKey(kBlockScreenKey), findsNothing);
    expect(calls, callsBefore);

    for (final state in <AppLifecycleState>[
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    expect(find.byKey(kBlockScreenKey), findsOneWidget);
    expect(calls, greaterThan(callsBefore));
  });
}
