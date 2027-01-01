import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/l10n/l10n_extensions.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../shared/widgets/keep_hangul_words_text.dart';
import '_widgets/auth_scaffold.dart';
import '_widgets/email_field.dart';
import '_widgets/form_error_banner.dart';
import '_widgets/primary_cta.dart';
import 'forgot_password_notifier.dart';

/// 비밀번호 재설정 메일 발송 화면 (D-37, D-38).
///
/// 단일 이메일 필드 + 발송 버튼 + inline 성공/실패 메시지로 구성된다.
/// 성공 시 [Duration] 2 초 후 자동으로 pop 한다 (D-37).
///
/// EEP(Email Enumeration Protection) 활성 환경에서는
/// `sendPasswordResetEmail` 이 존재하지 않는 이메일에 대해서도
/// 성공 응답을 반환할 수 있다. 따라서 본 화면의 성공 메시지는
/// "메일을 보냈다" 가 아니라 중립적인 [authForgotSent] 표현을 사용한다
/// (RESEARCH.md Pitfall 1 회피).
///
/// D-05 강제: 화면은 redirect 가드에 navigation 을 위임하므로
/// `context.go` / `context.replace` 를 사용하지 않는다. back navigation
/// 만 [context.pop] 으로 허용한다.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  /// [ForgotPasswordScreen] 을 생성한다.
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  /// 메일을 보낸 뒤 화면을 닫기까지 기다리는 시간.
  // design-literal: 메일을 보낸 뒤 화면을 닫기까지 기다리는 동작 시간이다 — 전환 motion(최대 1초)이 아니다
  static const Duration _kAutoPopDelay = Duration(seconds: 2);

  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _emailFocus = FocusNode();

  /// Firebase 에러를 [FormErrorBanner] 로 노출하기 위한 로컬 상태.
  AppException? _bannerError;

  /// 성공 inline 메시지 표시 여부.
  bool _sentSuccessfully = false;

  /// 성공 후 자동 pop 예약 타이머. dispose 에서 cancel 한다.
  Timer? _autoPopTimer;

  @override
  void dispose() {
    _autoPopTimer?.cancel();
    _emailController.dispose();
    _emailFocus.dispose();
    super.dispose();
  }

  /// 폼 제출 핸들러.
  ///
  /// 성공 상태에서는 재제출을 차단한다. validator 통과 시 키보드를
  /// 내리고 [ForgotPasswordNotifier.submit] 을 호출한다.
  Future<void> _handleSubmit() async {
    if (_sentSuccessfully) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _bannerError = null);
    await ref
        .read(forgotPasswordProvider.notifier)
        .submit(email: _emailController.text.trim());
    // 본 메서드의 state 전이 (성공 시 `_onSuccess`, 실패 시 `_bannerError`
    // 갱신) 는 build() 안 ref.listen<AsyncValue<void>>(forgotPasswordProvider)
    // 가 담당하므로 await 후 setState / context 호출 미필요.
    //
    // 만약 향후 post-await 액션 (setState / context.go / context.push 등) 을
    // 추가한다면 그 줄 바로 위에 `if (!mounted) return;` 가드를 새로 배치할
    // 것 — 본 위치에 mounted 가드를 미리 두는 dead-defense 패턴은
    // use_build_context_synchronously 린트 가 새 가드 누락을 감지할 수 있도록
    // 의도적으로 제거 (16.1-REVIEW IN-02 — email_login_screen.dart 가 이미
    // 문서화한 규약을 본 파일에도 일치시킨다).
  }

  /// 성공 응답 수신 시 inline 메시지를 표시하고 2 초 후 자동 pop 한다.
  ///
  /// production 환경에서는 GoRouter 의 [context.pop] 을 사용한다.
  /// 단, `/forgot-password` 가 딥링크로 직접 진입되어 pop 할 스택이
  /// 없는 경우에는 `/login` chooser 로 명시 이동한 뒤 `/login/email` 을
  /// push 하여 (스택 `[/login, /login/email]`) 사용자가 화면에 갇히는
  /// dead-end 를 회피한다 (Phase 6 WR-03 · Phase 16.1 CR-01 — chooser 를
  /// 건너뛰고 `/login/email` 로 바로 go() 하면 back 스택이 비어 소셜
  /// chooser 도달 경로가 사라진다). GoRouter context 부재(예: 위젯 단위
  /// 테스트) 시에는 [Navigator] API 로 graceful fallback 하며,
  /// Navigator 로도 pop 이 불가한 경우 [_sentSuccessfully] 를 false 로
  /// 되돌려 재제출을 허용한다. D-05 강제: `context.go` /
  /// `context.replace` 는 사용하지 않되, 본 케이스는 인증 성공이 아닌
  /// 폼 완료 후 UX flow 종료이므로 명시 go 를 예외로 허용한다.
  void _onSuccess() {
    if (!mounted || _sentSuccessfully) return;
    setState(() => _sentSuccessfully = true);
    _autoPopTimer = Timer(_kAutoPopDelay, () {
      if (!mounted) return;
      final goRouter = GoRouter.maybeOf(context);
      if (goRouter != null) {
        if (context.canPop()) {
          context.pop();
        } else {
          // 딥링크로 진입한 최상위 forgot 화면 — 이메일 로그인 화면으로
          // 명시 이동 (Phase 16.1). 정상 흐름은 canPop() 으로 되돌아가므로
          // 이 분기를 타지 않는다.
          //
          // CR-01: /login/email 은 /login 의 sub-route 가 아니라 최상위
          // 형제 route 이므로 go() 단독 호출은 back 스택이 빈 상태로
          // 착지시켜 소셜 chooser 도달 경로를 없앤다. chooser 에 먼저
          // 착지시킨 뒤 form 을 push 하여 스택을 [/login, /login/email]
          // 로 만든다.
          context.go(AppRoutes.login);
          unawaited(context.push<void>(AppRoutes.emailLogin));
        }
      } else {
        final popped = Navigator.of(context).maybePop();
        // Navigator 로도 pop 이 불가한 경우 사용자가 dead-end 에 갇히지
        // 않도록 성공 상태를 되돌려 재제출을 허용한다.
        unawaited(
          popped.then((didPop) {
            if (!mounted || didPop) return;
            setState(() => _sentSuccessfully = false);
          }),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final spacing = context.appSpacing;
    final colors = context.colorScheme;
    final state = ref.watch(forgotPasswordProvider);
    final isLoading = state.isLoading;

    ref.listen<AsyncValue<void>>(forgotPasswordProvider, (previous, next) {
      if (next is AsyncError) {
        // WR-04 hotfix: dispose 후 ref.listen 콜백 race 방어.
        // 성공 arm 은 `_onSuccess` 선두에서 이미 mounted 를 확인하는데
        // (:95) 에러 arm 만 빠져 있어 같은 콜백 안에서 두 arm 의 규약이
        // 달랐다. 발송 버튼을 누른 뒤 응답 전에 back 으로 이탈하면
        // autoDispose notifier 의 dispose 프레임과 AsyncError emit 이 겹쳐
        // `setState() called after dispose` 가 던져진다. 형제 4 surface
        // (email_login / email_signup / login_screen / login_prompt_sheet)
        // 는 모두 이 가드를 갖고 있다.
        if (!mounted) return;
        final err = next.error;
        // IN-07 (Phase 09 review): `is AppException` 는 현재 항상 참인
        // dead guard 다 (Result.failure 시그니처가 AppException 으로
        // 제한되므로). 문제는 방어의 **방향**이다 — 조건이 거짓이 되는 날
        // (예: 향후 notifier 가 raw 예외를 싣는 변경) 배너도 로그도 없이
        // 조용히 사라진다. verify_email_screen.dart 가 이미 쓰는 fallback
        // 패턴으로 통일해 에러가 무음 폐기되지 않게 한다.
        setState(() {
          _bannerError = err is AppException
              ? err
              : ServiceUnavailable(cause: err);
        });
      } else if (previous is AsyncLoading && next is AsyncData) {
        _onSuccess();
      }
    });

    return AuthScaffold(
      title: l10n.authForgotTitle,
      showBackButton: true,
      child: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Gap(spacing.xxl),
            KeepHangulWordsText(
              l10n.authForgotDescription,
              style: context.appTypography.bodyMedium.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            Gap(spacing.lg),
            EmailField(
              controller: _emailController,
              focusNode: _emailFocus,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _handleSubmit(),
            ),
            Gap(spacing.sm),
            FormErrorBanner(exception: _bannerError),
            if (_sentSuccessfully) ...[
              Gap(spacing.sm),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: spacing.md,
                  vertical: spacing.sm,
                ),
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(context.appRadius.sm),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.check_circle_outline,
                      color: colors.onPrimaryContainer,
                      size: context.appIconSizes.sm,
                    ),
                    SizedBox(width: spacing.sm),
                    Expanded(
                      child: KeepHangulWordsText(
                        l10n.authForgotSent,
                        style: context.appTypography.bodyMedium.copyWith(
                          color: colors.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            Gap(spacing.xl),
            PrimaryCta(
              label: l10n.authForgotCta,
              isLoading: isLoading,
              onPressed: _sentSuccessfully ? null : _handleSubmit,
            ),
          ],
        ),
      ),
    );
  }
}
