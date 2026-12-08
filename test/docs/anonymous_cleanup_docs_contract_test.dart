// 익명 계정 정리 문서 계약 (Phase 36.1 검증 보강).
//
// 사용자 가이드의 「익명 계정 정리」 절은 금지 · 호출 꼴만 고정하고, 사실 서술 문장은
// 일부러 시험하지 않는다(수동 확인 몫). 유지보수자 문서는 소스와 호출 꼴을 맞춘다.
// 유지보수자 트리에서만 돈다 — 그 밖의 트리에서는 최상위 group 이 건너뛰어진다.
//
// T-36.1-V5: 「익명 계정 정리」 절에 콘솔에서 계정을 지우라는 안내 줄(콘솔 + 지우다
//   · 삭제 동사)이 0 건이고, 근거 없는 「켜지 말」 경고가 0 건이다.
// T-36.1-V6: 유지보수자 문서 9 단계의 호출 꼴(`callerIsAnonymous` 포함 · 1회)과
//   `isAnonymousCaller(request.auth)` 가 있고, 4 로그인 callable 소스가 그 판정을
//   실제로 부른다.

import 'package:flutter_test/flutter_test.dart';

import '../helpers/planning_docs.dart';
import '../helpers/source_text.dart';

/// 사용자 가이드 경로.
const String _guidePath = 'docs/guide.md';

/// 검사 대상 절 헤딩.
const String _sectionHeading = '### 익명 계정 정리';

/// 유지보수자 문서 경로.
const String _maintainerDocPath =
    'docs/maintainer/custom-token-provider-add-remove.md';

/// 문서가 적은 `resolveIdentity` 호출 꼴 (정식 · 익명 판정 인자 포함).
const String _callFormWithFlag =
    'resolveIdentity(db, {provider, providerUserId, callerUid, '
    'callerIsAnonymous})';

/// 판정 인자가 빠진 옛 호출 꼴.
const String _callFormWithoutFlag =
    'resolveIdentity(db, {provider, providerUserId, callerUid})';

/// 익명 판정 호출 표기.
const String _isAnonymousCall = 'isAnonymousCaller(request.auth)';

/// 로그인 callable 4개 소스.
const List<String> _loginCallablePaths = <String>[
  'functions/src/auth/kakao_custom_token.ts',
  'functions/src/auth/line_custom_token.ts',
  'functions/src/auth/naver_custom_token.ts',
  'functions/src/auth/naver_web_custom_token.ts',
];

/// 콘솔에서 지우라고 안내하는 줄을 가르는 지우기 동사.
final RegExp _deleteVerb = RegExp('지운|지우|지워|삭제');

/// [section] 에서 콘솔에서 계정을 지우라는 안내로 읽히는 줄(콘솔 + 지우기 동사)을 돌려준다.
List<String> findConsoleDeleteLines(String section) => section
    .split('\n')
    .where((String l) => l.contains('콘솔') && _deleteVerb.hasMatch(l))
    .toList();

void main() {
  group('익명 계정 정리 문서 계약', skip: skipUnlessMaintainerTree(), () {
    test('T-36.1-V5: 정리 절에 콘솔 계정 삭제 안내 · 「켜지 말」 경고가 없다', () {
      final String section = sliceMarkdownSection(
        readTrackedFile(_guidePath),
        _sectionHeading,
        maxLevel: 3,
      );

      // 양성 대조 — 절을 실제로 잘랐고, 콘솔 줄(확인 · 업그레이드)이 있다.
      expect(section, isNotEmpty);
      expect(
        section.split('\n').where((String l) => l.contains('콘솔')).length,
        greaterThanOrEqualTo(2),
      );
      // 탐지기 자체 대조 — 금지 꼴 줄은 잡고, 확인 안내 줄은 놓아 준다.
      expect(
        findConsoleDeleteLines('- 남은 계정은 콘솔의 Authentication 에서 지운다.'),
        hasLength(1),
      );
      expect(
        findConsoleDeleteLines('- Firebase 콘솔의 Authentication 에서 확인한다.'),
        isEmpty,
      );

      expect(findConsoleDeleteLines(section), isEmpty);
      expect(countOccurrences(section, '켜지 말'), 0);
    });

    test('T-36.1-V6: 유지보수자 문서 호출 꼴이 4 로그인 callable 소스와 맞다', () {
      final String doc = readTrackedFile(_maintainerDocPath);

      expect(countOccurrences(doc, _callFormWithFlag), 1);
      expect(countOccurrences(doc, 'callerIsAnonymous'), greaterThan(0));
      expect(countOccurrences(doc, _callFormWithoutFlag), 0);
      expect(countOccurrences(doc, _isAnonymousCall), greaterThanOrEqualTo(1));

      for (final String path in _loginCallablePaths) {
        final String code = stripBlockComments(
          stripSlashComments(readTrackedFile(path)),
        );
        expect(
          countOccurrences(code, _isAnonymousCall),
          greaterThanOrEqualTo(1),
          reason: '$path 가 익명 판정을 부르지 않는다',
        );
        expect(
          countOccurrences(code, 'callerIsAnonymous'),
          greaterThanOrEqualTo(1),
          reason: '$path 가 resolveIdentity 에 판정을 넘기지 않는다',
        );
      }
    });
  });
}
