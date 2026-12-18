// 막는 화면 덮개 시험 도구 — 시험용 막는 화면 함수를 넣어 덮개를 그린다.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter_kit/core/crashlytics/crashlytics_service.dart';
import 'package:flutter_starter_kit/core/providers/firebase_providers.dart';
import 'package:flutter_starter_kit/core/theme/app_system_bars.dart';
import 'package:flutter_starter_kit/features/app_block/presentation/app_block_overlay.dart';
import 'package:flutter_starter_kit/features/app_block/presentation/app_block_slot.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/session_ending_overlay.dart';
import 'package:flutter_starter_kit/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// 시험용 막는 화면의 key.
const kBlockScreenKey = ValueKey<String>('block_screen');

/// 아래 앱 첫 화면 버튼의 key.
const kUnderButtonKey = ValueKey<String>('under_button');

/// 아래 앱 첫 화면 입력 칸의 key.
const kUnderFieldKey = ValueKey<String>('under_field');

/// 아래 앱 상세 화면 입력 칸의 key.
const kDetailFieldKey = ValueKey<String>('detail_field');

/// 아래 앱 상세 화면의 대화상자 열기 버튼 key.
const kOpenDialogKey = ValueKey<String>('open_dialog');

/// 아래 앱 상세 화면 State 를 찾는 key.
final GlobalKey<DetailBodyState> detailStateKey = GlobalKey<DetailBodyState>();

/// 시험이 막힘을 켜고 끄는 스위치.
class AppBlockSwitch extends Notifier<bool> {
  @override
  bool build() => false;

  /// 막힘을 [value] 로 바꾼다.
  // 덮개 시험들이 `notifier.set(true)` 꼴로 부르는 이름이라 setter 로 바꾸지 않는다.
  // ignore: use_setters_to_change_properties
  void set(bool value) => state = value;
}

/// [AppBlockSwitch] 의 provider.
final appBlockSwitchProvider = NotifierProvider<AppBlockSwitch, bool>(
  AppBlockSwitch.new,
);

/// 아래 앱 · 막는 화면 버튼을 누른 횟수.
class AppBlockTapCounts {
  /// 아래 앱 버튼을 누른 횟수.
  int under = 0;

  /// 막는 화면 버튼을 누른 횟수.
  int block = 0;
}

/// 시험 한 번의 [AppBlockTapCounts] — 컨테이너마다 새로 만든다.
final appBlockTapCountsProvider = Provider<AppBlockTapCounts>(
  (ref) => AppBlockTapCounts(),
);

/// 스위치가 켜지면 [TestBlockScreen] 을 돌려주는 시험용 막는 화면 함수.
Widget? blockWhenSwitchOn(AppBlockScreenInput input) =>
    input.watch(appBlockSwitchProvider) ? const TestBlockScreen() : null;

/// 시험용 막는 화면 — 글 `BLOCK` 과 버튼 `BLOCK_BUTTON`.
class TestBlockScreen extends ConsumerWidget {
  /// [TestBlockScreen] 을 생성한다.
  const TestBlockScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    key: kBlockScreenKey,
    body: SafeArea(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Text('BLOCK'),
            ElevatedButton(
              onPressed: () => ref.read(appBlockTapCountsProvider).block++,
              child: const Text('BLOCK_BUTTON'),
            ),
          ],
        ),
      ),
    ),
  );
}

/// 스위치가 켜지면 왼쪽 위 구석에 버튼 `BLOCK_BUTTON` 만 둔 막는 화면을 돌려준다.
Widget? cornerBlockWhenSwitchOn(AppBlockScreenInput input) =>
    input.watch(appBlockSwitchProvider)
    ? const Align(
        key: kBlockScreenKey,
        alignment: Alignment.topLeft,
        child: Material(
          type: MaterialType.transparency,
          child: _CornerBlockButton(),
        ),
      )
    : null;

/// 구석 막는 화면의 버튼 — 누르면 막는 화면 탭 수를 올린다.
class _CornerBlockButton extends ConsumerWidget {
  const _CornerBlockButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) => ElevatedButton(
    onPressed: () => ref.read(appBlockTapCountsProvider).block++,
    child: const Text('BLOCK_BUTTON'),
  );
}

/// [point] 의 hit 경로에 막는 화면과 그 자손이 하나도 없음을 단언한다.
void expectBlockScreenPassesHit(WidgetTester tester, Offset point) {
  expect(find.byKey(kBlockScreenKey), findsOneWidget);
  final Set<RenderObject> blockRenderObjects = find
      .descendant(
        of: find.byKey(kBlockScreenKey),
        matching: find.byWidgetPredicate((_) => true),
        matchRoot: true,
      )
      .evaluate()
      .map((element) => element.renderObject)
      .whereType<RenderObject>()
      .toSet();
  final hitTargets = tester
      .hitTestOnBinding(point)
      .path
      .map((entry) => entry.target);
  expect(hitTargets.where(blockRenderObjects.contains), isEmpty);
}

/// 오류 보고 호출을 모으는 가짜 [CrashlyticsService].
class RecordingCrashlytics extends Fake implements CrashlyticsService {
  /// 받은 reason 들.
  final List<String?> reasons = <String?>[];

  /// 받은 오류 객체들.
  final List<Object> errors = <Object>[];

  /// 받은 스택들.
  final List<StackTrace?> stacks = <StackTrace?>[];

  /// 호출된 순간의 scheduler phase 들.
  final List<SchedulerPhase> phases = <SchedulerPhase>[];

  @override
  bool get isEnabled => true;

  @override
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    String? reason,
    bool fatal = false,
  }) async {
    reasons.add(reason);
    errors.add(error);
    stacks.add(stack);
    phases.add(SchedulerBinding.instance.schedulerPhase);
  }
}

/// 아래 앱 첫 화면 — 글 `UNDER_HOME` · 버튼 `UNDER_BUTTON` · 입력 칸.
class UnderHome extends ConsumerWidget {
  /// [UnderHome] 을 생성한다.
  const UnderHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: SafeArea(
      child: Column(
        children: <Widget>[
          const Text('UNDER_HOME'),
          ElevatedButton(
            key: kUnderButtonKey,
            onPressed: () => ref.read(appBlockTapCountsProvider).under++,
            child: const Text('UNDER_BUTTON'),
          ),
          const TextField(key: kUnderFieldKey),
        ],
      ),
    ),
  );
}

/// 아래 앱 상세 화면 — State 가 유지되는지 보는 셈 · 입력 칸 · 대화상자 버튼.
class DetailBody extends ConsumerStatefulWidget {
  /// [DetailBody] 를 생성한다.
  const DetailBody({super.key});

  @override
  ConsumerState<DetailBody> createState() => DetailBodyState();
}

/// [DetailBody] 의 State — 시험이 [count] 와 객체 동일성을 본다.
class DetailBodyState extends ConsumerState<DetailBody> {
  /// `UNDER_INCREMENT` 를 누른 횟수.
  int count = 0;

  void _increment() {
    ref.read(appBlockTapCountsProvider).under++;
    setState(() => count++);
  }

  void _openDialog() {
    ref.read(appBlockTapCountsProvider).under++;
    unawaited(
      showDialog<void>(
        context: context,
        builder: (_) => const AlertDialog(content: Text('UNDER_DIALOG')),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        children: <Widget>[
          const Text('UNDER_DETAIL'),
          Text('count=$count'),
          ElevatedButton(
            onPressed: _increment,
            child: const Text('UNDER_INCREMENT'),
          ),
          const TextField(key: kDetailFieldKey),
          ElevatedButton(
            key: kOpenDialogKey,
            onPressed: _openDialog,
            child: const Text('OPEN_DIALOG'),
          ),
        ],
      ),
    ),
  );
}

/// 아래 앱의 어두운 AppBar 화면 — 상태 표시줄 아이콘을 밝게 둔다.
class DarkBarScreen extends StatelessWidget {
  /// [DarkBarScreen] 을 생성한다.
  const DarkBarScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      backgroundColor: const Color(0xFF000000),
      systemOverlayStyle: SystemUiOverlayStyle.light,
      title: const Text('UNDER_DARK'),
    ),
  );
}

/// [pumpAppBlockHarness] 가 돌려주는 시험 손잡이.
class AppBlockHarness {
  /// [AppBlockHarness] 를 생성한다.
  AppBlockHarness({
    required this.container,
    required this.router,
    required this.crashlytics,
    required this.platformCalls,
  });

  /// 시험의 provider 컨테이너.
  final ProviderContainer container;

  /// 아래 앱의 라우터.
  final GoRouter router;

  /// 오류 보고 호출을 모으는 가짜.
  final RecordingCrashlytics crashlytics;

  /// `SystemChannels.platform` 으로 나간 호출들.
  final List<MethodCall> platformCalls;

  /// 아래 앱 버튼을 누른 횟수.
  int get underTaps => container.read(appBlockTapCountsProvider).under;

  /// 막는 화면 버튼을 누른 횟수.
  int get blockTaps => container.read(appBlockTapCountsProvider).block;

  /// 스위치로 막힘을 켜고 끈다.
  void setBlocked(bool value) =>
      container.read(appBlockSwitchProvider.notifier).set(value);

  /// 엔진에 알린 「프레임워크가 뒤로 가기를 받는지」 값들(순서대로).
  List<Object?> get frameworkHandlesBack => platformCalls
      .where((call) => call.method == 'SystemNavigator.setFrameworkHandlesBack')
      .map((call) => call.arguments)
      .toList();

  /// 앱 밖으로 나가는 호출 수.
  int get systemPops => platformCalls
      .where((call) => call.method == 'SystemNavigator.pop')
      .length;
}

/// 덮개를 production 과 같은 순서로 얹은 시험 앱을 그린다.
///
/// `AppSystemBarsRegion` → [AppBlockOverlay] → [SessionEndingOverlay] →
/// Navigator. 라우터는 `/`([UnderHome]) · `/detail`([DetailBody]) ·
/// `/dark`([DarkBarScreen]) 이다.
Future<AppBlockHarness> pumpAppBlockHarness(
  WidgetTester tester, {
  AppBlockScreenBuilder screenBuilder = blockWhenSwitchOn,
}) async {
  final platformCalls = <MethodCall>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      platformCalls.add(call);
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  final crashlytics = RecordingCrashlytics();
  final container = ProviderContainer(
    overrides: [
      isFirebaseInitializedProvider.overrideWithValue(false),
      crashlyticsServiceProvider.overrideWithValue(crashlytics),
    ],
  );
  addTearDown(container.dispose);
  final router = GoRouter(
    routes: <RouteBase>[
      GoRoute(
        path: '/',
        builder: (_, _) => const UnderHome(),
        routes: <RouteBase>[
          GoRoute(
            path: 'detail',
            builder: (_, _) => DetailBody(key: detailStateKey),
          ),
          GoRoute(path: 'dark', builder: (_, _) => const DarkBarScreen()),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        routerConfig: router,
        builder: (context, child) => AppSystemBarsRegion(
          child: AppBlockOverlay(
            screenBuilder: screenBuilder,
            child: SessionEndingOverlay(child: child!),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return AppBlockHarness(
    container: container,
    router: router,
    crashlytics: crashlytics,
    platformCalls: platformCalls,
  );
}
