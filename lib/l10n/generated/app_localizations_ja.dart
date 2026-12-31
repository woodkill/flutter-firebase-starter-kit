// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get appTitle => 'StarterKit';

  @override
  String get commonOk => 'OK';

  @override
  String get commonCancel => 'キャンセル';

  @override
  String get commonRetry => '再試行';

  @override
  String get commonCopied => 'コピーしました';

  @override
  String get commonClose => '閉じる';

  @override
  String get commonSave => '保存';

  @override
  String get commonDelete => '削除';

  @override
  String get commonEdit => '編集';

  @override
  String get commonLoading => '読み込み中';

  @override
  String get authSocialSigningIn => 'サインイン処理中…';

  @override
  String get authSigningOut => 'ログアウト処理中…';

  @override
  String get homeLanguage => '言語';

  @override
  String get homeColorPalette => 'カラーパレット';

  @override
  String get homeColorGroupPrimary => 'プライマリ';

  @override
  String get homeColorGroupSecondary => 'セカンダリ';

  @override
  String get homeColorGroupTertiary => 'ターシャリ';

  @override
  String get homeColorGroupError => 'エラー';

  @override
  String get homeColorGroupSurface => 'サーフェス';

  @override
  String get homeColorGroupOutline => 'アウトライン & ユーティリティ';

  @override
  String get homeTypography => 'タイポグラフィ';

  @override
  String get homeSpacing => 'スペーシング';

  @override
  String get homeBuildEnvironment => 'ビルド環境';

  @override
  String get homeEnvFlavor => 'フレーバー';

  @override
  String get homeEnvAppName => 'アプリ名';

  @override
  String get homeEnvFirebase => 'Firebase';

  @override
  String get homeEnvFirebaseProjectId => 'Firebase プロジェクト ID';

  @override
  String get homeFirebaseConnected => '接続済み';

  @override
  String get homeFirebaseNotConnected => '未接続';

  @override
  String get homeFirebaseStatusConnected => 'Firebase 接続済み';

  @override
  String get homeFirebaseStatusNotConnected => 'Firebase 未接続';

  @override
  String get homeFirebaseProjectIdPlaceholderWarning =>
      'Firebase プロジェクト ID が placeholder のままです。ビルド前に flavor 別の config JSON を置き換えてください。';

  @override
  String get errorNetworkTimeout => '接続がタイムアウトしました。もう一度お試しください。';

  @override
  String get errorNoInternet => 'インターネット接続がありません。';

  @override
  String get errorRequestTimeout => 'リクエストがタイムアウトしました。もう一度お試しください。';

  @override
  String get errorInvalidCredentials => 'メールアドレスまたはパスワードが正しくありません。';

  @override
  String get errorUserNotFound => 'ユーザーが見つかりません。';

  @override
  String get errorEmailAlreadyInUse => 'このメールアドレスは既に使用されています。';

  @override
  String get errorWeakPassword => 'パスワードが脆弱です。';

  @override
  String get errorSessionExpired => 'セッションの有効期限が切れました。再度ログインしてください。';

  @override
  String get errorInternalServer => '問題が発生しました。しばらくしてからもう一度お試しください。';

  @override
  String get errorServiceUnavailable => 'サービスを一時的にご利用いただけません。';

  @override
  String get errorInvalidEmail => '有効なメールアドレスではありません。';

  @override
  String get errorUserDisabled => 'このアカウントは無効化されています。サポートにお問い合わせください。';

  @override
  String get errorTooManyRequests => '試行回数が多すぎます。しばらくしてからもう一度お試しください。';

  @override
  String get errorUnknown => '不明なエラーが発生しました。';

  @override
  String get errorUnauthenticated => 'この操作にはログインが必要です。ログインしてからもう一度お試しください。';

  @override
  String get errorEmailRequired => 'メールアドレスを入力してください。';

  @override
  String get errorInvalidEmailFormat => '有効なメールアドレスの形式で入力してください。';

  @override
  String get errorPasswordTooShort => 'パスワードは8文字以上で入力してください。';

  @override
  String get errorDisplayNameRequired => 'お名前を入力してください。';

  @override
  String get errorDisplayNameTooLong => 'お名前は32文字以内で入力してください。';

  @override
  String get errorNotFoundTitle => 'ページが見つかりません';

  @override
  String get errorNotFoundBody => 'リクエストされたページは存在しません。';

  @override
  String get errorNotFoundGoHomeCta => 'ホームへ';

  @override
  String get authLoginTitle => 'ログイン';

  @override
  String get authSignupTitle => 'アカウント作成';

  @override
  String get authForgotTitle => 'パスワードリセット';

  @override
  String get authLoginEmailLabel => 'メールアドレス';

  @override
  String get authLoginPasswordLabel => 'パスワード';

  @override
  String get authSignupDisplayNameLabel => 'お名前';

  @override
  String get authForgotDescription => 'ご登録のメールアドレスにパスワード再設定メールをお送りします。';

  @override
  String get authLoginCta => 'ログイン';

  @override
  String get authSignupCta => 'アカウントを作成';

  @override
  String get authForgotCta => '再設定メールを送信';

  @override
  String get authLoginForgotPassword => 'パスワードをお忘れですか？';

  @override
  String get authLoginNoAccount => 'アカウントをお持ちでない方はこちら';

  @override
  String get authSignupHasAccount => 'すでにアカウントをお持ちの方はログイン';

  @override
  String get authForgotSent => 'パスワード再設定メールを送信しました。受信トレイをご確認ください。';

  @override
  String get authAccountSectionTitle => 'アカウント';

  @override
  String get authAccountDisplayName => '表示名';

  @override
  String get authAccountEmail => 'メールアドレス';

  @override
  String get authAccountPhotoUrl => 'プロフィール写真';

  @override
  String get authAccountUid => 'ユーザーID';

  @override
  String get authAccountCreatedAt => '作成日';

  @override
  String get authAccountSignUpMethod => '登録方法';

  @override
  String get authAccountLinkedAccounts => '連携済みアカウント';

  @override
  String get authAccountLinkedAccountsNone => 'なし';

  @override
  String get authAccountProviderEmailPassword => 'メール / パスワード';

  @override
  String get authAccountCopyToken => 'IDトークンをコピー';

  @override
  String get authAccountCopied => 'クリップボードにコピーしました。';

  @override
  String get authAccountSignOut => 'ログアウト';

  @override
  String get debugAuthTokenUnavailable => 'IDトークンを取得できません (debug)';

  @override
  String get debugAuthTokenCopiedWarning =>
      'IDトークンをコピーしました — デバッグ専用。共有しないでください。有効期限（1時間）まで他のアプリから読み取れます。';

  @override
  String get authLogoutConfirmTitle => 'ログアウト';

  @override
  String get authLogoutConfirmMessage => 'ログアウトしますか？';

  @override
  String get authShowPassword => 'パスワードを表示';

  @override
  String get authHidePassword => 'パスワードを非表示';

  @override
  String get authVerifyEmailTitle => 'メール認証';

  @override
  String authVerifyEmailDescription(String email) {
    return '認証メールを$emailに送信しました。メール内のリンクをクリックして認証を完了してください。';
  }

  @override
  String get authVerifyEmailDescriptionNoEmail =>
      'ご登録のメールアドレスに認証メールを送信しました。メール内のリンクをクリックして認証を完了してください。';

  @override
  String get authVerifyEmailSpamHint => 'メールが届かない場合は、迷惑メールフォルダをご確認ください。';

  @override
  String get authVerifyEmailCheck => '認証を確認する';

  @override
  String get authVerifyEmailResend => '認証メールを再送信';

  @override
  String authVerifyEmailResendCooldown(int seconds) {
    return '再送信まで($seconds秒)';
  }

  @override
  String get authVerifyEmailLogout => '別のアカウントでログイン';

  @override
  String get authVerifyEmailSuccess => 'メール認証が完了しました。';

  @override
  String showcaseItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件',
      one: '1件',
      zero: '項目なし',
    );
    return '$_temp0';
  }

  @override
  String get showcaseDateFormat => '日付形式';

  @override
  String get showcaseNumberFormat => '数値形式';

  @override
  String get showcaseCurrentLocale => '現在のロケール';

  @override
  String get showcaseDateShort => '短い形式';

  @override
  String get showcaseDateLong => '長い形式';

  @override
  String get showcaseDateTime => '時刻';

  @override
  String get showcaseNumberCompact => '省略表記';

  @override
  String get showcaseNumberDecimal => '区切り付き';

  @override
  String get authOrDivider => 'または';

  @override
  String get authGoogleSignIn => 'Googleでログイン';

  @override
  String get errorAccountExistsWithDifferentCredential =>
      'このメールアドレスは別の方法で登録されています。パスワードでログインしてください。';

  @override
  String get errorAccountExistsWithUnknownProvider =>
      'このメールアドレスは別の方法で登録されています。最初に登録した方法でログインしてください。';

  @override
  String errorAccountExistsWithProvider(String provider) {
    return 'このメールアドレスは$providerで登録されています。$providerでログインしてアカウントを連携してください。';
  }

  @override
  String get authAccountProviderGoogle => 'Google';

  @override
  String get authAppleSignIn => 'Appleでサインイン';

  @override
  String get authAccountProviderApple => 'Apple';

  @override
  String get authFacebookSignIn => 'Facebookでログイン';

  @override
  String get authAccountProviderFacebook => 'Facebook';

  @override
  String get authKakaoSignIn => 'Kakaoでログイン';

  @override
  String get authAccountProviderKakao => 'カカオ';

  @override
  String get authNaverSignIn => 'NAVERでログイン';

  @override
  String get authLineSignIn => 'LINEでログイン';

  @override
  String authBrandAssetMissing(String label) {
    return 'アセットが見つかりません: $label';
  }

  @override
  String get authAccountProviderNaver => 'ネイバー';

  @override
  String get authAccountProviderLine => 'LINE';

  @override
  String get errorUnknownProvider => '不明なログイン方法';

  @override
  String get onboardingSkip => 'スキップ';

  @override
  String onboardingPageIndicator(int current, int total) {
    return '$total ページ中 $current ページ';
  }

  @override
  String get onboardingNext => '次へ';

  @override
  String get onboardingGetStarted => 'はじめる';

  @override
  String get onboardingSlide1Title => 'すぐに始められます';

  @override
  String get onboardingSlide1Body => 'アカウント登録なしで主要機能をお試しいただけます。';

  @override
  String get onboardingSlide2Title => 'データは安全に保護';

  @override
  String get onboardingSlide2Body => '必要になったタイミングでログインすれば、データはそのまま引き継がれます。';

  @override
  String get onboardingSlide3Title => 'どこでも一緒に';

  @override
  String get onboardingSlide3Body => 'あらゆる言語と端末で同じ体験をお届けします。';

  @override
  String get termsAcceptAll => 'すべて同意する';

  @override
  String get termsRequired => '必須';

  @override
  String get termsOptional => '任意';

  @override
  String get termsService => '利用規約';

  @override
  String get termsPrivacy => 'プライバシーポリシー';

  @override
  String get termsMarketing => 'マーケティング情報の受信';

  @override
  String get termsViewDetail => '詳細を見る';

  @override
  String get termsRequiredError => '必須項目にすべて同意してください。';

  @override
  String get termsDetailServiceTitle => '利用規約';

  @override
  String get termsDetailPrivacyTitle => 'プライバシーポリシー';

  @override
  String get termsDocumentOpenFailed => '文書を開けませんでした。しばらくしてからもう一度お試しください。';

  @override
  String get termsDetailPlaceholder =>
      'ここに規約の本文を記載してください。プロジェクトの法務チームが確認した最終版に置き換えてください。';

  @override
  String get splashPreparing => 'アプリを準備しています...';

  @override
  String get splashFailureTitle => '接続できません';

  @override
  String get splashFailureMessage => '接続に問題があります。再試行するか、オフラインで続行できます。';

  @override
  String get splashContinueOffline => '後でサインイン';

  @override
  String splashErrorCodeFingerprint(String code) {
    return 'エラーコード: $code';
  }

  @override
  String get homeGuestBanner => 'ゲストとして利用中 · ログインでさらに多くの機能を利用できます';

  @override
  String get homeDevGuideTitle => 'この本文をアプリのホームに置き換えてください';

  @override
  String get homeDevGuideBody =>
      'home_body.dart だけを編集してください。この案内とデモ画面はリリースビルドには表示されません。';

  @override
  String get homeDevGuideOpenDemo => 'デモ画面を開く';

  @override
  String get homeSignIn => 'ログイン';

  @override
  String get homeProtectedExampleTitle => '例：この機能にはログインが必要です';

  @override
  String get homeProtectedExampleBody =>
      '\'AuthRequired\' でラップすると、保護されたアクションで自動的にログインシートが開きます。';

  @override
  String get homeProtectedExampleCta => '保護されたアクションを実行';

  @override
  String get authPromptSheetTitle => 'ログインが必要です';

  @override
  String get authPromptSheetBody => 'この機能を使い続けるには、アカウントが必要です。';

  @override
  String get authContinueWithEmail => 'メールアドレスで続行';

  @override
  String get accountLinkingDismiss => '別の方法でログイン';

  @override
  String get devToolsSectionTitle => 'Dev Tools';

  @override
  String get devToolsSectionDescription => 'デバッグビルドでのみ表示される開発者向けツールです。';

  @override
  String get devToolsResetOnboarding => 'オンボーディングをリセット';

  @override
  String get devToolsResetOnboardingDone => 'オンボーディングの状態をリセットしました。';

  @override
  String get devToolsTriggerError => 'テストエラーを送信';

  @override
  String get devToolsTriggerErrorDone => 'テストエラーをCrashlyticsに送信しました。';

  @override
  String get devToolsTriggerAnalytics => 'アナリティクスイベントを送信';

  @override
  String get devToolsTriggerAnalyticsDone => 'テスト用アナリティクスイベントを送信しました。';

  @override
  String get devToolsForceSignOut => '強制ログアウト';

  @override
  String get demoScreenTitle => '開発者・デモ画面';

  @override
  String get demoAccountDebugSection => 'アカウントのデバッグ情報';

  @override
  String get accountLinkingSheetTitle => '登録済みのメールアドレスです';

  @override
  String get settingsTitle => '設定';

  @override
  String get settingsAccountSection => 'アカウント';

  @override
  String get settingsGuestLabel => 'ゲストとして利用中';

  @override
  String get settingsSignInOrSignUp => 'ログイン・登録';

  @override
  String get settingsGeneralSection => '一般';

  @override
  String get settingsTheme => 'テーマ';

  @override
  String get settingsThemeSystem => 'システム';

  @override
  String get settingsThemeLight => 'ライト';

  @override
  String get settingsThemeDark => 'ダーク';

  @override
  String get settingsLanguage => '言語';

  @override
  String get settingsDeveloperSection => '開発者';

  @override
  String get settingsDemoScreenSubtitle => 'リリースビルドでは表示されません。';

  @override
  String get accountProfileSection => 'プロフィール';

  @override
  String get accountSignInMethodsSection => 'ログイン方法';

  @override
  String settingsAccountEmail(String email) {
    return '$email';
  }

  @override
  String get settingsAccountLinkingSection => 'アカウント連携';

  @override
  String get settingsAccountLinkingGuide => 'ほかのログイン方法を追加できます。';

  @override
  String settingsLinkProviderCta(String provider) {
    return '$providerと連携';
  }

  @override
  String accountLinkingSucceededSnackbar(String provider) {
    return '$providerアカウントを連携しました。';
  }

  @override
  String accountLinkingSignInThenLinkHint(String provider) {
    return '$providerアカウントでログインしました。他のログイン方法は「設定」>「アカウント」>「アカウント連携」から追加できます。';
  }

  @override
  String get authReauthRequired => 'セキュリティのため、再ログインしてから再試行してください。';

  @override
  String get authReauthTitle => '本人確認';

  @override
  String get authReauthGuide => 'セキュリティのため、現在ログインしているアカウントでもう一度ログインしてください。';

  @override
  String get authReauthEmailGuide => 'セキュリティのため、このアカウントのパスワードを入力してください。';

  @override
  String get authReauthConfirmCta => '確認';

  @override
  String get authReauthSucceeded => '本人確認が完了しました。操作をもう一度お試しください。';

  @override
  String get errorReauthUserMismatch =>
      '現在ログインしているアカウントとは別のアカウントです。同じアカウントでもう一度お試しください。';

  @override
  String get errorReauthMethodUnavailable =>
      '現在、このアカウントのログイン方法では本人確認ができません。しばらくしてからもう一度お試しください。';

  @override
  String authSignInFailedEmailInUse(String provider) {
    return '選んだアカウントのメールアドレスは別のアカウントですでに使われているため、ログインできませんでした。登録時に使った$providerアカウントかどうか確認するか、下の別の方法でログインしてください。';
  }

  @override
  String get authSignInFailedTransient =>
      'ネットワークまたはサービスのエラーでログインできませんでした。しばらくしてからもう一度お試しください。';

  @override
  String get authSignInFailedUnknown => 'ログインに失敗しました。しばらくしてからもう一度お試しください。';

  @override
  String get settingsLinkFailedAlreadyLinked =>
      'このログイン方法は既に別のアカウントに連携されています。連携を解除してからもう一度お試しください。';

  @override
  String get settingsLinkFailedAlreadyLinkedHere =>
      'このログイン方法はすでにこのアカウントに連携されています。';

  @override
  String get settingsLinkFailedEmailInUse => 'このメールアドレスは既に別のアカウントで使用されています。';

  @override
  String get settingsLinkFailedTransient =>
      'ネットワークまたはサービスのエラーで連携できませんでした。しばらくしてからもう一度お試しください。';

  @override
  String get settingsLinkFailedUnknown =>
      'アカウントの連携に失敗しました。しばらくしてからもう一度お試しください。';

  @override
  String settingsLinkUnsupportedProvider(String provider) {
    return '$providerアカウントの連携はまだ対応していません。';
  }

  @override
  String settingsUnlinkProviderSemantic(String provider) {
    return '$providerの連携を解除';
  }

  @override
  String settingsUnlinkDialogTitle(String provider) {
    return '$providerの連携を解除しますか？';
  }

  @override
  String settingsUnlinkDialogBody(String provider) {
    return '解除すると、$providerアカウントでログインできなくなります。';
  }

  @override
  String get settingsUnlinkConfirmAction => '解除';

  @override
  String accountUnlinkSucceededSnackbar(String provider) {
    return '$providerアカウントの連携を解除しました。';
  }

  @override
  String get settingsUnlinkFailedLastCredential => 'ログイン方法が1つだけのため、連携を解除できません。';

  @override
  String get settingsUnlinkFailedAlreadyUnlinked => 'このアカウントはすでに連携が解除されています。';

  @override
  String get settingsUnlinkFailedTransient =>
      'ネットワークまたはサービスのエラーで連携を解除できませんでした。しばらくしてからもう一度お試しください。';

  @override
  String get settingsUnlinkFailedUnknown => '連携の解除に失敗しました。しばらくしてからもう一度お試しください。';

  @override
  String settingsUnlinkDialogDisclosure(String provider) {
    return '$providerとのアプリ連携（アクセス）も解除されます。';
  }

  @override
  String settingsUnlinkDialogSignInGuide(String provider) {
    return '解除するには、$providerで一度ログインします。';
  }

  @override
  String settingsUnlinkFailedIdentityMismatch(String provider) {
    return '連携中の$providerアカウントではありません。連携中のアカウントでもう一度ログインしてください。';
  }

  @override
  String settingsUnlinkFailedDisconnect(String provider) {
    return '$providerとのアプリ連携を解除できなかったため、連携はそのままです。しばらくしてからもう一度お試しください。';
  }

  @override
  String settingsUnlinkFailedAfterDisconnect(String provider) {
    return '$providerとのアプリ連携は解除しましたが、アカウントの連携は解除できませんでした。しばらくしてからもう一度お試しください。';
  }

  @override
  String settingsUnlinkFailedProviderConfig(String provider) {
    return 'アプリの設定の問題で$providerとのアプリ連携を解除できなかったため、連携はそのままです。';
  }

  @override
  String get settingsDangerZoneSection => 'Danger zone';

  @override
  String get settingsDangerZoneExplainer => '以下の操作は取り消せません。';

  @override
  String get settingsWithdrawalLabel => 'アカウントを削除';

  @override
  String get withdrawalDialogTitle => 'アカウントを削除';

  @override
  String get withdrawalDialogBodyLine1 => 'アカウントとすべてのデータが完全に削除されます。';

  @override
  String get withdrawalDialogBodyLine2 => '削除後に復元することはできません。';

  @override
  String get withdrawalDialogBodyLine3 =>
      '再登録するには、同じメールアドレスまたは同じログイン方法で新規登録する必要があります。';

  @override
  String get withdrawalConfirmFieldHint => '削除';

  @override
  String withdrawalConfirmFieldLabel(String phrase) {
    return '続行するには「$phrase」と入力してください。';
  }

  @override
  String get withdrawalConfirmAction => '削除';

  @override
  String get withdrawalReauthRequired => 'セキュリティのため、再ログインしてから再試行してください。';

  @override
  String get withdrawalSuccess => 'アカウントを削除しました。';

  @override
  String get withdrawalFinalizing => 'アカウント削除処理中…';

  @override
  String get withdrawalFailure => 'アカウントを削除できませんでした。再試行してください。';

  @override
  String get withdrawalFailureTransient =>
      'ネットワークまたはサービスエラーによりアカウントを削除できませんでした。しばらくしてから再試行してください。';

  @override
  String get withdrawalConfirmActionSemantic => 'アカウント退会 — 永久削除、復元不可';

  @override
  String get withdrawalDisconnectIntro =>
      'アカウントを削除する前に、連携中のサービスとのアプリ連携（アクセス）を1つずつ解除します。サービスによっては、解除のためにもう一度ログインが必要です。';

  @override
  String get withdrawalDisconnectStatusWaiting => '未処理';

  @override
  String get withdrawalDisconnectStatusNeedsSignIn => 'ログインすると解除します';

  @override
  String get withdrawalDisconnectStatusWorking => '解除中…';

  @override
  String get withdrawalDisconnectStatusDone => '解除済み';

  @override
  String get withdrawalDisconnectStatusFailed => '解除できませんでした';

  @override
  String withdrawalDisconnectStatusMismatch(String provider) {
    return '連携中の$providerアカウントでログインしてください';
  }

  @override
  String get withdrawalDisconnectStatusSkipped => 'スキップ済み';

  @override
  String withdrawalDisconnectSkippedGuide(String provider) {
    return '$providerのアカウント設定から、このアプリの連携を解除してください。';
  }

  @override
  String get withdrawalDisconnectSkip => 'スキップ';

  @override
  String withdrawalDisconnectSkipSemantic(String provider) {
    return '$providerをスキップ';
  }

  @override
  String withdrawalDisconnectRetrySemantic(String provider) {
    return '$providerを再試行';
  }

  @override
  String withdrawalDisconnectRowSemantic(String provider, String status) {
    return '$provider：$status';
  }

  @override
  String get withdrawalDisconnectFinalHint =>
      'すべてのサービスを解除またはスキップすると、アカウントを削除できます。';

  @override
  String get homeAnnouncementLabel => 'お知らせ';

  @override
  String get homeAnnouncementDismiss => 'お知らせを閉じる';

  @override
  String get settingsNotificationsSection => '通知';

  @override
  String get settingsNotificationsToggle => '通知を受け取る';

  @override
  String get settingsNotificationsToggleSubtitle => 'この端末で通知を受け取ります。';

  @override
  String get settingsNotificationsPermissionDenied =>
      'このアプリの通知がオフになっています。端末の設定で通知を許可してください。';

  @override
  String get errorNotificationsUpdateFailed =>
      '通知設定を変更できませんでした。しばらくしてからもう一度お試しください。';

  @override
  String get settingsProfilePhotoSourceCustom => 'アップロードした写真';

  @override
  String get settingsProfilePhotoSourceSocial => 'ソーシャルアカウントの写真';

  @override
  String get settingsProfilePhotoSourceNone => 'なし';

  @override
  String get settingsProfilePhotoUploading => '写真をアップロード中…';

  @override
  String get settingsProfilePhotoPick => 'ギャラリーから選択';

  @override
  String get settingsProfilePhotoRemove => 'アップロードした写真を削除';

  @override
  String get settingsProfilePhotoUpdated => 'プロフィール写真を変更しました。';

  @override
  String get settingsProfilePhotoRemoved => 'アップロードした写真を削除しました。';

  @override
  String get errorProfilePhotoUploadFailed =>
      '写真をアップロードできませんでした。しばらくしてからもう一度お試しください。';

  @override
  String get errorProfilePhotoRemoveFailed =>
      '写真を削除できませんでした。しばらくしてからもう一度お試しください。';

  @override
  String get errorProfilePhotoUnusable => 'この写真は使用できません。別の写真を選択してください。';

  @override
  String get devToolsSendTestPush => '自分にテスト通知を送る';

  @override
  String devToolsSendTestPushDone(int count) {
    return 'テスト通知を$count台の端末に送りました。';
  }

  @override
  String get devToolsSendTestPushNoDevice =>
      '通知を受け取る端末がありません。設定で「通知を受け取る」をオンにしてください。';

  @override
  String get devToolsSendTestPushAnonymous =>
      'ゲストの状態ではテスト通知を送れません。ログイン後、設定で「通知を受け取る」をオンにしてください。';

  @override
  String get devToolsSendTestPushDisabled => 'この環境ではテスト通知を送信できません。';

  @override
  String get errorAppCheckFailed =>
      'リクエストを確認できませんでした。しばらくしてからもう一度お試しください。解決しない場合は、アプリを最新バージョンにアップデートしてください。';

  @override
  String get errorWidgetFallbackTitle => '問題が発生しました';

  @override
  String get errorWidgetFallbackBody => 'アプリを終了して、もう一度起動してください。';

  @override
  String get notificationChannelGeneralName => '一般の通知';

  @override
  String get notificationChannelGeneralDescription => 'このアプリから送信される通知です。';
}
