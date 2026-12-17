// callable 실패가 오프라인 모양인지 가르는 판정 — 킷의 callable 오류 매퍼와 앱의 callable 코드가 함께 쓴다.
import 'package:cloud_functions/cloud_functions.dart'
    show FirebaseFunctionsException;

/// callable 실패 [e] 가 오프라인(연결 없음 · 시간 초과) 모양인지 판정한다.
///
/// 참인 모양은 셋이고, message 는 보지 않는다(기기 언어로 바뀌는 값이다).
/// - `'unavailable'` — Android 플러그인이 전송 실패(IOException)를 넘기는 모양.
/// - `'deadline-exceeded'` — 시간 초과(두 플랫폼).
/// - `'unknown'` 이면서 `details == null` — iOS 가 오프라인 전송 실패를 넘기는
///   모양. cloud_functions 6.5.0 의 iOS 플러그인(`FirebaseFunctionsPlugin.swift`
///   의 `createFlutterError`)은 `com.firebase.functions` 도메인 밖 오류(연결
///   없음 · ID 토큰 갱신 실패 등)를 code `'unknown'` · details 없음으로 넘긴다.
///   cloud_functions 6.5.0 의 Android 플러그인(`FlutterFirebaseFunctionsPlugin.kt`
///   의 `getExceptionDetails`)도 원인이 Functions 오류가 아닌 실패를 code
///   `'unknown'` · details 없음으로 넘긴다.
///
/// 이 모양에는 드물게 오프라인이 아닌 실패(TLS · 응답 직렬화 오류)도 섞이고,
/// 함수가 `HttpsError` 를 code `unknown` 으로 details 없이 던져도 참이다 — 그래도
/// 연결을 확인하라는 안내가 서비스 장애 안내보다 맞다고 보고 두 플랫폼에 같은
/// 판정을 쓴다.
///
/// 호출하는 쪽은 서버 거부(`details.reason`)와 `classifyAppCheckRejection` 을
/// 먼저 본 뒤 이 판정을 쓴다 — `'unavailable'` 은 details 가 있어도 참이라,
/// 서버가 `unavailable` 에 reason 을 실어 보내는 거부는 이 판정 앞에서 가른다.
///
/// `cloud_functions` 를 올릴 때는 iOS 플러그인의 `createFlutterError` 를 다시
/// 읽는다 — 그 매핑이 오프라인 오류에 details 를 싣는 쪽으로 바뀌면 이 판정은
/// iOS 오프라인을 놓친다. 킷 시험은 Dart 쪽 예외 모양만 만들어 그 변화를 보지
/// 못한다.
bool isOfflineCallableFailure(FirebaseFunctionsException e) => switch (e.code) {
  'unavailable' || 'deadline-exceeded' => true,
  'unknown' => e.details == null,
  _ => false,
};
