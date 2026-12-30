// 오류 보고 호출을 모으는 공용 가짜 — 기능 폴더마다 사본을 두지 않는다.
import 'package:flutter/scheduler.dart';
import 'package:flutter_starter_kit/core/crashlytics/crashlytics_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// 오류 보고 호출을 모으는 가짜 [CrashlyticsService].
class RecordingCrashlytics extends Fake implements CrashlyticsService {
  /// 받은 reason 들.
  final List<String?> reasons = <String?>[];

  /// 받은 오류 객체들.
  final List<Object> errors = <Object>[];

  /// 받은 스택들.
  final List<StackTrace?> stacks = <StackTrace?>[];

  /// 받은 fatal 표지들.
  final List<bool> fatals = <bool>[];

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
    fatals.add(fatal);
    phases.add(SchedulerBinding.instance.schedulerPhase);
  }
}
