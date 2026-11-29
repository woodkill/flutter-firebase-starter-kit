// 킷 판 약관 문서 자리를 보는 유지보수자 전용 시험 — adopter 가 사용자 파일을
// 채우면 SLOT-01 은 실패하는 것이 맞으므로 유지보수자 트리에서만 돈다.
import 'package:flutter/widgets.dart';
import 'package:flutter_starter_kit/features/terms/presentation/app_terms_document_slot.dart';
import 'package:flutter_starter_kit/features/terms/presentation/app_terms_documents.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/planning_docs.dart';
import '../../helpers/source_text.dart';

/// 여는 함수 소스 경로.
const _openerPath =
    'lib/features/terms/presentation/terms_document_opener.dart';

/// 사용자 파일 경로.
const _userFilePath =
    'lib/features/terms/presentation/app_terms_documents.dart';

/// 킷 파일 경로.
const _kitFilePath =
    'lib/features/terms/presentation/app_terms_document_slot.dart';

void main() {
  group(
    '약관 문서 자리 — 킷 판',
    () {
      testWidgets('T-35-SLOT-01: 킷 판 buildAppTermsDocuments 는 두 약관 모두 주소가 없다', (
        tester,
      ) async {
        late AppTermsDocuments documents;
        await tester.pumpWidget(
          Builder(
            builder: (context) {
              documents = buildAppTermsDocuments(
                AppTermsDocumentsInput(context: context),
              );
              return const SizedBox.shrink();
            },
          ),
        );

        expect(documents.service, isNull);
        expect(documents.privacy, isNull);
      });

      test('T-35-SLOT-02: terms_document_opener.dart 는 provider 반환형으로 '
          'buildAppTermsDocuments 를 묶는다', () {
        final String code = stripSlashComments(readTrackedFile(_openerPath));

        expect(
          RegExp(
            r'AppTermsDocumentsBuilder\s+appTermsDocumentsBuilder\s*\(\s*Ref\s+ref\s*\)\s*=>\s*buildAppTermsDocuments\s*;',
          ).allMatches(code).length,
          1,
        );
        expect(
          RegExp(r'\?\?\s*buildAppTermsDocuments').allMatches(code).length,
          0,
        );
      });

      test('T-35-SLOT-03: 두 자리 파일의 머리 줄이 소유를 밝힌다', () {
        expect(
          readTrackedFile(_userFilePath).split('\n').first,
          '// 약관 「상세 보기」 가 여는 문서 — 내 앱의 파일이다(킷 판은 두 약관 모두 앱 안 화면).',
        );
        expect(
          readTrackedFile(_kitFilePath).split('\n').take(2).toList(),
          <String>[
            '// 약관 문서 자리의 값 · 입력 객체 · 함수 꼴 — 킷 파일이다',
            '// (내 문서 주소는 app_terms_documents.dart 에 둔다).',
          ],
        );
      });

      test('T-35-SLOT-04: terms_document_opener.dart 는 launchUrl 을 인앱 '
          '브라우저 모드 한 곳에서만 부른다', () {
        final String code = stripSlashComments(readTrackedFile(_openerPath));

        expect(
          RegExp(
            r'launchUrl\(\s*url\s*,\s*mode:\s*LaunchMode\.inAppBrowserView\s*,?\s*\)',
          ).allMatches(code).length,
          1,
        );
        expect(RegExp(r'LaunchMode\.').allMatches(code).length, 1);
        expect(RegExp(r'launchUrl\(').allMatches(code).length, 1);
      });
    },
    // adopter 가 채우는 사용자 파일 · 묶는 꼴을 보는 킷 시험이라 유지보수자
    // 트리에서만 본다(testWidgets 의 skip 은 bool 이라 group 에 건다).
    skip: skipUnlessMaintainerTree(),
  );
}
