// Phase 16.10 plan 07 — 탈퇴 진행 화면 (WithdrawalDisconnectScreen) widget 테스트.
//
// 행 상태는 fake step 결과로 도달시킨다(Completer 제어). 스피너가 있는 상태에서는
// pumpAndSettle 이 끝나지 않는다 — pump(Duration) 만 쓴다. 상호작용 테스트는
// viewport 를 400×1400 으로 키워 화면 밖 탭 miss 를 피한다.
//
//   WS1: 카카오 한 줄 계정 — 탈퇴 다이얼로그 확인 → 진행 화면(삭제 0) → 행 완료 → 「탈퇴」 활성 → 삭제 1회
//   WS2: 행 상태 7종 — 아이콘 · 색 · 상태 문구
//   WS3: 구분선 = 행 수 − 1 (6행 → 5 · 1행 → 0) · outlineVariant · 1.0
//   WS4: 모두 끝난 상태에도 아래 영역 위 선 존재
//   WS5: 현재 재로그인 행만 브랜드 버튼 + 건너뛰기
//   WS6: 서버 행 실패 = 건너뛰기 왼쪽 · 재시도 오른쪽
//   WS7: 건너뛴 행 아래 직접 해제 안내
//   WS8: 미완료 = 안내 + 비활성 → 전부 끝남 = 안내 없음 + 활성(error 배경)
//   WS9: semantics — 행 머리 label · 버튼 button+tap · 「탈퇴」 enabled 플래그 · 표시 순서 = 낭독 순서
//   WS10: 해제 중 · 삭제 중 canPop false · 그 외 true
//   WS11: 5분 창 (b) — 재인증 push(reauth=1) → pop(true) → 카카오 재실행 · 끝나기 전 삭제 증가 0
//   WS12: 일시 오류 · 기타 오류 SnackBar · 화면 유지
//   WS13: 성공 SnackBar
//   WS14: ko/en/ja 280 중간 상태 overflow 0 · 「탈퇴」 viewport 안
//   WS15: 사용자 트리거 진행 중 다른 행 버튼 · 「탈퇴」 비활성
//   WS16: 5분 창 (a) — 「해제됨」 재로그인 행 재개방 · 재인증 push 0
//   WS17: 5분 창 (b) — 재인증 결과 없이 돌아와도 카카오 재실행
//   WS18: (review WR-01) 진행 화면 서버 조회 실패 → 재시도 안내 · 이전 화면 복귀 · 삭제 0
//   WS19: (review IN-04) 서버 확정 행 0 → 진행 화면 닫힘 · 삭제 0
//   WS20: (review IN-02 iter3) 목록 조회 중 = 원형 스피너 1개 · commonLoading 낭독
//   WS21: (review IN-02 iter3) 조회 끝(행 ≥ 1) = 목록 조회 스피너 0 · 행 스피너와 구분
//   WS22: (review IN-02 iter3) 조회 중에도 back 허용 (canPop true)
//   T-17-WD-05: (Phase 17 D-43 · UI-SPEC (A) 행 4) App Check 실패 전이 1회 = SnackBar
//        errorAppCheckFailed 1회 · 행 표시 유지 · 재빌드 추가 0 · 재시도 실패 전이에 1회 더 ·
//        ServiceUnavailable 실패 전이 SnackBar 0
//   T-17-WD-06: (UI-SPEC E6 long-text) ja 280 × 800 SnackBar 무절단 · overflow 0
//   T-172-WITHDRAW-02: (Phase 17.2 review WR-01) pop 불가 진행 화면의 _leave() fallback
//        go(settings) → 홈 하위 트리에서 스택 ['/', '/settings']

import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter_kit/core/auth/auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/provider_id.dart';
import 'package:flutter_starter_kit/core/auth/strategies/apple_auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/google_auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/line_auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/naver_auth_strategy.dart';
import 'package:flutter_starter_kit/core/crashlytics/crashlytics_service.dart';
import 'package:flutter_starter_kit/core/error/app_exception.dart';
import 'package:flutter_starter_kit/core/router/app_routes.dart';
import 'package:flutter_starter_kit/core/theme/app_theme.dart';
import 'package:flutter_starter_kit/core/theme/theme_extensions.dart';
import 'package:flutter_starter_kit/features/auth/data/auth_repository.dart';
import 'package:flutter_starter_kit/features/auth/domain/user.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/social_button.dart';
import 'package:flutter_starter_kit/features/settings/data/disconnect/disconnect_step.dart';
import 'package:flutter_starter_kit/features/settings/data/disconnect/disconnect_steps.dart';
import 'package:flutter_starter_kit/features/settings/data/settings_repository.dart';
import 'package:flutter_starter_kit/features/settings/presentation/_widgets/withdrawal_confirmation_dialog.dart';
import 'package:flutter_starter_kit/features/settings/presentation/withdrawal_disconnect_notifier.dart';
import 'package:flutter_starter_kit/features/settings/presentation/withdrawal_disconnect_screen.dart';
import 'package:flutter_starter_kit/l10n/generated/app_localizations.dart';
import 'package:flutter_starter_kit/shared/auth/provider_label_formatter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/brand_button_text_scale.dart';
import '../../../helpers/keep_hangul_words_finder.dart';
import '../../../helpers/route_tree.dart' show readMatchedLocations;

class _MockSettingsRepository extends Mock implements SettingsRepository {}

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockCrashlyticsService extends Mock implements CrashlyticsService {}

class _MockFirebaseAuth extends Mock implements fb.FirebaseAuth {}

class _MockFirebaseFunctions extends Mock implements FirebaseFunctions {}

class _MockGoogleSignIn extends Mock implements GoogleSignIn {}

/// 결과를 테스트가 제어하는 끊기 step — run 호출마다 Completer 1개.
class _FakeStep extends DisconnectStep {
  _FakeStep(this.provider, {this.signInStrategy});

  @override
  final AccountProvider provider;

  @override
  final AuthStrategy? signInStrategy;

  /// run 호출 순서대로 쌓인 결과 Completer.
  final List<Completer<DisconnectOutcome>> calls =
      <Completer<DisconnectOutcome>>[];

  @override
  Future<DisconnectOutcome> run(
    DisconnectDeps deps, {
    required bool reloginForFreshness,
  }) {
    final completer = Completer<DisconnectOutcome>();
    calls.add(completer);
    return completer.future;
  }
}

/// 레지스트리와 같은 모양의 fake step 6종 — 서버 2 · 재로그인 4.
class _Fakes {
  final _FakeStep kakao = _FakeStep(AccountProvider.kakao);
  final _FakeStep facebook = _FakeStep(AccountProvider.facebook);
  final _FakeStep google = _FakeStep(
    AccountProvider.google,
    signInStrategy: const GoogleAuthStrategy(),
  );
  final _FakeStep apple = _FakeStep(
    AccountProvider.apple,
    signInStrategy: const AppleAuthStrategy(),
  );
  final _FakeStep naver = _FakeStep(
    AccountProvider.naver,
    signInStrategy: const NaverAuthStrategy(),
  );
  final _FakeStep line = _FakeStep(
    AccountProvider.line,
    signInStrategy: const LineAuthStrategy(),
  );

  /// 레지스트리 목록.
  List<DisconnectStep> get all => <DisconnectStep>[
    kakao,
    facebook,
    google,
    apple,
    naver,
    line,
  ];
}

/// 재인증 route stub 방문 기록 (WS11 · WS16 · WS17).
class _LoginVisits {
  /// stub builder 가 받은 location 목록.
  final List<String> locations = <String>[];
}

User _userWith(List<String> providerIds) => User(
  uid: 'uid-test',
  emailVerified: true,
  createdAt: DateTime(2026),
  providerIds: providerIds,
);

/// 16.8 W5 fixture — 가입 naver · 보유 6종.
const List<String> _w5ProviderIds = <String>[
  'google.com',
  'apple.com',
  'facebook.com',
  'kakao',
  'line',
  'naver',
];

DisconnectDeps _deps() => DisconnectDeps(
  auth: _MockFirebaseAuth(),
  functions: _MockFirebaseFunctions(),
  googleSignIn: _MockGoogleSignIn(),
  platform: TargetPlatform.android,
  read: ProviderContainer.test().read,
);

_MockAuthRepository _authRepo() {
  final authRepo = _MockAuthRepository();
  when(authRepo.signOutAndResetOnboarding).thenAnswer((_) async {});
  return authRepo;
}

/// 테스트 viewport 를 [size] 논리 크기 · DPR 3 으로 둔다.
void _useView(WidgetTester tester, {Size size = const Size(400, 1400)}) {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

/// 탈퇴 다이얼로그 진입 root + 진행 화면 route + /login stub 을 띄운다 (WS1).
///
/// [serverRead] 가 있으면 서버 1회 조회를 그 함수로 바꾼다 (review WR-01) —
/// 없으면 [providerIds] 를 돌려준다.
Future<void> _pumpWithDialogEntry(
  WidgetTester tester, {
  required List<String> providerIds,
  required List<DisconnectStep> steps,
  required _MockSettingsRepository settingsRepo,
  Future<List<String>> Function()? serverRead,
}) async {
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () =>
                  unawaited(WithdrawalConfirmationDialog.show(context)),
              child: const Text('open-dialog'),
            ),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.withdrawalDisconnect,
        builder: (context, state) => const WithdrawalDisconnectScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) =>
            const Scaffold(body: Center(child: Text('login-stub'))),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        currentUserProvider.overrideWith((ref) => _userWith(providerIds)),
        // 행 입력 = 서버 1회 조회 (review WR-01).
        serverProviderIdsReaderProvider.overrideWithValue(
          serverRead ?? () async => providerIds,
        ),
        disconnectStepsProvider.overrideWithValue(steps),
        disconnectDepsProvider.overrideWithValue(_deps()),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        authRepositoryProvider.overrideWithValue(_authRepo()),
        crashlyticsServiceProvider.overrideWithValue(_MockCrashlyticsService()),
      ],
      child: MaterialApp.router(
        locale: const Locale('ko'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light(),
        routerConfig: router,
      ),
    ),
  );
}

/// 사후 정리(저장소 로그아웃)가 [gate] 가 끝날 때까지 끝나지 않는 저장소.
_MockAuthRepository _gatedAuthRepo(Completer<void> gate) {
  final authRepo = _MockAuthRepository();
  when(authRepo.signOutAndResetOnboarding).thenAnswer((_) => gate.future);
  return authRepo;
}

/// 카카오 1행 진행 화면에서 행을 끝내고 「탈퇴」 를 눌러 삭제 성공까지 진행한다
/// (quick 261011-e6c — E6C-WD fixture).
///
/// 삭제 호출 수를 세는 목록을 돌려준다. 성공 SnackBar 는 「탈퇴」 를 가리지
/// 않게 걷어 낸다.
Future<List<int>> _deleteWithKakaoRow(
  WidgetTester tester, {
  required _MockAuthRepository authRepo,
  _MockCrashlyticsService? crashlytics,
}) async {
  _useView(tester);
  final fakes = _Fakes();
  final deletion = _countingRepo();
  await _pumpScreen(
    tester,
    providerIds: <String>['kakao'],
    fakes: fakes,
    settingsRepo: deletion.repo,
    authRepo: authRepo,
    crashlytics: crashlytics,
  );
  fakes.kakao.calls.last.complete(const DisconnectDone());
  await tester.pumpAndSettle();
  // 양성 대조: 삭제 전에는 「탈퇴」 가 눌리고 뒤로 가기가 열려 있다.
  expect(_finalButton(tester).onPressed, isNotNull);
  expect(_canPop(tester), isTrue);

  await tester.tap(_finalButtonFinder());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  expect(deletion.count[0], 1, reason: '서버 삭제 1회 성공');
  ScaffoldMessenger.of(
    tester.element(find.byType(WithdrawalDisconnectScreen)),
  ).removeCurrentSnackBar();
  await tester.pumpAndSettle();
  return deletion.count;
}

/// 진행 화면을 root 로 띄우고 첫 프레임 뒤 start 를 반영한다.
///
/// /login stub 은 [visits] 에 location 을 기록하고 「reauth-ok」(pop(true)) ·
/// 「reauth-back」(결과 없는 pop) 버튼을 둔다. [serverRead] 가 있으면 서버
/// 1회 조회를 그 함수로 바꾼다 — 없으면 [providerIds] 를 바로 돌려준다.
/// [extraRoutes] 는 진행 화면 · /login 뒤에 붙는 route 다 — 앞의 두 route 가
/// 먼저 match 되므로 진행 화면은 그대로 pop 불가 1장으로 뜬다. 띄운
/// [GoRouter] 를 돌려준다.
Future<GoRouter> _pumpScreen(
  WidgetTester tester, {
  required List<String> providerIds,
  required _Fakes fakes,
  required _MockSettingsRepository settingsRepo,
  _LoginVisits? visits,
  Locale locale = const Locale('ko'),
  Future<List<String>> Function()? serverRead,
  List<RouteBase> extraRoutes = const <RouteBase>[],
  _MockAuthRepository? authRepo,
  _MockCrashlyticsService? crashlytics,
}) async {
  final router = GoRouter(
    initialLocation: AppRoutes.withdrawalDisconnect,
    routes: [
      GoRoute(
        path: AppRoutes.withdrawalDisconnect,
        builder: (context, state) => const WithdrawalDisconnectScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) {
          visits?.locations.add(state.uri.toString());
          return Scaffold(
            body: Column(
              children: [
                TextButton(
                  onPressed: () => context.pop(true),
                  child: const Text('reauth-ok'),
                ),
                TextButton(
                  onPressed: () => context.pop(),
                  child: const Text('reauth-back'),
                ),
              ],
            ),
          );
        },
      ),
      ...extraRoutes,
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        currentUserProvider.overrideWith((ref) => _userWith(providerIds)),
        // 행 입력 = 서버 1회 조회 (review WR-01).
        serverProviderIdsReaderProvider.overrideWithValue(
          serverRead ?? () async => providerIds,
        ),
        disconnectStepsProvider.overrideWithValue(fakes.all),
        disconnectDepsProvider.overrideWithValue(_deps()),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        authRepositoryProvider.overrideWithValue(authRepo ?? _authRepo()),
        crashlyticsServiceProvider.overrideWithValue(
          crashlytics ?? _MockCrashlyticsService(),
        ),
      ],
      child: MaterialApp.router(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light(),
        routerConfig: router,
      ),
    ),
  );
  // 첫 프레임 뒤 start() → 행 스냅샷 반영.
  await tester.pump();
  return router;
}

/// 삭제 호출 수를 세는 settings repository — [answers] 를 순서대로 적용한다.
///
/// 원소가 null 이면 성공, [Object] 면 그 값을 던진다. 목록을 넘으면 성공.
({_MockSettingsRepository repo, List<int> count}) _countingRepo([
  List<Object?> answers = const <Object?>[],
]) {
  final repo = _MockSettingsRepository();
  final count = <int>[0];
  when(repo.requestAccountDeletion).thenAnswer((_) async {
    final index = count[0];
    count[0] = index + 1;
    final answer = index < answers.length ? answers[index] : null;
    if (answer != null) Error.throwWithStackTrace(answer, StackTrace.current);
  });
  return (repo: repo, count: count);
}

/// 진행 화면의 notifier (fixture 도달용).
WithdrawalDisconnect _notifierOf(WidgetTester tester) =>
    ProviderScope.containerOf(
      tester.element(find.byType(WithdrawalDisconnectScreen)),
    ).read(withdrawalDisconnectProvider.notifier);

Finder _row(AccountProvider provider) =>
    find.byKey(ValueKey<AccountProvider>(provider));

Finder _inRow(AccountProvider provider, Finder matching) =>
    find.descendant(of: _row(provider), matching: matching);

Finder _finalButtonFinder() => find.descendant(
  of: find.byType(WithdrawalDisconnectScreen),
  matching: find.byType(FilledButton),
);

FilledButton _finalButton(WidgetTester tester) =>
    tester.widget<FilledButton>(_finalButtonFinder());

String _label(AppLocalizations l10n, String providerId) =>
    formatProviderLabels(<String>[providerId], l10n).single;

ColorScheme _schemeOf(WidgetTester tester) =>
    tester.element(find.byType(WithdrawalDisconnectScreen)).colorScheme;

/// 진행 화면 [PopScope] 의 canPop.
bool _canPop(WidgetTester tester) => tester
    .widget<PopScope<Object?>>(
      find
          .descendant(
            of: find.byType(WithdrawalDisconnectScreen),
            matching: find.byWidgetPredicate((w) => w is PopScope<Object?>),
          )
          .first,
    )
    .canPop;

/// 행 사이 구분선 — foreground 아래 테두리를 가진 DecoratedBox.
Finder _rowDividers() => find.descendant(
  of: find.byType(ListView),
  matching: find.byWidgetPredicate(
    (w) => switch (w) {
      DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(border: Border(bottom: final side)),
      ) =>
        side.width == 1.0 && side.style == BorderStyle.solid,
      _ => false,
    },
  ),
);

/// 아래 고정 영역 위 선 — 위 테두리를 가진 Container.
Finder _footerBorder() => find.descendant(
  of: find.byType(WithdrawalDisconnectScreen),
  matching: find.byWidgetPredicate(
    (w) => switch (w) {
      Container(decoration: BoxDecoration(border: Border(top: final side))) =>
        side.width == 1.0 && side.style == BorderStyle.solid,
      _ => false,
    },
  ),
);

/// W5 중간 상태 — Facebook 해제됨 · 카카오 실패 · Google 해제됨 · Apple 건너뜀 ·
/// 네이버 로그인 대기(현재) · 라인 대기 (UI-SPEC §Golden fixture mid).
Future<void> _reachW5Mid(WidgetTester tester, _Fakes fakes) async {
  fakes.facebook.calls.last.complete(const DisconnectDone());
  fakes.kakao.calls.last.complete(const DisconnectFailed(ServiceUnavailable()));
  await tester.pump();
  final notifier = _notifierOf(tester);
  unawaited(notifier.signInAndDisconnect(AccountProvider.google));
  fakes.google.calls.last.complete(const DisconnectDone());
  await tester.pump();
  notifier.skip(AccountProvider.apple);
  await tester.pump();
}

void main() {
  group('Phase 16.10 — WithdrawalDisconnectScreen', () {
    testWidgets(
      'WS1: 카카오 한 줄 계정 — 다이얼로그 확인 → 진행 화면 · 삭제 0 → 행 완료 → 「탈퇴」 → 삭제 1회',
      (tester) async {
        _useView(tester);
        final settingsRepo = _MockSettingsRepository();
        when(settingsRepo.requestAccountDeletion).thenAnswer((_) async {});
        final kakao = _FakeStep(AccountProvider.kakao);
        await _pumpWithDialogEntry(
          tester,
          providerIds: <String>['kakao'],
          steps: <DisconnectStep>[kakao],
          settingsRepo: settingsRepo,
        );
        final l10n = await AppLocalizations.delegate.load(const Locale('ko'));

        await tester.tap(find.text('open-dialog'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), '탈퇴');
        await tester.pump();
        await tester.tap(
          find.descendant(
            of: find.byType(WithdrawalConfirmationDialog),
            matching: find.byType(FilledButton),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        // 다이얼로그 닫힘 · 진행 화면 표시 · 이 시점 삭제 호출 0.
        expect(find.byType(WithdrawalConfirmationDialog), findsNothing);
        expect(find.byType(WithdrawalDisconnectScreen), findsOneWidget);
        verifyNever(settingsRepo.requestAccountDeletion);
        expect(kakao.calls.length, 1);
        expect(
          findKeepHangulWordsText(l10n.withdrawalDisconnectStatusWorking),
          findsOneWidget,
        );
        expect(_finalButton(tester).onPressed, isNull);

        kakao.calls.last.complete(const DisconnectDone());
        await tester.pumpAndSettle();
        expect(
          findKeepHangulWordsText(l10n.withdrawalDisconnectStatusDone),
          findsOneWidget,
        );
        expect(
          findKeepHangulWordsText(l10n.withdrawalDisconnectFinalHint),
          findsNothing,
        );
        expect(_finalButton(tester).onPressed, isNotNull);

        await tester.tap(_finalButtonFinder());
        await tester.pumpAndSettle();
        verify(settingsRepo.requestAccountDeletion).called(1);
        expect(findKeepHangulWordsText(l10n.withdrawalSuccess), findsOneWidget);
      },
    );

    testWidgets('WS2: 행 상태 7종 — 아이콘 · 색 · 상태 문구', (tester) async {
      _useView(tester);
      final fakes = _Fakes();
      await _pumpScreen(
        tester,
        providerIds: _w5ProviderIds,
        fakes: fakes,
        settingsRepo: _countingRepo().repo,
      );
      final l10n = await AppLocalizations.delegate.load(const Locale('ko'));
      final scheme = _schemeOf(tester);
      final success = tester
          .element(find.byType(WithdrawalDisconnectScreen))
          .appColors
          .success;
      Color? iconColor(AccountProvider provider, IconData icon) =>
          tester.widget<Icon>(_inRow(provider, find.byIcon(icon))).color;

      // 해제 중 — 행 아이콘 자리 스피너 (주기 734 ms 지점 = 호 모양).
      await tester.pump(const Duration(milliseconds: 734));
      expect(
        _inRow(AccountProvider.kakao, find.byType(CircularProgressIndicator)),
        findsOneWidget,
      );
      expect(
        _inRow(
          AccountProvider.kakao,
          findKeepHangulWordsText(l10n.withdrawalDisconnectStatusWorking),
        ),
        findsOneWidget,
      );
      // 로그인 대기 (현재 재로그인 행).
      expect(
        iconColor(AccountProvider.google, Icons.login),
        scheme.onSurfaceVariant,
      );
      expect(
        _inRow(
          AccountProvider.google,
          findKeepHangulWordsText(l10n.withdrawalDisconnectStatusNeedsSignIn),
        ),
        findsOneWidget,
      );
      // 대기.
      expect(
        iconColor(AccountProvider.line, Icons.radio_button_unchecked),
        scheme.onSurfaceVariant,
      );
      expect(
        _inRow(
          AccountProvider.line,
          findKeepHangulWordsText(l10n.withdrawalDisconnectStatusWaiting),
        ),
        findsOneWidget,
      );

      fakes.facebook.calls.last.complete(const DisconnectDone());
      fakes.kakao.calls.last.complete(
        const DisconnectFailed(ServiceUnavailable()),
      );
      await tester.pump();
      // 해제됨.
      expect(iconColor(AccountProvider.facebook, Icons.check_circle), success);
      expect(
        _inRow(
          AccountProvider.facebook,
          findKeepHangulWordsText(l10n.withdrawalDisconnectStatusDone),
        ),
        findsOneWidget,
      );
      // 실패.
      expect(
        iconColor(AccountProvider.kakao, Icons.error_outline),
        scheme.error,
      );
      expect(
        _inRow(
          AccountProvider.kakao,
          findKeepHangulWordsText(l10n.withdrawalDisconnectStatusFailed),
        ),
        findsOneWidget,
      );

      // 신원 불일치.
      await tester.tap(find.byType(SocialButton));
      await tester.pump();
      fakes.google.calls.last.complete(const DisconnectIdentityMismatch());
      await tester.pump();
      final googleLabel = _label(l10n, 'google.com');
      expect(
        iconColor(AccountProvider.google, Icons.error_outline),
        scheme.error,
      );
      expect(
        _inRow(
          AccountProvider.google,
          findKeepHangulWordsText(
            l10n.withdrawalDisconnectStatusMismatch(googleLabel),
          ),
        ),
        findsOneWidget,
      );

      // 건너뜀.
      await tester.tap(
        _inRow(
          AccountProvider.google,
          find.ancestor(
            of: findKeepHangulWordsText(l10n.withdrawalDisconnectSkip),
            matching: find.byType(TextButton),
          ),
        ),
      );
      await tester.pump();
      expect(
        iconColor(AccountProvider.google, Icons.remove_circle_outline),
        scheme.onSurfaceVariant,
      );
      expect(
        _inRow(
          AccountProvider.google,
          findKeepHangulWordsText(l10n.withdrawalDisconnectStatusSkipped),
        ),
        findsOneWidget,
      );
    });

    testWidgets('WS3: 구분선 = 행 수 − 1 · outlineVariant · 1.0 (6행 → 5 · 1행 → 0)', (
      tester,
    ) async {
      _useView(tester);
      await _pumpScreen(
        tester,
        providerIds: _w5ProviderIds,
        fakes: _Fakes(),
        settingsRepo: _countingRepo().repo,
      );
      final scheme = _schemeOf(tester);
      expect(_rowDividers(), findsNWidgets(5));
      for (final element in _rowDividers().evaluate()) {
        final box = element.widget as DecoratedBox;
        expect(box.position, DecorationPosition.foreground);
        final border = (box.decoration as BoxDecoration).border! as Border;
        expect(border.bottom.color, scheme.outlineVariant);
        expect(border.top, BorderSide.none);
      }
      // 마지막 행(라인)은 구분선으로 감싸지 않는다.
      expect(
        find.ancestor(of: _row(AccountProvider.line), matching: _rowDividers()),
        findsNothing,
      );

      await tester.pumpWidget(const SizedBox());
      await _pumpScreen(
        tester,
        providerIds: <String>['kakao'],
        fakes: _Fakes(),
        settingsRepo: _countingRepo().repo,
      );
      expect(_rowDividers(), findsNothing);
    });

    testWidgets('WS4: 모두 끝난 상태(스크롤 0)에도 아래 영역 위 선 존재', (tester) async {
      _useView(tester);
      final fakes = _Fakes();
      await _pumpScreen(
        tester,
        providerIds: <String>['kakao'],
        fakes: fakes,
        settingsRepo: _countingRepo().repo,
      );
      fakes.kakao.calls.last.complete(const DisconnectDone());
      await tester.pumpAndSettle();

      expect(_footerBorder(), findsOneWidget);
      final container = tester.widget<Container>(_footerBorder());
      final border = (container.decoration! as BoxDecoration).border! as Border;
      expect(border.top.color, _schemeOf(tester).outlineVariant);
      expect(border.top.width, 1.0);
    });

    testWidgets('WS5: 현재 재로그인 행만 브랜드 버튼 + 건너뛰기 · 대기 행 버튼 0', (tester) async {
      _useView(tester);
      await _pumpScreen(
        tester,
        providerIds: _w5ProviderIds,
        fakes: _Fakes(),
        settingsRepo: _countingRepo().repo,
      );
      final l10n = await AppLocalizations.delegate.load(const Locale('ko'));

      expect(find.byType(SocialButton), findsOneWidget);
      expect(
        _inRow(AccountProvider.google, find.byType(SocialButton)),
        findsOneWidget,
      );
      expect(
        _inRow(
          AccountProvider.google,
          find.ancestor(
            of: findKeepHangulWordsText(l10n.withdrawalDisconnectSkip),
            matching: find.byType(TextButton),
          ),
        ),
        findsOneWidget,
      );
      for (final provider in <AccountProvider>[
        AccountProvider.apple,
        AccountProvider.naver,
        AccountProvider.line,
      ]) {
        expect(_inRow(provider, find.byType(TextButton)), findsNothing);
        expect(_inRow(provider, find.byType(SocialButton)), findsNothing);
      }
    });

    testWidgets('WS6: 서버 행 실패 — 건너뛰기 왼쪽 · 재시도 오른쪽', (tester) async {
      _useView(tester);
      final fakes = _Fakes();
      await _pumpScreen(
        tester,
        providerIds: <String>['kakao'],
        fakes: fakes,
        settingsRepo: _countingRepo().repo,
      );
      final l10n = await AppLocalizations.delegate.load(const Locale('ko'));
      fakes.kakao.calls.last.complete(
        const DisconnectFailed(ServiceUnavailable()),
      );
      await tester.pumpAndSettle();

      final skip = _inRow(
        AccountProvider.kakao,
        find.ancestor(
          of: findKeepHangulWordsText(l10n.withdrawalDisconnectSkip),
          matching: find.byType(TextButton),
        ),
      );
      final retry = _inRow(
        AccountProvider.kakao,
        find.ancestor(
          of: findKeepHangulWordsText(l10n.commonRetry),
          matching: find.byType(TextButton),
        ),
      );
      expect(skip, findsOneWidget);
      expect(retry, findsOneWidget);
      expect(tester.getCenter(skip).dx, lessThan(tester.getCenter(retry).dx));

      await tester.tap(retry);
      await tester.pump();
      expect(fakes.kakao.calls.length, 2);
    });

    testWidgets('WS7: 건너뛴 행 아래 직접 해제 안내', (tester) async {
      _useView(tester);
      final fakes = _Fakes();
      await _pumpScreen(
        tester,
        providerIds: <String>['kakao'],
        fakes: fakes,
        settingsRepo: _countingRepo().repo,
      );
      final l10n = await AppLocalizations.delegate.load(const Locale('ko'));
      fakes.kakao.calls.last.complete(
        const DisconnectFailed(ServiceUnavailable()),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        _inRow(
          AccountProvider.kakao,
          find.ancestor(
            of: findKeepHangulWordsText(l10n.withdrawalDisconnectSkip),
            matching: find.byType(TextButton),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final guide = l10n.withdrawalDisconnectSkippedGuide(
        _label(l10n, 'kakao'),
      );
      expect(
        _inRow(AccountProvider.kakao, findKeepHangulWordsText(guide)),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(findKeepHangulWordsText(guide)).dy,
        greaterThan(
          tester
              .getTopLeft(
                findKeepHangulWordsText(l10n.withdrawalDisconnectStatusSkipped),
              )
              .dy,
        ),
      );
    });

    testWidgets('WS8: 미완료 = 안내 + 비활성 → 전부 끝남 = 안내 없음 + 활성 · error 배경', (
      tester,
    ) async {
      _useView(tester);
      final fakes = _Fakes();
      await _pumpScreen(
        tester,
        providerIds: <String>['kakao', 'google.com'],
        fakes: fakes,
        settingsRepo: _countingRepo().repo,
      );
      final l10n = await AppLocalizations.delegate.load(const Locale('ko'));
      fakes.kakao.calls.last.complete(const DisconnectDone());
      await tester.pumpAndSettle();

      expect(
        findKeepHangulWordsText(l10n.withdrawalDisconnectFinalHint),
        findsOneWidget,
      );
      expect(_finalButton(tester).onPressed, isNull);

      await tester.tap(
        _inRow(
          AccountProvider.google,
          find.ancestor(
            of: findKeepHangulWordsText(l10n.withdrawalDisconnectSkip),
            matching: find.byType(TextButton),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        findKeepHangulWordsText(l10n.withdrawalDisconnectFinalHint),
        findsNothing,
      );
      final button = _finalButton(tester);
      expect(button.onPressed, isNotNull);
      expect(
        button.style?.backgroundColor?.resolve(<WidgetState>{}),
        _schemeOf(tester).error,
      );
    });

    testWidgets(
      'WS9: semantics — 행 머리 label · 버튼 button+tap · 「탈퇴」 enabled · 표시 순서 = 낭독 순서',
      (tester) async {
        _useView(tester);
        final handle = tester.ensureSemantics();
        final fakes = _Fakes();
        await _pumpScreen(
          tester,
          providerIds: _w5ProviderIds,
          fakes: fakes,
          settingsRepo: _countingRepo().repo,
        );
        final l10n = await AppLocalizations.delegate.load(const Locale('ko'));
        fakes.facebook.calls.last.complete(const DisconnectDone());
        fakes.kakao.calls.last.complete(
          const DisconnectFailed(ServiceUnavailable()),
        );
        await tester.pump();
        _notifierOf(tester).skip(AccountProvider.google);
        await tester.pump();

        String label(String id) => _label(l10n, id);
        final facebookRow = l10n.withdrawalDisconnectRowSemantic(
          label('facebook.com'),
          l10n.withdrawalDisconnectStatusDone,
        );
        final kakaoRow = l10n.withdrawalDisconnectRowSemantic(
          label('kakao'),
          l10n.withdrawalDisconnectStatusFailed,
        );
        final kakaoSkip = l10n.withdrawalDisconnectSkipSemantic(label('kakao'));
        final kakaoRetry = l10n.withdrawalDisconnectRetrySemantic(
          label('kakao'),
        );
        final googleRow = l10n.withdrawalDisconnectRowSemantic(
          label('google.com'),
          l10n.withdrawalDisconnectStatusSkipped,
        );
        final googleGuide = l10n.withdrawalDisconnectSkippedGuide(
          label('google.com'),
        );
        final appleRow = l10n.withdrawalDisconnectRowSemantic(
          label('apple.com'),
          l10n.withdrawalDisconnectStatusNeedsSignIn,
        );
        final appleSkip = l10n.withdrawalDisconnectSkipSemantic(
          label('apple.com'),
        );
        final naverRow = l10n.withdrawalDisconnectRowSemantic(
          label('naver'),
          l10n.withdrawalDisconnectStatusWaiting,
        );
        final lineRow = l10n.withdrawalDisconnectRowSemantic(
          label('line'),
          l10n.withdrawalDisconnectStatusWaiting,
        );

        for (final rowLabel in <String>[
          facebookRow,
          kakaoRow,
          googleRow,
          appleRow,
          naverRow,
          lineRow,
        ]) {
          expect(
            find.bySemanticsLabel(rowLabel),
            findsOneWidget,
            reason: rowLabel,
          );
        }
        for (final buttonLabel in <String>[kakaoSkip, kakaoRetry, appleSkip]) {
          expect(
            tester.getSemantics(find.bySemanticsLabel(buttonLabel)),
            isSemantics(label: buttonLabel, isButton: true, hasTapAction: true),
            reason: buttonLabel,
          );
        }
        expect(
          tester.getSemantics(
            find.bySemanticsLabel(l10n.withdrawalConfirmActionSemantic),
          ),
          isSemantics(
            label: l10n.withdrawalConfirmActionSemantic,
            isButton: true,
            hasEnabledState: true,
            isEnabled: false,
          ),
        );
        expect(find.bySemanticsLabel(googleGuide), findsOneWidget);

        // 표시 순서 = 낭독 순서.
        final traversal = <String>[
          for (final node in tester.semantics.simulatedAccessibilityTraversal())
            node.label,
        ];
        final expectedOrder = <String>[
          l10n.withdrawalDisconnectIntro,
          facebookRow,
          kakaoRow,
          kakaoSkip,
          kakaoRetry,
          googleRow,
          googleGuide,
          appleRow,
          appleSkip,
          naverRow,
          lineRow,
          l10n.withdrawalDisconnectFinalHint,
          l10n.withdrawalConfirmActionSemantic,
        ];
        final indices = <int>[
          for (final value in expectedOrder) traversal.indexOf(value),
        ];
        expect(indices, isNot(contains(-1)), reason: '$traversal');
        final sorted = <int>[...indices]..sort();
        expect(indices, sorted, reason: '$traversal');
        handle.dispose();
      },
    );

    testWidgets('WS10: 해제 중 · 삭제 중 canPop false · 그 외 true', (tester) async {
      _useView(tester);
      final fakes = _Fakes();
      final settingsRepo = _MockSettingsRepository();
      final deletion = Completer<void>();
      when(
        settingsRepo.requestAccountDeletion,
      ).thenAnswer((_) => deletion.future);
      await _pumpScreen(
        tester,
        providerIds: <String>['kakao'],
        fakes: fakes,
        settingsRepo: settingsRepo,
      );
      expect(_canPop(tester), isFalse);

      fakes.kakao.calls.last.complete(const DisconnectDone());
      await tester.pumpAndSettle();
      expect(_canPop(tester), isTrue);

      await tester.tap(_finalButtonFinder());
      await tester.pump();
      expect(_canPop(tester), isFalse);
      expect(_finalButton(tester).onPressed, isNull);
      expect(
        find.descendant(
          of: find.byType(WithdrawalDisconnectScreen),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );

      deletion.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets(
      'WS11: 5분 창 (b) — 카카오만 · 재인증 push(reauth=1) → pop(true) → 카카오 재실행 · 끝나기 전 삭제 증가 0',
      (tester) async {
        _useView(tester);
        final fakes = _Fakes();
        final visits = _LoginVisits();
        final deletion = _countingRepo(<Object?>[
          const ReauthenticationRequiredException(),
        ]);
        await _pumpScreen(
          tester,
          providerIds: <String>['kakao'],
          fakes: fakes,
          settingsRepo: deletion.repo,
          visits: visits,
        );
        final l10n = await AppLocalizations.delegate.load(const Locale('ko'));
        fakes.kakao.calls.last.complete(const DisconnectDone());
        await tester.pumpAndSettle();

        await tester.tap(_finalButtonFinder());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(deletion.count[0], 1);
        expect(
          findKeepHangulWordsText(l10n.withdrawalReauthRequired),
          findsOneWidget,
        );
        expect(visits.locations, hasLength(1));
        expect(visits.locations.single, contains('reauth=1'));

        await tester.tap(find.text('reauth-ok'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 734));
        expect(fakes.kakao.calls.length, 2);
        expect(
          _inRow(
            AccountProvider.kakao,
            findKeepHangulWordsText(l10n.withdrawalDisconnectStatusWorking),
          ),
          findsOneWidget,
        );
        expect(_finalButton(tester).onPressed, isNull);
        expect(deletion.count[0], 1);

        fakes.kakao.calls.last.complete(const DisconnectDone());
        await tester.pumpAndSettle();
        expect(_finalButton(tester).onPressed, isNotNull);
        // 재인증 안내 SnackBar 가 「탈퇴」 를 가리지 않게 걷어 낸다.
        ScaffoldMessenger.of(
          tester.element(find.byType(WithdrawalDisconnectScreen)),
        ).removeCurrentSnackBar();
        await tester.pumpAndSettle();
        await tester.tap(_finalButtonFinder());
        await tester.pump();
        expect(deletion.count[0], 2);
      },
    );

    testWidgets(
      'WS12: 일시 오류 → withdrawalFailureTransient · 기타 → withdrawalFailure · 화면 유지',
      (tester) async {
        _useView(tester);
        final fakes = _Fakes();
        final deletion = _countingRepo(<Object?>[
          const NoInternetConnection(),
          const UnknownException(),
        ]);
        await _pumpScreen(
          tester,
          providerIds: <String>['kakao'],
          fakes: fakes,
          settingsRepo: deletion.repo,
        );
        final l10n = await AppLocalizations.delegate.load(const Locale('ko'));
        fakes.kakao.calls.last.complete(const DisconnectDone());
        await tester.pumpAndSettle();

        await tester.tap(_finalButtonFinder());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(
          findKeepHangulWordsText(l10n.withdrawalFailureTransient),
          findsOneWidget,
        );
        expect(find.byType(WithdrawalDisconnectScreen), findsOneWidget);
        expect(_finalButton(tester).onPressed, isNotNull);

        // SnackBar 가 사라진 뒤 다시 누른다.
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        await tester.tap(_finalButtonFinder());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(findKeepHangulWordsText(l10n.withdrawalFailure), findsOneWidget);
        expect(find.byType(WithdrawalDisconnectScreen), findsOneWidget);
        expect(
          _inRow(
            AccountProvider.kakao,
            findKeepHangulWordsText(l10n.withdrawalDisconnectStatusDone),
          ),
          findsOneWidget,
        );
        expect(deletion.count[0], 2);
      },
    );

    testWidgets('WS13: 삭제 성공 → withdrawalSuccess SnackBar', (tester) async {
      _useView(tester);
      final fakes = _Fakes();
      final deletion = _countingRepo();
      await _pumpScreen(
        tester,
        providerIds: <String>['kakao'],
        fakes: fakes,
        settingsRepo: deletion.repo,
      );
      final l10n = await AppLocalizations.delegate.load(const Locale('ko'));
      fakes.kakao.calls.last.complete(const DisconnectDone());
      await tester.pumpAndSettle();

      await tester.tap(_finalButtonFinder());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(findKeepHangulWordsText(l10n.withdrawalSuccess), findsOneWidget);
      expect(deletion.count[0], 1);
    });

    for (final lang in <String>['ko', 'en', 'ja']) {
      testWidgets(
        'WS14: $lang 280 × 800 W5 중간 상태 — overflow 0 · 「탈퇴」 viewport 안',
        (tester) async {
          _useView(tester, size: const Size(280, 800));
          final fakes = _Fakes();
          await _pumpScreen(
            tester,
            providerIds: _w5ProviderIds,
            fakes: fakes,
            settingsRepo: _countingRepo().repo,
            locale: Locale(lang),
          );
          await _reachW5Mid(tester, fakes);

          expect(tester.takeException(), isNull);
          final rect = tester.getRect(_finalButtonFinder());
          expect(rect.bottom, lessThanOrEqualTo(800));
          expect(rect.top, greaterThanOrEqualTo(0));
          expect(
            ProviderScope.containerOf(
              tester.element(find.byType(WithdrawalDisconnectScreen)),
            ).read(withdrawalDisconnectProvider).currentReloginRow?.provider,
            AccountProvider.naver,
          );
        },
      );
    }

    // quick 261011-e6c — 서버 삭제가 끝난 뒤 온보딩에 닿기 전까지 「탈퇴」 는 다시
    // 눌리지 않는다. 뒤로 가기는 진행 오버레이가 덮는 동안만 잠긴다.
    testWidgets('E6C-WD-01: 삭제 성공 + 사후 정리 미완 — 「탈퇴」 비활성 · canPop false · '
        '다시 탭해도 삭제 1회', (tester) async {
      final cleanup = Completer<void>();
      final deletionCount = await _deleteWithKakaoRow(
        tester,
        authRepo: _gatedAuthRepo(cleanup),
      );

      expect(_finalButton(tester).onPressed, isNull);
      expect(_canPop(tester), isFalse);

      await tester.tap(_finalButtonFinder(), warnIfMissed: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(deletionCount[0], 1, reason: '이미 삭제된 계정으로 다시 탈퇴하지 않는다');

      // 정리 — 사후 정리를 끝낸다.
      cleanup.complete();
      await tester.pump();
    });

    testWidgets('E6C-WD-02: 사후 정리 throw 뒤 — 「탈퇴」 여전히 비활성 · canPop true', (
      tester,
    ) async {
      final authRepo = _MockAuthRepository();
      when(
        authRepo.signOutAndResetOnboarding,
      ).thenAnswer((_) async => throw StateError('cleanup failed'));
      final crashlytics = _MockCrashlyticsService();
      // `any<Object>()` 의 자리 값 — 이 파일에는 다른 fallback 등록이 없다.
      registerFallbackValue(Object());
      when(
        () => crashlytics.recordError(
          any<Object>(),
          any<StackTrace?>(),
          reason: any(named: 'reason'),
          fatal: any(named: 'fatal'),
        ),
      ).thenAnswer((_) async {});

      final deletionCount = await _deleteWithKakaoRow(
        tester,
        authRepo: authRepo,
        crashlytics: crashlytics,
      );

      expect(_finalButton(tester).onPressed, isNull);
      expect(
        _canPop(tester),
        isTrue,
        reason: '오버레이가 걷히면 삭제된 계정으로 갇히지 않게 뒤로 가기는 풀린다',
      );
      await tester.tap(_finalButtonFinder(), warnIfMissed: false);
      await tester.pump();
      expect(deletionCount[0], 1);
    });

    testWidgets('E6C-WD-03: 30초 경과(사후 정리 미완) — 「탈퇴」 여전히 비활성 · canPop true', (
      tester,
    ) async {
      final cleanup = Completer<void>();
      final deletionCount = await _deleteWithKakaoRow(
        tester,
        authRepo: _gatedAuthRepo(cleanup),
      );
      expect(_canPop(tester), isFalse, reason: '상한 전에는 잠겨 있다');

      await tester.pump(const Duration(seconds: 30));
      await tester.pump();

      expect(_finalButton(tester).onPressed, isNull);
      expect(_canPop(tester), isTrue);
      await tester.tap(_finalButtonFinder(), warnIfMissed: false);
      await tester.pump();
      expect(deletionCount[0], 1);

      // 정리 — 사후 정리를 끝낸다.
      cleanup.complete();
      await tester.pump();
    });

    testWidgets('WS15: 사용자 트리거 진행 중 — 다른 행 버튼 · 「탈퇴」 비활성', (tester) async {
      _useView(tester);
      final fakes = _Fakes();
      await _pumpScreen(
        tester,
        providerIds: <String>['kakao', 'google.com'],
        fakes: fakes,
        settingsRepo: _countingRepo().repo,
      );
      final l10n = await AppLocalizations.delegate.load(const Locale('ko'));
      fakes.kakao.calls.last.complete(
        const DisconnectFailed(ServiceUnavailable()),
      );
      await tester.pump();

      await tester.tap(find.byType(SocialButton));
      await tester.pump();
      expect(fakes.google.calls.length, 1);
      for (final text in <String>[
        l10n.withdrawalDisconnectSkip,
        l10n.commonRetry,
      ]) {
        final button = tester.widget<TextButton>(
          _inRow(
            AccountProvider.kakao,
            find.ancestor(
              of: findKeepHangulWordsText(text),
              matching: find.byType(TextButton),
            ),
          ),
        );
        expect(button.onPressed, isNull, reason: text);
      }
      expect(_finalButton(tester).onPressed, isNull);

      fakes.google.calls.last.complete(const DisconnectDone());
      await tester.pump();
      final retry = tester.widget<TextButton>(
        _inRow(
          AccountProvider.kakao,
          find.ancestor(
            of: findKeepHangulWordsText(l10n.commonRetry),
            matching: find.byType(TextButton),
          ),
        ),
      );
      expect(retry.onPressed, isNotNull);
    });

    testWidgets(
      'WS16: 5분 창 (a) — 「해제됨」 Google 행 재개방 · 재인증 push 0 · Google 로그인 뒤 「탈퇴」 활성',
      (tester) async {
        _useView(tester);
        final fakes = _Fakes();
        final visits = _LoginVisits();
        final deletion = _countingRepo(<Object?>[
          const ReauthenticationRequiredException(),
        ]);
        await _pumpScreen(
          tester,
          providerIds: <String>['kakao', 'google.com'],
          fakes: fakes,
          settingsRepo: deletion.repo,
          visits: visits,
        );
        final l10n = await AppLocalizations.delegate.load(const Locale('ko'));
        fakes.kakao.calls.last.complete(const DisconnectDone());
        await tester.pump();
        await tester.tap(find.byType(SocialButton));
        await tester.pump();
        fakes.google.calls.last.complete(const DisconnectDone());
        await tester.pumpAndSettle();

        await tester.tap(_finalButtonFinder());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(deletion.count[0], 1);
        expect(
          findKeepHangulWordsText(l10n.withdrawalReauthRequired),
          findsOneWidget,
        );
        expect(visits.locations, isEmpty);
        expect(find.byType(WithdrawalDisconnectScreen), findsOneWidget);

        expect(
          _inRow(
            AccountProvider.google,
            findKeepHangulWordsText(l10n.withdrawalDisconnectStatusNeedsSignIn),
          ),
          findsOneWidget,
        );
        expect(
          _inRow(AccountProvider.google, find.byType(SocialButton)),
          findsOneWidget,
        );
        expect(
          _inRow(
            AccountProvider.google,
            find.ancestor(
              of: findKeepHangulWordsText(l10n.withdrawalDisconnectSkip),
              matching: find.byType(TextButton),
            ),
          ),
          findsOneWidget,
        );
        expect(
          _inRow(
            AccountProvider.kakao,
            findKeepHangulWordsText(l10n.withdrawalDisconnectStatusDone),
          ),
          findsOneWidget,
        );
        expect(_finalButton(tester).onPressed, isNull);
        expect(
          findKeepHangulWordsText(l10n.withdrawalDisconnectFinalHint),
          findsOneWidget,
        );

        await tester.tap(find.byType(SocialButton));
        await tester.pump();
        expect(fakes.google.calls.length, 2);
        fakes.google.calls.last.complete(const DisconnectDone());
        await tester.pump();
        await tester.pump(const Duration(seconds: 5));
        expect(_finalButton(tester).onPressed, isNotNull);
        expect(visits.locations, isEmpty);
        expect(deletion.count[0], 1);
      },
    );

    testWidgets('WS17: 5분 창 (b) — 재인증에서 결과 없이 돌아와도 카카오 재실행 · 끝나기 전 삭제 증가 0', (
      tester,
    ) async {
      _useView(tester);
      final fakes = _Fakes();
      final visits = _LoginVisits();
      final deletion = _countingRepo(<Object?>[
        const ReauthenticationRequiredException(),
      ]);
      await _pumpScreen(
        tester,
        providerIds: <String>['kakao'],
        fakes: fakes,
        settingsRepo: deletion.repo,
        visits: visits,
      );
      final l10n = await AppLocalizations.delegate.load(const Locale('ko'));
      fakes.kakao.calls.last.complete(const DisconnectDone());
      await tester.pumpAndSettle();

      await tester.tap(_finalButtonFinder());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        findKeepHangulWordsText(l10n.withdrawalReauthRequired),
        findsOneWidget,
      );
      expect(visits.locations, hasLength(1));

      await tester.tap(find.text('reauth-back'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 734));
      expect(fakes.kakao.calls.length, 2);
      expect(_finalButton(tester).onPressed, isNull);
      expect(deletion.count[0], 1);

      fakes.kakao.calls.last.complete(const DisconnectDone());
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      expect(_finalButton(tester).onPressed, isNotNull);
      expect(deletion.count[0], 1);
    });

    testWidgets(
      'WS18 (review WR-01): 진행 화면 서버 조회 실패 → 재시도 안내 · 이전 화면 복귀 · 삭제 0',
      (tester) async {
        _useView(tester);
        final settingsRepo = _MockSettingsRepository();
        when(settingsRepo.requestAccountDeletion).thenAnswer((_) async {});
        final kakao = _FakeStep(AccountProvider.kakao);
        // 다이얼로그 확인 때는 읽히고, 진행 화면 시작 때는 실패한다.
        final reads = <int>[0];
        await _pumpWithDialogEntry(
          tester,
          providerIds: <String>['kakao'],
          steps: <DisconnectStep>[kakao],
          settingsRepo: settingsRepo,
          serverRead: () async {
            reads[0] += 1;
            if (reads[0] > 1) throw StateError('offline');
            return <String>['kakao'];
          },
        );
        final l10n = await AppLocalizations.delegate.load(const Locale('ko'));

        await tester.tap(find.text('open-dialog'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), '탈퇴');
        await tester.pump();
        await tester.tap(
          find.descendant(
            of: find.byType(WithdrawalConfirmationDialog),
            matching: find.byType(FilledButton),
          ),
        );
        await tester.pumpAndSettle();

        expect(reads[0], 2);
        expect(find.byType(WithdrawalDisconnectScreen), findsNothing);
        expect(find.text('open-dialog'), findsOneWidget);
        expect(
          findKeepHangulWordsText(l10n.withdrawalFailureTransient),
          findsOneWidget,
        );
        expect(kakao.calls, isEmpty);
        verifyNever(settingsRepo.requestAccountDeletion);
      },
    );

    testWidgets('WS19 (review IN-04): 서버가 확정한 행이 0 이면 진행 화면을 닫는다 · 삭제 0', (
      tester,
    ) async {
      _useView(tester);
      final settingsRepo = _MockSettingsRepository();
      when(settingsRepo.requestAccountDeletion).thenAnswer((_) async {});
      final kakao = _FakeStep(AccountProvider.kakao);
      // 다이얼로그 판정 뒤 연결이 사라진 경우 — 진행 화면 시작 때는 행 0.
      final reads = <int>[0];
      await _pumpWithDialogEntry(
        tester,
        providerIds: <String>['kakao'],
        steps: <DisconnectStep>[kakao],
        settingsRepo: settingsRepo,
        serverRead: () async {
          reads[0] += 1;
          return reads[0] > 1 ? <String>['password'] : <String>['kakao'];
        },
      );
      final l10n = await AppLocalizations.delegate.load(const Locale('ko'));

      await tester.tap(find.text('open-dialog'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '탈퇴');
      await tester.pump();
      await tester.tap(
        find.descendant(
          of: find.byType(WithdrawalConfirmationDialog),
          matching: find.byType(FilledButton),
        ),
      );
      await tester.pumpAndSettle();

      expect(reads[0], 2);
      expect(find.byType(WithdrawalDisconnectScreen), findsNothing);
      expect(find.text('open-dialog'), findsOneWidget);
      // 오류가 아니므로 실패 안내는 없다.
      expect(
        findKeepHangulWordsText(l10n.withdrawalFailureTransient),
        findsNothing,
      );
      expect(kakao.calls, isEmpty);
      verifyNever(settingsRepo.requestAccountDeletion);
    });

    group('review IN-02 (iteration 3) — 목록 조회 중 원형 스피너', () {
      /// 목록 조회 스피너 — `commonLoading` 낭독이 붙은 것만 (행 스피너 제외).
      Finder listLoadingSpinner(AppLocalizations l10n) => find.descendant(
        of: find.byType(WithdrawalDisconnectScreen),
        matching: find.byWidgetPredicate(
          (w) =>
              w is CircularProgressIndicator &&
              w.semanticsLabel == l10n.commonLoading,
        ),
      );

      testWidgets('WS20: 조회 중(pending) = 스피너 1개 · commonLoading 으로 낭독된다', (
        tester,
      ) async {
        _useView(tester);
        final fakes = _Fakes();
        final read = Completer<List<String>>();
        await _pumpScreen(
          tester,
          providerIds: _w5ProviderIds,
          fakes: fakes,
          settingsRepo: _countingRepo().repo,
          serverRead: () => read.future,
        );
        // 스피너 생성 뒤 주기 734 ms 지점 (호 모양 · UI-SPEC F1).
        await tester.pump(const Duration(milliseconds: 734));
        final l10n = await AppLocalizations.delegate.load(const Locale('ko'));

        expect(
          find.descendant(
            of: find.byType(WithdrawalDisconnectScreen),
            matching: find.byType(CircularProgressIndicator),
          ),
          findsOneWidget,
        );
        expect(listLoadingSpinner(l10n), findsOneWidget);
        expect(find.bySemanticsLabel(l10n.commonLoading), findsOneWidget);
        // 행은 아직 0 — 소개 문단 · 안내 · 비활성 「탈퇴」 는 그대로다.
        expect(find.byType(SocialButton), findsNothing);
        expect(
          findKeepHangulWordsText(l10n.withdrawalDisconnectIntro),
          findsOneWidget,
        );
        expect(
          findKeepHangulWordsText(l10n.withdrawalDisconnectFinalHint),
          findsOneWidget,
        );
        expect(_finalButton(tester).onPressed, isNull);

        read.complete(<String>['kakao']);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
      });

      testWidgets('WS21: 조회 끝(행 ≥ 1) = 목록 조회 스피너 0 · 행 스피너는 행 안에만', (
        tester,
      ) async {
        _useView(tester);
        final fakes = _Fakes();
        final read = Completer<List<String>>();
        await _pumpScreen(
          tester,
          providerIds: <String>['kakao'],
          fakes: fakes,
          settingsRepo: _countingRepo().repo,
          serverRead: () => read.future,
        );
        final l10n = await AppLocalizations.delegate.load(const Locale('ko'));
        expect(listLoadingSpinner(l10n), findsOneWidget);

        read.complete(<String>['kakao']);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 734));

        // 카카오 행은 해제 중 — 스피너는 행 아이콘 자리 1개뿐이다.
        expect(listLoadingSpinner(l10n), findsNothing);
        expect(find.bySemanticsLabel(l10n.commonLoading), findsNothing);
        expect(
          _inRow(AccountProvider.kakao, find.byType(CircularProgressIndicator)),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(WithdrawalDisconnectScreen),
            matching: find.byType(CircularProgressIndicator),
          ),
          findsOneWidget,
        );

        fakes.kakao.calls.last.complete(const DisconnectDone());
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(WithdrawalDisconnectScreen),
            matching: find.byType(CircularProgressIndicator),
          ),
          findsNothing,
        );
      });

      testWidgets('WS22: 조회 중에도 back 은 막히지 않는다 (canPop true)', (tester) async {
        _useView(tester);
        final fakes = _Fakes();
        final read = Completer<List<String>>();
        await _pumpScreen(
          tester,
          providerIds: _w5ProviderIds,
          fakes: fakes,
          settingsRepo: _countingRepo().repo,
          serverRead: () => read.future,
        );
        final l10n = await AppLocalizations.delegate.load(const Locale('ko'));
        expect(listLoadingSpinner(l10n), findsOneWidget);
        expect(_canPop(tester), isTrue);

        read.complete(<String>['kakao']);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
      });
    });

    testWidgets(
      'T-172-WITHDRAW-02 (Phase 17.2 review WR-01): pop 불가 진행 화면의 _leave() '
      'fallback go(settings) = 홈 · 설정 2장',
      (tester) async {
        _useView(tester);
        // production 처럼 설정을 홈 GoRoute 하위에 둔 트리. 진행 화면은 앞쪽
        // 최상위 route 로 먼저 match 되어 pop 불가 1장으로 뜬다(딥링크 · 라우터
        // 복원 상황) — 그래서 `_leave()` 는 pop 이 아니라 fallback 분기를 탄다.
        final router = await _pumpScreen(
          tester,
          providerIds: <String>['kakao'],
          fakes: _Fakes(),
          settingsRepo: _countingRepo().repo,
          // 진행 화면 시작 때 서버가 확정한 행 = 0 → 리스너가 `_leave()` 호출.
          serverRead: () async => <String>['password'],
          extraRoutes: <RouteBase>[
            GoRoute(
              path: AppRoutes.home,
              builder: (context, state) =>
                  const Scaffold(body: Center(child: Text('home-stub'))),
              routes: [
                GoRoute(
                  path: AppRoutes.settingsSegment,
                  builder: (context, state) => const Scaffold(
                    body: Center(child: Text('settings-stub')),
                  ),
                ),
              ],
            ),
          ],
        );
        await tester.pumpAndSettle();

        expect(
          readMatchedLocations(router.routerDelegate.currentConfiguration),
          <String>[AppRoutes.home, AppRoutes.settings],
          reason:
              '_leave() 의 pop 불가 fallback 은 go(AppRoutes.settings) — 홈 하위 '
              '트리에서 홈 · 설정 2장 (17.2 todo 결정 3)',
        );
        expect(find.byType(WithdrawalDisconnectScreen), findsNothing);
        expect(find.text('settings-stub'), findsOneWidget);
        expect(router.canPop(), isTrue, reason: '설정에서 홈으로 pop 가능');
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Phase 17 D-43 · UI-SPEC (A) 행 4 — App Check 실패 전이 SnackBar', () {
    /// 화면 위 SnackBar 를 애니메이션 없이 지운다 — 이후 새로 뜨는지 본다.
    void clearSnackBars(WidgetTester tester) {
      ScaffoldMessenger.of(
        tester.element(find.byType(WithdrawalDisconnectScreen)),
      ).removeCurrentSnackBar();
    }

    testWidgets(
      'T-17-WD-05 App Check 실패 전이 1회 = SnackBar 1회 · 행 표시 유지 · 재빌드 추가 0 · 재시도 실패 전이에 1회 더',
      (tester) async {
        _useView(tester);
        final fakes = _Fakes();
        await _pumpScreen(
          tester,
          providerIds: <String>['kakao', 'facebook.com'],
          fakes: fakes,
          settingsRepo: _countingRepo().repo,
        );
        final l10n = await AppLocalizations.delegate.load(const Locale('ko'));
        expect(find.byType(SnackBar), findsNothing);

        // 진행 → App Check 실패 전이.
        fakes.kakao.calls.last.complete(
          const DisconnectFailed(AppCheckFailedException()),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.byType(SnackBar), findsOneWidget);
        expect(
          findKeepHangulWordsText(l10n.errorAppCheckFailed),
          findsOneWidget,
        );
        // 행 표시 = 「해제하지 못했습니다」 + 재시도 (기존 그대로).
        expect(
          _inRow(
            AccountProvider.kakao,
            findKeepHangulWordsText(l10n.withdrawalDisconnectStatusFailed),
          ),
          findsOneWidget,
        );
        final retry = _inRow(
          AccountProvider.kakao,
          find.ancestor(
            of: findKeepHangulWordsText(l10n.commonRetry),
            matching: find.byType(TextButton),
          ),
        );
        expect(retry, findsOneWidget);

        // 같은 실패 상태 — 다른 행 상태 변화 · 강제 재빌드에도 추가 0.
        clearSnackBars(tester);
        await tester.pump();
        expect(find.byType(SnackBar), findsNothing);
        fakes.facebook.calls.last.complete(const DisconnectDone());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        tester
            .element(find.byType(WithdrawalDisconnectScreen))
            .markNeedsBuild();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(SnackBar), findsNothing);
        expect(findKeepHangulWordsText(l10n.errorAppCheckFailed), findsNothing);

        // 재시도 → 다시 App Check 실패 전이 → SnackBar 1회 더 (누적 2).
        await tester.ensureVisible(retry);
        await tester.tap(retry);
        await tester.pump();
        expect(fakes.kakao.calls.length, 2);
        expect(find.byType(SnackBar), findsNothing);
        fakes.kakao.calls.last.complete(
          const DisconnectFailed(AppCheckFailedException()),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(SnackBar), findsOneWidget);
        expect(
          findKeepHangulWordsText(l10n.errorAppCheckFailed),
          findsOneWidget,
        );
        expect(findKeepHangulWordsText('login-stub'), findsNothing);
      },
    );

    testWidgets('T-17-WD-05 ServiceUnavailable 실패 전이 → SnackBar 0 (기존 동작)', (
      tester,
    ) async {
      _useView(tester);
      final fakes = _Fakes();
      await _pumpScreen(
        tester,
        providerIds: <String>['kakao'],
        fakes: fakes,
        settingsRepo: _countingRepo().repo,
      );
      final l10n = await AppLocalizations.delegate.load(const Locale('ko'));

      fakes.kakao.calls.last.complete(
        const DisconnectFailed(ServiceUnavailable()),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(SnackBar), findsNothing);
      expect(
        _inRow(
          AccountProvider.kakao,
          findKeepHangulWordsText(l10n.withdrawalDisconnectStatusFailed),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'T-17-WD-06 ja 280 × 800 — errorAppCheckFailed SnackBar 무절단 · overflow 0',
      (tester) async {
        _useView(tester, size: const Size(280, 800));
        final fakes = _Fakes();
        await _pumpScreen(
          tester,
          providerIds: <String>['kakao'],
          fakes: fakes,
          settingsRepo: _countingRepo().repo,
          locale: const Locale('ja'),
        );
        final l10n = await AppLocalizations.delegate.load(const Locale('ja'));

        fakes.kakao.calls.last.complete(
          const DisconnectFailed(AppCheckFailedException()),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(tester.takeException(), isNull);
        final content = find.descendant(
          of: find.byType(SnackBar),
          matching: find.text(l10n.errorAppCheckFailed),
        );
        expect(content, findsOneWidget);
        final text = tester.widget<Text>(content);
        // 잘림 없이 높이가 늘어난다 — 줄 수 제한 · ellipsis 0.
        expect(text.maxLines, isNull);
        expect(text.overflow, isNot(TextOverflow.ellipsis));
        final rect = tester.getRect(find.byType(SnackBar));
        expect(rect.top, greaterThanOrEqualTo(0));
        expect(rect.bottom, lessThanOrEqualTo(800));
      },
    );
  });

  group('큰 글자 · 좁은 화면의 소셜 버튼 라벨', () {
    for (final locale in kBrandScaleLocales) {
      testWidgets('T-177-SCALE-06 (${locale.languageCode}): 글자 배율 2.0 · 폭 280 '
          '에서 탈퇴 진행 화면의 재로그인 버튼 라벨만 상한에서 멈춘다', (tester) async {
        applyLargeTextNarrowView(tester);

        // 6종을 모두 가진 계정 — 첫 재로그인 행(Google)에 브랜드 버튼이 뜬다.
        final button = find.byType(SocialButton);
        final list = find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        );
        final errors = await collectBrandScaleErrors(() async {
          await _pumpScreen(
            tester,
            providerIds: _w5ProviderIds,
            fakes: _Fakes(),
            settingsRepo: _countingRepo().repo,
            locale: locale,
          );
          // 서버 행이 진행 중이라 스피너가 돈다 — settle 을 기다리지 않는다.
          // 큰 글자에서는 행이 길어져 재로그인 행이 목록 아래로 밀리고, 목록은
          // 보이는 근처의 행만 만든다. 목록 끝까지 내려 모든 행을 한 번씩
          // 그린 다음, 버튼이 있는 행으로 돌아와 잰다.
          await tester.scrollUntilVisible(button, 100, scrollable: list);
          await tester.drag(list, const Offset(0, -5000));
          await tester.pump();
          await tester.scrollUntilVisible(button, -100, scrollable: list);
          await tester.ensureVisible(button);
          await tester.pump();
        });

        expect(button.hitTestable(), findsOneWidget);
        expectBrandButtonLabelsCapped(
          tester,
          errors,
          surface: 'withdrawal',
          locale: locale,
          minButtons: 1,
        );
      });
    }
  });
}
