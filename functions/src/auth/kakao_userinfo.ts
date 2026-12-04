// Kakao OIDC 사용자 정보(userinfo)로 이메일 인증 여부를 정하는 helper.
//
// 왜: 카카오 ID 토큰 페이로드에는 이메일 인증 여부 claim 이 없다 — 이메일
// 인증 · 유효 여부는 OIDC 사용자 정보 조회 응답의 `email_verified` 에만 있다
// (공식 문서 https://developers.kakao.com/docs/ko/kakaologin/rest-api 의
// 「ID 토큰 페이로드」 · 「OIDC: 사용자 정보 조회」 표). 그래서 서버는 앱이
// 로그인 · 재인증 때 함께 보낸 카카오 액세스 토큰으로 userinfo 를 한 번
// 불러 그 값을 읽는다.
//
// 계약:
// - throw 하지 않는다 — 결과는 언제나 boolean 이다. 확인 실패는 false 이고
//   로그인은 계속된다(인증 메일 게이트를 지날 뿐이다).
// - true 는 다음을 모두 만족할 때뿐이다 — fetch 가 resolve · `resp.ok` ·
//   본문 JSON 파싱 성공 · 본문 `sub` 가 문자열이고 검증한 ID 토큰 `sub` 와
//   같음 · 응답 `email` 이 문자열이고 ID 토큰 `email` 과 같음(정규화 없는
//   문자열 일치) · `email_verified === true`.
// - fetch 는 정확히 1회 · 재시도 0. accessToken 이 없거나 잘못됐으면 0회.
//
// sub 대조 이유: 액세스 토큰은 호출자가 마음대로 넣을 수 있는 값이다. 남의
// 카카오 액세스 토큰을 붙여 그 계정의 「인증됨」 을 빌리는 것을 막으려면,
// userinfo 가 말하는 회원번호가 이 로그인의 ID 토큰 회원번호와 같아야 한다.
//
// email 대조 이유: userinfo 의 `email_verified` 는 같은 응답의 `email` 에
// 대한 값이다. ID 토큰 발급 뒤 카카오계정 이메일이 바뀌면 두 주소가 다를 수
// 있으므로, 주소가 같을 때만 그 인증 여부를 ID 토큰 이메일에 붙인다.
//
// PII: 로그는 `event` · `outcome` · `status` · `code`(err.name)만 싣는다 —
// 액세스 토큰 · userinfo 본문 · email · sub · 닉네임 · err.message 는 싣지
// 않는다.
import * as logger from "firebase-functions/logger";

import {MAX_TOKEN_ARG_LENGTH} from "../shared/require_string_arg";

const KAKAO_USERINFO_URL = "https://kapi.kakao.com/v1/oidc/userinfo";

// 클라이언트 callable timeout 은 10 s 이고 ID 토큰 검증의 JWKS 콜드 fetch
// 가 5 s 까지 걸릴 수 있다. 이 호출은 선택 보강(enrichment)이라 로그인을
// 클라이언트 timeout 밖으로 밀면 안 되므로 Naver(5 s)보다 짧게 둔다.
// `AbortSignal.timeout` 이라 헤더 수신뿐 아니라 `resp.json()` 본문 읽기까지
// 이 안에 끝나야 한다.
const USERINFO_TIMEOUT_MS = 3000;

/** userinfo 판정 결과 — 로그 `outcome` 필드 값. */
export const KAKAO_USERINFO_OUTCOMES = [
  "access_token_absent",
  "access_token_invalid",
  "fetch_failed",
  "http_status",
  "parse_failed",
  "sub_invalid",
  "sub_mismatch",
  "email_mismatch",
  "claim_absent",
  "claim_invalid",
  "verified",
  "unverified",
  "unexpected_error",
] as const;

/** [KAKAO_USERINFO_OUTCOMES] 의 원소 타입. */
export type KakaoUserinfoOutcome = typeof KAKAO_USERINFO_OUTCOMES[number];

// info 로 남기는 outcome — 정상적으로 일어나는 갈래(옛 앱 빌드 · 동의 없음
// · 판정 완료). 나머지는 warn.
const INFO_OUTCOMES: ReadonlySet<KakaoUserinfoOutcome> = new Set([
  "access_token_absent",
  "claim_absent",
  "verified",
  "unverified",
]);

const LOG_EVENT = "kakao_userinfo_email_verified";

/**
 * 판정 결과 한 줄을 남긴다 — PII 없는 필드만.
 *
 * @param {KakaoUserinfoOutcome} outcome 판정 결과.
 * @param {{status: (number|undefined), code: (string|undefined)}} [extra]
 *     `http_status` 의 status · `fetch_failed` / `parse_failed` /
 *     `unexpected_error` 의 err.name.
 */
function logOutcome(
  outcome: KakaoUserinfoOutcome,
  extra: {status?: number; code?: string} = {},
): void {
  const fields = {event: LOG_EVENT, outcome, ...extra};
  if (INFO_OUTCOMES.has(outcome)) {
    logger.info("Kakao userinfo email_verified resolved", fields);
  } else {
    logger.warn("Kakao userinfo email_verified unavailable", fields);
  }
}

/**
 * 값이 JSON 객체(null · 배열 아님)인지 가린다.
 *
 * @param {unknown} value 검사할 값.
 * @return {boolean} plain 객체이면 true.
 */
function isJsonObject(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

/**
 * 에러를 PII 없는 짧은 코드로 줄인다 — err.name 만.
 *
 * @param {unknown} err 잡힌 값.
 * @return {string} err.name 또는 `"unknown"`.
 */
function errorName(err: unknown): string {
  return err instanceof Error ? err.name : "unknown";
}

/**
 * 판정 본체 — 위 파일 머리 주석의 순서대로 결과를 정한다.
 *
 * @param {{accessToken: unknown, expectedSub: string, expectedEmail: string}}
 *     input 신뢰할 수 없는 callable accessToken 과 검증한 ID 토큰 sub ·
 *     email.
 * @return {Promise<boolean>} 인증된 이메일이면 true.
 */
async function resolveOrThrow(input: {
  accessToken: unknown;
  expectedSub: string;
  expectedEmail: string;
}): Promise<boolean> {
  const {accessToken, expectedSub, expectedEmail} = input;

  // (a) 옛 앱 빌드는 accessToken 을 보내지 않는다.
  if (accessToken === undefined || accessToken === null) {
    logOutcome("access_token_absent");
    return false;
  }
  // (b) 선택 칸이라 잘못된 값은 invalid-argument 대신 없는 값으로 다룬다.
  if (
    typeof accessToken !== "string" ||
    accessToken.length === 0 ||
    accessToken.length > MAX_TOKEN_ARG_LENGTH ||
    // HTTP 헤더 forbidden chars (CRLF / NUL) — Authorization 헤더 injection
    // 을 막는다. Naver callable 과 같은 정규식.
    // eslint-disable-next-line no-control-regex -- 의도된 CRLF/NUL 헤더 필터
    /[\r\n\x00]/.test(accessToken)
  ) {
    logOutcome("access_token_invalid");
    return false;
  }

  // (c) fetch 1회 · 재시도 0.
  let resp: Response;
  try {
    resp = await fetch(KAKAO_USERINFO_URL, {
      method: "GET",
      headers: {Authorization: `Bearer ${accessToken}`},
      signal: AbortSignal.timeout(USERINFO_TIMEOUT_MS),
    });
  } catch (err: unknown) {
    logOutcome("fetch_failed", {code: errorName(err)});
    return false;
  }

  // (d) 401(만료 · 무효 토큰) · 5xx 등 — status 만 남긴다.
  if (!resp.ok) {
    logOutcome("http_status", {status: resp.status});
    return false;
  }

  // (e) 본문 읽기 — timeout 은 도달 실패와 같은 갈래로 본다.
  let body: unknown;
  try {
    body = await resp.json();
  } catch (err: unknown) {
    const code = errorName(err);
    logOutcome(code === "TimeoutError" ? "fetch_failed" : "parse_failed", {
      code,
    });
    return false;
  }

  // (f) 본문이 객체가 아니거나 sub 가 문자열이 아님.
  if (!isJsonObject(body) || typeof body.sub !== "string") {
    logOutcome("sub_invalid");
    return false;
  }
  // (g) 남의 액세스 토큰 — 이 로그인의 회원번호와 다르다.
  if (body.sub !== expectedSub) {
    logOutcome("sub_mismatch");
    return false;
  }
  // (h) claim 은 같은 응답의 email 에 대한 값 — ID 토큰 이메일과 다른
  // 주소(없음 · 문자열 아님 포함)의 인증 여부를 옮기지 않는다. 두 주소 모두
  // 로그에 싣지 않는다.
  if (typeof body.email !== "string" || body.email !== expectedEmail) {
    logOutcome("email_mismatch");
    return false;
  }

  const claim = body.email_verified;
  // (i) 이메일 동의가 없으면 claim 이 없다.
  if (claim === undefined) {
    logOutcome("claim_absent");
    return false;
  }
  // (j) boolean 이 아닌 값("true" · 1 · null)은 인증 근거로 쓰지 않는다.
  if (typeof claim !== "boolean") {
    logOutcome("claim_invalid");
    return false;
  }
  // (k) 엄격 true 만 인증됨.
  if (claim === true) {
    logOutcome("verified");
    return true;
  }
  logOutcome("unverified");
  return false;
}

/**
 * 카카오 OIDC 사용자 정보로 이메일 인증 여부를 정한다 (never-throw).
 *
 * `GET https://kapi.kakao.com/v1/oidc/userinfo` 를 앱이 보낸 액세스 토큰으로
 * 정확히 1회 부르고(재시도 0 · 3 s), 응답 `sub` 가 [expectedSub] 와 같고
 * 응답 `email` 이 [expectedEmail] 과 정확히 같으며(정규화 없음)
 * `email_verified === true` 일 때만 true 를 돌려준다. accessToken 이 없거나
 * 잘못됐으면 fetch 없이 false 다. 그 밖 모든 실패(HTTP 오류 · timeout ·
 * 파싱 실패 · 예기치 못한 throw)도 false 이고 throw 하지 않는다 — 호출자는
 * 로그인을 그대로 이어 간다.
 *
 * 결과마다 `kakao_userinfo_email_verified` 이벤트 로그 한 줄을 남긴다
 * (`outcome` · `status` · `code` 만 — 토큰 · 본문 · email · sub 금지).
 *
 * @param {{accessToken: unknown, expectedSub: string, expectedEmail: string}}
 *     input `request.data?.accessToken`(신뢰할 수 없는 선택 칸)과 검증을
 *     마친 카카오 ID 토큰의 `sub` · `email`.
 * @return {Promise<boolean>} 카카오가 인증했다고 알려 준 이메일이면 true.
 */
export async function resolveKakaoEmailVerified(input: {
  accessToken: unknown;
  expectedSub: string;
  expectedEmail: string;
}): Promise<boolean> {
  try {
    return await resolveOrThrow(input);
  } catch (err: unknown) {
    // 구조로 never-throw 를 보장한다 — 예: fetch mock · 런타임이 Response
    // 아닌 값을 돌려준 경우.
    logOutcome("unexpected_error", {code: errorName(err)});
    return false;
  }
}
