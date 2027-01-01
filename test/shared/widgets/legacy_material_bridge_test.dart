// `flutter/material.dart` 를 쓰는 외부 패키지용 호환 장치 [LegacyMaterialBridge].
//
// 옛 위젯에 테마를 넘기는 일은 `material_ui` 의 몫이라 여기서 다시 재지 않는다. 여기서는
// 실제 [App] 의 맨 바깥에 장치가 한 번 있는지와, 장치가 되돌리는 아이콘 테마를 킷이
// 다시 걸어 앱 화면의 아이콘이 그대로인지를 본다.
// 아이콘의 색 · 크기는 `IconTheme.of` 가 아니라 그려진 글리프([RichText])에서 읽는다.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter_kit/app.dart';
import 'package:flutter_starter_kit/core/config/splash_config.dart';
import 'package:flutter_starter_kit/core/providers/firebase_providers.dart';
import 'package:flutter_starter_kit/core/theme/app_system_bars.dart';
import 'package:flutter_starter_kit/core/theme/app_theme.dart';
import 'package:flutter_starter_kit/features/home/presentation/home_screen.dart';
import 'package:flutter_starter_kit/shared/widgets/legacy_material_bridge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/app_block_fakes.dart';

/// [body] 를 [theme] 로 그린다 — `lib/app.dart` builder 꼴.
Future<void> _pumpWithBridge(
  WidgetTester tester,
  Widget body, {
  required ThemeData theme,
}) => tester.pumpWidget(
  MaterialApp(
    theme: theme,
    builder: (context, child) => LegacyMaterialBridge(child: child!),
    home: Scaffold(body: Center(child: body)),
  ),
);

/// [icon] 글리프에 실제로 걸린 글자 스타일을 돌려준다.
TextStyle _readGlyphStyle(WidgetTester tester, IconData icon) {
  final glyph = find.descendant(
    of: find.byIcon(icon),
    matching: find.byType(RichText),
  );
  expect(glyph, findsOneWidget);
  final style = tester.widget<RichText>(glyph).text.style;
  if (style == null) {
    fail('아이콘 글리프에 스타일이 없다');
  }
  return style;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SplashConfig.overrideMinDuration = const Duration(milliseconds: 1);
  });

  tearDown(() {
    SplashConfig.overrideMinDuration = null;
  });

  group('LegacyMaterialBridge', () {
    testWidgets('T-42-BRIDGE-01: 실제 App — 장치가 하나 있고 내비게이션 바 영역보다 '
        '바깥이다', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [isFirebaseInitializedProvider.overrideWithValue(false)],
          child: const App(appBlockScreenBuilder: noAppBlockScreen),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);

      final bridge = find.byType(LegacyMaterialBridge);
      expect(bridge, findsOneWidget);
      // 사용 중단 표시가 붙은 타입이라 이름으로 찾는다.
      expect(
        find.descendant(
          of: bridge,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget.runtimeType.toString() ==
                'MaterialUiCompatibilityBridge',
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: bridge, matching: find.byType(AppSystemBarsRegion)),
        findsOneWidget,
        reason: '막는 화면과 진행 오버레이까지 장치 안에 있어야 한다',
      );
    });

    for (final (label, theme) in [
      ('라이트', AppTheme.light()),
      ('다크', AppTheme.dark()),
    ]) {
      testWidgets('T-42-BRIDGE-02: 색을 정하지 않은 아이콘 버튼이 앱 테마의 색이다 — $label', (
        tester,
      ) async {
        await _pumpWithBridge(
          tester,
          IconButton(onPressed: () {}, icon: const Icon(Icons.close)),
          theme: theme,
        );

        expect(
          _readGlyphStyle(tester, Icons.close).color,
          theme.colorScheme.onSurfaceVariant,
        );
      });
    }

    testWidgets('T-42-BRIDGE-03: 바꾼 iconTheme 의 색 · 크기가 화면까지 온다', (
      tester,
    ) async {
      const color = Color(0xFF8E24AA);
      await _pumpWithBridge(
        tester,
        const Icon(Icons.star),
        theme: AppTheme.light().copyWith(
          iconTheme: const IconThemeData(color: color, size: 31),
        ),
      );

      final style = _readGlyphStyle(tester, Icons.star);
      expect(style.color, color);
      expect(style.fontSize, 31);
    });
  });
}
