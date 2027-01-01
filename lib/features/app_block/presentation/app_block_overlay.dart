// 막는 화면을 Navigator 위에 덮는 층 — 킷 파일이다
// (내 막는 화면은 app_block_screen.dart 에 둔다).
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderException;
import 'package:material_ui/material_ui.dart';

import '../../../core/crashlytics/crashlytics_service.dart';
import '../../../core/theme/app_system_bars.dart';
import 'app_block_screen.dart';
import 'app_block_slot.dart';

/// 앱이 돌려준 막는 화면을 Navigator 위에 덮는 층이다.
///
/// **늘 같은 [Stack] 을 돌려준다.** [child](Navigator) 는 늘 첫 자리에 있고
/// 막힘이 켜지고 꺼지면 플래그만 바뀐다 — 막힐 때 child 를 트리에서 빼면
/// 풀리는 순간 Navigator 가 다시 만들어져 보던 화면 · 입력이 사라진다.
///
/// - 진행 오버레이(`SessionEndingOverlay`) 바깥에 둔다 — 막는 화면이 늘 맨
///   위다.
/// - 막는 화면은 [Overlay] 하나 · 전용 [ScaffoldMessenger] · 시스템 바 기본
///   값 영역([AppSystemBarsRegion])으로 감싼다.
/// - Android 뒤로 가기는 두 겹으로 막는다. 프레임워크가 받는 뒤로 가기는 앱
///   밖으로 내보내고, 막힌 동안 프레임워크가 뒤로 가기를 받지 않게 엔진에
///   알린다.
/// - 앱 시작 · 백그라운드 복귀 때와 지켜본 값이 바뀔 때 함수를 다시 부른다.
/// - 함수가 던지면 막지 않고 오류 보고에 한 번 기록한다.
class AppBlockOverlay extends ConsumerStatefulWidget {
  /// [child] 위에 막는 화면을 덮는 층을 생성한다.
  const AppBlockOverlay({required this.child, this.screenBuilder, super.key});

  /// 덮개 아래에 그대로 둘 앱 본체 — `MaterialApp.router` 의 Navigator.
  final Widget child;

  /// 막는 화면 함수 — null 이면 사용자 파일의 [buildAppBlockScreen] 이다.
  final AppBlockScreenBuilder? screenBuilder;

  /// 막는 화면 함수가 던졌을 때의 오류 보고 reason.
  static const String screenBuilderErrorReason = 'app_block_screen_builder';

  @override
  ConsumerState<AppBlockOverlay> createState() => _AppBlockOverlayState();
}

class _AppBlockOverlayState extends ConsumerState<AppBlockOverlay>
    with WidgetsBindingObserver {
  late final AppLifecycleListener _lifecycleListener;
  bool _isBlocked = false;
  bool _navigatorCanHandlePop = false;
  bool _hasRecordedFailure = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lifecycleListener = AppLifecycleListener(onResume: _handleResume);
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// 백그라운드에서 돌아오면 막는 화면 함수를 다시 부른다.
  void _handleResume() {
    if (!mounted) return;
    setState(() {});
  }

  /// 막힌 동안 프레임워크가 받은 뒤로 가기는 아래 route 를 닫지 않고 앱 밖으로
  /// 내보낸다.
  @override
  Future<bool> didPopRoute() async {
    if (!_isBlocked) return false;
    unawaited(SystemNavigator.pop());
    return true;
  }

  /// 아래 Navigator 의 뒤로 가기 가능 여부를 기억하고, 막힌 동안에는 그 알림이
  /// 엔진까지 올라가지 않게 삼킨다.
  bool _handleNavigationNotification(NavigationNotification notification) {
    _navigatorCanHandlePop = notification.canHandlePop;
    return _isBlocked;
  }

  /// 막힘이 바뀐 뒤 엔진에 프레임워크가 뒤로 가기를 받을지 다시 알린다.
  void _syncFrameworkHandlesBack() {
    if (!mounted) return;
    NavigationNotification(
      canHandlePop: !_isBlocked && _navigatorCanHandlePop,
    ).dispatch(context);
  }

  /// 막는 화면 함수를 부른다 — 던지면 막지 않는다.
  ///
  /// debug 실행에서는 원인 오류 타입을 콘솔에도 남긴다(메시지는 남기지 않는다).
  Widget? _callScreenBuilder(AppBlockScreenBuilder buildScreen) {
    try {
      return buildScreen(
        AppBlockScreenInput(context: context, watch: ref.watch),
      );
    } on Object catch (error, stack) {
      if (kDebugMode) {
        final (Object cause, _) = _unwrapProviderException(error, stack);
        debugPrint('app_block screen builder failed: ${cause.runtimeType}');
      }
      _recordFailure(error, stack);
      return null;
    }
  }

  /// 막는 화면 함수의 실패를 State 당 한 번, 원인 오류 타입만 기록한다.
  void _recordFailure(Object error, StackTrace stack) {
    if (_hasRecordedFailure) return;
    _hasRecordedFailure = true;
    final (Object cause, StackTrace causeStack) = _unwrapProviderException(
      error,
      stack,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final CrashlyticsService crashlytics = ref.read(
        crashlyticsServiceProvider,
      );
      unawaited(
        crashlytics.recordError(
          StateError('app block screen builder failed: ${cause.runtimeType}'),
          causeStack,
          reason: AppBlockOverlay.screenBuilderErrorReason,
        ),
      );
    });
  }

  /// 지켜본 provider 의 오류는 [ProviderException] 으로(겹으로도) 감싸 오므로
  /// 가장 안쪽 원인과 그 스택을 꺼낸다.
  static (Object, StackTrace) _unwrapProviderException(
    Object error,
    StackTrace stack,
  ) {
    var cause = error;
    var causeStack = stack;
    while (cause is ProviderException) {
      causeStack = cause.stackTrace;
      cause = cause.exception;
    }
    return (cause, causeStack);
  }

  /// 막는 화면 안의 보통 위젯(툴팁 · 텍스트 입력 · 스낵바)이 쓰는 조상을 둔다.
  Widget _wrapScreen(Widget screen) => Overlay.wrap(
    child: ScaffoldMessenger(child: AppSystemBarsRegion(child: screen)),
  );

  @override
  Widget build(BuildContext context) {
    // 형을 적은 지역 변수로 묶는다 — 사용자 파일 함수의 꼴이 typedef 와 어긋나면
    // 이 줄에서 컴파일 오류가 난다.
    final AppBlockScreenBuilder buildScreen =
        widget.screenBuilder ?? buildAppBlockScreen;
    final Widget? screen = _callScreenBuilder(buildScreen);
    final isBlocked = screen != null;
    if (isBlocked != _isBlocked) {
      _isBlocked = isBlocked;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _syncFrameworkHandlesBack(),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        ExcludeFocus(
          excluding: isBlocked,
          child: ExcludeSemantics(
            excluding: isBlocked,
            child: AbsorbPointer(
              absorbing: isBlocked,
              child: NotificationListener<NavigationNotification>(
                onNotification: _handleNavigationNotification,
                child: widget.child,
              ),
            ),
          ),
        ),
        if (screen != null) _wrapScreen(screen),
      ],
    );
  }
}
