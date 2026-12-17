/**
 * TermsAcceptanceJson 5-key 계약 sentinel (Phase 16 Plan 16-14 — G-16-A9-1).
 *
 * 서버 수신 타입 `functions/src/shared/terms_acceptance_json.ts` 의 키 집합을
 * 컴파일타임 + 런타임 양쪽에서 고정한다. 3 Custom Token provider
 * (kakao/naver/line) 가 `termsAcceptanceSnapshot` 으로 수신하는 값의
 * 형태가 곧 이 타입이다.
 *
 * **client 짝 (한쪽만 바꾸면 안 된다):**
 * `test/features/auth/data/auth_repository_terms_snapshot_test.dart` 의
 * `_serverContractKeys` 상수. 본 파일의 `CONTRACT_KEYS` 와 항상 동일해야 하며,
 * 어느 한쪽 키 집합을 바꾸면 반대쪽도 반드시 함께 갱신한다.
 *
 * **본 파일은 test 전용이다** — `functions/src/` 변경 0, Cloud Function
 * 재배포를 유발하지 않는다.
 */

import {readFileSync} from "fs";
import {resolve} from "path";

import type {TermsAcceptanceJson} from "../../src/shared/terms_acceptance_json";
import {parseTermsAcceptanceJson} from "../../src/shared/terms_acceptance_json";

/** 서버 계약 키 배열 — client `_serverContractKeys` 와 동일 집합. */
const CONTRACT_KEYS = [
  "version",
  "service",
  "privacy",
  "marketing",
  "acceptedAt",
] as const;

/** [CONTRACT_KEYS] 원소 타입. */
type ContractKey = (typeof CONTRACT_KEYS)[number];

/**
 * `T` 가 `never` 일 때만 `true` 로 평가되는 조건부 타입.
 *
 * 아래 두 할당이 컴파일되면 타입 키 집합과 [CONTRACT_KEYS] 가 양방향으로
 * 일치한다는 뜻이다 (6번째 필드가 생기거나 필드가 사라지면 컴파일 실패).
 */
type IsNever<T> = [T] extends [never] ? true : false;

/** 타입에는 있으나 계약 배열에 없는 키 — 반드시 never. */
const noExtraTypeKey: IsNever<
  Exclude<keyof TermsAcceptanceJson, ContractKey>
> = true;

/** 계약 배열에는 있으나 타입에 없는 키 — 반드시 never. */
const noExtraContractKey: IsNever<
  Exclude<ContractKey, keyof TermsAcceptanceJson>
> = true;

/**
 * 앱이 약관 버전을 정하는 사용자 파일의 경로.
 *
 * `functions/test/shared/` → repo root 는 3단계 위다. 경로가 바뀌면 아래
 * readFileSync 가 즉시 throw 하므로 stale 참조가 조용히 남지 않는다.
 */
const APP_TERMS_VERSION_PATH = resolve(
  __dirname,
  "../../../lib/features/terms/presentation/app_terms_version.dart",
);

describe("TermsAcceptanceJson 5-key 계약", () => {
  it("컴파일타임 양방향 exhaustiveness — 타입 키 집합 == CONTRACT_KEYS", () => {
    // 두 상수가 `true` 로 컴파일된 것 자체가 exhaustiveness 증거다.
    expect(noExtraTypeKey).toBe(true);
    expect(noExtraContractKey).toBe(true);
  });

  it("런타임 계약 키 집합이 정확히 5 키다", () => {
    expect([...CONTRACT_KEYS].sort()).toEqual([
      "acceptedAt",
      "marketing",
      "privacy",
      "service",
      "version",
    ]);
  });
});

/**
 * WR-02 — 런타임 타입가드 `parseTermsAcceptanceJson`.
 *
 * `TermsAcceptanceJson` 은 컴파일타임 타입일 뿐이고 callable arg 는 임의
 * JSON 이므로, mirror 직전 검증이 없으면 (a) 임의 값이 Firestore
 * `users/{uid}.termsAccepted` 에 착지하고 (b) 정수가 아니거나 1 미만인
 * `version` 이 동의 기록으로 남으며 (c) 파싱 불가 `acceptedAt` 하나로
 * `HttpsError('internal')` → 로그인 전체가 실패한다.
 */
describe("parseTermsAcceptanceJson (WR-02)", () => {
  const valid = {
    version: 1,
    service: true,
    privacy: true,
    marketing: false,
    acceptedAt: "2026-09-07T09:00:00.000Z",
  };

  it("정상 5 필드 → 그대로 좁혀진 값을 반환한다", () => {
    expect(parseTermsAcceptanceJson(valid)).toEqual(valid);
  });

  it("여분 키는 제거된다 (Firestore 착지 표면 0)", () => {
    const parsed = parseTermsAcceptanceJson({...valid, evil: "payload"});
    expect(parsed).not.toBeNull();
    expect(Object.keys(parsed as object).sort()).toEqual([
      "acceptedAt",
      "marketing",
      "privacy",
      "service",
      "version",
    ]);
  });

  it.each([
    ["object 아님 (string)", "not-an-object"],
    ["object 아님 (number)", 7],
    ["null", null],
    ["undefined", undefined],
    ["version 문자열", {...valid, version: "1"}],
    ["version 비정수", {...valid, version: 1.5}],
    ["service 문자열", {...valid, service: "yes"}],
    ["privacy 문자열", {...valid, privacy: "yes"}],
    ["marketing 숫자", {...valid, marketing: 1}],
    ["acceptedAt 숫자", {...valid, acceptedAt: 1757236800000}],
    ["acceptedAt 파싱 불가", {...valid, acceptedAt: "not-a-date"}],
    ["필드 누락", {version: 1, service: true}],
    ["version 0", {...valid, version: 0}],
    ["version 음수", {...valid, version: -1}],
    ["service=false (필수 동의 미충족)", {...valid, service: false}],
    ["privacy=false (필수 동의 미충족)", {...valid, privacy: false}],
  ])("%s → null (필드 무시, 로그인은 계속)", (_label, input) => {
    expect(parseTermsAcceptanceJson(input)).toBeNull();
  });

  it("marketing=false 는 선택 동의라 통과한다 (과잉 차단 방지)", () => {
    expect(parseTermsAcceptanceJson({...valid, marketing: false})).toEqual({
      ...valid,
      marketing: false,
    });
  });

  // eslint-disable-next-line max-len
  it("NUU-SRV-01 사용자 파일의 약관 버전과 그보다 1 큰 값이 파서를 통과한다", () => {
    // 앱이 값을 올린 트리에서도 뜻이 남도록 고정값이 아니라 사용자 파일의
    // 선언 줄을 읽는다. `//` 로 시작하는 주석 줄은 뺀다.
    const source = readFileSync(APP_TERMS_VERSION_PATH, "utf8");
    const code = source
      .split("\n")
      .filter((line) => !/^\s*\/\//.test(line))
      .join("\n");
    const matches = [
      ...code.matchAll(/\bconst\s+int\s+appTermsVersion\s*=\s*(\d+)\s*;/g),
    ];
    expect(matches).toHaveLength(1);
    const appVersion = Number(matches[0][1]);
    expect(appVersion).toBeGreaterThanOrEqual(1);

    expect(parseTermsAcceptanceJson({...valid, version: appVersion}))
      .toEqual({...valid, version: appVersion});
    expect(parseTermsAcceptanceJson({...valid, version: appVersion + 1}))
      .toEqual({...valid, version: appVersion + 1});
  });

  it.each([
    ["2", 2],
    ["Number.MAX_SAFE_INTEGER", Number.MAX_SAFE_INTEGER],
  ])("NUU-SRV-02 version %s → 상한 없이 그대로 통과한다", (_label, version) => {
    expect(parseTermsAcceptanceJson({...valid, version}))
      .toEqual({...valid, version});
  });

  it.each([
    ["0", 0],
    ["-1", -1],
    ["1.5", 1.5],
    ["문자열 \"2\"", "2"],
    ["Number.MAX_SAFE_INTEGER + 1", Number.MAX_SAFE_INTEGER + 1],
    ["1e300", 1e300],
    ["Infinity", Infinity],
    ["NaN", NaN],
  ])("NUU-SRV-03 version %s → null (필드 무시, 로그인은 계속)", (_label, version) => {
    expect(parseTermsAcceptanceJson({...valid, version})).toBeNull();
  });
});
