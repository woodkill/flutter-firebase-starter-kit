import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n_extensions.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../shared/widgets/keep_hangul_words_text.dart';

/// 약관 상세 화면이 표시할 약관 종류 (Phase 10 D-21).
enum TermsType {
  /// 이용약관 (`/terms/service`).
  service,

  /// 개인정보처리방침 (`/terms/privacy`).
  privacy,
}

/// 약관 상세 placeholder 화면 (Phase 10 D-21).
///
/// `/terms/service`, `/terms/privacy` 두 경로에서 [type] 으로 분기한다.
/// Starter Kit 은 placeholder 텍스트만 제공하므로, 프로젝트에서 실제 약관
/// 본문(이용약관, 개인정보처리방침)으로 교체해야 한다. 웹 문서로 열려면 문서
/// 자리 `app_terms_documents.dart` 에 그 약관의 주소를 적는다 — 킷
/// 진입점(온보딩 「상세 보기」 · 알림 탭)과 `openTermsDocument` 를 부르는 앱
/// 진입점이 이 화면 대신 인앱 브라우저로 연다.
class TermsDetailScreen extends StatelessWidget {
  /// [TermsDetailScreen] 을 생성한다.
  const TermsDetailScreen({required this.type, super.key});

  /// 표시할 약관 종류.
  final TermsType type;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final spacing = context.appSpacing;
    final typography = context.appTypography;
    final colorScheme = context.colorScheme;

    final title = type == TermsType.service
        ? l10n.termsDetailServiceTitle
        : l10n.termsDetailPrivacyTitle;

    return Scaffold(
      backgroundColor: colorScheme.surfaceContainerHigh,
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(spacing.lg),
          child: KeepHangulWordsText(
            l10n.termsDetailPlaceholder,
            style: typography.bodyMedium,
          ),
        ),
      ),
    );
  }
}
