// 계정 삭제 정리 트리거 문서 계약 (Phase 37 검증 보강).
//
// 사용자 가이드가 운영자에게 알려 주는 로그 검색 꼴(이벤트 접두사 · 접미사)이
// 트리거 소스의 orphan 이벤트 이름과 어긋나지 않는지 고정한다.
// 유지보수자 트리에서만 돈다 — 그 밖의 트리에서는 최상위 group 이 건너뛰어진다.
//
// T-37-DOCS-01: 가이드가 인용한 접두사 · 접미사가 소스의 orphan 이벤트
//   (4건 이상) 전부와 들어맞는다.

import 'package:flutter_test/flutter_test.dart';

import '../helpers/planning_docs.dart';
import '../helpers/source_text.dart';

/// 사용자 가이드 경로.
const String _guidePath = 'docs/guide.md';

/// 검사 대상 절 헤딩.
const String _sectionHeading = '## 알아 둘 동작';

/// 트리거 소스 경로.
const String _triggerSourcePath =
    'functions/src/auth/cleanup_deleted_account.ts';

/// 소스의 orphan 이벤트 리터럴.
final RegExp _orphanEvent = RegExp('cleanup_deleted_account_[a-z_]+_orphan');

/// 가이드 문장 「`접두사` 로 시작하고 `접미사` 으로 끝나는 이벤트」 꼴.
final RegExp _guideQuote = RegExp(
  '`(cleanup_deleted_[a-z_]+)` 로 시작하고 `([a-z_]+)` 으로 끝나는 이벤트',
);

void main() {
  group('계정 삭제 정리 문서 계약', skip: skipUnlessMaintainerTree(), () {
    test('T-37-DOCS-01: 가이드가 인용한 접두사 · 접미사가 소스의 orphan 이벤트 전부와 맞는다', () {
      final String section = sliceMarkdownSection(
        readTrackedFile(_guidePath),
        _sectionHeading,
        maxLevel: 2,
      );
      expect(section, isNotEmpty);

      final RegExpMatch? quote = _guideQuote.firstMatch(section);
      expect(quote, isNotNull, reason: '가이드에 접두사 · 접미사 인용 줄이 있어야 한다');
      final String prefix = quote!.group(1)!;
      final String suffix = quote.group(2)!;

      final Set<String> events = _orphanEvent
          .allMatches(readTrackedFile(_triggerSourcePath))
          .map((RegExpMatch m) => m.group(0)!)
          .toSet();
      // 양성 대조 — 정규식이 소스에서 실제로 orphan 이벤트를 찾는다.
      expect(events.length, greaterThanOrEqualTo(4));

      for (final event in events) {
        expect(
          event.startsWith(prefix),
          isTrue,
          reason: '$event ↔ 접두사 $prefix',
        );
        expect(event.endsWith(suffix), isTrue, reason: '$event ↔ 접미사 $suffix');
      }
    });
  });
}
