// 킷 판 막는 화면 자리를 보는 유지보수자 전용 시험 — 받은 앱이 사용자 파일을
// 채우면 T-38-SLOT-01 은 실패하는 것이 맞으므로 유지보수자 트리에서만 돈다.
import 'package:flutter/widgets.dart';
import 'package:flutter_starter_kit/features/app_block/presentation/app_block_screen.dart';
import 'package:flutter_starter_kit/features/app_block/presentation/app_block_slot.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart'
    show ProviderListenable;

import '../../helpers/planning_docs.dart';
import '../../helpers/source_text.dart';

/// 사용자 파일 경로.
const _userFilePath =
    'lib/features/app_block/presentation/app_block_screen.dart';

/// 킷 파일 경로.
const _kitFilePath = 'lib/features/app_block/presentation/app_block_slot.dart';

/// 덮개 소스 경로.
const _overlayPath =
    'lib/features/app_block/presentation/app_block_overlay.dart';

/// 앱 루트 위젯 소스 경로.
const _appPath = 'lib/app.dart';

void main() {
  group(
    '막는 화면 자리 — 킷 판',
    () {
      testWidgets('T-38-SLOT-01: 킷 판 buildAppBlockScreen 은 아무것도 지켜보지 않고 '
          '「없음」 을 돌려준다', (tester) async {
        var watches = 0;
        // 부를 때마다 셈을 올린 뒤 던지는 가짜 지켜보기 함수.
        T countingWatch<T>(ProviderListenable<T> provider) {
          watches++;
          throw StateError('watch is not expected');
        }

        var isCalled = false;
        Widget? screen = const SizedBox.shrink();
        await tester.pumpWidget(
          Builder(
            builder: (context) {
              screen = buildAppBlockScreen(
                AppBlockScreenInput(context: context, watch: countingWatch),
              );
              isCalled = true;
              return const SizedBox.shrink();
            },
          ),
        );

        expect(isCalled, isTrue);
        expect(screen, isNull);
        expect(watches, 0);
        // 함수를 먼저 부르고 소스를 나중에 본다.
        final String code = stripSlashComments(readTrackedFile(_userFilePath));
        expect(
          RegExp(
            r'Widget\?\s+buildAppBlockScreen\(\s*AppBlockScreenInput\s+input\s*\)\s*=>\s*null\s*;',
          ).allMatches(code).length,
          1,
        );
      });

      testWidgets('T-38-SLOT-02: 덮개는 형을 적은 지역 변수로 buildAppBlockScreen 을 묶고 '
          'App 은 주입 인자를 덮개에 넘긴다', (tester) async {
        final String overlay = stripSlashComments(
          readTrackedFile(_overlayPath),
        );
        final String app = stripSlashComments(readTrackedFile(_appPath));

        expect(
          RegExp(
            r'final\s+AppBlockScreenBuilder\s+\w+\s*=\s*widget\s*\.\s*screenBuilder\s*\?\?\s*buildAppBlockScreen\s*;',
          ).allMatches(overlay).length,
          1,
        );
        expect(
          RegExp(
            r'screenBuilder\s*:\s*appBlockScreenBuilder',
          ).allMatches(app).length,
          1,
        );
      });

      testWidgets('T-38-SLOT-03: 자리 파일 셋의 첫 줄이 소유를 밝힌다', (tester) async {
        expect(
          readTrackedFile(_userFilePath).split('\n').first,
          '// 모든 화면 위에 덮을 막는 화면 — 내 앱의 파일이다(킷 판은 막지 않는다).',
        );
        expect(
          readTrackedFile(_kitFilePath).split('\n').take(2).toList(),
          <String>[
            '// 막는 화면 자리의 입력 객체 · 함수 꼴 — 킷 파일이다',
            '// (내 함수는 app_block_screen.dart 에 둔다).',
          ],
        );
        expect(
          readTrackedFile(_overlayPath).split('\n').take(2).toList(),
          <String>[
            '// 막는 화면을 Navigator 위에 덮는 층 — 킷 파일이다',
            '// (내 막는 화면은 app_block_screen.dart 에 둔다).',
          ],
        );
      });
    },
    // 받은 앱이 채우는 사용자 파일 · 묶는 꼴을 보는 킷 시험이라 유지보수자
    // 트리에서만 본다(testWidgets 의 skip 은 bool 이라 group 에 건다).
    skip: skipUnlessMaintainerTree(),
  );
}
