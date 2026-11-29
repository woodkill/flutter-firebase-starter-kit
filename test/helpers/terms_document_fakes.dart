// 약관 문서 자리 시험 도구 — 킷 판 문서 자리 · 부른 주소를 기록하는 가짜 launcher · override 묶음.
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_starter_kit/features/terms/presentation/app_terms_document_slot.dart';
import 'package:flutter_starter_kit/features/terms/presentation/terms_document_opener.dart';

/// 킷 판 문서 자리 — 두 약관 모두 앱 안 화면이다.
///
/// 사용자 파일(`app_terms_documents.dart`)을 채운 저장소에서도 킷 시험이 킷 판
/// 그대로 그려지도록 이 함수를 override 로 넣는다.
AppTermsDocuments buildKitTermsDocuments(AppTermsDocumentsInput input) =>
    const AppTermsDocuments();

/// 부른 주소를 기록하고 정해 둔 결과를 돌려주는 가짜 launcher.
class FakeTermsDocumentLauncher {
  /// [FakeTermsDocumentLauncher] 를 생성한다 — [result] 가 없으면 `true` 를 돌려준다.
  FakeTermsDocumentLauncher({Future<bool> Function()? result})
    : _result = result ?? _launched;

  /// 결과를 정하지 않았을 때의 결과 — 열기에 성공했다.
  static Future<bool> _launched() async => true;

  final Future<bool> Function() _result;

  /// 부른 주소 — 부른 차례대로다.
  final List<Uri> calls = <Uri>[];

  /// [url] 을 기록하고 정해 둔 결과를 돌려준다.
  Future<bool> launch(Uri url) {
    calls.add(url);
    return _result();
  }
}

/// 문서 자리 [build] 와 가짜 [launcher] 를 넣는 override 묶음을 만든다.
///
/// [launcher] 가 없으면 늘 `true` 를 돌려주는 가짜를 넣는다 — 시험이 실제
/// 브라우저를 부르지 않는다.
List<Override> termsDocumentOverrides({
  AppTermsDocumentsBuilder build = buildKitTermsDocuments,
  FakeTermsDocumentLauncher? launcher,
}) {
  final FakeTermsDocumentLauncher fake =
      launcher ?? FakeTermsDocumentLauncher();
  return <Override>[
    appTermsDocumentsBuilderProvider.overrideWithValue(build),
    termsDocumentLauncherProvider.overrideWithValue(fake.launch),
  ];
}

/// 킷 판 문서 자리 + 늘 `true` 인 가짜 launcher — 킷 시험 격리 기본값이다.
final List<Override> kitTermsDocumentOverrides = termsDocumentOverrides();
