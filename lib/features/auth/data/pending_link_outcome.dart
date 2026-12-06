/// 계정 연결 시트 경로 A 의 성공 결과 — 기존 수단 로그인 뒤 충돌 때 받은
/// 자격증명까지 연결했는지 (debug fb-limited-sheet-user-mismatch).
///
/// `AuthRepository.linkPendingNativeCredential` 가 `Result.success` 에 싣는다.
/// 로그인 단계가 실패하면 `Result.failure`, IdP 단계에서 취소하면 `null` 이므로
/// 이 값이 왔다면 로그인은 이미 성립한 것이다.
enum PendingLinkOutcome {
  /// 시트가 지목한 기존 계정으로 로그인했고, 충돌 때 받은 자격증명도 그 계정에
  /// 연결했다.
  linked,

  /// 로그인만 성립했다 — 연결은 건너뛰었거나(로그인한 계정이 시트가 지목한
  /// 계정과 같음을 확인하지 못함) 실패했다. 오류가 아니며, 나머지 수단은 계정
  /// 정보 화면 「계정 연결」 에서 추가한다(경로 B 와 같은 끝).
  signedInOnly,
}
