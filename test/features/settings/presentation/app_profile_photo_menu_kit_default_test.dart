// 사진 메뉴 앞 자리의 킷 판을 보는 유지보수자 전용 시험 — 받은 앱이 사용자 파일을
// 채우면 1YG-KIT-01 은 실패하는 것이 맞으므로 유지보수자 트리에서만 돈다.
import 'package:flutter/widgets.dart';
import 'package:flutter_starter_kit/features/settings/presentation/app_profile_photo_menu.dart';
import 'package:flutter_starter_kit/features/settings/presentation/app_profile_photo_menu_slot.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart'
    show ProviderListenable;

import '../../../helpers/planning_docs.dart';
import '../../../helpers/source_text.dart';

/// 자리 파일들이 있는 폴더.
const _directory = 'lib/features/settings/presentation';

/// 사용자 파일 경로.
const _userFilePath = '$_directory/app_profile_photo_menu.dart';

/// 킷 파일 경로 → 첫 두 줄.
const _kitFileHeads = <String, List<String>>{
  '$_directory/app_profile_photo_menu_slot.dart': <String>[
    '// 프로필 사진 메뉴 앞 자리의 입력 객체 · 함수 꼴 — 킷 파일이다',
    '// (내 함수는 app_profile_photo_menu.dart 에 둔다).',
  ],
  '$_directory/profile_photo_menu_decider.dart': <String>[
    '// 프로필 사진 메뉴를 열지 정하는 함수를 사진 행에 건네는 provider — 킷 파일이다',
    '// (내 함수는 app_profile_photo_menu.dart 에 둔다).',
  ],
};

void main() {
  group(
    '사진 메뉴 앞 자리 — 킷 판',
    () {
      testWidgets('1YG-KIT-01: 킷 판 함수는 아무것도 읽지 않고 곧바로 연다고 답한다', (tester) async {
        var reads = 0;
        // 부를 때마다 셈을 올린 뒤 던지는 가짜 읽기 함수.
        T countingRead<T>(ProviderListenable<T> provider) {
          reads++;
          throw StateError('read is not expected');
        }

        await tester.pumpWidget(const SizedBox.shrink());
        final Object answer = shouldOpenAppProfilePhotoMenu(
          AppProfilePhotoMenuInput(
            context: tester.element(find.byType(SizedBox)),
            read: countingRead,
          ),
        );

        // Future 가 아니라 곧바로 온 bool 이다.
        expect(answer, isTrue);
        expect(reads, 0);
        // 사용자 파일이 다른 일을 하지 않는 한 줄 함수인지 소스로 본다.
        final String code = stripSlashComments(readTrackedFile(_userFilePath));
        expect(
          RegExp(
            r'FutureOr<bool>\s+shouldOpenAppProfilePhotoMenu\(\s*AppProfilePhotoMenuInput\s+input\s*,?\s*\)\s*=>\s*true\s*;',
          ).allMatches(code).length,
          1,
        );
      });

      test('1YG-KIT-02: 자리 파일 셋의 첫 줄이 소유를 밝힌다', () {
        expect(
          readTrackedFile(_userFilePath).split('\n').first,
          '// 프로필 사진 메뉴를 열기 전에 먼저 판정하는 함수 — 내 앱의 파일이다(킷 판은 늘 연다).',
        );
        for (final MapEntry(:key, :value) in _kitFileHeads.entries) {
          expect(readTrackedFile(key).split('\n').take(2).toList(), value);
        }
      });
    },
    // 받은 앱이 채우는 사용자 파일을 보는 킷 시험이라 유지보수자 트리에서만
    // 본다(testWidgets 의 skip 은 bool 이라 group 에 건다).
    skip: skipUnlessMaintainerTree(),
  );
}
