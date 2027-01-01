// 막는 화면 덮개 — 실제 App 과 production 라우터 위에서 막는 화면이 어느 화면이든
// 덮고, 풀리면 보던 화면이 그대로 돌아오는지 본다. 사용자 파일의 자리 함수 대신
// 시험용 막는 함수([blockWhenSwitchOn])를 넘긴다.
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_starter_kit/app.dart';
import 'package:flutter_starter_kit/core/auth/auth_strategies_registry.dart';
import 'package:flutter_starter_kit/core/auth/auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/google_auth_strategy.dart';
import 'package:flutter_starter_kit/core/config/splash_config.dart';
import 'package:flutter_starter_kit/core/error/result.dart';
import 'package:flutter_starter_kit/core/providers/firebase_providers.dart';
import 'package:flutter_starter_kit/core/router/app_routes.dart';
import 'package:flutter_starter_kit/features/auth/application/session_ending.dart';
import 'package:flutter_starter_kit/features/auth/data/auth_repository.dart';
import 'package:flutter_starter_kit/features/auth/domain/user.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/auth_in_progress_overlay.dart';
import 'package:flutter_starter_kit/features/auth/presentation/email_signup_screen.dart';
import 'package:flutter_starter_kit/features/auth/presentation/login_screen.dart';
import 'package:flutter_starter_kit/features/auth/presentation/verify_email_screen.dart';
import 'package:flutter_starter_kit/features/home/presentation/home_screen.dart';
import 'package:flutter_starter_kit/features/onboarding/presentation/onboarding_screen.dart';
import 'package:flutter_starter_kit/features/splash/presentation/splash_screen.dart';
import 'package:flutter_starter_kit/features/terms/presentation/terms_detail_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/router_harness.dart';
import '../../helpers/terms_document_fakes.dart';
import 'app_block_harness.dart';

class _MockFirebaseAuth extends Mock implements fb.FirebaseAuth {}

class _MockAuthRepository extends Mock implements AuthRepository {}

/// 로그인 전 화면이 Firebase 없이 그려지도록 덮는 override 들.
///
/// 로그인 화면은 로그인 수단 목록을, 이메일 인증 화면은 사용자 다시 읽기를 부른다.
List<Override> _signedOutScreenOverrides() {
  final repo = _MockAuthRepository();
  when(repo.reloadUser).thenAnswer((_) async => const Result.success(null));
  return <Override>[
    activeStrategiesProvider.overrideWith(
      (ref) => const <AuthStrategy>[GoogleAuthStrategy()],
    ),
    authRepositoryProvider.overrideWithValue(repo),
  ];
}

/// 막힘을 켠 채 실제 [App] 의 첫 프레임만 그린다(스플래시 진행은 시험이 한다).
Future<void> _pumpBlockedFromStart(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  SplashConfig.overrideMinDuration = const Duration(milliseconds: 1);
  addTearDown(() => SplashConfig.overrideMinDuration = null);
  final auth = _MockFirebaseAuth();
  when(auth.authStateChanges).thenAnswer((_) => const Stream<fb.User?>.empty());
  when(auth.userChanges).thenAnswer((_) => const Stream<fb.User?>.empty());
  when(() => auth.currentUser).thenReturn(null);
  final container = ProviderContainer(
    overrides: [
      isFirebaseInitializedProvider.overrideWithValue(false),
      firebaseAuthProvider.overrideWithValue(auth),
      ...kitTermsDocumentOverrides,
    ],
  );
  addTearDown(container.dispose);
  container.read(appBlockSwitchProvider.notifier).set(true);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const App(appBlockScreenBuilder: blockWhenSwitchOn),
    ),
  );
}

void main() {
  group('막는 화면 덮개 — 실제 App', () {
    testWidgets('T-38-APP-01: 막힌 채 시작하면 첫 프레임부터 막는 화면만 눌리고 아래는 홈까지 간다', (
      tester,
    ) async {
      await _pumpBlockedFromStart(tester);

      expect(find.byType(SplashScreen), findsOneWidget);
      expect(find.byType(SplashScreen).hitTestable(), findsNothing);
      expect(find.byKey(kBlockScreenKey).hitTestable(), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(HomeScreen).hitTestable(), findsNothing);
      expect(find.byKey(kBlockScreenKey).hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    final screens = <String, Type>{
      AppRoutes.onboarding: OnboardingScreen,
      AppRoutes.login: LoginScreen,
      AppRoutes.signup: EmailSignupScreen,
      AppRoutes.verifyEmail: VerifyEmailScreen,
      AppRoutes.termsService: TermsDetailScreen,
      AppRoutes.home: HomeScreen,
    };
    for (final MapEntry(key: path, value: screenType) in screens.entries) {
      testWidgets('T-38-APP-02: $path 위에서 막히고 풀리면 그대로다', (tester) async {
        final app = await pumpProductionApp(
          tester,
          appBlockScreenBuilder: blockWhenSwitchOn,
          extraOverrides: _signedOutScreenOverrides(),
        );
        app.router.go(path);
        await tester.pumpAndSettle();
        final screen = find.byType(screenType);
        expect(screen.hitTestable(), findsOneWidget);

        app.container.read(appBlockSwitchProvider.notifier).set(true);
        await tester.pump();
        expect(screen, findsOneWidget);
        expect(screen.hitTestable(), findsNothing);
        expect(find.byKey(kBlockScreenKey).hitTestable(), findsOneWidget);

        app.container.read(appBlockSwitchProvider.notifier).set(false);
        await tester.pump();
        expect(find.byKey(kBlockScreenKey), findsNothing);
        expect(screen.hitTestable(), findsOneWidget);
        expect(app.router.state.matchedLocation, path);
        expect(tester.takeException(), isNull);
      });
    }

    final userStates = <String, User?>{
      '로그인 전': null,
      '둘러보기': User(
        uid: 'guest-38',
        emailVerified: false,
        createdAt: DateTime.utc(2026),
      ),
      '로그인 뒤': User(
        uid: 'member-38',
        email: 'member@example.com',
        emailVerified: true,
        createdAt: DateTime.utc(2026),
        providerIds: const <String>['password'],
      ),
    };
    for (final MapEntry(key: state, value: user) in userStates.entries) {
      testWidgets('T-38-APP-03: $state 상태의 홈 위에서 막히고 풀리면 그대로다', (tester) async {
        final app = await pumpProductionApp(
          tester,
          appBlockScreenBuilder: blockWhenSwitchOn,
          extraOverrides: [
            ..._signedOutScreenOverrides(),
            currentUserProvider.overrideWith((ref) => user),
          ],
        );
        expect(app.container.read(currentUserProvider), user);
        final home = find.byType(HomeScreen);
        expect(home.hitTestable(), findsOneWidget);

        app.container.read(appBlockSwitchProvider.notifier).set(true);
        await tester.pump();
        expect(home, findsOneWidget);
        expect(home.hitTestable(), findsNothing);
        expect(find.byKey(kBlockScreenKey).hitTestable(), findsOneWidget);

        app.container.read(appBlockSwitchProvider.notifier).set(false);
        await tester.pump();
        expect(find.byKey(kBlockScreenKey), findsNothing);
        expect(home.hitTestable(), findsOneWidget);
        expect(app.router.state.matchedLocation, AppRoutes.home);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('T-38-STACK-01: 탈퇴 진행 오버레이 위에서도 막는 화면만 눌린다', (tester) async {
      final app = await pumpProductionApp(
        tester,
        appBlockScreenBuilder: blockWhenSwitchOn,
      );
      app.container
          .read(sessionEndingProvider.notifier)
          .beginWithdrawalCleanup();
      await tester.pump(const Duration(milliseconds: 400));
      // 진행 오버레이의 AbsorbPointer 는 입력을 삼키지만 hit 경로에 자신을 넣지
      // 않는다 — 오버레이를 바로 감싼 Stack 이 hit 경로에 드는지로 본다.
      final progress = find.byType(AuthInProgressOverlay);
      final progressLayer = find
          .ancestor(of: progress, matching: find.byType(Stack))
          .first;
      expect(progressLayer.hitTestable(), findsOneWidget);

      app.container.read(appBlockSwitchProvider.notifier).set(true);
      await tester.pump();
      expect(find.text('BLOCK_BUTTON').hitTestable(), findsOneWidget);
      expect(progress, findsOneWidget);
      expect(progressLayer.hitTestable(), findsNothing);

      app.container.read(appBlockSwitchProvider.notifier).set(false);
      await tester.pump();
      expect(find.byKey(kBlockScreenKey), findsNothing);
      expect(progressLayer.hitTestable(), findsOneWidget);

      // 진행 상한 타이머가 남은 채 끝나지 않게 상한을 넘긴다.
      await tester.pump(const Duration(seconds: 31));
      expect(tester.takeException(), isNull);
    });

    testWidgets('T-38-STACK-02: 아래 대화상자는 막힌 동안 눌리지 않고 풀리면 그대로 눌린다', (
      tester,
    ) async {
      final app = await pumpProductionApp(
        tester,
        appBlockScreenBuilder: blockWhenSwitchOn,
      );
      unawaited(
        showDialog<void>(
          context: tester.element(find.byType(HomeScreen)),
          builder: (_) => const AlertDialog(content: Text('UNDER_DIALOG')),
        ),
      );
      await tester.pumpAndSettle();
      final dialog = find.text('UNDER_DIALOG');
      expect(dialog.hitTestable(), findsOneWidget);

      app.container.read(appBlockSwitchProvider.notifier).set(true);
      await tester.pump();
      expect(dialog, findsOneWidget);
      expect(dialog.hitTestable(), findsNothing);
      expect(find.byKey(kBlockScreenKey).hitTestable(), findsOneWidget);

      app.container.read(appBlockSwitchProvider.notifier).set(false);
      await tester.pump();
      expect(find.byKey(kBlockScreenKey), findsNothing);
      expect(dialog.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
