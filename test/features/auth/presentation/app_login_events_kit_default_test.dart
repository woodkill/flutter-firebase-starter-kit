// 킷 판 로그인 이벤트 자리를 보는 유지보수자 전용 시험 — adopter 가 사용자 파일을
// 채우면 T-34-SLOT-01 은 실패하는 것이 맞으므로 유지보수자 트리에서만 돈다.
import 'package:flutter_starter_kit/features/auth/presentation/_helpers/app_login_event_dispatch.dart';
import 'package:flutter_starter_kit/features/auth/presentation/app_login_event_slot.dart';
import 'package:flutter_starter_kit/features/auth/presentation/app_login_events.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart'
    show ProviderListenable;

import '../../../helpers/planning_docs.dart';
import '../../../helpers/source_text.dart';

/// 로그인 시트 소스 경로.
const _sheetPath =
    'lib/features/auth/presentation/_widgets/login_prompt_sheet.dart';

/// 로그인 화면 소스 경로.
const _screenPath = 'lib/features/auth/presentation/login_screen.dart';

/// 사용자 파일 경로.
const _userFilePath = 'lib/features/auth/presentation/app_login_events.dart';

/// 킷 파일 경로.
const _kitFilePath = 'lib/features/auth/presentation/app_login_event_slot.dart';

void main() {
  group('로그인 이벤트 자리 — 킷 판', () {
    test(
      'T-34-SLOT-01: 킷 판 handleAppLoginEvent 는 아무것도 읽지 않는 빈 함수다',
      () async {
        var reads = 0;
        // 부를 때마다 셈을 올린 뒤 던지는 가짜 읽기 함수.
        T countingRead<T>(ProviderListenable<T> provider) {
          reads++;
          throw StateError('read is not expected');
        }

        // 사용자 함수를 문장으로 부르지 않고 킷 가드를 거쳐 부른다 — adopter 가
        // 함수를 async 로 바꿔도 이 시험 파일이 버린 Future 린트로 깨지지 않는다.
        dispatchAppLoginEvent(
          handleAppLoginEvent,
          AppLoginEventInput(
            event: const AppLoginEvent(
              kind: AppLoginEventKind.opened,
              surface: AppLoginSurface.loginSheet,
            ),
            read: countingRead,
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(reads, 0);
        final String code = stripSlashComments(readTrackedFile(_userFilePath));
        expect(
          RegExp(
            r'void\s+handleAppLoginEvent\(\s*AppLoginEventInput\s+input\s*\)\s*\{\s*\}',
          ).allMatches(code).length,
          1,
        );
      },
      // adopter 가 채우는 사용자 파일이라 유지보수자 트리에서만 본다.
      skip: skipUnlessMaintainerTree(),
    );

    test(
      'T-34-SLOT-02: 시트 · 화면은 형을 적은 지역 변수로 handleAppLoginEvent 를 '
      '묶는다',
      () {
        final String sheet = stripSlashComments(readTrackedFile(_sheetPath));
        final String screen = stripSlashComments(readTrackedFile(_screenPath));
        final functionBinding = RegExp(
          r'final\s+AppLoginEventHandler\s+\w+\s*=\s*onLoginEvent\s*\?\?\s*handleAppLoginEvent\s*;',
        );
        final widgetBinding = RegExp(
          r'final\s+AppLoginEventHandler\s+\w+\s*=\s*widget\s*\.\s*onLoginEvent\s*\?\?\s*handleAppLoginEvent\s*;',
        );

        expect(functionBinding.allMatches(sheet).length, 1);
        expect(widgetBinding.allMatches(sheet).length, 1);
        expect(widgetBinding.allMatches(screen).length, 1);
      },
      // 사용자 파일 함수와 묶는 꼴을 보는 킷 소스 시험이라 유지보수자 트리에서만 본다.
      skip: skipUnlessMaintainerTree(),
    );

    test(
      'T-34-SLOT-03: 두 자리 파일의 첫 줄이 소유를 밝힌다',
      () {
        expect(
          readTrackedFile(_userFilePath).split('\n').first,
          '// 로그인 시트 · 화면 이벤트를 받는 함수 — 내 앱의 파일이다(킷 판은 빈 함수).',
        );
        expect(
          readTrackedFile(_kitFilePath).split('\n').take(2).toList(),
          <String>[
            '// 로그인 시트 · 화면 이벤트 자리의 값 · 입력 객체 · 함수 꼴 — 킷 파일이다',
            '// (내 함수는 app_login_events.dart 에 둔다).',
          ],
        );
      },
      // adopter 가 사용자 파일 머리를 고칠 수 있어 유지보수자 트리에서만 본다.
      skip: skipUnlessMaintainerTree(),
    );
  });
}
