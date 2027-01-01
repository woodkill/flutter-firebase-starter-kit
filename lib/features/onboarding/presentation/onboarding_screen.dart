import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/analytics/analytics_service.dart';
import '../../../core/error/result.dart';
import '../../../core/l10n/l10n_extensions.dart';
import '../../../core/providers/firebase_providers.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../shared/widgets/keep_hangul_words_text.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/presentation/_widgets/primary_cta.dart';
import '../../terms/presentation/terms_notifier.dart';
import '_widgets/onboarding_indicator.dart';
import '_widgets/onboarding_slide.dart';
import '_widgets/terms_checkbox_group.dart';
import 'app_terms_confirmation_slot.dart';
import 'app_terms_confirmations.dart';
import 'onboarding_notifier.dart';

/// 3-slide onboarding 캐러셀 + 마지막 슬라이드 약관 동의 (Phase 10
/// D-01~D-08, D-15).
///
/// 흐름:
/// 1. 1~2번 슬라이드: AppBar "건너뛰기" 노출, FilledButton "다음" 으로 이동.
/// 2. 3번 슬라이드(마지막): "건너뛰기" 숨김, [TermsCheckboxGroup] 표시,
///    FilledButton "시작하기". 필수 약관 둘과 필수 확인 행
///    ([termsConfirmationsBuilder]) 가운데 하나라도 체크하지 않은 채 누르면
///    진행하지 않고 오류 문구를 보인다.
/// 3. "시작하기" 탭 → [TermsNotifier.accept] → [AuthRepository.signInAnonymously]
///    → [OnboardingNotifier.markSeen] → Analytics 이벤트 → [AppRoutes.home].
/// 4. **Issue #9 (Plan 10-13):** 이미 정식(비익명) 사용자로 로그인된 상태에서
///    `/onboarding` 에 도달한 경우(재동의), `signInAnonymously` 를 skip 하고
///    [TermsNotifier.mirrorToFirestore] 를 `force: true` 로 호출하여 A 의
///    Firestore 에 재동의를 기록한다.
class OnboardingScreen extends ConsumerStatefulWidget {
  /// [OnboardingScreen] 을 생성한다.
  const OnboardingScreen({this.termsConfirmationsBuilder, super.key});

  /// 약관 묶음의 필수 확인 행을 만드는 함수다.
  ///
  /// null 이면 사용자 파일의 `buildAppTermsConfirmations` 를 쓴다. 킷 시험은
  /// 빈 목록을 돌려주는 함수를 넣어 사용자 파일의 행과 떨어져 그린다.
  final AppTermsConfirmationsBuilder? termsConfirmationsBuilder;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pageController = PageController();
  int _currentPage = 0;
  bool _service = false;
  bool _privacy = false;
  bool _marketing = false;
  bool _showRequiredError = false;
  bool _isSubmitting = false;

  /// 체크한 필수 확인 행의 index 집합 (WR-16 — 부모가 단일 진실원).
  ///
  /// 체크는 행 위치를 따른다. build 사이에 행 수가 바뀌면 체크를 모두 버린다 —
  /// 남겨 두면 누르지 않은 행이 옛 위치의 체크를 받아 체크된 채로 그려진다.
  final Set<int> _checkedConfirmations = <int>{};

  /// 마지막 `build` 에서 builder 로 받은 필수 확인 행 목록.
  List<AppTermsConfirmation> _confirmations = const <AppTermsConfirmation>[];

  /// 온보딩 슬라이드 개수 (IN-07 — 단일 진실원).
  ///
  /// PageView children 개수 · [_lastPage] · [OnboardingIndicator.count] 세 곳이
  /// 각각 하드코딩되어 있었다. 누락 시 (a) 인디케이터 도트 수가 실제 페이지와
  /// 어긋나거나 (b) [_isLastPage] 가 마지막이 아닌 페이지에서 true 가 되어
  /// 약관 체크박스가 없는 페이지에 "시작하기" 가 노출되며, 어느 쪽도 정적
  /// 분석에 걸리지 않는다. 슬라이드를 추가/삭제하면 본 상수와 PageView
  /// children 만 함께 고치면 된다.
  static const int _slideCount = 3;

  static const int _lastPage = _slideCount - 1;

  bool get _isLastPage => _currentPage == _lastPage;

  /// 필수 확인 행을 모두 체크했는지 — 행이 없으면 true 다.
  bool get _allConfirmationsChecked => List<int>.generate(
    _confirmations.length,
    (i) => i,
  ).every(_checkedConfirmations.contains);

  /// 「시작하기」 로 진행할 수 있는지 — 필수 약관 둘과 필수 확인 행 모두.
  bool get _requiredChecked => _service && _privacy && _allConfirmationsChecked;

  /// "전체 동의" 체크박스 표시 값 (WR-16 — 부모가 단일 진실원).
  bool get _allTermsChecked =>
      _service && _privacy && _marketing && _allConfirmationsChecked;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _handleCta() async {
    if (!_isLastPage) {
      await _pageController.nextPage(
        duration: Durations.medium2,
        curve: Easing.standard,
      );
      return;
    }
    if (!_requiredChecked) {
      setState(() => _showRequiredError = true);
      return;
    }
    setState(() => _isSubmitting = true);
    // 제출 구간의 SnackBar 안내에 쓸 l10n 핸들을 await 이전에 캡처한다.
    final l10n = context.l10n;

    // CR-02: 제출 구간 전체를 try/finally 로 감싼다. 과거에는 성공 경로와
    // 알려진 실패 경로에서만 `_isSubmitting = false` 를 되돌렸기 때문에,
    // 중간에서 예외가 던져지면 (대표적으로 Firebase 미초기화 빌드의
    // `[core/no-app]`) 플래그가 true 로 고정되어 `_isCtaEnabled` 가 영구
    // false 가 됐다 — 사용자에게는 에러 메시지도 복구 수단도 없는 정지
    // 상태였다. finally 는 어떤 경로로 빠져나가든 CTA 를 되살린다.
    var isCompleted = false;
    try {
      final termsResult = await ref
          .read(termsProvider.notifier)
          .accept(service: _service, privacy: _privacy, marketing: _marketing);
      if (!mounted) return;
      if (termsResult is Failure<void>) {
        // WR-10: 종전에는 CTA 만 원상 복귀하고 안내가 없어 "시작하기를
        // 눌렀는데 아무 일도 일어나지 않는" dead-end 였다. 실제 실패 원인은
        // SharedPreferences 쓰기 실패이므로 재시도 여지를 알려야 한다.
        // 기존 키를 재사용한다 (신규 ARB 키 0).
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: KeepHangulWordsText(l10n.errorUnknown)),
        );
        return;
      }

      // CR-02 / Phase 1 D-13 가드: Firebase 미초기화 빌드 (stg/prod
      // placeholder 기본 상태, `firebase-configure.sh` 실행 전 dev) 에서
      // `firebaseAuthProvider` 를 읽으면 `[core/no-app]` 이 던져진다.
      // 미초기화 상태에서는 "정식 로그인 사용자" 자체가 성립할 수 없으므로
      // currentUser 를 null 로 간주하고 재동의 분기를 건너뛴다.
      final isFirebaseReady = ref.read(isFirebaseInitializedProvider);

      // Issue #9 (Plan 10-13) — 재동의 경로: 이미 정식 사용자로 로그인된
      // 상태에서 `/onboarding` 으로 리다이렉트된 경우(Plan 10-11 stale 가드 +
      // Plan 10-12 mirror skip 로 발동된 분기 (5) /onboarding),
      // signInAnonymously 호출은 A 세션을 새 익명 세션으로 덮어쓰므로 skip
      // 한다. 대신 A 의 Firestore 에 재동의 내용을 force write 하여
      // analytics + markSeen 경로로 마무리한다.
      //
      // Starter-kit 관점: "재동의 UX" 를 프로젝트에서 불필요하다고 판단하면
      // 이 분기 조건 (`!currentFbUser.isAnonymous`) 을 주석 처리하거나, 상위
      // `auth_guard.dart` 분기 (5) 를 비활성화하여 전체 기능을 끌 수 있다.
      final currentFbUser = isFirebaseReady
          ? ref.read(firebaseAuthProvider).currentUser
          : null;
      final isReConsent = currentFbUser != null && !currentFbUser.isAnonymous;

      if (isReConsent) {
        final mirrorResult = await ref
            .read(termsProvider.notifier)
            .mirrorToFirestore(uid: currentFbUser.uid, force: true);
        if (!mounted) return;
        if (mirrorResult is Failure) {
          // WR-11: 빈 조건문(주석만 있는 블록) 을 없애고 사용자에게 transient
          // 안내를 노출한다. 법적 동의 기록이 조용히 유실되는 비용이 SnackBar
          // 1회보다 크다. 홈 진행은 그대로 유지한다 — termsNotifier 가
          // Crashlytics 에 이미 기록했고 재동의 자체는 로컬에 반영됐다.
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: KeepHangulWordsText(l10n.settingsLinkFailedTransient),
            ),
          );
        }
      } else if (isFirebaseReady) {
        // 기본 경로 (최초 사용자 / 익명 사용자) — 기존 signInAnonymously 호출.
        final anonResult = await ref
            .read(authRepositoryProvider)
            .signInAnonymously();
        if (!mounted) return;
        if (anonResult is Failure) {
          // D-27 오프라인 처리는 Splash 단계에서 수행. 여기서는 단순 fallback.
          return;
        }
      }
      // Firebase 미초기화 (isFirebaseReady=false) 는 위 두 분기 모두 건너뛴다.
      // 익명 사인인 자체가 불가능한 환경이므로 약관 동의 + markSeen (둘 다
      // SharedPreferences 전용) 만 로컬에 기록하고 홈으로 진행한다 — D-13
      // ("Firebase 없이도 앱 정상 실행") 을 온보딩 경로에서도 성립시킨다.

      await ref.read(onboardingProvider.notifier).markSeen();
      await ref.read(analyticsServiceProvider).logEvent('onboarding_completed');

      if (!mounted) return;
      isCompleted = true;
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }

    if (isCompleted && mounted) {
      context.go(AppRoutes.home);
    }
  }

  void _handleSkip() {
    _pageController.animateToPage(
      _lastPage,
      duration: Durations.medium2,
      curve: Easing.standard,
    );
  }

  /// 약관 3 플래그를 갱신한다 (WR-16 — 부모가 단일 진실원).
  ///
  /// 지정하지 않은 인자는 현재 값을 유지한다. 필수 항목(약관 둘 · 확인 행)이
  /// 모두 충족되면 `_showRequiredError` 헬퍼 텍스트를 내린다.
  void _setTerms({bool? service, bool? privacy, bool? marketing}) {
    setState(() {
      _service = service ?? _service;
      _privacy = privacy ?? _privacy;
      _marketing = marketing ?? _marketing;
      if (_requiredChecked) {
        _showRequiredError = false;
      }
    });
  }

  /// 필수 확인 행 [index] 의 체크를 갱신한다 (WR-16 — 부모가 단일 진실원).
  ///
  /// 필수 항목이 모두 충족되면 `_showRequiredError` 헬퍼 텍스트를 내린다
  /// ([_setTerms] 와 같은 규칙).
  void _setConfirmation(int index, bool checked) {
    setState(() {
      if (checked) {
        _checkedConfirmations.add(index);
      } else {
        _checkedConfirmations.remove(index);
      }
      if (_requiredChecked) {
        _showRequiredError = false;
      }
    });
  }

  /// 필수 확인 행 전체의 체크를 한 번에 바꾼다 — `setState` 는 부르는 쪽이 한다.
  void _markAllConfirmations(bool checked) {
    _checkedConfirmations.clear();
    if (checked) {
      _checkedConfirmations.addAll(
        List<int>.generate(_confirmations.length, (i) => i),
      );
    }
  }

  /// "전체 동의" 토글 — 3 플래그와 필수 확인 행을 한 번에 설정한다 (WR-16).
  void _handleAllTermsChanged(bool? value) {
    final next = value ?? false;
    _markAllConfirmations(next);
    _setTerms(service: next, privacy: next, marketing: next);
  }

  void _handlePageChanged(int index) {
    setState(() {
      _currentPage = index;
      if (index != _lastPage) {
        _showRequiredError = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // 형을 적은 지역 변수로 묶는다 — 사용자 파일 함수의 꼴이 typedef 와 어긋나면
    // 이 줄에서 컴파일 오류가 난다. build 에서 불러 hot reload 에도 행이 반영된다.
    final AppTermsConfirmationsBuilder buildConfirmations =
        widget.termsConfirmationsBuilder ?? buildAppTermsConfirmations;
    final confirmations = buildConfirmations(
      AppTermsConfirmationsInput(context: context),
    );
    // 행 수가 바뀌면 옛 위치의 체크를 버린다 — 체크는 행 위치에 붙어 있어,
    // 남겨 두면 누르지 않은 새 행이 체크된 채로 그려지고 진행 판정도 통과한다.
    if (confirmations.length != _confirmations.length) {
      _checkedConfirmations.clear();
    }
    _confirmations = confirmations;
    final l10n = context.l10n;
    final spacing = context.appSpacing;
    final typography = context.appTypography;
    final colorScheme = context.colorScheme;
    // 투명 AppBar 뒤로 보이는 것은 Scaffold 바탕(surface)이라 아이콘 밝기도 그
    // 색으로 판정한다. SDK 가 불투명 AppBar 에 쓰는 것과 같은 판정 함수라 사용자
    // 소유 색 역할 파일에서 surface 를 바꿔도 바탕을 따라간다.
    final isSurfaceDark =
        ThemeData.estimateBrightnessForColor(colorScheme.surface) ==
        Brightness.dark;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        // design-literal: 온보딩 AppBar 는 색 없이 화면 배경을 그대로 비춘다 — 색 토큰 자리가 아니다
        backgroundColor: Colors.transparent,
        // 인자가 없으면 SDK 가 AppBar 바탕색 밝기로 아이콘을 고르는데, 투명색은
        // 어두운 색으로 판정돼 늘 흰 아이콘이 된다. 그래서 바탕 밝기로 명시한다.
        // 프리셋은 내비게이션 바 색까지 담으므로 상태 표시줄 필드만 담는다 —
        // statusBarBrightness 는 iOS 용이라 아이콘과 반대 값이다(스플래시 틀과 같은 꼴).
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarIconBrightness: isSurfaceDark
              ? Brightness.light
              : Brightness.dark,
          statusBarBrightness: isSurfaceDark
              ? Brightness.dark
              : Brightness.light,
        ),
        actions: [
          if (!_isLastPage)
            TextButton(
              onPressed: _handleSkip,
              child: KeepHangulWordsText(
                l10n.onboardingSkip,
                style: typography.labelLarge.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          Gap(spacing.sm),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: _handlePageChanged,
                children: [
                  OnboardingSlide(
                    icon: Icons.rocket_launch,
                    title: l10n.onboardingSlide1Title,
                    body: l10n.onboardingSlide1Body,
                  ),
                  OnboardingSlide(
                    icon: Icons.security,
                    title: l10n.onboardingSlide2Title,
                    body: l10n.onboardingSlide2Body,
                  ),
                  SingleChildScrollView(
                    padding: EdgeInsets.symmetric(horizontal: spacing.lg),
                    child: Column(
                      children: [
                        // 마지막 슬라이드는 아이콘 원을 그리지 않는다 — 360×780 dp 기본
                        // 글자 배율에서 약관 묶음과 필수 미동의 오류 문구까지 한 화면에
                        // 들어가게(quick 261121-lf2).
                        OnboardingSlide(
                          title: l10n.onboardingSlide3Title,
                          body: l10n.onboardingSlide3Body,
                        ),
                        // 확인 행이 있을 때만 줄인다(행 1개 · 안내도 한 화면에) — 없으면 그대로.
                        Gap(_confirmations.isEmpty ? spacing.xl : spacing.sm),
                        TermsCheckboxGroup(
                          service: _service,
                          privacy: _privacy,
                          marketing: _marketing,
                          allChecked: _allTermsChecked,
                          onServiceChanged: (v) =>
                              _setTerms(service: v ?? false),
                          onPrivacyChanged: (v) =>
                              _setTerms(privacy: v ?? false),
                          onMarketingChanged: (v) =>
                              _setTerms(marketing: v ?? false),
                          onAllChanged: _handleAllTermsChanged,
                          confirmations: _confirmations,
                          confirmationChecks: [
                            for (var i = 0; i < _confirmations.length; i++)
                              _checkedConfirmations.contains(i),
                          ],
                          onConfirmationChanged: (index, value) =>
                              _setConfirmation(index, value ?? false),
                          showConfirmationHints: _showRequiredError,
                        ),
                        if (_showRequiredError) ...[
                          Gap(spacing.sm),
                          KeepHangulWordsText(
                            l10n.termsRequiredError,
                            style: typography.bodyMedium.copyWith(
                              color: colorScheme.error,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Gap(spacing.xl),
            OnboardingIndicator(count: _slideCount, activeIndex: _currentPage),
            Gap(spacing.xl),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: spacing.lg,
                vertical: spacing.lg,
              ),
              // WR-08: 공용 PrimaryCta 를 재사용한다. 직접 만든 복제본에는
              // PrimaryCta 가 가진 Semantics(label: commonLoading) 래퍼가 없어
              // 제출 중 스크린 리더가 상태를 읽지 못했고, 48/24/2 하드코딩으로
              // 매직 넘버도 재도입됐다. PrimaryCta 는 isLoading 일 때 버튼을
              // disabled 로 만들므로 기존 `_isCtaEnabled = !_isSubmitting`
              // 의미가 그대로 보존된다 — 필수 미동의 시에도 탭 가능해
              // `_showRequiredError` 분기가 유지된다 (Plan 10-03 Test 5 의도).
              child: PrimaryCta(
                label: _isLastPage
                    ? l10n.onboardingGetStarted
                    : l10n.onboardingNext,
                onPressed: _handleCta,
                isLoading: _isSubmitting,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
