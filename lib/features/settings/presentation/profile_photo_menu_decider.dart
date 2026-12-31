// 프로필 사진 메뉴를 열지 정하는 함수를 사진 행에 건네는 provider — 킷 파일이다
// (내 함수는 app_profile_photo_menu.dart 에 둔다).
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'app_profile_photo_menu.dart';
import 'app_profile_photo_menu_slot.dart';

part 'profile_photo_menu_decider.g.dart';

/// 사진 메뉴를 열지 정하는 함수가 던졌을 때의 오류 보고 reason 이다.
const String kProfilePhotoMenuDeciderErrorReason =
    'app_profile_photo_menu_decider';

/// 프로필 사진 메뉴를 열지 정하는 함수를 돌려준다.
///
/// 사용자 파일의 [shouldOpenAppProfilePhotoMenu] 다. 반환형을 적어 묶으므로
/// 사용자 함수의 꼴이 [AppProfilePhotoMenuDecider] 와 어긋나면 이 줄에서 컴파일
/// 오류가 난다. 킷 시험은 이 provider 를 override 해 시험용 함수를 넣는다.
@Riverpod(keepAlive: true)
AppProfilePhotoMenuDecider profilePhotoMenuDecider(Ref ref) =>
    shouldOpenAppProfilePhotoMenu;
