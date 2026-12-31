// 프로필 사진 메뉴 앞 자리의 입력 객체 · 함수 꼴 — 킷 파일이다
// (내 함수는 app_profile_photo_menu.dart 에 둔다).
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart'
    show ProviderListenable;

/// 앱의 provider 를 읽는 함수 꼴이다.
typedef AppProfilePhotoMenuProviderReader =
    T Function<T>(ProviderListenable<T> provider);

/// 프로필 사진 메뉴를 열지 정하는 함수가 받는 값이다.
///
/// 지금은 [context] 와 [read] 둘이다. 킷이 나중에 더하는 값은 기본값이 있는
/// 선택 인자로 더한다 — 이 객체를 받는 내 함수는 그대로 컴파일된다.
@immutable
class AppProfilePhotoMenuInput {
  /// [AppProfilePhotoMenuInput] 을 생성한다.
  const AppProfilePhotoMenuInput({required this.context, required this.read});

  /// 프로필 사진 행의 context — 내 창을 띄우고 내 ARB 문구 · 테마를 읽는 데 쓴다.
  ///
  /// 기다린 뒤에 쓰려면 먼저 `context.mounted` 를 본다 — 기다리는 동안 화면을
  /// 떠났을 수 있다.
  final BuildContext context;

  /// 내 provider 를 읽는 함수 — `input.read(myProvider)` 꼴로 쓴다.
  ///
  /// 기다리는 동안 화면을 떠났어도 읽을 수 있다.
  final AppProfilePhotoMenuProviderReader read;
}

/// 프로필 사진 메뉴를 열지 정하는 함수 꼴이다 — 열면 true 다.
///
/// 곧바로 답하거나(`bool`) 창을 띄우고 기다린 뒤 답한다(`Future<bool>`).
typedef AppProfilePhotoMenuDecider =
    FutureOr<bool> Function(AppProfilePhotoMenuInput input);
