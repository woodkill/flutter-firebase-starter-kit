// 첫 화면(뒤로 갈 route 없음)에서 막혔다 풀릴 때 엔진 신호가 false 로 돌아옴을 고정한다.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_block_harness.dart';

void main() {
  testWidgets('T-38-SIGNAL-01: 첫 화면에서 막혔다 풀리면 엔진 신호 마지막 값이 '
      'false 로 돌아온다', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      final harness = await pumpAppBlockHarness(tester);
      harness.setBlocked(true);
      await tester.pumpAndSettle();
      expect(harness.frameworkHandlesBack.last, false);

      harness.setBlocked(false);
      await tester.pumpAndSettle();
      expect(harness.frameworkHandlesBack.last, false);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
