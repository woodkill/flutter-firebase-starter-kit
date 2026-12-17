// 약관 버전을 올린 앱의 온보딩 재동의 화면 시험.
//
// 진짜 `TermsNotifier` 와 mock Firestore 로, 지금 버전(N =
// `TermsNotifier.currentVersion`)으로 동의한 정식 사용자가 버전을 올린 앱(N + 1 —
// `termsVersionProvider` override)에서 필수 확인 행까지 다시 체크해야 진행하고,
// 재동의가 올린 버전으로 Firestore 에 기록되는지 본다. 사용자 파일의 약관 버전을
// 올린 트리에서도 그대로 통과한다.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter_kit/core/analytics/analytics_service.dart';
import 'package:flutter_starter_kit/core/crashlytics/crashlytics_service.dart';
import 'package:flutter_starter_kit/core/providers/firebase_providers.dart';
import 'package:flutter_starter_kit/core/router/app_routes.dart';
import 'package:flutter_starter_kit/core/theme/app_theme.dart';
import 'package:flutter_starter_kit/features/auth/data/auth_repository.dart';
import 'package:flutter_starter_kit/features/onboarding/presentation/app_terms_confirmation_slot.dart';
import 'package:flutter_starter_kit/features/onboarding/presentation/onboarding_screen.dart';
import 'package:flutter_starter_kit/features/terms/presentation/terms_notifier.dart';
import 'package:flutter_starter_kit/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/keep_hangul_words_finder.dart';
import '../../helpers/terms_tile_finder.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockAnalyticsService extends Mock implements AnalyticsService {
  @override
  bool get isEnabled => false;
}

class _MockCrashlytics extends Mock implements CrashlyticsService {}

class _MockFirebaseAuth extends Mock implements fb.FirebaseAuth {}

class _MockFbUser extends Mock implements fb.User {}

class _MockFirestore extends Mock implements FirebaseFirestore {}

// cloud_firestore 의 sealed 타입을 mocktail mock 으로 대신하는 시험 전용 우회다.
// ignore: subtype_of_sealed_class
class _MockCollection extends Mock
    implements CollectionReference<Map<String, dynamic>> {}

// cloud_firestore 의 sealed 타입을 mocktail mock 으로 대신하는 시험 전용 우회다.
// ignore: subtype_of_sealed_class
class _MockDoc extends Mock
    implements DocumentReference<Map<String, dynamic>> {}

// cloud_firestore 의 sealed 타입을 mocktail mock 으로 대신하는 시험 전용 우회다.
// ignore: subtype_of_sealed_class
class _MockSnapshot extends Mock
    implements DocumentSnapshot<Map<String, dynamic>> {}

class _FakeSetOptions extends Fake implements SetOptions {}

/// 정식 사용자 uid.
const _uid = 'A-UID';

/// 확인 행 문구.
const _confirmationLabel = 'Test confirmation A';

/// 확인 행 안내.
const _confirmationHint = 'Test confirmation A is required.';

/// 공통 필수 미동의 문구(en `termsRequiredError`).
const _requiredErrorText = 'Please agree to all required items.';

/// 안내가 있는 확인 행 하나를 돌려주는 builder.
List<AppTermsConfirmation> _buildOneConfirmation(
  AppTermsConfirmationsInput input,
) => const <AppTermsConfirmation>[
  AppTermsConfirmation(
    label: _confirmationLabel,
    missingHint: _confirmationHint,
  ),
];

/// 온보딩 · 홈 두 경로만 둔 router 를 만든다.
GoRouter _buildRouter() => GoRouter(
  initialLocation: AppRoutes.onboarding,
  routes: [
    GoRoute(
      path: AppRoutes.onboarding,
      name: AppRoutes.onboardingName,
      builder: (_, _) => const OnboardingScreen(
        termsConfirmationsBuilder: _buildOneConfirmation,
      ),
    ),
    GoRoute(
      path: AppRoutes.home,
      name: AppRoutes.homeName,
      builder: (_, _) => const Scaffold(body: Text('HOME')),
    ),
  ],
);

/// 문구가 [label] 인 약관 행의 체크박스를 화면 안으로 끌어와 누른다.
Future<void> _tapTermsTile(WidgetTester tester, String label) async {
  final Finder tile = findTermsTileOf(label);
  expect(tile, findsOneWidget, reason: label);
  final Finder checkbox = findTermsTileCheckbox(tile);
  await tester.ensureVisible(checkbox);
  await tester.tap(checkbox);
  await tester.pump();
}

/// 「Get started」 를 화면 안으로 끌어와 누르고 전환이 끝날 때까지 기다린다.
Future<void> _tapGetStarted(WidgetTester tester) async {
  final Finder cta = find.widgetWithText(FilledButton, 'Get started');
  await tester.ensureVisible(cta);
  await tester.tap(cta);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() {
    registerFallbackValue(StackTrace.empty);
    registerFallbackValue(<String, dynamic>{});
    registerFallbackValue(_FakeSetOptions());
  });

  testWidgets('NUU-SCREEN-01: 올린 약관 버전 · 정식 사용자는 필수 확인 행까지 다시 '
      '체크해야 진행하고, 재동의가 올린 버전으로 기록된다', (tester) async {
    const int stored = TermsNotifier.currentVersion;
    const int raised = TermsNotifier.currentVersion + 1;
    SharedPreferences.setMockInitialValues(<String, Object>{});

    final mockRepo = _MockAuthRepository();
    final mockAnalytics = _MockAnalyticsService();
    final mockCrashlytics = _MockCrashlytics();
    final mockAuth = _MockFirebaseAuth();
    final mockUser = _MockFbUser();
    final mockFirestore = _MockFirestore();
    final mockCollection = _MockCollection();
    final mockDoc = _MockDoc();
    final mockSnapshot = _MockSnapshot();

    when(
      () => mockAnalytics.logEvent(any(), parameters: any(named: 'parameters')),
    ).thenAnswer((_) async {});
    when(
      () => mockCrashlytics.recordError(
        any<Object>(),
        any<StackTrace?>(),
        reason: any(named: 'reason'),
        fatal: any(named: 'fatal'),
      ),
    ).thenAnswer((_) async {});
    when(() => mockUser.uid).thenReturn(_uid);
    when(() => mockUser.isAnonymous).thenReturn(false);
    when(() => mockUser.emailVerified).thenReturn(true);
    when(() => mockAuth.currentUser).thenReturn(mockUser);
    when(() => mockFirestore.collection(any())).thenReturn(mockCollection);
    when(() => mockCollection.doc(any())).thenReturn(mockDoc);
    when(mockDoc.get).thenAnswer((_) async => mockSnapshot);
    when(
      () => mockDoc.set(any<Map<String, dynamic>>(), any<SetOptions>()),
    ).thenAnswer((_) async {});
    when(() => mockSnapshot.exists).thenReturn(true);
    when(mockSnapshot.data).thenReturn(<String, dynamic>{
      'termsAccepted': <String, dynamic>{
        'version': stored,
        'service': true,
        'privacy': true,
        'marketing': false,
        'acceptedAt': Timestamp.fromDate(DateTime.utc(2024, 3, 1, 9)),
      },
    });

    final container = ProviderContainer(
      overrides: [
        isFirebaseInitializedProvider.overrideWithValue(true),
        authRepositoryProvider.overrideWithValue(mockRepo),
        analyticsServiceProvider.overrideWithValue(mockAnalytics),
        crashlyticsServiceProvider.overrideWithValue(mockCrashlytics),
        firebaseAuthProvider.overrideWithValue(mockAuth),
        firebaseFirestoreProvider.overrideWithValue(mockFirestore),
        termsVersionProvider.overrideWithValue(raised),
      ],
    );
    addTearDown(container.dispose);

    // 재동의 전제 — 지금 버전 동의는 올린 버전에 미달이라 복원하지 않는다.
    await container.read(termsProvider.notifier).reloadForUser(uid: _uid);
    expect(container.read(termsProvider).acceptance, isNull);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: AppTheme.light(),
          locale: const Locale('en'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: _buildRouter(),
        ),
      ),
    );
    await tester.pump();

    // 마지막 슬라이드로 간다.
    await tester.tap(find.widgetWithText(FilledButton, 'Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Next'));
    await tester.pumpAndSettle();

    final AppLocalizations l10n = AppLocalizations.of(
      tester.element(find.byType(OnboardingScreen)),
    );

    // 이용약관 · 개인정보처리방침만 체크하면 진행하지 않는다.
    await _tapTermsTile(tester, l10n.termsService);
    await _tapTermsTile(tester, l10n.termsPrivacy);
    await _tapGetStarted(tester);
    expect(find.text('HOME'), findsNothing);
    expect(findKeepHangulWordsText(_requiredErrorText), findsOneWidget);
    verifyNever(
      () => mockDoc.set(any<Map<String, dynamic>>(), any<SetOptions>()),
    );

    // 확인 행까지 체크하면 진행하고, 올린 버전으로 다시 기록한다.
    await _tapTermsTile(tester, _confirmationLabel);
    await _tapGetStarted(tester);
    expect(find.text('HOME'), findsOneWidget);

    final List<dynamic> captured = verify(
      () => mockDoc.set(captureAny(), any<SetOptions>()),
    ).captured;
    expect(captured, hasLength(1), reason: 'set 은 한 번이다');
    final terms =
        (captured.single as Map<String, dynamic>)['termsAccepted']
            as Map<String, dynamic>;
    expect(terms['version'], raised);
    expect(terms['marketing'], isFalse);
    verifyNever(mockRepo.signInAnonymously);
  });
}
