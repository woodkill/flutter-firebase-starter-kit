// Android 앱 데이터 백업 규칙 계약.
//
// Android 의 자동 백업(Google 백업)과 기기 간 이동은 앱의 shared_prefs 폴더를 옮기지만,
// Firebase 로그인이 그 폴더의 키 파일을 잠근 Android Keystore 열쇠는 옮기지 않는다. 그래서
// 킷은 Android 11 이하 전체 백업 규칙의 절과 Android 12 이상 데이터 추출 규칙의 두 절
// (Google 백업 · 기기 간 이동) 모두에서 shared_prefs 폴더를 통째로 뺀다. 이 시험은
// manifest `<application>` 의 두 속성이 규칙 파일을 가리키고, 그 파일의 세 절에 sharedpref
// exclude 가 있으며 include 가 없음을 소스 텍스트로 잠근다.
//
// 규칙 파일 이름은 manifest 속성 값에서 푼다 — 킷을 받은 저장소가 자기 exclude 를 합치거나
// 규칙 파일 이름을 바꾼 트리에서도 실제로 쓰이는 파일을 검사한다.
//
// tracked 파일만 읽고, 주석을 걷은 뒤 센다 — 설명 주석이 토큰을 언급하면 「있어야 한다」
// 단언이 공허하게 참이 되고, 주석으로 감싼 exclude 줄을 규칙으로 세게 된다.
//
// FDW-BACKUP-04(킷의 정확한 꼴)는 킷 유지보수 규칙이라 유지보수자 트리에서만 돈다 — 킷을
// 받은 저장소는 자기 exclude 를 더할 수 있고, 거기서 이 시험이 실패하면 안 된다.

import 'package:flutter_test/flutter_test.dart';

import '../helpers/planning_docs.dart';
import '../helpers/source_text.dart';

const String _manifestPath = 'android/app/src/main/AndroidManifest.xml';
const String _resXmlDir = 'android/app/src/main/res/xml';
const String _fullBackupAttr = 'fullBackupContent';
const String _extractionAttr = 'dataExtractionRules';
const String _guideRef = 'docs/guide.md 「알아 둘 동작」 의 「앱 데이터 백업 · 복원」';
const String _kitExcludeLine = '<exclude domain="sharedpref" path="." />';

/// manifest `<application>` 여는 태그다(속성 사이 줄바꿈 포함).
final RegExp _applicationOpenTag = RegExp(r'<application\b[^>]*>');

/// shared_prefs 폴더 전체를 빼는 exclude 다 — 속성 순서 · 공백 무관, path 는 점 하나만.
final RegExp _sharedPrefExclude = RegExp(
  r'<exclude\b(?=[^>]*\bdomain\s*=\s*"sharedpref")(?=[^>]*\bpath\s*=\s*"\.")[^>]*>',
);

/// include 요소 여는 꺾쇠다 — 하나라도 있으면 적은 것만 백업된다.
final RegExp _includeTag = RegExp(r'<include\b');

/// 주석을 걷은 manifest 본문을 돌려준다.
String _readManifest() => stripXmlComments(readTrackedFile(_manifestPath));

/// 주석을 걷은 manifest 에서 `<application>` 여는 태그 하나를 돌려준다.
String _applicationTag() {
  final List<RegExpMatch> tags = _applicationOpenTag
      .allMatches(_readManifest())
      .toList();
  if (tags.length != 1) {
    fail(
      'manifest 에 `<application>` 여는 태그가 정확히 1 개여야 한다 (지금 ${tags.length} 개)',
    );
  }
  return tags.single.group(0)!;
}

/// `<application>` 의 `android:<[attr]>="@xml/<이름>"` 값을 규칙 파일 경로로 푼다.
///
/// 속성이 정확히 1 번이 아니면 이유를 알리며 실패한다.
String _resolveRulesPath(String attr) {
  final List<RegExpMatch> values = RegExp(
    'android:$attr\\s*=\\s*"@xml/([A-Za-z0-9_]+)"',
  ).allMatches(_applicationTag()).toList();
  if (values.length != 1) {
    fail(
      '`<application>` 여는 태그에 android:$attr="@xml/<이름>" 이 정확히 1 번 있어야 한다 '
      '(지금 ${values.length} 번) — $_guideRef',
    );
  }
  return '$_resXmlDir/${values.single.group(1)}.xml';
}

/// 주석을 걷은 규칙 파일 본문을 돌려준다.
String _readRules(String path) => stripXmlComments(readTrackedFile(path));

/// [xml] 에서 [section] 절의 본문(여는 태그와 닫는 태그 사이)을 모두 돌려준다.
List<String> _sectionBodies(String xml, String section) => RegExp(
  '<$section\\b[^>]*>(.*?)</$section\\s*>',
  dotAll: true,
).allMatches(xml).map((RegExpMatch match) => match.group(1)!).toList();

/// [body] 의 sharedpref exclude 수를 센다.
int _countSharedPrefExcludes(String body) =>
    _sharedPrefExclude.allMatches(body).length;

void main() {
  group('Android 백업 규칙 계약 (FDW-BACKUP)', () {
    test('FDW-BACKUP-01 manifest `<application>` 의 두 속성이 규칙 파일을 가리킨다', () {
      final String path = _resolveRulesPath(_fullBackupAttr);
      final String extractionPath = _resolveRulesPath(_extractionAttr);
      final String manifest = _readManifest();

      for (final attr in <String>[_fullBackupAttr, _extractionAttr]) {
        expect(
          RegExp('android:$attr\\s*=').allMatches(manifest).length,
          1,
          reason:
              'android:$attr 은 manifest 전체에서 `<application>` 에만 1 번 — $_guideRef',
        );
      }
      for (final rulesPath in <String>[path, extractionPath]) {
        expect(
          readTrackedFile(rulesPath),
          isNotEmpty,
          reason: '$rulesPath 는 manifest 가 가리키는 규칙 파일이다',
        );
      }
    });

    test('FDW-BACKUP-02 전체 백업 규칙 절이 shared_prefs 를 빼고 include 가 없다', () {
      final String xml = _readRules(_resolveRulesPath(_fullBackupAttr));
      final List<String> bodies = _sectionBodies(xml, 'full-backup-content');

      expect(
        bodies.length,
        1,
        reason: 'full-backup-content 절이 정확히 1 개여야 한다 — $_guideRef',
      );
      expect(
        _countSharedPrefExcludes(bodies.single),
        greaterThanOrEqualTo(1),
        reason: '세 절마다 sharedpref exclude 가 있어야 한다 — $_guideRef',
      );
      expect(
        _includeTag.allMatches(xml).length,
        0,
        reason: 'include 를 하나라도 두면 적은 것만 백업되므로 exclude 만 쓴다 — $_guideRef',
      );
    });

    test('FDW-BACKUP-03 데이터 추출 규칙의 두 절이 shared_prefs 를 빼고 include 가 없다', () {
      final String xml = _readRules(_resolveRulesPath(_extractionAttr));

      expect(
        _sectionBodies(xml, 'data-extraction-rules').length,
        1,
        reason: 'data-extraction-rules 루트가 정확히 1 개여야 한다 — $_guideRef',
      );
      for (final section in <String>['cloud-backup', 'device-transfer']) {
        final List<String> bodies = _sectionBodies(xml, section);
        expect(
          bodies.length,
          1,
          reason: '$section 절이 정확히 1 개여야 한다 — 절이 없으면 그 방식은 모든 파일을 옮긴다',
        );
        expect(
          _countSharedPrefExcludes(bodies.single),
          greaterThanOrEqualTo(1),
          reason: '세 절마다 sharedpref exclude 가 있어야 한다($section) — $_guideRef',
        );
      }
      expect(
        _includeTag.allMatches(xml).length,
        0,
        reason: 'include 를 하나라도 두면 적은 것만 백업되므로 exclude 만 쓴다 — $_guideRef',
      );
    });

    test('FDW-BACKUP-04 킷 꼴 — 속성 두 줄 자리 · 파일 이름 · 절마다 exclude 한 줄', () {
      final String rawManifest = readTrackedFile(_manifestPath);
      // 유지보수자 전용 정확한 바이트 창이다 — 속성 두 줄이 android:name 바로 다음에
      // 이 순서로 있어야 adopter manifest 의 같은 두 줄과 충돌 없이 합쳐진다.
      const attrWindow =
          '        android:name="\${applicationName}"\n'
          '        android:fullBackupContent="@xml/backup_rules"\n'
          '        android:dataExtractionRules="@xml/data_extraction_rules"\n'
          '        android:icon="@mipmap/ic_launcher">';

      expect(
        countOccurrences(rawManifest, attrWindow),
        1,
        reason: 'android:name 다음 두 속성 줄 · android:icon 순서의 4 줄 창이 1 번',
      );
      for (final attr in <String>[_fullBackupAttr, _extractionAttr]) {
        expect(
          countOccurrences(rawManifest, attr),
          1,
          reason: '주석을 포함한 manifest 에서 $attr 는 1 번 — 주석은 속성 이름을 쓰지 않는다',
        );
      }

      final String fullPath = _resolveRulesPath(_fullBackupAttr);
      final String extractionPath = _resolveRulesPath(_extractionAttr);
      expect(fullPath, '$_resXmlDir/backup_rules.xml');
      expect(extractionPath, '$_resXmlDir/data_extraction_rules.xml');

      final String fullXml = _readRules(fullPath);
      final String extractionXml = _readRules(extractionPath);
      final sections = <(String, String)>[
        (fullXml, 'full-backup-content'),
        (extractionXml, 'cloud-backup'),
        (extractionXml, 'device-transfer'),
      ];
      for (final (String xml, String section) in sections) {
        final List<String> bodies = _sectionBodies(xml, section);
        expect(bodies.length, 1, reason: '$section 절이 정확히 1 개');
        expect(
          bodies.single.trim(),
          _kitExcludeLine,
          reason: '킷의 $section 절 본문은 sharedpref exclude 한 줄이다',
        );
      }
      expect(
        countOccurrences(extractionXml, 'cross-platform'),
        0,
        reason: '킷 데이터 추출 규칙은 Google 백업 · 기기 간 이동 두 절만 둔다',
      );
    }, skip: skipUnlessMaintainerTree());
  });
}
