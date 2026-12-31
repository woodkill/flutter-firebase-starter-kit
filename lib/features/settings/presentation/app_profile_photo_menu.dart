// 프로필 사진 메뉴를 열기 전에 먼저 판정하는 함수 — 내 앱의 파일이다(킷 판은 늘 연다).
import 'dart:async';

import 'app_profile_photo_menu_slot.dart';

/// 계정 정보 화면의 프로필 사진 행을 누르면 사진 메뉴를 열지 정한다 — 열면 true 다.
///
/// - 킷은 행을 누를 때마다 사진 메뉴를 열기 전에 이 함수를 한 번 부른다.
/// - 킷 판은 늘 연다(늘 true).
/// - false 면 킷은 메뉴를 열지 않고 아무것도 보이지 않는다. 까닭을 알리는 창은 이
///   함수 안에서 `input.context` 로 띄우고, 창이 닫힌 뒤 답한다.
/// - 답이 올 때까지 행을 다시 눌러도 아무 일이 없다. 함수가 끝나지 않으면 화면을
///   나갔다 들어올 때까지 행이 눌리지 않으므로, 오래 걸릴 수 있는 일에는 시간
///   제한을 둔다.
/// - 이 함수가 던지면 킷은 true 로 답한 것으로 본다. 던진 오류는 오류 타입만
///   오류 보고에 남긴다.
/// - true 여도 그때 계정 정보 화면이 맨 앞이 아니거나(내 창이 아직 떠 있을 때
///   포함) 로그아웃했거나 사진을 바꾸는 중이면 메뉴를 열지 않는다.
/// - 알려 주는 자리이고 쓰기를 막는 장치가 아니다 — 실제로 막으려면
///   `storage.rules` · `firestore.rules` 에 조건을 더한다.
/// - 킷은 이 파일을 고치지 않는다. 킷 시험은 이 함수 대신 시험용 함수를
///   넣는다(`profilePhotoMenuDeciderProvider`).
/// - 안내: `docs/guide.md` 「프로필 사진 바꾸기를 막고 까닭 알리기」.
FutureOr<bool> shouldOpenAppProfilePhotoMenu(AppProfilePhotoMenuInput input) =>
    true;
