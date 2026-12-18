// 막는 화면 자리의 입력 객체 · 함수 꼴 — 킷 파일이다
// (내 함수는 app_block_screen.dart 에 둔다).
import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart'
    show ProviderListenable;

/// 앱의 provider 를 지켜보는 함수 꼴이다.
///
/// 지켜본 값이 바뀌면 킷이 막는 화면 함수를 그 순간 다시 부른다.
typedef AppBlockProviderWatcher = T Function<T>(ProviderListenable<T> provider);

/// 막는 화면 함수가 받는 값이다.
///
/// 지금은 [context] 와 [watch] 둘이다. 킷이 나중에 더하는 값은 기본값이 있는
/// 선택 인자로 더한다 — 이 객체를 받는 내 함수는 그대로 컴파일된다.
@immutable
class AppBlockScreenInput {
  /// [AppBlockScreenInput] 을 생성한다.
  const AppBlockScreenInput({required this.context, required this.watch});

  /// 덮개 자리의 context — 내 ARB 문구 · 테마를 읽는 데 쓴다.
  final BuildContext context;

  /// 내 provider 를 지켜보는 함수 — `input.watch(myProvider)` 꼴로 쓴다.
  final AppBlockProviderWatcher watch;
}

/// 지금 막을 화면을 돌려주는 함수 꼴이다 — 막지 않으면 null 이다.
typedef AppBlockScreenBuilder = Widget? Function(AppBlockScreenInput input);
