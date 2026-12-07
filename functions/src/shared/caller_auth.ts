// debug reauth-login-auto-merge (2026-09-17) — Custom Token callable caller 판정.
//
// 3 Custom Token provider (kakao / naver / line) 의 로그인 callable 은
// 미인증 · 익명 · 정식 로그인 caller 를 모두 받는다. 익명 caller 는
// `resolveIdentity` 가 미인증 caller 와 같게 다룬다 (새 가입은 사전
// createUser uid · 재로그인은 매핑 uid). 정식 caller 는 자기 계정에 매핑된
// identity 로만 통과한다 (동의 없는 연결 · 프로필 덮어쓰기 차단). 그 판정
// 입력을 이 한 곳에서 만든다.

/**
 * onCall `request.auth` 중 caller 판정에 필요한 부분 shape.
 *
 * firebase-functions v2 `CallableRequest.auth` 는 `{uid, token, rawToken}` 이며
 * `token` 은 검증된 Firebase ID Token (DecodedIdToken) 이다.
 */
type CallerAuthLike = {
  uid: string;
  token?: {firebase?: {sign_in_provider?: string}};
};

/**
 * caller 세션이 익명 로그인인지 판정한다.
 *
 * Firebase ID Token 의 `firebase.sign_in_provider` claim 이 `"anonymous"` 일
 * 때만 `true` 다 (`link_oidc_provider.ts` 의 익명 거부와 같은 claim).
 * claim 이 없거나 다른 값이면 `false` — 호출자는 이를 **비익명** 으로 다뤄
 * 가드를 적용한다 (fail-closed). 미인증 호출(`auth` 부재)은 caller 가 없으므로
 * `false` 를 돌려주며, `callerUid` 도 없어 가드 대상이 아니다.
 *
 * @param {CallerAuthLike | undefined} auth onCall `request.auth`.
 * @return {boolean} 익명 로그인 세션이면 true.
 */
export function isAnonymousCaller(auth: CallerAuthLike | undefined): boolean {
  return auth?.token?.firebase?.sign_in_provider === "anonymous";
}
