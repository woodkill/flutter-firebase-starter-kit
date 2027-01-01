import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/l10n/l10n_extensions.dart';
import '../../../core/providers/firebase_providers.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../shared/widgets/keep_hangul_words_text.dart';
import '../data/auth_repository.dart' show currentUserProvider;
import '_widgets/auth_scaffold.dart';
import '_widgets/email_field.dart';
import '_widgets/form_error_banner.dart';
import '_widgets/password_field.dart';
import '_widgets/primary_cta.dart';
import 'login_notifier.dart';
import 'reauth_notifier.dart';

/// 이메일/비밀번호 로그인 전용 화면 (Phase 16.1 D-01, `/login/email`).
///
/// Phase 16.1 이메일 격하(relegation) 로 [LoginScreen] 의 chooser 에서
/// 분리된 form 전용 surface 다. 소셜 로그인 진입점은 이 화면에 존재하지
/// 않으며 (A 단독 책임), 항상 chooser 위에 push 된 상태로 진입하므로
/// AppBar back 버튼으로 chooser 에 복귀할 수 있다.
///
/// `/login/email` 은 `/login` 의 sub-route 가 아니라 최상위 형제 route 다
/// (D-01). 따라서 back 버튼 노출은 **호출자의 책임**이며, 이 경로로
/// 진입시키는 모든 지점은 chooser 착지 후 push 해야 한다 (CR-01):
/// `context.push` 직접 호출 2곳 (`LoginScreen` CTA · `LoginPromptSheet`
/// CTA) 과 `go` + `push` 2단 호출 2곳 (`AccountLinkingSheet` 경로 C ·
/// `ForgotPasswordScreen` 딥링크 fallback). `go(AppRoutes.emailLogin)`
/// 단독 호출은 back 스택이 빈 dead-end 를 만들므로 금지한다.
///
/// 폼 제출 결과는 [LoginNotifier] 가 [AsyncValue] (void) 로 노출한다.
/// 성공 + `emailVerified` 시 [context.go] 로 Home 이동을 명시적으로 호출한다
/// (Issue #5 safety net). `emailVerified=false` 인 신규 가입 직후 race 는
/// `resolveAuthRedirect` 분기 (4) `/verify-email` redirect 에 위임한다.
/// 실패 시 [FormErrorBanner] 에 inline 으로 표시한다 (Dialog/SnackBar 0).
///
/// **재인증 모드 ([isReauth]):** `/login/email?reauth=1` 이면 현재 계정 비밀번호
/// 재인증 화면을 그린다 (debug reauth-login-auto-merge, 사용자 sign-off Q3) —
/// 이메일 칸은 현재 계정 email 읽기 전용, 제출은 `확인`, 가입 링크 없음.
class EmailLoginScreen extends ConsumerStatefulWidget {
  /// [EmailLoginScreen] 을 생성한다.
  const EmailLoginScreen({this.isReauth = false, super.key});

  /// 재인증 모드 여부 — 라우터가 `/login/email?reauth=1` 표시로 결정한다.
  final bool isReauth;

  @override
  ConsumerState<EmailLoginScreen> createState() => _EmailLoginScreenState();
}

class _EmailLoginScreenState extends ConsumerState<EmailLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();

  /// 이메일/비밀번호 로그인 에러를 이메일 필드 영역에 표시하기 위한 상태.
  AppException? _emailError;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  /// 폼 제출 핸들러.
  ///
  /// validator 통과 시 키보드를 내리고 [LoginNotifier.submit] 을 호출한다.
  /// 성공 + emailVerified 시 [context.go] 로 Home 이동을 명시적으로 호출한다
  /// (Issue #5 safety net — Plan 10-08 패턴 확장). emailVerified=false 인
  /// 신규 가입 직후 race 에서는 분기 (4) /verify-email redirect 에 위임한다.
  ///
  /// Phase 16.1 D-07: 원본 [LoginScreen] 이 갖고 있던 7개 소셜 provider
  /// `isLoading` guard (T-07-05 / T-08-60) 는 이식하지 않는다 — 이 화면에는
  /// 소셜 진입점이 0 이라 조건이 성립할 수 없다.
  ///
  /// 이중 제출 방어는 2겹이다 (WR-01 정정):
  /// 1. 이 화면의 [PrimaryCta.isLoading] disabled — 같은 화면 재제출 차단.
  /// 2. chooser ([LoginScreen]) 의 `SocialSignInSection.isFormLoading` —
  ///    chooser 가 `loginProvider` 를 watch 하므로, 제출 중 back 으로
  ///    복귀해도 소셜 버튼이 비활성이다 (교차 방향 잠금).
  Future<void> _handleSubmit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _emailError = null;
    });
    await ref
        .read(loginProvider.notifier)
        .submit(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
    // 본 메서드의 state 전이 (성공 시 Home navigate, 실패 시 _emailError
    // 배너 갱신) 는 build() 안 ref.listen<AsyncValue<void>>(loginProvider)
    // 가 담당하므로 await 후 setState / context 호출 미필요.
    //
    // 만약 향후 post-await 액션 (setState / context.go / context.push 등)
    // 을 추가한다면 그 줄 바로 위에 `if (!mounted) return;` 가드를 새로
    // 배치할 것 — 본 위치에 mounted 가드를 미리 두는 dead-defense 패턴은
    // use_build_context_synchronously 린트 가 새 가드 누락을 감지할 수
    // 있도록 의도적으로 제거 (WR-05).
  }

  @override
  Widget build(BuildContext context) {
    // 재인증 모드는 일반 로그인 listener 를 등록하지 않는다 (isReauth 불변).
    if (widget.isReauth) return const _ReauthPasswordForm();
    final l10n = context.l10n;
    final spacing = context.appSpacing;
    final state = ref.watch(loginProvider);

    // 이메일/비밀번호 로그인 결과: 성공 + emailVerified -> Home safety net
    // (Issue #5 — Plan 10-08 패턴 확장), 에러 -> _emailError 배너.
    ref.listen<AsyncValue<void>>(loginProvider, (previous, next) {
      // Issue #5 safety net: AsyncLoading -> AsyncData 전이 + 정식 인증 +
      // emailVerified 가드. emailVerified=false 인 신규 가입 직후 race 에서는
      // 분기 (4) /verify-email redirect 가 우선되어야 하므로 Home 이동 차단.
      if (previous is AsyncLoading && next is AsyncData) {
        if (!mounted) return;
        final user = ref.read(firebaseAuthProvider).currentUser;
        if (user != null && !user.isAnonymous && user.emailVerified) {
          context.go(AppRoutes.home);
        }
        return;
      }
      if (next is AsyncError) {
        // WR-04 hotfix: dispose 후 ref.listen 콜백 race 방어.
        if (!mounted) return;
        final err = next.error;
        // IN-07 (Phase 09 review): `is AppException` 는 현재 항상 참인
        // dead guard 다 (Result.failure 시그니처가 AppException 으로
        // 제한되므로). 문제는 방어의 **방향**이다 — 조건이 거짓이 되는 날
        // (예: 향후 notifier 가 raw 예외를 싣는 변경) 배너도 로그도 없이
        // 조용히 사라진다. verify_email_screen.dart 가 이미 쓰는 fallback
        // 패턴으로 통일해 에러가 무음 폐기되지 않게 한다.
        setState(() {
          _emailError = err is AppException
              ? err
              : ServiceUnavailable(cause: err);
        });
      }
    });

    return AuthScaffold(
      title: l10n.authLoginTitle,
      showBackButton: true,
      child: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Gap(spacing.xxl),
              EmailField(
                controller: _emailController,
                focusNode: _emailFocus,
                onSubmitted: (_) => _passwordFocus.requestFocus(),
              ),
              Gap(spacing.md),
              PasswordField(
                controller: _passwordController,
                focusNode: _passwordFocus,
                isNewPassword: false,
                onSubmitted: (_) => _handleSubmit(),
              ),
              Gap(spacing.md),
              FormErrorBanner(exception: _emailError),
              Gap(spacing.xl),
              PrimaryCta(
                label: l10n.authLoginCta,
                isLoading: state.isLoading,
                onPressed: _handleSubmit,
              ),
              Gap(spacing.md),
              TextButton(
                // 재인증 표시 전달 (R_EXTRA_G3_REAUTH_LOGIN_BOUNCE). GoRouterState
                // 는 탭 시점에만 읽는다 — build 에서 읽으면 GoRouter 없이 pump
                // 하는 화면 테스트가 GoError 로 깨진다.
                onPressed: () => context.push(
                  AppRoutes.forwardReauthMarker(
                    AppRoutes.forgotPassword,
                    from: GoRouterState.of(context).uri,
                  ),
                ),
                child: KeepHangulWordsText(l10n.authLoginForgotPassword),
              ),
              Gap(spacing.sm),
              TextButton(
                onPressed: () => context.push(
                  AppRoutes.forwardReauthMarker(
                    AppRoutes.signup,
                    from: GoRouterState.of(context).uri,
                  ),
                ),
                child: KeepHangulWordsText(l10n.authLoginNoAccount),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 재인증 모드 비밀번호 화면 (debug reauth-login-auto-merge, Q3).
///
/// 사용자 sign-off 된 렌더의 구조를 따른다 — 제목 · 안내 · 읽기 전용 이메일 ·
/// 비밀번호 · 오류 배너 자리 · `확인` · 비밀번호 찾기. 이메일은 입력받지 않고
/// 현재 계정 email 을 보여 주기만 한다 (재인증 자격증명도 repository 가 현재
/// 계정 email 로 만든다). 성공하면 `pop(true)` 로 선택 화면에 완료를 넘기고,
/// 선택 화면이 SnackBar + 설정 복귀를 처리한다.
class _ReauthPasswordForm extends ConsumerStatefulWidget {
  const _ReauthPasswordForm();

  @override
  ConsumerState<_ReauthPasswordForm> createState() =>
      _ReauthPasswordFormState();
}

class _ReauthPasswordFormState extends ConsumerState<_ReauthPasswordForm> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _passwordFocus = FocusNode();

  /// 마지막 비밀번호 재인증 실패. 제출 시작 시 비운다.
  AppException? _error;

  @override
  void dispose() {
    _passwordController.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _error = null);
    await ref
        .read(passwordReauthProvider.notifier)
        .reauthenticate(password: _passwordController.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final spacing = context.appSpacing;
    final email = ref.watch(currentUserProvider)?.email ?? '';
    final state = ref.watch(passwordReauthProvider);

    ref.listen<AsyncValue<bool>>(passwordReauthProvider, (previous, next) {
      if (previous is AsyncLoading && next is AsyncData<bool>) {
        if (!mounted) return;
        if (next.value) Navigator.of(context).pop(true);
        return;
      }
      if (next is AsyncError) {
        if (!mounted) return;
        final err = next.error;
        setState(() {
          _error = err is AppException ? err : ServiceUnavailable(cause: err);
        });
      }
    });

    return AuthScaffold(
      title: l10n.authReauthTitle,
      showBackButton: true,
      child: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Gap(spacing.xxl),
            KeepHangulWordsText(
              l10n.authReauthEmailGuide,
              style: context.appTypography.bodyMedium.copyWith(
                color: context.colorScheme.onSurfaceVariant,
              ),
            ),
            Gap(spacing.lg),
            // 읽기 전용 · 일반 색 (Q3 ①) — disabled 회색이 아니다.
            TextFormField(
              key: ValueKey<String>(email),
              initialValue: email,
              readOnly: true,
              decoration: InputDecoration(labelText: l10n.authLoginEmailLabel),
            ),
            Gap(spacing.md),
            PasswordField(
              controller: _passwordController,
              focusNode: _passwordFocus,
              isNewPassword: false,
              onSubmitted: (_) => _handleSubmit(),
            ),
            Gap(spacing.md),
            FormErrorBanner(exception: _error),
            Gap(spacing.xl),
            PrimaryCta(
              label: l10n.authReauthConfirmCta,
              isLoading: state.isLoading,
              onPressed: _handleSubmit,
            ),
            Gap(spacing.md),
            TextButton(
              onPressed: () => context.push(
                AppRoutes.buildReauthLocation(AppRoutes.forgotPassword),
              ),
              child: KeepHangulWordsText(l10n.authLoginForgotPassword),
            ),
          ],
        ),
      ),
    );
  }
}
