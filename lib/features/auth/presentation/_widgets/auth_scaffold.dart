import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/theme_extensions.dart';

/// Phase 6 인증 화면(Login/Signup/ForgotPassword) 공통 [Scaffold] 래퍼.
///
/// AppBar(title) + SafeArea + GestureDetector(unfocus) + SingleChildScrollView
/// 패턴을 통일하여 키보드 UX 와 패딩이 일관되게 적용되도록 한다.
/// (06-UI-SPEC.md / Interaction Contract / Keyboard, D-27, D-28)
class AuthScaffold extends StatelessWidget {
  /// [AuthScaffold] 를 생성한다.
  const AuthScaffold({
    super.key,
    required this.title,
    required this.child,
    this.showBackButton = false,
  });

  /// AppBar 에 표시할 화면 타이틀.
  final String title;

  /// 화면 본문. 일반적으로 [Form] + [Column] 트리.
  final Widget child;

  /// AppBar back 버튼을 허용할지 여부이며 기본값은 false 다.
  ///
  /// false 면 항상 표시하지 않는다. true 여도 현재 route 를 닫을 수 있을 때
  /// (아래에 route 가 있는 push 진입)만 [AppBar] 가 [BackButton] 을 그린다.
  /// go 루트 교체 · 딥링크 · 최초 진입에서는 자동으로 표시하지 않으므로, push 와
  /// go 로 모두 열릴 수 있는 화면은 true 를 넘기면 된다. 예: 로그인 화면은 push
  /// 진입에서만 표시한다 (R_EXTRA_G2_IOS_BACK_NAV). guard 가 관리해 뒤로가기를
  /// 허용하지 않는 화면(이메일 검증)은 false 를 유지한다.
  final bool showBackButton;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    return Scaffold(
      appBar: AppBar(
        title: Text(title, style: context.textTheme.headlineMedium),
        automaticallyImplyLeading: showBackButton,
      ),
      body: SafeArea(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          child: SingleChildScrollView(
            padding: EdgeInsets.all(spacing.lg),
            child: child,
          ),
        ),
      ),
    );
  }
}
