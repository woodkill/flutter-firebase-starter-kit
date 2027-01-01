// 쓸 수 없는 사진 문구 계약 — 세 언어 원문 · 올리기 실패 문구와 다름 (T-41-COPY-04).
import 'package:flutter_starter_kit/core/error/app_exception.dart';
import 'package:flutter_starter_kit/core/l10n/exception_l10n.dart';
import 'package:flutter_starter_kit/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// 언어 코드 → 쓸 수 없는 사진 문구 원문.
const Map<String, String> _kUnusableCopy = <String, String>{
  'ko': '이 사진은 사용할 수 없습니다. 다른 사진을 선택해 주세요.',
  'en': "This photo can't be used. Please choose a different one.",
  'ja': 'この写真は使用できません。別の写真を選択してください。',
};

/// [locale] 위젯 트리에서 [resolveExceptionMessage] 로 [exception] 을 해석한다.
Future<String> _resolveIn(
  WidgetTester tester,
  Locale locale,
  AppException exception,
) async {
  late String resolved;
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) {
          resolved = resolveExceptionMessage(context, exception);
          return const SizedBox.shrink();
        },
      ),
    ),
  );
  return resolved;
}

void main() {
  testWidgets('T-41-COPY-04: 쓸 수 없는 사진 문구는 세 언어 원문이고, 다시 시도하라는 '
      '올리기 실패 문구와 다르다', (tester) async {
    for (final MapEntry(key: code, value: copy) in _kUnusableCopy.entries) {
      final unusable = await _resolveIn(
        tester,
        Locale(code),
        const ProfilePhotoRejectedException(),
      );
      expect(unusable, copy, reason: code);

      final failed = await _resolveIn(
        tester,
        Locale(code),
        const ProfilePhotoUploadException(),
      );
      expect(failed, isNot(unusable), reason: code);
    }
  });
}
