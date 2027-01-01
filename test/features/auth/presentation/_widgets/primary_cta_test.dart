import 'package:flutter_starter_kit/core/theme/app_icon_sizes.dart';
import 'package:flutter_starter_kit/core/theme/app_theme.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/primary_cta.dart';
import 'package:flutter_starter_kit/l10n/generated/app_localizations.dart';
import 'package:flutter_starter_kit/shared/widgets/small_progress_indicator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// 단일 PrimaryCta 를 영문 로케일로 pump 하는 헬퍼.
///
/// [AppTheme.light()] 를 주입하여 ThemeExtension 3종이 context 에서
/// resolve 되도록 한다 (PrimaryCta 는 colorScheme.onPrimary 를 사용).
Future<void> pumpCta(
  WidgetTester tester, {
  required bool isLoading,
  required VoidCallback? onPressed,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: Scaffold(
        body: PrimaryCta(
          label: 'Submit',
          onPressed: onPressed,
          isLoading: isLoading,
        ),
      ),
    ),
  );
}

void main() {
  group('PrimaryCta', () {
    testWidgets('isLoading=false 시 라벨 텍스트가 표시된다', (tester) async {
      await pumpCta(tester, isLoading: false, onPressed: () {});
      expect(find.text('Submit'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('isLoading=true 시 spinner 로 교체되고 disabled', (tester) async {
      await pumpCta(tester, isLoading: true, onPressed: () {});
      expect(find.text('Submit'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      final btn = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(btn.onPressed, isNull);
    });

    testWidgets('T-24-LIT-03: 로딩 스피너는 공용 작은 진행 표시(지름 sm · onPrimary)다', (
      tester,
    ) async {
      await pumpCta(tester, isLoading: true, onPressed: () {});

      final indicatorFinder = find.byType(SmallProgressIndicator);
      expect(indicatorFinder, findsOneWidget);
      final indicator = tester.widget<SmallProgressIndicator>(indicatorFinder);
      final ctaContext = tester.element(indicatorFinder);
      expect(indicator.dimension, const AppIconSizes().sm);
      expect(indicator.color, Theme.of(ctaContext).colorScheme.onPrimary);
      final progress = tester.widget<CircularProgressIndicator>(
        find.descendant(
          of: indicatorFinder,
          matching: find.byType(CircularProgressIndicator),
        ),
      );
      expect(progress.strokeWidth, 2);
    });

    testWidgets('onPressed=null 이면 disabled', (tester) async {
      await pumpCta(tester, isLoading: false, onPressed: null);
      final btn = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(btn.onPressed, isNull);
    });

    test('큰 버튼 높이는 48 이다', () {
      expect(kPrimaryCtaHeight, 48);
    });

    for (final isLoading in <bool>[false, true]) {
      testWidgets('isLoading=$isLoading 에서도 버튼 높이가 kPrimaryCtaHeight 다', (
        tester,
      ) async {
        await pumpCta(tester, isLoading: isLoading, onPressed: () {});

        expect(
          tester.getSize(find.byType(FilledButton)).height,
          kPrimaryCtaHeight,
        );
      });
    }
  });
}
