// 막는 화면 덮개의 막힘 · 풀림을 고정한다 — 함수가 화면을 돌려주면 모든 화면
// 위에 덮이고, 「없음」 을 돌려주면 덮개만 사라져 아래 앱의 State · 입력 글자 ·
// 열린 대화상자 · 위치가 그대로 드러난다.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
