// 약관 「상세 보기」 가 여는 문서 — 내 앱의 파일이다(킷 판은 두 약관 모두 앱 안 화면).
import 'app_terms_document_slot.dart';

/// 두 약관의 웹 문서 주소를 돌려준다.
///
/// - 주소가 null 인 약관은 앱 안 약관 화면이 열린다. 두 약관은 따로 정한다.
/// - 언어 · flavor 마다 주소를 다르게 두려면 `input.context` 의 언어와
///   `AppConfig.flavor` 로 고른다.
/// - 웹 문서는 인앱 브라우저(iOS Safari 보기 · Android Custom Tabs)로 열린다.
/// - 내 앱의 약관 진입점(예: 설정 화면)은 `openTermsDocument(context,
///   TermsType.privacy)` 를 부른다 — 약관 경로를 직접 push 하면 주소를 정해도
///   앱 안 화면이 열린다.
/// - 킷은 이 파일을 고치지 않는다. 킷 시험은 `appTermsDocumentsBuilderProvider`
///   override 로 킷 판 함수를 넣어 그린다.
/// - 안내: `docs/guide.md` 「약관 문서를 웹 주소로 열기」.
AppTermsDocuments buildAppTermsDocuments(AppTermsDocumentsInput input) =>
    const AppTermsDocuments();
