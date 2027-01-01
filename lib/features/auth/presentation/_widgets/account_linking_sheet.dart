// Phase 16 D-01/D-02/D-03 — LoginPromptSheet mirror (RESEARCH Pattern 6
// verbatim). 동일 이메일 충돌 직후 노출되는 modal bottom sheet — 기존
// provider 단일 강조 (D-02 single button) + cancel 시 state 손실 0 (D-03).
//
// Plan 16-04 (Task 4.2) — Plan 16-01 placeholder 본체 채움 완료.
import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/auth/provider_id.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../core/error/result.dart';
import '../../../../core/l10n/l10n_extensions.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/theme_extensions.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../../shared/widgets/keep_hangul_words_text.dart';
import '../../data/auth_repository.dart';
import '../../data/pending_link_outcome.dart';
import 'auth_in_progress_overlay.dart';
import 'branded_social_button.dart';

/// 계정 연결 시트 최대 높이 — 화면 높이에 곱하는 비율.
// design-literal: 버튼 두 개짜리 계정 연결 시트의 상한이다 — 로그인 안내 시트와 일부러 다르다
const double _kAccountLinkingMaxHeightFactor = 0.75;

/// step 1 "기존 provider 로 로그인" 결과 override 콜백 시그니처
/// (Phase 16 Plan 16-19 seam).
///
/// 반환 `true` = step 1 로그인 성공, `false` = 취소 또는 실패. 테스트 / 호출처
/// 커스텀 override 전용 seam 이며 **프로덕션 호출처는 주입하지 않는다** —
/// 미주입 시 sheet 가 [AuthRepository.signInWithExistingProvider] 를 직접
/// 호출한다 (실 repository 경로).
typedef ExistingProviderSignInCallback =
    Future<bool> Function(AccountProvider existingProvider);

/// 계정 연동 Bottom Sheet (Phase 16 D-01 / D-02 / D-03).
///
/// 동일 이메일이 다른 provider 로 이미 가입된 상황을 감지하면 (D-12 의
/// `lookupSignInMethods` callable wiring 또는 identity_index conflictKind
/// existingProvider 응답) login_screen 의 catch path 가 본 sheet 를
/// 즉시 노출한다.
///
/// **레이아웃 (top → bottom):**
/// 1. Drag handle (앱 테마 `bottomSheetTheme` 가 켠다)
/// 2. [Gap] lg
/// 3. 헤더 텍스트 (`accountLinkingSheetTitle` 또는 fallback)
/// 4. [Gap] sm
/// 5. 본문 텍스트 (`errorAccountExistsWithProvider({provider})` 또는 unknown
///    fallback)
/// 6. [Gap] xl
/// 7. 단일 BrandedSocialButton — [existingProvider] 에 매핑된 brand button
///    (email 인 경우 FilledButton fallback)
/// 8. [Gap] md
/// 9. TextButton "다른 방식으로 로그인" — 탭 시 Navigator.pop(false) (D-03)
/// 10. [Gap] lg (safe-area 하단)
///
/// **D-02 single button assertion:** 소셜 6 BrandedSocialButton factory
/// (Phase 13.3) 중 정확히 1 개만 노출 — widget test W4 가 sentinel.
///
/// **2단계 reactive 플로우 (Phase 16 Plan 16-19, CR-02 close):** CTA 는 현재
/// 사용자에게 곧바로 link 하지 않는다. 충돌 시점의 caller 는 정의상 미인증이거나
/// 익명이라 현재 사용자에게 거는 link · 재인증이 구조적으로 성공할 수 없기
/// 때문이다 (경로 A 도 2026-12-06 iOS 실기기에서 익명 재인증 `user-mismatch` 로
/// 확인 — debug fb-limited-sheet-user-mismatch). 분기는 4 경로다
/// (mockup `surface-a-two-step-reactive.md`):
/// - **경로 C** — [existingProvider] 가 email: pop(false) 후 `/login`
///   chooser 착지 + `/login/email` push (Phase 16.1 에서 도착지가
///   이메일 form 전용 화면으로 바뀌었다 — CR-01).
/// - **경로 A** — [pendingCredential] 이 존재하는 native 충돌 (client-side
///   `account-exists-with-different-credential`):
///   [AuthRepository.linkPendingNativeCredential] 가 기존 provider 로
///   **로그인**한 뒤, 로그인한 계정이 시트가 지목한 계정이면 그 자격증명을
///   1회 연결한다. 연결까지 되면 안내 없이 `/home`, 로그인만 되면 경로 B 와
///   같은 step 2 안내 SnackBar 뒤 `/home`.
/// - **경로 B** — 그 외 (서버 `already-exists` 로 pendingCredential 부재):
///   [AuthRepository.signInWithExistingProvider] 로 **기존 provider 에 로그인**
///   (step 1). 성공 시 안내 SnackBar 로 step 2 위치를 알린다.
/// - **경로 D** — (경로 A · B 공통) 로그인 취소는 silent no-op, 로그인 실패는
///   SnackBar 후 sheet 유지.
///
/// **step 2 는 계정 정보 화면 「계정 연결」** (proactive arm —
/// `SettingsNotifier.linkProvider` →
/// [AuthRepository.linkCustomTokenProviderArm]) 이 담당한다.
/// 그 메서드는 본 sheet 에서만 호출이 사라졌을 뿐 orphan 이 아니다.
///
/// **Naver:** step 1 **로그인 대상**으로 완전히 지원되고, 연결 대상으로도
/// Phase 16.9 부터 지원된다(계정 정보 화면 Surface D
/// [AuthRepository.linkNaverProviderArm])
/// — 따라서 과거의 naver 전용 graceful 차단 분기는 제거되었다.
///
/// **충돌 이메일 미수신 (Phase 09 WR-06).** 본 위젯은 충돌한 이메일 주소를
/// 매개변수로 받지 않는다. 과거에는 `collisionEmail` 을 `required` 로 받으면서
/// "UI 본문 메시지의 컨텍스트" 라고 문서화했지만 **읽는 코드가 한 곳도
/// 없었다** — 본문은 `errorAccountExistsWithProvider(providerLabel)` 로
/// provider 라벨만 쓴다. 게다가 native 3 provider 경로에서는 실제 평문
/// 이메일이 들어오고 Custom Token 경로에서는 서버 PII 정책상 항상 `''` 이라,
/// **provider 에 따라 위젯이 받는 PII 유무가 달랐는데 화면 출력은 완전히
/// 동일**했다. 렌더되지 않는 값에 "렌더된다" 는 계약을 붙여 두면 다음 개발자가
/// `Text(collisionEmail)` 을 추가해 provider-의존 UI 를 만들게 된다. 매개변수를
/// 제거해 계약을 확정하고 PII 전달 표면도 함께 없앴다.
///
/// 향후 이메일을 **표시**하기로 결정한다면 provider 별 null 차이를 화면에서
/// 흡수해야 한다 — 전용 ARB 키(예: `errorAccountExistsWithProviderAndEmail`)를
/// 두고 빈 문자열일 때 provider-only 문구로 분기한다.
class AccountLinkingSheet extends ConsumerStatefulWidget {
  /// [AccountLinkingSheet] 를 생성한다.
  const AccountLinkingSheet({
    required this.existingProvider,
    this.pendingCredential,
    this.onExistingProviderSignIn,
    super.key,
  });

  /// 기존에 가입된 provider — D-09 양방향 식별 결과 ([AccountProvider] enum).
  ///
  /// `lookupSignInMethods` callable 또는 identity_index conflictKind 응답
  /// 으로 채워진다. unknown 인 경우 본 sheet 는 노출되지 않고 unknown
  /// fallback 메시지 (`errorAccountExistsWithUnknownProvider`) 가 직접
  /// inline 노출되어야 한다 (LoginScreen 책임).
  final AccountProvider existingProvider;

  /// 충돌 시점에 보존된 native pending credential (Phase 16 16-08).
  ///
  /// `AccountExistsWithDifferentCredential.pendingCredential` 에서 추출해
  /// 호출처(LoginScreen · LoginPromptSheet)가 그 객체 그대로 전달한다.
  /// native 3값 (google/apple/facebook) 버튼 tap 시
  /// [AuthRepository.linkPendingNativeCredential] 의 입력으로 사용한다 —
  /// repository 는 이 객체 identity 로 충돌 email 을 찾아 대조하므로 복사 ·
  /// 재구성하지 않는다. `null` 이면 경로 B (기존 provider 로그인만) 다.
  final Object? pendingCredential;

  /// 경로 B step 1 로그인 결과 override 콜백 (Phase 16 Plan 16-19 seam).
  ///
  /// 주입되면 경로 B 가 [AuthRepository.signInWithExistingProvider] 대신 본
  /// 콜백의 bool 결과를 사용한다 (`true` = 성공, `false` = 취소·실패).
  /// **유일한 프로덕션 호출처 (LoginScreen) 는 주입하지 않는다** —
  /// 테스트 / 호출처 커스텀 override 전용 seam 이며, 미주입이 실 repository
  /// 경로 (기본값) 다.
  final ExistingProviderSignInCallback? onExistingProviderSignIn;

  /// [AccountLinkingSheet] 를 modal bottom sheet 로 표시한다.
  ///
  /// 반환값:
  /// - `true` — 경로 A · B 로그인 성공 (경로 A 는 연결 여부와 무관). 두 경우
  ///   모두 sheet 가 직접 `/home` 으로 이동한다.
  /// - `false` — 사용자 cancel (TextButton 탭 또는 dismiss, D-03) /
  ///   email-existing redirect (경로 C).
  /// - `null` — barrier dismiss, 또는 로그인 성립 뒤 auth guard 의 이동이 시트
  ///   route 를 먼저 내린 경우.
  static Future<bool?> show(
    BuildContext context, {
    required AccountProvider existingProvider,
    Object? pendingCredential,
    ExistingProviderSignInCallback? onExistingProviderSignIn,
  }) {
    final size = MediaQuery.sizeOf(context);
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      constraints: BoxConstraints(
        maxHeight: size.height * _kAccountLinkingMaxHeightFactor,
      ),
      builder: (_) => AccountLinkingSheet(
        existingProvider: existingProvider,
        pendingCredential: pendingCredential,
        onExistingProviderSignIn: onExistingProviderSignIn,
      ),
    );
  }

  @override
  ConsumerState<AccountLinkingSheet> createState() =>
      _AccountLinkingSheetState();
}

class _AccountLinkingSheetState extends ConsumerState<AccountLinkingSheet> {
  /// CTA 진행 중 — section-level modal overlay (UI-SPEC Surface A State:
  /// native linkWithCredential / step 1 기존 provider 로그인 진행) +
  /// 이중 탭 차단.
  bool _isLinking = false;

  /// CTA tap 핸들러 (Phase 16 Plan 16-19 — 2단계 reactive 플로우).
  ///
  /// 분기 순서는 경로 C → 경로 A → 경로 B 다.
  /// - **경로 C (email-existing):** 비밀번호 입력 화면이 필요하므로
  ///   pop(false) 후 `/login` chooser 로 이동한 뒤 `/login/email` 을
  ///   push 한다. 자동 link 를 시도하지 않는다는 정책은 그대로이고,
  ///   Phase 16.1 에서 도착지만 이메일 form 전용 화면으로 바뀌었다.
  ///   2단 이동인 이유는 CR-01 (back 스택 확보) 참조.
  /// - **경로 A (native + pendingCredential 존재):** client-side
  ///   `account-exists-with-different-credential` 로 credential 이 보존된
  ///   충돌 — [_signInAndLinkPending] 가 기존 provider 로 로그인한 뒤 그
  ///   자격증명을 1회 연결한다. pendingCredential 이 없는 native 충돌은 이
  ///   경로에 들어오지 않는다 (경로 B).
  /// - **경로 B (그 외 = 서버 already-exists):** [AccountLinkingSheet.
  ///   onExistingProviderSignIn] 이 주입되었으면 그 bool 결과를, 아니면
  ///   [AuthRepository.signInWithExistingProvider] 결과를 사용해 **기존
  ///   provider 로 로그인** (step 1) 한다. 성공 시 pop(true) → 안내 SnackBar
  ///   (step 2 = 설정 > 내 계정 > 계정 연결) → `/home`.
  /// - **경로 D:** (경로 A · B 공통) 취소(null) 는 silent no-op (sheet 유지),
  ///   로그인 실패는 SnackBar 후 sheet 유지 — 고른 계정의 이메일을 다른 계정이
  ///   이미 쓰는 결정적 실패도 이 경로로 흡수되어 crash 0 · 네비게이션 0 이다.
  Future<void> _onLinkPressed() async {
    if (_isLinking) return; // 이중 탭 가드.
    final navigator = Navigator.of(context);
    final router = GoRouter.of(context);
    // await 이후 build context 사용 회피 — 진행 전 capture (PII 0: 라벨/ARB만).
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    final provider = widget.existingProvider;
    final providerLabel = _providerLabel(l10n, provider);

    // 경로 C — email-existing 은 sheet 안에서 완결 불가 (/login/email
    // redirect). Phase 16.1 로 이메일 form 이 전용 화면으로 분리되면서
    // 안내 문구("원래 방식으로 로그인")와 도착지가 일치하게 됐다.
    //
    // CR-01: /login/email 은 /login 의 sub-route 가 아니라 최상위 형제
    // route 다 (D-01). 따라서 go() 단독 호출은 스택 원소가 1 개뿐인
    // 상태로 착지시키고, AuthScaffold 의 AppBar back 버튼이 렌더되지
    // 않아 소셜 chooser 로 되돌아갈 경로가 사라진다. chooser 에 먼저
    // 착지시킨 뒤 form 을 push 하여 스택을 [/login, /login/email] 로
    // 만든다.
    if (provider == AccountProvider.email) {
      navigator.pop(false);
      router.go(AppRoutes.login);
      unawaited(router.push<void>(AppRoutes.emailLogin));
      return;
    }

    // 경로 B — 서버 already-exists (pendingCredential 부재) 또는 Custom Token
    // 충돌: link 가 아니라 기존 provider 로 **로그인** (step 1).
    if (!provider.isNative || widget.pendingCredential == null) {
      setState(() => _isLinking = true);
      final outcome = await _signInWithExistingProvider(provider);
      if (!mounted) return;
      switch (outcome) {
        case _ExistingProviderSignInOutcome.success:
          navigator.pop(true);
          // step 2 안내 — 나머지 로그인 수단은 설정 > 내 계정 > 계정 연결에서 추가
          // (PII 0: ARB + provider 라벨만).
          messenger.showSnackBar(
            SnackBar(
              content: KeepHangulWordsText(
                l10n.accountLinkingSignInThenLinkHint(providerLabel),
              ),
            ),
          );
          router.go(AppRoutes.home);
        case _ExistingProviderSignInOutcome.cancelledOrFailed:
          // 취소(silent) / 실패(SnackBar 표시 완료) — sheet 유지 (재시도 가능).
          setState(() => _isLinking = false);
      }
      return;
    }

    // 경로 A — native 3값 (google/apple/facebook) + pendingCredential 보존:
    // 기존 provider 로 로그인 → 지목한 계정이면 그 자격증명 1회 연결.
    setState(() => _isLinking = true);
    await _signInAndLinkPending(
      provider,
      navigator: navigator,
      router: router,
      messenger: messenger,
      l10n: l10n,
      providerLabel: providerLabel,
    );
  }

  /// 경로 A — 기존 provider 로 로그인한 뒤 보류 자격증명을 1회 연결한다
  /// (debug fb-limited-sheet-user-mismatch).
  ///
  /// [AuthRepository.linkPendingNativeCredential] 의 결과 4갈래:
  /// - `null` (IdP 단계 취소) — silent no-op, sheet 유지.
  /// - [PendingLinkOutcome.linked] — pop(true) + `/home` (안내 없음).
  /// - [PendingLinkOutcome.signedInOnly] — 로그인은 됐지만 연결은 건너뛰었거나
  ///   실패했다(조건 ① ②). 오류가 아니므로 경로 B 성공과 같은 step 2 안내
  ///   SnackBar 뒤 `/home`.
  /// - [Failure] — 로그인 단계 실패다(연결 실패는 여기 오지 않는다). 경로 B
  ///   step 1 실패와 같은 문구([_signInFailureMessage]) 후 sheet 유지.
  ///
  /// **시트가 먼저 내려가는 경우:** 로그인이 성립하면 `userChanges` 로 auth
  /// guard 가 `/login` 을 홈으로 바꾸며, 연결 요청을 기다리는 사이 시트 route
  /// 가 먼저 제거될 수 있다 (LoginScreen 위에서). 그래서 성공 2갈래는
  /// `mounted` 와 무관하게 진행 전 잡아 둔 [messenger] · [router] 로 안내 ·
  /// 이동하고, pop 만 `mounted` 일 때 한다. 실패 · 취소는 세션이 바뀌지 않아
  /// 시트가 남아 있으므로 `mounted` 일 때만 처리한다.
  Future<void> _signInAndLinkPending(
    AccountProvider provider, {
    required NavigatorState navigator,
    required GoRouter router,
    required ScaffoldMessengerState messenger,
    required AppLocalizations l10n,
    required String providerLabel,
  }) async {
    final result = await ref
        .read(authRepositoryProvider)
        .linkPendingNativeCredential(
          existingProvider: provider,
          pendingCredential: widget.pendingCredential,
        );
    switch (result) {
      case null:
        // 사용자가 로그인 창을 취소 — no-op, sheet 유지 (재시도 가능).
        if (mounted) setState(() => _isLinking = false);
      case Success<PendingLinkOutcome>(data: PendingLinkOutcome.linked):
        if (mounted) navigator.pop(true);
        router.go(AppRoutes.home);
      case Success<PendingLinkOutcome>(data: PendingLinkOutcome.signedInOnly):
        if (mounted) navigator.pop(true);
        // 조건 ① ② — 로그인은 성립 · 연결은 계정 정보 화면에서 (경로 B 와
        // 같은 안내 · PII 0: ARB + provider 라벨만).
        messenger.showSnackBar(
          SnackBar(
            content: KeepHangulWordsText(
              l10n.accountLinkingSignInThenLinkHint(providerLabel),
            ),
          ),
        );
        router.go(AppRoutes.home);
      case Failure<PendingLinkOutcome>(:final exception):
        if (!mounted) return;
        if (kDebugMode) {
          debugPrint(
            'AccountLinkingSheet path A sign-in failed: '
            'type=${exception.runtimeType}',
          );
        }
        messenger.showSnackBar(
          SnackBar(
            content: KeepHangulWordsText(
              _signInFailureMessage(
                l10n,
                exception,
                providerLabel: providerLabel,
              ),
            ),
          ),
        );
        setState(() => _isLinking = false);
    }
  }

  /// 경로 B step 1 — 기존 provider 로 로그인 (Phase 16 Plan 16-19).
  ///
  /// [AccountLinkingSheet.onExistingProviderSignIn] 이 주입되어 있으면 그
  /// bool 결과를 사용하고, 없으면 [AuthRepository.signInWithExistingProvider]
  /// 를 직접 호출한다 (실 repository 경로 — 프로덕션 기본값).
  ///
  /// 실패 피드백 표시 책임은 본 메서드가 지고, navigation 분기는 호출처
  /// [_onLinkPressed] 가 [_ExistingProviderSignInOutcome] 로 결정한다.
  ///
  /// - 사용자 취소 (`null`) — silent no-op (피드백 0, sheet 유지).
  /// - [Failure] — 재시도 가능(transient) 과 그 외를 분리해 안내한다 (WR-01,
  ///   3차 리뷰 — IN-07 에서 정정. WR-03 은
  ///   `ProviderAlreadyLinkedToThisAccount` 의 ARB 키 교체다). 이전에는 `errorAccountExistsWithUnknownProvider` ("이 이메일은
  ///   다른 방식으로 가입되어 있습니다. 처음 가입한 방식으로 다시 로그인해
  ///   주세요") 로 collapse 했는데, 사용자는 바로 그 순간 시트가 지목한 "처음
  ///   가입한 방식" 으로 로그인을 시도해 실패한 상태다 — 지시가 자기 자신을
  ///   가리키는 순환이며 복구 행동을 알려주지 않는다. 고른 계정의 이메일을
  ///   다른 계정이 이미 쓰는 결정적 실패도 이 분기에서 SnackBar 로 끝나
  ///   crash 0 · linkedProviders 변경 0 이다.
  ///
  /// **분기 값은 3개다** (`authSignInFailedTransient` /
  /// `authSignInFailedEmailInUse` / `authSignInFailedUnknown`) —
  /// 세 키 모두 step 1 전용이다. 예외로 App Check 차단은 모든 callable
  /// 표면 공용 문구 `errorAppCheckFailed` 를 쓴다(Phase 17 D-43 — 재로그인
  /// 아님 · D-42). IN-06 (4차 리뷰) 이전에는 앞뒤 두 값이
  /// Surface D 의 `settingsLinkFailed*` ("연결하지 못했습니다") 를 재사용했는데,
  /// 그 순간 사용자가 수행한 동작은 link 가 아니라 *로그인* 이라 소비처 계약
  /// (ARB description) 과 어휘가 어긋났다. —
  /// proactive `AccountLinkingSection` 의 5값 outcome switch (transientFailure /
  /// emailInUse / alreadyLinked / alreadyLinkedHere / failed) 의 **부분집합**
  /// 이며 mirror 가 아니다. step 1 은 link 가 아니라 *로그인* 이므로
  /// already-linked 계열은 이 경로의 실패 원인이 될 수 없다. 이메일 충돌은
  /// 원인이 되지만 뜻이 다르다 — 연결의 emailInUse 는 연결하려는 수단의
  /// 이메일이고, 여기서는 로그인하려고 고른 계정의 이메일이라 문구를 따로
  /// 둔다.
  ///
  /// **결정적 실패의 분리 (4차 WR-01 · quick 261208-i1b):** 고른 계정의
  /// 이메일을 다른 계정이 이미 쓰는 실패는 [AccountExistsWithDifferentCredential]
  /// 로 도착하며 같은 계정으로 다시 시도해도 결과가 같다. transient 와
  /// catch-all 어느 쪽에 넣어도 "잠시 후 다시 시도" 문구가 붙어 같은 실패를
  /// 되풀이하게 하므로 전용 arm 으로 분리해 가입한 계정인지 확인하거나 하단
  /// dismiss(다른 방식)로 가라고 안내한다.
  ///
  /// **PII invariant (T-16-19-02):** 실패 로그는 `kDebugMode` 가드 하에
  /// runtimeType 만 1줄 출력한다 — 충돌 이메일 / ID Token / provider token
  /// 본문 0 (`linkCustomTokenProviderArm` 로그 형식 mirror).
  /// Phase 09 WR-06 이후 본 위젯은 충돌 이메일을 **전달받지도 않는다** —
  /// 클래스 doc 의 "충돌 이메일 미수신" 항목 참조.
  Future<_ExistingProviderSignInOutcome> _signInWithExistingProvider(
    AccountProvider provider,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    final providerLabel = _providerLabel(l10n, provider);

    final callback = widget.onExistingProviderSignIn;
    if (callback != null) {
      // 주입된 seam (테스트/호출처 override) 은 bool 계약만 노출한다.
      final ok = await callback(provider);
      return ok
          ? _ExistingProviderSignInOutcome.success
          : _ExistingProviderSignInOutcome.cancelledOrFailed;
    }

    final result = await ref
        .read(authRepositoryProvider)
        .signInWithExistingProvider(provider: provider);
    // 사용자 취소 (no-op, silent).
    if (result == null) return _ExistingProviderSignInOutcome.cancelledOrFailed;
    if (!mounted) return _ExistingProviderSignInOutcome.cancelledOrFailed;
    switch (result) {
      case Success<dynamic>():
        return _ExistingProviderSignInOutcome.success;
      case Failure<dynamic>(:final exception):
        if (kDebugMode) {
          debugPrint(
            'AccountLinkingSheet step1 sign-in failed: '
            'type=${exception.runtimeType}',
          );
        }
        // 실패 — user-visible 안내 (stuck sheet 방지). 순환 안내 대신
        // 원인별 문구를 쓴다 (3차 WR-01 + 4차 WR-01 / IN-06 — 경로 A 와 공용).
        messenger.showSnackBar(
          SnackBar(
            content: KeepHangulWordsText(
              _signInFailureMessage(
                l10n,
                exception,
                providerLabel: providerLabel,
              ),
            ),
          ),
        );
        return _ExistingProviderSignInOutcome.cancelledOrFailed;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final spacing = context.appSpacing;
    final typography = context.appTypography;
    final colorScheme = context.colorScheme;

    final providerLabel = _providerLabel(l10n, widget.existingProvider);

    // WR-05 — 진행 중에는 **시트 자체**를 잠근다.
    //
    // `_isLinking` 은 시트 *내부 위젯* 만 비활성화할 뿐이고
    // `AuthInProgressOverlay` 도 시트 body 안의 Stack 에 들어 있어 barrier 를
    // 덮지 못한다. step 1(`signInWithExistingProvider`) 은 실제 IdP OAuth
    // 왕복이라 수 초가 걸리는데, 그 사이 시트가 닫히면 `!mounted` 조기 return
    // 때문에 `navigator.pop(true)` · step 2 안내 SnackBar · `router.go(home)`
    // 가 **한 줄도 실행되지 않는다** — 그런데 Firebase 세션은 이미 성립해
    // 있다. 사용자는 로그인이 끝난 상태로 "로그인이 필요합니다" 시트를 계속
    // 보게 된다.
    //
    // **두 경로를 각각 다른 장치로 막아야 한다 (Flutter 3.41.4 실측).**
    // - barrier 탭 → `ModalBarrier` 가 `Navigator.maybePop` 을 호출하므로
    //   [PopScope] 가 막는다. Android 시스템 back 도 동일.
    // - drag 내림 → `_ModalBottomSheet.onClosing` 이 `Navigator.pop` 을
    //   **직접** 호출한다 (`maybePop` 이 아니다). 즉 [PopScope] 로는 막히지
    //   않는다. `enableDrag` 는 `show()` 시점에 고정되는 final 필드라 상태에
    //   연동할 수도 없다. 따라서 시트 최상단에 vertical drag 를 선점하는
    //   제스처 차단기를 깔아 route 의 drag 인식기가 제스처 아레나에서 이기지
    //   못하게 한다 (더 안쪽 인식기가 먼저 등록되어 우선한다).
    return PopScope(
      canPop: !_isLinking,
      child: Stack(
        children: <Widget>[
          SafeArea(
            child: SingleChildScrollView(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: spacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Gap(spacing.lg),
                    // 헤더 (클래스 doc 레이아웃 3번) — UI-SPEC Layout Contract
                    // Surface A 의 titleMedium / onSurface / Gap sm verbatim.
                    KeepHangulWordsText(
                      l10n.accountLinkingSheetTitle,
                      style: typography.titleMedium.copyWith(
                        color: colorScheme.onSurface,
                      ),
                    ),
                    Gap(spacing.sm),
                    // 본문 (클래스 doc 레이아웃 5번) — UI-SPEC Layout Contract
                    // Surface A 의 bodyLarge / onSurfaceVariant verbatim.
                    KeepHangulWordsText(
                      l10n.errorAccountExistsWithProvider(providerLabel),
                      style: typography.bodyLarge.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Gap(spacing.xl),
                    _BrandedLinkButton(
                      provider: widget.existingProvider,
                      label: _resolveSignInLabel(l10n, widget.existingProvider),
                      // IN-04: 진행 중에는 null 로 **비활성** 상태를 표현한다.
                      // no-op 클로저는 위젯이 활성으로 보이고 접근성 트리
                      // 에서도 enabled 로 노출되어, 같은 조건에서 null 을
                      // 넘기는 아래 취소 TextButton 과 비대칭이었다
                      // (AuthInProgressOverlay 가 탭을 막더라도 시각/시맨틱
                      // 상태는 일치해야 한다).
                      onPressed: _isLinking ? null : _onLinkPressed,
                    ),
                    Gap(spacing.md),
                    TextButton(
                      onPressed: _isLinking
                          ? null
                          : () => Navigator.of(context).pop(false),
                      child: KeepHangulWordsText(
                        l10n.accountLinkingDismiss,
                        style: typography.labelLarge.copyWith(
                          color: colorScheme.primary,
                        ),
                      ),
                    ),
                    Gap(spacing.lg),
                  ],
                ),
              ),
            ),
          ),
          // UI-SPEC Surface A State — native linkWithCredential / Custom Token
          // 연결 callable(linkKakaoProvider · linkNaverProvider ·
          // linkLineProvider) 진행 (section-level modal overlay).
          if (_isLinking) const AuthInProgressOverlay(),
          // WR-05 drag 차단기 — `PopScope` 가 막지 못하는 유일한 dismiss
          // 경로. `AuthInProgressOverlay` 의 `AbsorbPointer` 는 **자손** 의
          // 입력만 흡수할 뿐 조상인 route 의 drag 인식기는 막지 못하므로,
          // 별도의 vertical drag 인식기를 최상단에 둬야 한다. 빈 콜백이지만
          // 제스처 아레나에서 drag 를 선점하는 것이 목적이다.
          if (_isLinking)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onVerticalDragStart: (_) {},
                onVerticalDragUpdate: (_) {},
                onVerticalDragEnd: (_) {},
              ),
            ),
        ],
      ),
    );
  }
}

/// 경로 B (step 1 기존 provider 로그인) 의 navigation 분기 신호
/// (Phase 16 Plan 16-19).
///
/// `_signInWithExistingProvider` 가 실패 피드백 (SnackBar) 표시 책임을 지고,
/// 본 enum 으로 호출처 [_AccountLinkingSheetState._onLinkPressed] 의 navigation
/// (pop / route) 분기를 결정한다 — proactive `AccountLinkOutcome` mirror.
enum _ExistingProviderSignInOutcome {
  /// step 1 로그인 성공 — sheet pop(true) + 안내 SnackBar + /home.
  success,

  /// 사용자 취소(silent) / 로그인 실패(SnackBar 표시 완료) — sheet 유지.
  cancelledOrFailed,
}

/// 시트 CTA 의 **로그인** 단계 실패 문구를 고른다 (경로 A · B 공용).
///
/// 원인별로 나눈다 (3차 WR-01 + 4차 WR-01 / IN-06). transient 타입 집합은
/// Surface D `SettingsNotifier._mapLinkFailure` 의 transient arm 과 같지만,
/// 문구는 step 1 전용 키다 (동작이 link 가 아니라 로그인 — IN-06). 경로 A 도
/// 실패는 로그인 단계에서만 온다 — 로그인 뒤 연결 실패는
/// [PendingLinkOutcome.signedInOnly] 로 성공 갈래에 실린다
/// (debug fb-limited-sheet-user-mismatch).
///
/// [providerLabel] 은 시트가 로그인하라고 한 수단의 라벨이다 — 이메일 충돌
/// 문구가 「가입할 때 쓴 {provider} 계정」 으로 쓴다.
String _signInFailureMessage(
  AppLocalizations l10n,
  AppException exception, {
  required String providerLabel,
}) {
  return switch (exception) {
    NetworkException() ||
    TooManyRequests() ||
    ServiceUnavailable() => l10n.authSignInFailedTransient,
    // 4차 WR-01 · quick 261208-i1b — 고른 계정의 이메일을 다른 계정이 이미
    // 쓴다. 서버 첫 가입 createUser 의 auth/email-already-exists(callable
    // already-exists) · native email-already-in-use(Google · Apple) ·
    // Firebase account-exists-with-different-credential 이 이 타입으로 온다.
    // 같은 계정으로 다시 시도해도 결과가 같은 결정적 실패라 catch-all 의
    // "잠시 후 다시 시도" 문구로 흡수하지 않고, 가입한 계정 확인과 하단
    // dismiss(다른 방식)를 안내한다.
    AccountExistsWithDifferentCredential() => l10n.authSignInFailedEmailInUse(
      providerLabel,
    ),
    // Phase 17 D-43 — App Check 차단은 모든 callable 표면에서 같은
    // 문구 · 재로그인 아님(D-42).
    AppCheckFailedException() => l10n.errorAppCheckFailed,
    _ => l10n.authSignInFailedUnknown,
  };
}

/// [existingProvider] 에 매핑된 provider 라벨 ([AccountProvider] 값마다 1 ARB
/// key) 을 반환한다.
String _providerLabel(AppLocalizations l10n, AccountProvider provider) {
  return switch (provider) {
    AccountProvider.google => l10n.authAccountProviderGoogle,
    AccountProvider.apple => l10n.authAccountProviderApple,
    AccountProvider.facebook => l10n.authAccountProviderFacebook,
    AccountProvider.email => l10n.authAccountProviderEmailPassword,
    AccountProvider.kakao => l10n.authAccountProviderKakao,
    AccountProvider.naver => l10n.authAccountProviderNaver,
    AccountProvider.line => l10n.authAccountProviderLine,
  };
}

/// 시트의 버튼에 쓰는 글자를 돌려준다.
///
/// 소셜 수단은 그 수단의 로그인 문구이고, 이메일은 수단 이름이다.
String _resolveSignInLabel(AppLocalizations l10n, AccountProvider provider) {
  return switch (provider) {
    AccountProvider.google => l10n.authGoogleSignIn,
    AccountProvider.apple => l10n.authAppleSignIn,
    AccountProvider.facebook => l10n.authFacebookSignIn,
    AccountProvider.email => l10n.authAccountProviderEmailPassword,
    AccountProvider.kakao => l10n.authKakaoSignIn,
    AccountProvider.naver => l10n.authNaverSignIn,
    AccountProvider.line => l10n.authLineSignIn,
  };
}

/// 단일 provider 강조 link 버튼 (D-02 single button).
///
/// 7 [AccountProvider] 중 6 은 Phase 13.3 의 [BrandedSocialButton]
/// factory 로 위임 (변경 0). `email` 만 native social 이 아니므로
/// FilledButton fallback (이메일/비밀번호 진입 trigger) 으로 처리한다.
class _BrandedLinkButton extends StatelessWidget {
  const _BrandedLinkButton({
    required this.provider,
    required this.label,
    required this.onPressed,
  });

  final AccountProvider provider;
  final String label;

  /// `null` = 비활성 (IN-04) — [BrandedSocialButton] / [FilledButton] 모두
  /// `onPressed == null` 을 disabled 시각·시맨틱 상태로 해석한다.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return switch (provider) {
      AccountProvider.google => BrandedSocialButton.google(
        label: label,
        onPressed: onPressed,
      ),
      AccountProvider.apple => BrandedSocialButton.apple(
        label: label,
        onPressed: onPressed,
      ),
      AccountProvider.facebook => BrandedSocialButton.facebook(
        label: label,
        onPressed: onPressed,
      ),
      AccountProvider.email => FilledButton(
        onPressed: onPressed,
        child: KeepHangulWordsText(label),
      ),
      AccountProvider.kakao => BrandedSocialButton.kakao(
        label: label,
        onPressed: onPressed,
      ),
      AccountProvider.naver => BrandedSocialButton.naver(
        label: label,
        onPressed: onPressed,
      ),
      AccountProvider.line => BrandedSocialButton.line(
        label: label,
        onPressed: onPressed,
      ),
    };
  }
}
