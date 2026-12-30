// 앱이 보이는 동안 온 푸시를 띄울지 정하는 함수 — 내 앱의 파일이다(킷 판은 모두 띄운다).
import 'app_foreground_notification_slot.dart';

/// 앱이 보이는 동안 온 푸시를 띄울지 정한다 — 띄우면 true 다.
///
/// - 킷은 앱이 화면에 보이는 동안 온, 제목 · 본문이 있는 푸시마다 이 함수를
///   부른다. 앱이 뒤에 있거나 꺼져 있을 때 온 푸시에는 부르지 않는다.
/// - 킷 판은 모두 띄운다(늘 true).
/// - false 면 배너 · 소리 · 배지가 없고 알림 목록에도 남지 않는다.
/// - 기다리는 작업 없이 곧바로 답하고 다른 일을 하지 않는다 — iPhone 은 답이
///   올 때까지 배너를 띄우지 않으므로, 함수가 오래 걸리면 배너가 그만큼 늦는다.
/// - 이 함수가 던지거나 iPhone 에서 답이 1초 안에 오지 않으면 킷은 띄운다. 던진
///   오류는 오류 타입만 오류 보고에 한 번 남긴다.
/// - 킷은 이 파일을 고치지 않는다. 킷 시험은 이 함수 대신 시험용 함수를
///   넣는다(`foregroundNotificationDeciderProvider`).
/// - 안내: `docs/guide.md` 「앱이 보이는 동안 온 알림 가리기」.
bool shouldShowAppForegroundNotification(
  AppForegroundNotificationInput input,
) => true;
