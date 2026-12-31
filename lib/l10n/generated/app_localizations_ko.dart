// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get appTitle => 'StarterKit';

  @override
  String get commonOk => '확인';

  @override
  String get commonCancel => '취소';

  @override
  String get commonRetry => '재시도';

  @override
  String get commonCopied => '복사되었습니다';

  @override
  String get commonClose => '닫기';

  @override
  String get commonSave => '저장';

  @override
  String get commonDelete => '삭제';

  @override
  String get commonEdit => '편집';

  @override
  String get commonLoading => '불러오는 중';

  @override
  String get authSocialSigningIn => '로그인 처리 중…';

  @override
  String get authSigningOut => '로그아웃 처리 중…';

  @override
  String get homeLanguage => '언어';

  @override
  String get homeColorPalette => '컬러 팔레트';

  @override
  String get homeColorGroupPrimary => '프라이머리';

  @override
  String get homeColorGroupSecondary => '세컨더리';

  @override
  String get homeColorGroupTertiary => '터셔리';

  @override
  String get homeColorGroupError => '에러';

  @override
  String get homeColorGroupSurface => '서피스';

  @override
  String get homeColorGroupOutline => '아웃라인 & 유틸리티';

  @override
  String get homeTypography => '타이포그래피';

  @override
  String get homeSpacing => '간격';

  @override
  String get homeBuildEnvironment => '빌드 환경';

  @override
  String get homeEnvFlavor => '플레이버';

  @override
  String get homeEnvAppName => '앱 이름';

  @override
  String get homeEnvFirebase => 'Firebase';

  @override
  String get homeEnvFirebaseProjectId => 'Firebase 프로젝트 ID';

  @override
  String get homeFirebaseConnected => '연결됨';

  @override
  String get homeFirebaseNotConnected => '연결 안 됨';

  @override
  String get homeFirebaseStatusConnected => 'Firebase 연결됨';

  @override
  String get homeFirebaseStatusNotConnected => 'Firebase 연결되지 않음';

  @override
  String get homeFirebaseProjectIdPlaceholderWarning =>
      'Firebase 프로젝트 ID가 placeholder입니다. 빌드 전에 flavor별 config JSON을 교체하세요.';

  @override
  String get errorNetworkTimeout => '연결 시간이 초과되었습니다. 다시 시도해 주세요.';

  @override
  String get errorNoInternet => '인터넷 연결이 없습니다.';

  @override
  String get errorRequestTimeout => '요청 시간이 초과되었습니다. 다시 시도해 주세요.';

  @override
  String get errorInvalidCredentials => '이메일 또는 비밀번호가 올바르지 않습니다.';

  @override
  String get errorUserNotFound => '사용자를 찾을 수 없습니다.';

  @override
  String get errorEmailAlreadyInUse => '이미 사용 중인 이메일입니다.';

  @override
  String get errorWeakPassword => '비밀번호가 너무 약합니다.';

  @override
  String get errorSessionExpired => '세션이 만료되었습니다. 다시 로그인해 주세요.';

  @override
  String get errorInternalServer => '문제가 발생했습니다. 나중에 다시 시도해 주세요.';

  @override
  String get errorServiceUnavailable => '서비스를 일시적으로 사용할 수 없습니다.';

  @override
  String get errorInvalidEmail => '올바른 이메일 주소가 아닙니다.';

  @override
  String get errorUserDisabled => '비활성화된 계정입니다. 관리자에게 문의해 주세요.';

  @override
  String get errorTooManyRequests => '요청이 너무 많습니다. 잠시 후 다시 시도해 주세요.';

  @override
  String get errorUnknown => '알 수 없는 오류가 발생했습니다.';

  @override
  String get errorUnauthenticated => '로그인이 필요한 작업입니다. 로그인 후 다시 시도해 주세요.';

  @override
  String get errorEmailRequired => '이메일을 입력해 주세요.';

  @override
  String get errorInvalidEmailFormat => '올바른 이메일 형식을 입력해 주세요.';

  @override
  String get errorPasswordTooShort => '비밀번호는 8자 이상이어야 합니다.';

  @override
  String get errorDisplayNameRequired => '이름을 입력해 주세요.';

  @override
  String get errorDisplayNameTooLong => '이름은 32자 이하로 입력해 주세요.';

  @override
  String get errorNotFoundTitle => '페이지를 찾을 수 없습니다';

  @override
  String get errorNotFoundBody => '요청하신 페이지가 존재하지 않습니다.';

  @override
  String get errorNotFoundGoHomeCta => '홈으로';

  @override
  String get authLoginTitle => '로그인';

  @override
  String get authSignupTitle => '계정 만들기';

  @override
  String get authForgotTitle => '비밀번호 재설정';

  @override
  String get authLoginEmailLabel => '이메일';

  @override
  String get authLoginPasswordLabel => '비밀번호';

  @override
  String get authSignupDisplayNameLabel => '이름';

  @override
  String get authForgotDescription => '가입하신 이메일로 비밀번호 재설정 메일을 보내드립니다.';

  @override
  String get authLoginCta => '로그인';

  @override
  String get authSignupCta => '가입하기';

  @override
  String get authForgotCta => '재설정 메일 보내기';

  @override
  String get authLoginForgotPassword => '비밀번호를 잊으셨나요?';

  @override
  String get authLoginNoAccount => '계정이 없으신가요? 가입하기';

  @override
  String get authSignupHasAccount => '이미 계정이 있으신가요? 로그인';

  @override
  String get authForgotSent => '재설정 메일이 발송되었습니다. 받은편지함을 확인해 주세요.';

  @override
  String get authAccountSectionTitle => '계정';

  @override
  String get authAccountDisplayName => '표시 이름';

  @override
  String get authAccountEmail => '이메일';

  @override
  String get authAccountPhotoUrl => '프로필 사진';

  @override
  String get authAccountUid => '사용자 ID';

  @override
  String get authAccountCreatedAt => '가입일';

  @override
  String get authAccountSignUpMethod => '가입 수단';

  @override
  String get authAccountLinkedAccounts => '연결된 계정';

  @override
  String get authAccountLinkedAccountsNone => '없음';

  @override
  String get authAccountProviderEmailPassword => '이메일 / 비밀번호';

  @override
  String get authAccountCopyToken => 'ID 토큰 복사';

  @override
  String get authAccountCopied => '클립보드에 복사되었습니다.';

  @override
  String get authAccountSignOut => '로그아웃';

  @override
  String get debugAuthTokenUnavailable => 'ID 토큰을 사용할 수 없음 (debug)';

  @override
  String get debugAuthTokenCopiedWarning =>
      'ID 토큰을 복사했습니다 — 디버그 전용. 공유 금지, 만료(1시간) 전까지 다른 앱이 읽을 수 있습니다.';

  @override
  String get authLogoutConfirmTitle => '로그아웃';

  @override
  String get authLogoutConfirmMessage => '로그아웃 하시겠습니까?';

  @override
  String get authShowPassword => '비밀번호 표시';

  @override
  String get authHidePassword => '비밀번호 숨기기';

  @override
  String get authVerifyEmailTitle => '이메일 인증';

  @override
  String authVerifyEmailDescription(String email) {
    return '인증 메일을 $email(으)로 보냈습니다. 메일의 링크를 클릭하여 인증을 완료해 주세요.';
  }

  @override
  String get authVerifyEmailDescriptionNoEmail =>
      '가입하신 이메일 주소로 인증 메일을 보냈습니다. 메일의 링크를 클릭하여 인증을 완료해 주세요.';

  @override
  String get authVerifyEmailSpamHint => '메일이 보이지 않으면 스팸함을 확인해 주세요.';

  @override
  String get authVerifyEmailCheck => '인증 확인';

  @override
  String get authVerifyEmailResend => '인증 메일 재전송';

  @override
  String authVerifyEmailResendCooldown(int seconds) {
    return '재전송 가능 ($seconds초 후)';
  }

  @override
  String get authVerifyEmailLogout => '다른 계정으로 로그인';

  @override
  String get authVerifyEmailSuccess => '이메일 인증이 완료되었습니다.';

  @override
  String showcaseItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count개 항목',
      one: '1개 항목',
      zero: '항목 없음',
    );
    return '$_temp0';
  }

  @override
  String get showcaseDateFormat => '날짜 형식';

  @override
  String get showcaseNumberFormat => '숫자 형식';

  @override
  String get showcaseCurrentLocale => '현재 로케일';

  @override
  String get showcaseDateShort => '짧은 형식';

  @override
  String get showcaseDateLong => '긴 형식';

  @override
  String get showcaseDateTime => '시간';

  @override
  String get showcaseNumberCompact => '축약';

  @override
  String get showcaseNumberDecimal => '소수 구분';

  @override
  String get authOrDivider => '또는';

  @override
  String get authGoogleSignIn => 'Google로 로그인';

  @override
  String get errorAccountExistsWithDifferentCredential =>
      '이 이메일은 다른 방식으로 가입되어 있습니다. 비밀번호로 로그인해 주세요.';

  @override
  String get errorAccountExistsWithUnknownProvider =>
      '이 이메일은 다른 방식으로 가입되어 있습니다. 처음 가입한 방식으로 다시 로그인해 주세요.';

  @override
  String errorAccountExistsWithProvider(String provider) {
    return '이 이메일은 $provider 계정으로 가입되어 있습니다. $provider 계정으로 로그인하여 연결하세요.';
  }

  @override
  String get authAccountProviderGoogle => 'Google';

  @override
  String get authAppleSignIn => 'Apple로 로그인';

  @override
  String get authAccountProviderApple => 'Apple';

  @override
  String get authFacebookSignIn => 'Facebook으로 로그인';

  @override
  String get authAccountProviderFacebook => 'Facebook';

  @override
  String get authKakaoSignIn => '카카오 로그인';

  @override
  String get authAccountProviderKakao => '카카오';

  @override
  String get authNaverSignIn => '네이버 아이디로 로그인';

  @override
  String get authLineSignIn => 'LINE으로 로그인';

  @override
  String authBrandAssetMissing(String label) {
    return '자산 없음: $label';
  }

  @override
  String get authAccountProviderNaver => '네이버';

  @override
  String get authAccountProviderLine => '라인';

  @override
  String get errorUnknownProvider => '알 수 없는 로그인 수단';

  @override
  String get onboardingSkip => '건너뛰기';

  @override
  String onboardingPageIndicator(int current, int total) {
    return '$total 페이지 중 $current 페이지';
  }

  @override
  String get onboardingNext => '다음';

  @override
  String get onboardingGetStarted => '시작하기';

  @override
  String get onboardingSlide1Title => '빠르게 시작하세요';

  @override
  String get onboardingSlide1Body => '회원가입 없이도 앱의 주요 기능을 둘러볼 수 있어요.';

  @override
  String get onboardingSlide2Title => '안전하게 보관해요';

  @override
  String get onboardingSlide2Body => '필요한 순간에 로그인하면 데이터가 그대로 이어져요.';

  @override
  String get onboardingSlide3Title => '어디서나 함께';

  @override
  String get onboardingSlide3Body => '모든 언어와 기기에서 동일한 경험을 제공해요.';

  @override
  String get termsAcceptAll => '전체 동의';

  @override
  String get termsRequired => '필수';

  @override
  String get termsOptional => '선택';

  @override
  String get termsService => '이용약관';

  @override
  String get termsPrivacy => '개인정보처리방침';

  @override
  String get termsMarketing => '마케팅 정보 수신';

  @override
  String get termsViewDetail => '상세 보기';

  @override
  String get termsRequiredError => '필수 항목에 모두 동의해주세요.';

  @override
  String get termsDetailServiceTitle => '이용약관';

  @override
  String get termsDetailPrivacyTitle => '개인정보처리방침';

  @override
  String get termsDocumentOpenFailed => '문서를 열 수 없어요. 잠시 뒤 다시 시도해 주세요.';

  @override
  String get termsDetailPlaceholder =>
      '여기에 약관 내용을 채워 넣으세요. 프로젝트의 법무팀 검토를 거친 최종 문구로 교체해야 합니다.';

  @override
  String get splashPreparing => '앱을 준비하고 있어요...';

  @override
  String get splashFailureTitle => '연결할 수 없어요';

  @override
  String get splashFailureMessage =>
      '지금 연결에 문제가 있어요. 다시 시도하거나 오프라인으로 계속할 수 있어요.';

  @override
  String get splashContinueOffline => '나중에 다시 로그인';

  @override
  String splashErrorCodeFingerprint(String code) {
    return '오류 코드: $code';
  }

  @override
  String get homeGuestBanner => '게스트로 이용 중이에요 · 로그인하면 더 많은 기능을 사용할 수 있어요';

  @override
  String get homeDevGuideTitle => '이 본문을 앱 홈으로 바꾸세요';

  @override
  String get homeDevGuideBody =>
      'home_body.dart 만 고치면 돼요. 이 안내와 데모 화면은 release 빌드에 없어요.';

  @override
  String get homeDevGuideOpenDemo => '데모 화면 열기';

  @override
  String get homeSignIn => '로그인';

  @override
  String get homeProtectedExampleTitle => '예시: 이 기능은 로그인이 필요해요';

  @override
  String get homeProtectedExampleBody =>
      '\'AuthRequired\' 래퍼를 사용하면 보호된 동작에서 자동으로 로그인 시트를 열 수 있어요.';

  @override
  String get homeProtectedExampleCta => '보호된 동작 실행';

  @override
  String get authPromptSheetTitle => '로그인이 필요해요';

  @override
  String get authPromptSheetBody => '이 기능을 계속 사용하려면 계정이 필요해요.';

  @override
  String get authContinueWithEmail => '이메일로 계속';

  @override
  String get accountLinkingDismiss => '다른 방식으로 로그인';

  @override
  String get devToolsSectionTitle => 'Dev Tools';

  @override
  String get devToolsSectionDescription => '디버그 빌드에서만 보이는 개발자 도구예요.';

  @override
  String get devToolsResetOnboarding => '온보딩 다시 보기';

  @override
  String get devToolsResetOnboardingDone => '온보딩 상태를 초기화했어요.';

  @override
  String get devToolsTriggerError => '테스트 에러 전송';

  @override
  String get devToolsTriggerErrorDone => 'Crashlytics에 테스트 에러를 보냈어요.';

  @override
  String get devToolsTriggerAnalytics => 'Analytics 이벤트 전송';

  @override
  String get devToolsTriggerAnalyticsDone => 'Analytics 테스트 이벤트를 보냈어요.';

  @override
  String get devToolsForceSignOut => '강제 로그아웃';

  @override
  String get demoScreenTitle => '개발자 · 데모 화면';

  @override
  String get demoAccountDebugSection => '계정 디버그 정보';

  @override
  String get accountLinkingSheetTitle => '이미 가입된 이메일입니다';

  @override
  String get settingsTitle => '설정';

  @override
  String get settingsAccountSection => '내 계정';

  @override
  String get settingsGuestLabel => '게스트로 이용 중';

  @override
  String get settingsSignInOrSignUp => '로그인 · 가입';

  @override
  String get settingsGeneralSection => '일반';

  @override
  String get settingsTheme => '테마';

  @override
  String get settingsThemeSystem => '시스템';

  @override
  String get settingsThemeLight => '라이트';

  @override
  String get settingsThemeDark => '다크';

  @override
  String get settingsLanguage => '언어';

  @override
  String get settingsDeveloperSection => '개발자';

  @override
  String get settingsDemoScreenSubtitle => 'release 빌드에서는 보이지 않습니다.';

  @override
  String get accountProfileSection => '프로필';

  @override
  String get accountSignInMethodsSection => '로그인 수단';

  @override
  String settingsAccountEmail(String email) {
    return '$email';
  }

  @override
  String get settingsAccountLinkingSection => '계정 연결';

  @override
  String get settingsAccountLinkingGuide => '다른 로그인 수단을 추가할 수 있습니다.';

  @override
  String settingsLinkProviderCta(String provider) {
    return '$provider 연결';
  }

  @override
  String accountLinkingSucceededSnackbar(String provider) {
    return '$provider 계정이 연결되었습니다';
  }

  @override
  String accountLinkingSignInThenLinkHint(String provider) {
    return '$provider 계정으로 로그인했습니다. 다른 로그인 수단은 설정 > 내 계정 > 계정 연결에서 추가할 수 있습니다.';
  }

  @override
  String get authReauthRequired => '보안을 위해 다시 로그인이 필요합니다. 로그인 후 다시 시도해 주세요.';

  @override
  String get authReauthTitle => '본인 확인';

  @override
  String get authReauthGuide => '보안을 위해 지금 로그인한 계정으로 한 번 더 로그인해 주세요.';

  @override
  String get authReauthEmailGuide => '보안을 위해 이 계정의 비밀번호를 입력해 주세요.';

  @override
  String get authReauthConfirmCta => '확인';

  @override
  String get authReauthSucceeded => '본인 확인이 끝났습니다. 하던 작업을 다시 시도해 주세요.';

  @override
  String get errorReauthUserMismatch =>
      '지금 로그인한 계정과 다른 계정입니다. 같은 계정으로 다시 시도해 주세요.';

  @override
  String get errorReauthMethodUnavailable =>
      '지금은 이 계정의 로그인 수단으로 본인 확인을 할 수 없습니다. 잠시 후 다시 시도해 주세요.';

  @override
  String authSignInFailedEmailInUse(String provider) {
    return '고른 계정의 이메일을 다른 계정이 이미 쓰고 있어 로그인하지 못했습니다. 가입할 때 쓴 $provider 계정이 맞는지 확인하거나, 아래에서 다른 방식으로 로그인해 주세요.';
  }

  @override
  String get authSignInFailedTransient =>
      '네트워크 또는 서비스 오류로 로그인하지 못했습니다. 잠시 후 다시 시도해 주세요.';

  @override
  String get authSignInFailedUnknown => '로그인에 실패했습니다. 잠시 후 다시 시도해 주세요.';

  @override
  String get settingsLinkFailedAlreadyLinked =>
      '이 로그인 정보는 이미 다른 계정에 연결되어 있습니다. 기존 연결을 해제한 뒤 다시 시도해 주세요.';

  @override
  String get settingsLinkFailedAlreadyLinkedHere => '이미 이 계정에 연결된 로그인 방식입니다.';

  @override
  String get settingsLinkFailedEmailInUse => '이 이메일은 이미 다른 계정에서 사용 중입니다.';

  @override
  String get settingsLinkFailedTransient =>
      '네트워크 또는 서비스 오류로 연결하지 못했습니다. 잠시 후 다시 시도해 주세요.';

  @override
  String get settingsLinkFailedUnknown => '계정 연결에 실패했습니다. 잠시 후 다시 시도해 주세요.';

  @override
  String settingsLinkUnsupportedProvider(String provider) {
    return '$provider 계정 연결은 아직 지원하지 않습니다.';
  }

  @override
  String settingsUnlinkProviderSemantic(String provider) {
    return '$provider 연결 해제';
  }

  @override
  String settingsUnlinkDialogTitle(String provider) {
    return '$provider 연결을 해제할까요?';
  }

  @override
  String settingsUnlinkDialogBody(String provider) {
    return '해제하면 $provider 계정으로 로그인할 수 없습니다.';
  }

  @override
  String get settingsUnlinkConfirmAction => '해제';

  @override
  String accountUnlinkSucceededSnackbar(String provider) {
    return '$provider 계정 연결이 해제되었습니다';
  }

  @override
  String get settingsUnlinkFailedLastCredential =>
      '로그인 수단이 하나뿐이라 연결을 해제할 수 없습니다.';

  @override
  String get settingsUnlinkFailedAlreadyUnlinked => '이미 연결이 해제된 계정입니다.';

  @override
  String get settingsUnlinkFailedTransient =>
      '네트워크 또는 서비스 오류로 연결을 해제하지 못했습니다. 잠시 후 다시 시도해 주세요.';

  @override
  String get settingsUnlinkFailedUnknown => '연결 해제에 실패했습니다. 잠시 후 다시 시도해 주세요.';

  @override
  String settingsUnlinkDialogDisclosure(String provider) {
    return '$provider 앱 연결(권한)도 함께 해제됩니다.';
  }

  @override
  String settingsUnlinkDialogSignInGuide(String provider) {
    return '해제하려면 $provider 계정으로 한 번 로그인합니다.';
  }

  @override
  String settingsUnlinkFailedIdentityMismatch(String provider) {
    return '연결된 $provider 계정이 아닙니다. 연결된 계정으로 다시 로그인해 주세요.';
  }

  @override
  String settingsUnlinkFailedDisconnect(String provider) {
    return '$provider 앱 연결을 해제하지 못해 연결을 유지했습니다. 잠시 후 다시 시도해 주세요.';
  }

  @override
  String settingsUnlinkFailedAfterDisconnect(String provider) {
    return '$provider 앱 연결은 해제했지만 계정 연결은 해제하지 못했습니다. 잠시 후 다시 시도해 주세요.';
  }

  @override
  String settingsUnlinkFailedProviderConfig(String provider) {
    return '앱 설정 문제로 $provider 앱 연결을 해제하지 못해 연결을 유지했습니다.';
  }

  @override
  String get settingsDangerZoneSection => 'Danger zone';

  @override
  String get settingsDangerZoneExplainer => '아래 작업은 복구할 수 없습니다.';

  @override
  String get settingsWithdrawalLabel => '회원탈퇴';

  @override
  String get withdrawalDialogTitle => '회원탈퇴';

  @override
  String get withdrawalDialogBodyLine1 => '이 계정과 모든 데이터는 영구 삭제됩니다.';

  @override
  String get withdrawalDialogBodyLine2 => '삭제 후에는 복구할 수 없습니다.';

  @override
  String get withdrawalDialogBodyLine3 =>
      '다시 가입하려면 동일 이메일 또는 동일 로그인 방식으로 신규 등록해야 합니다.';

  @override
  String get withdrawalConfirmFieldHint => '탈퇴';

  @override
  String withdrawalConfirmFieldLabel(String phrase) {
    return '계속하려면 \"$phrase\"를 입력하세요.';
  }

  @override
  String get withdrawalConfirmAction => '탈퇴';

  @override
  String get withdrawalReauthRequired =>
      '보안을 위해 다시 로그인이 필요합니다. 로그인 후 다시 시도해 주세요.';

  @override
  String get withdrawalSuccess => '회원탈퇴가 완료되었습니다.';

  @override
  String get withdrawalFinalizing => '탈퇴 처리 중…';

  @override
  String get withdrawalFailure => '회원탈퇴에 실패했습니다. 다시 시도해 주세요.';

  @override
  String get withdrawalFailureTransient =>
      '네트워크 또는 서비스 오류로 회원탈퇴에 실패했습니다. 잠시 후 다시 시도해 주세요.';

  @override
  String get withdrawalConfirmActionSemantic => '회원탈퇴 — 영구 삭제, 복구 불가';

  @override
  String get withdrawalDisconnectIntro =>
      '탈퇴하기 전에 이 계정에 연결된 서비스의 앱 연결(권한)을 하나씩 해제합니다. 일부 서비스는 해제를 위해 한 번 더 로그인해야 합니다.';

  @override
  String get withdrawalDisconnectStatusWaiting => '대기';

  @override
  String get withdrawalDisconnectStatusNeedsSignIn => '로그인하면 연결을 해제합니다';

  @override
  String get withdrawalDisconnectStatusWorking => '해제 중…';

  @override
  String get withdrawalDisconnectStatusDone => '해제됨';

  @override
  String get withdrawalDisconnectStatusFailed => '해제하지 못했습니다';

  @override
  String withdrawalDisconnectStatusMismatch(String provider) {
    return '연결된 $provider 계정으로 로그인하세요';
  }

  @override
  String get withdrawalDisconnectStatusSkipped => '건너뜀';

  @override
  String withdrawalDisconnectSkippedGuide(String provider) {
    return '$provider 계정 설정에서 이 앱의 연결을 직접 해제해 주세요.';
  }

  @override
  String get withdrawalDisconnectSkip => '건너뛰기';

  @override
  String withdrawalDisconnectSkipSemantic(String provider) {
    return '$provider 건너뛰기';
  }

  @override
  String withdrawalDisconnectRetrySemantic(String provider) {
    return '$provider 재시도';
  }

  @override
  String withdrawalDisconnectRowSemantic(String provider, String status) {
    return '$provider: $status';
  }

  @override
  String get withdrawalDisconnectFinalHint => '모든 서비스를 해제하거나 건너뛰면 탈퇴할 수 있습니다.';

  @override
  String get homeAnnouncementLabel => '공지';

  @override
  String get homeAnnouncementDismiss => '공지 닫기';

  @override
  String get settingsNotificationsSection => '알림';

  @override
  String get settingsNotificationsToggle => '알림 받기';

  @override
  String get settingsNotificationsToggleSubtitle => '이 기기에서 알림을 받습니다.';

  @override
  String get settingsNotificationsPermissionDenied =>
      '알림 권한이 꺼져 있습니다. 휴대폰 설정에서 이 앱의 알림을 허용해 주세요.';

  @override
  String get errorNotificationsUpdateFailed =>
      '알림 설정을 바꾸지 못했습니다. 잠시 후 다시 시도해 주세요.';

  @override
  String get settingsProfilePhotoSourceCustom => '직접 올린 사진';

  @override
  String get settingsProfilePhotoSourceSocial => '소셜 계정 사진';

  @override
  String get settingsProfilePhotoSourceNone => '없음';

  @override
  String get settingsProfilePhotoUploading => '사진을 올리는 중…';

  @override
  String get settingsProfilePhotoPick => '갤러리에서 사진 선택';

  @override
  String get settingsProfilePhotoRemove => '올린 사진 삭제';

  @override
  String get settingsProfilePhotoUpdated => '프로필 사진을 변경했습니다.';

  @override
  String get settingsProfilePhotoRemoved => '올린 사진을 삭제했습니다.';

  @override
  String get errorProfilePhotoUploadFailed => '사진을 올리지 못했습니다. 잠시 후 다시 시도해 주세요.';

  @override
  String get errorProfilePhotoRemoveFailed =>
      '사진을 삭제하지 못했습니다. 잠시 후 다시 시도해 주세요.';

  @override
  String get errorProfilePhotoUnusable => '이 사진은 사용할 수 없습니다. 다른 사진을 선택해 주세요.';

  @override
  String get devToolsSendTestPush => '나에게 테스트 알림 보내기';

  @override
  String devToolsSendTestPushDone(int count) {
    return '기기 $count대에 테스트 알림을 보냈어요.';
  }

  @override
  String get devToolsSendTestPushNoDevice =>
      '알림을 받을 기기가 없어요. 설정에서 알림 받기를 켜 주세요.';

  @override
  String get devToolsSendTestPushAnonymous =>
      '게스트 상태에서는 테스트 알림을 보낼 수 없어요. 로그인한 뒤 설정에서 알림 받기를 켜 주세요.';

  @override
  String get devToolsSendTestPushDisabled => '이 환경에서는 테스트 알림을 보낼 수 없어요.';

  @override
  String get errorAppCheckFailed =>
      '요청을 확인하지 못했습니다. 잠시 후 다시 시도해 주세요. 계속되면 앱을 최신 버전으로 업데이트해 주세요.';

  @override
  String get errorWidgetFallbackTitle => '문제가 발생했습니다';

  @override
  String get errorWidgetFallbackBody => '앱을 종료한 뒤 다시 실행해 주세요.';

  @override
  String get notificationChannelGeneralName => '일반 알림';

  @override
  String get notificationChannelGeneralDescription => '이 앱에서 보내는 알림입니다.';
}
