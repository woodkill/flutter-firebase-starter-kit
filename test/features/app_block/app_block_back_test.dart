// 막는 화면 덮개의 뒤로 가기 두 겹을 고정한다.
//
// - 프레임워크가 받는 길: 막힌 동안 popRoute · 버튼 이벤트 뒤로 가기는 아래
//   route 를 닫지 않고 앱 밖으로 나가는 호출을 낸다.
// - 제스처 길: 막힌 동안 엔진에 「프레임워크가 뒤로 가기를 받지 않는다」 를
//   알리고, 풀리면 아래 Navigator 의 값으로 돌려놓는다.
// 제스처로 앱이 실제로 나가는 것은 OS 동작이라 여기서 보지 않는다.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_block_harness.dart';

/// 엔진이 보내는 `flutter/backgesture` 채널 메시지를 흉내 낸다.
Future<void> _sendBackGesture(
  WidgetTester tester,
  String method, [
  Map<String, Object?>? arguments,
]) => tester.binding.defaultBinaryMessenger.handlePlatformMessage(
  'flutter/backgesture',
  const StandardMethodCodec().encodeMethodCall(MethodCall(method, arguments)),
  (_) {},
);

void main() {
  group('막는 화면 덮개 — 뒤로 가기', () {
    testWidgets('T-38-BACK-01: 막힌 동안 popRoute 는 소비되고 아래 route 가 남으며 '
        '앱 밖으로 나가는 호출이 1번이다', (tester) async {
      final harness = await pumpAppBlockHarness(tester);
      unawaited(harness.router.push('/detail'));
      await tester.pumpAndSettle();
      harness.setBlocked(true);
      await tester.pumpAndSettle();

      final handled = await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(handled, isTrue);
      expect(find.text('UNDER_DETAIL'), findsOneWidget);
      expect(harness.systemPops, 1);
    });

    testWidgets('T-38-BACK-02: 막히지 않으면 popRoute 가 아래 route 를 닫고 '
        '앱 밖으로 나가는 호출이 없다', (tester) async {
      final harness = await pumpAppBlockHarness(tester);
      unawaited(harness.router.push('/detail'));
      await tester.pumpAndSettle();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('UNDER_DETAIL'), findsNothing);
      expect(harness.systemPops, 0);
    });

    testWidgets('T-38-BACK-03: 막힌 동안 버튼 이벤트 뒤로 가기는 아래 route 를 '
        '남기고 앱 밖으로 나가는 호출이 1번이다', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        final harness = await pumpAppBlockHarness(tester);
        unawaited(harness.router.push('/detail'));
        await tester.pumpAndSettle();
        harness.setBlocked(true);
        await tester.pumpAndSettle();

        await _sendBackGesture(tester, 'startBackGesture', <String, Object?>{
          'touchOffset': null,
          'progress': 0.0,
          'swipeEdge': 0,
        });
        await _sendBackGesture(
          tester,
          'updateBackGestureProgress',
          <String, Object?>{
            'touchOffset': null,
            'progress': 0.5,
            'swipeEdge': 0,
          },
        );
        await _sendBackGesture(tester, 'commitBackGesture');
        await tester.pumpAndSettle();

        expect(find.text('UNDER_DETAIL'), findsOneWidget);
        expect(harness.systemPops, 1);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('T-38-BACK-04: 아래에 route 가 있을 때 막히면 엔진 신호가 false, '
        '풀리면 true 로 돌아온다', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        final harness = await pumpAppBlockHarness(tester);
        unawaited(harness.router.push('/detail'));
        await tester.pumpAndSettle();
        expect(harness.frameworkHandlesBack.last, isTrue);

        harness.setBlocked(true);
        await tester.pumpAndSettle();
        expect(harness.frameworkHandlesBack.last, isFalse);

        harness.setBlocked(false);
        await tester.pumpAndSettle();
        expect(harness.frameworkHandlesBack.last, isTrue);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('T-38-BACK-05: 막힌 동안 아래 Navigator 기록이 바뀌어도 엔진 신호는 '
        'false 로 남고 풀리면 true 다', (tester) async {
      final harness = await pumpAppBlockHarness(tester);
      harness.setBlocked(true);
      await tester.pumpAndSettle();

      unawaited(harness.router.push('/detail'));
      await tester.pumpAndSettle();
      expect(find.text('UNDER_DETAIL'), findsOneWidget);
      expect(harness.frameworkHandlesBack.last, isFalse);

      harness.setBlocked(false);
      await tester.pumpAndSettle();
      expect(harness.frameworkHandlesBack.last, isTrue);
    });

    testWidgets('T-38-BACK-06: 첫 화면에서 막혀도 popRoute 는 앱 밖으로 나가는 '
        '호출을 1번 낸다', (tester) async {
      final harness = await pumpAppBlockHarness(tester);
      harness.setBlocked(true);
      await tester.pumpAndSettle();

      final handled = await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(handled, isTrue);
      expect(harness.systemPops, 1);
      expect(find.text('UNDER_HOME'), findsOneWidget);
    });

    testWidgets('T-38-BACK-07: 막는 화면이 왼쪽 가장자리를 덮지 않아도 iPhone '
        '가장자리 끌기로 아래 화면이 넘어가지 않는다', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        final harness = await pumpAppBlockHarness(
          tester,
          screenBuilder: cornerBlockWhenSwitchOn,
        );
        unawaited(harness.router.push('/detail'));
        await tester.pumpAndSettle();
        harness.setBlocked(true);
        await tester.pumpAndSettle();
        expectBlockScreenPassesHit(tester, const Offset(5, 300));

        final blockedSwipe = await tester.startGesture(const Offset(5, 300));
        await blockedSwipe.moveBy(const Offset(400, 0));
        await blockedSwipe.up();
        await tester.pumpAndSettle();
        harness.setBlocked(false);
        await tester.pumpAndSettle();
        expect(find.text('UNDER_DETAIL'), findsOneWidget);

        // 대조 — 막지 않은 채 같은 끌기는 아래 화면을 넘긴다.
        final openSwipe = await tester.startGesture(const Offset(5, 300));
        await openSwipe.moveBy(const Offset(400, 0));
        await openSwipe.up();
        await tester.pumpAndSettle();
        expect(find.text('UNDER_DETAIL'), findsNothing);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  });
}
