// 킷 판 자리를 보는 유지보수자 전용 시험 — 받은 앱이 사용자 파일을 채우면
// T-40-SLOT-01 은 실패하는 것이 맞으므로 유지보수자 트리에서만 돈다.
import 'package:flutter_starter_kit/features/notifications/application/app_foreground_notification.dart';
import 'package:flutter_starter_kit/features/notifications/application/app_foreground_notification_slot.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart'
    show ProviderListenable;

import '../../../helpers/planning_docs.dart';
import '../../../helpers/source_text.dart';

/// 자리 파일들이 있는 폴더.
const _directory = 'lib/features/notifications/application';

/// 사용자 파일 경로.
const _userFilePath = '$_directory/app_foreground_notification.dart';

/// 입력 객체 · 함수 꼴을 둔 킷 파일 경로.
const _slotFilePath = '$_directory/app_foreground_notification_slot.dart';

/// 통로를 둔 킷 파일 경로.
const _channelFilePath = '$_directory/foreground_notification_channel.dart';

void main() {
  group(
    '앱이 보이는 동안 온 푸시 자리 — 킷 판',
    () {
      test('T-40-SLOT-01: 킷 판 함수는 아무것도 읽지 않고 늘 띄운다', () {
        var reads = 0;
        // 부를 때마다 셈을 올린 뒤 던지는 가짜 읽기 함수.
        T countingRead<T>(ProviderListenable<T> provider) {
          reads++;
          throw StateError('read is not expected');
        }

        for (final data in <Map<String, dynamic>>[
          <String, dynamic>{},
          <String, dynamic>{'route': '/settings'},
          <String, dynamic>{'kind': 'achievement'},
        ]) {
          expect(
            shouldShowAppForegroundNotification(
              AppForegroundNotificationInput(data: data, read: countingRead),
            ),
            isTrue,
          );
        }
        expect(reads, 0);

        final String code = stripSlashComments(readTrackedFile(_userFilePath));
        expect(
          RegExp(
            r'bool\s+shouldShowAppForegroundNotification\(\s*AppForegroundNotificationInput\s+input\s*,?\s*\)\s*=>\s*true\s*;',
          ).allMatches(code).length,
          1,
        );
      });

      test('T-40-SLOT-02: 통로 파일은 형을 적은 provider 로 사용자 파일의 함수를 '
          '묶는다', () {
        final String code = stripSlashComments(
          readTrackedFile(_channelFilePath),
        );
        expect(
          RegExp(
            r'AppForegroundNotificationDecider\s+foregroundNotificationDecider\(\s*Ref\s+ref\s*\)\s*=>\s*shouldShowAppForegroundNotification\s*;',
          ).allMatches(code).length,
          1,
        );
      });

      test('T-40-SLOT-03: 자리 파일 셋의 첫 줄이 소유를 밝힌다', () {
        expect(
          readTrackedFile(_userFilePath).split('\n').first,
          '// 앱이 보이는 동안 온 푸시를 띄울지 정하는 함수 — 내 앱의 파일이다(킷 판은 모두 띄운다).',
        );
        expect(
          readTrackedFile(_slotFilePath).split('\n').take(2).toList(),
          <String>[
            '// 앱이 보이는 동안 온 푸시 자리의 입력 객체 · 함수 꼴 — 킷 파일이다',
            '// (내 함수는 app_foreground_notification.dart 에 둔다).',
          ],
        );
        expect(
          readTrackedFile(_channelFilePath).split('\n').take(2).toList(),
          <String>[
            '// 앱이 보이는 동안 온 푸시를 띄울지 iOS 가 묻는 통로 — 킷 파일이다',
            '// (내 함수는 app_foreground_notification.dart 에 둔다).',
          ],
        );
      });
    },
    // 받은 앱이 채우는 사용자 파일 · 묶는 꼴을 보는 킷 시험이라 유지보수자
    // 트리에서만 본다.
    skip: skipUnlessMaintainerTree(),
  );
}
