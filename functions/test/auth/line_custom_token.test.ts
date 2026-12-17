/**
 * lineCustomToken onCall 회귀 테스트 (Phase 14 Plan 14-04 Task 1).
 *
 * **Mock 한계 명시 (Phase 14.1 D-14.1-03, memory
 * `feedback_oidc_mock_self_referential` §2):** 본 test 는 mock LINE 서버가
 * helper 의 nonceHashing 가정과 일관되게 동작한다는 self-referential 검증이다.
 * 실 LINE OIDC provider 의 nonce claim embed 동작은 Phase 14.1 D-14.1-02
 * cross-verify (line-sdk-android LineIdToken.java verbatim "the same value as
 * in the authentication request" + line-sdk-ios-swift LoginProcess.swift
 * verbatim `parameters["nonce"] = nonce` raw 직접 할당) 로 확인했으며, 본
 * mock 의 `mockServerEmbedNonce` fixture 가 그 정적 사실을 mirror 한다.
 * 그러나 본 mock 은 실 OIDC provider 의 모든 edge case (clock skew / network
 * failure / token rotation 등) 를 reproduce 하지 않는다. 실 단말 backend tier
 * UAT (.planning/phases/14-line-login/14-HUMAN-UAT.md §A1) 가 진짜 contract
 * 검증.
 *
 * Phase 12 kakao_custom_token.test.ts 직접 mirror — 5 deltas:
 *  1. helper mock = createOidcVerifier (Plan 14-01) — 직접 createRemoteJWKSet
 *     호출 0 (Pitfall 3 sentinel 보존).
 *  2. audience = LINE_CHANNEL_ID (mock value "fake-line-channel-id")
 *  3. algorithms = ES256 (Kakao = RS256)
 *  4. nonceHashing = none (Kakao 와 동일 mode, Phase 14.1 D-14.1-01 정정)
 *  5. provider = "line" (resolveIdentity 인자)
 *
 * Task 1 시나리오 (1-9):
 *  - Test 1: 정상 검증 + Identity Index 신규 등록 + Custom Token 발급
 *  - Test 2: iss mismatch → unauthenticated HttpsError
 *  - Test 3: aud mismatch → unauthenticated HttpsError
 *  - Test 4: exp 만료 → unauthenticated HttpsError
 *  - Test 5: nonce raw mismatch → unauthenticated HttpsError
 *  - Test 6: JWKS fetch 실패 (JWKSNoMatchingKey) → unauthenticated
 *  - Test 7: 익명 호출자 + identity_index 미등록 → 사전 createUser uid 로 새 계정
 *  - Test 8: 미인증 호출자 + identity_index 미등록 → 새 UID 자동 생성
 *  - Test 9: identity_index 기존 매핑 → 그 firebaseUid 재사용
 *
 * Task 2 (별도 commit) — Test 10-14 (conflictKind + PII regression) 추가.
 *
 * jest.mock 호출은 hoist 되므로 src import 보다 먼저 정의되어야 한다.
 */

// firebase-functions/logger mock — read-only export 라 jest.spyOn 미동작.
jest.mock("firebase-functions/logger", () => ({
  info: jest.fn(),
  warn: jest.fn(),
  error: jest.fn(),
  debug: jest.fn(),
  log: jest.fn(),
}));

// secret 주입 — 배포 환경 의존 제거.
jest.mock("firebase-functions/params", () => ({
  defineSecret: () => ({value: () => "fake-line-channel-id"}),
}));

// jose — Phase 14 D-LINE-02 retroactive 후 caller 가 jose.jwtVerify 를 직접
// 호출하지 않는다. errors 클래스만 보존 (PII regression / JWKS fetch error
// 등 jose error 생성 시뮬레이션 케이스용). createRemoteJWKSet stub 은 jose
// 모듈 lazy load 시 SyntaxError 차단용 (moduleNameMapper jose stub 와 동등).
jest.mock("jose", () => {
  /** Mock JOSEError — instanceof 분기 동작용. */
  class JOSEError extends Error {
    code?: string;
    /** @param {string} [message] error message. */
    constructor(message?: string) {
      super(message);
      this.name = "JOSEError";
    }
  }
  /** Mock JWTClaimValidationFailed — JOSEError 서브클래스. */
  class JWTClaimValidationFailed extends JOSEError {
    /** @param {string} [message] error message. */
    constructor(message?: string) {
      super(message);
      this.name = "JWTClaimValidationFailed";
      this.code = "ERR_JWT_CLAIM_VALIDATION_FAILED";
    }
  }
  /** Mock JWTExpired — JOSEError 서브클래스. */
  class JWTExpired extends JOSEError {
    /** @param {string} [message] error message. */
    constructor(message?: string) {
      super(message);
      this.name = "JWTExpired";
      this.code = "ERR_JWT_EXPIRED";
    }
  }
  /** Mock JWKSNoMatchingKey — JOSEError 서브클래스. */
  class JWKSNoMatchingKey extends JOSEError {
    /** @param {string} [message] error message. */
    constructor(message?: string) {
      super(message);
      this.name = "JWKSNoMatchingKey";
      this.code = "ERR_JWKS_NO_MATCHING_KEY";
    }
  }
  return {
    jwtVerify: jest.fn(),
    createRemoteJWKSet: jest.fn(() => "MOCK_JWKS"),
    errors: {
      JOSEError,
      JWTClaimValidationFailed,
      JWTExpired,
      JWKSNoMatchingKey,
    },
  };
});

// Phase 14 D-LINE-02 — createOidcVerifier helper mock. caller 는 helper 가
// 반환한 verifier 함수만 호출하므로 (issuer/aud/alg/nonce 검증 전부 흡수),
// 단일 mock 함수가 resolve(payload) / reject(joseError) 로 시나리오 모두
// 시뮬레이션 가능. Pitfall 3 — 의도적 nonce mismatch 케이스가 mock 가로채기로
// silently PASS 되지 않도록 reject path 도 명시.
const mockVerifyLineIdToken = jest.fn();
jest.mock("../../src/shared/oidc_verifier", () => ({
  createOidcVerifier: jest.fn(() => mockVerifyLineIdToken),
}));

// firebase-admin/auth — getAuth().createCustomToken / createUser / deleteUser /
// updateUser / getUserByEmail (Phase 9.2 Gap B default — auth/user-not-found).
const mockCreateCustomToken = jest.fn().mockResolvedValue("MOCK_LINE_TOKEN");
const mockCreateUser = jest.fn().mockResolvedValue({uid: "new-uid-line-pre"});
const mockDeleteUser = jest.fn().mockResolvedValue(undefined);
const mockUpdateUser = jest.fn().mockResolvedValue(undefined);
const mockGetUserByEmail = jest.fn().mockRejectedValue(
  Object.assign(new Error("not found"), {code: "auth/user-not-found"}),
);
// CR-02 (Phase 15 리뷰) — post-commit 보상 경로가 재시도 판정을 위해
// getAuth().getUser(uid) 로 현재 emailVerified / providerData 를 읽는다.
// 기본값은 "Custom Token 계정 + 이미 verified" (= 보상 불필요) 로 두어
// 기존 케이스 회귀 0.
const mockGetUser = jest.fn().mockResolvedValue({
  emailVerified: true,
  providerData: [],
});
jest.mock("firebase-admin/auth", () => ({
  getAuth: jest.fn(() => ({
    createCustomToken: mockCreateCustomToken,
    createUser: mockCreateUser,
    deleteUser: mockDeleteUser,
    updateUser: mockUpdateUser,
    getUserByEmail: mockGetUserByEmail,
    getUser: mockGetUser, // CR-02 post-commit 보상 판정.
  })),
}));

// firebase-admin/firestore — 단일 mock transaction.
const mockTxGet = jest.fn();
const mockTxSet = jest.fn();
const mockTxUpdate = jest.fn();
const mockIdxGet = jest.fn();
// Plan 16-17 — identity_index 역조회 (where('firebaseUid','==',uid).get()).
// 기본값 빈 결과 = Custom Token 후보 0 → 기존 케이스 회귀 0.
const mockIdxWhere = jest.fn();
const mockIdxWhereGet = jest.fn().mockResolvedValue({docs: []});
// Phase 16 D-13/D-14 (Plan 16-03 Task 3.2) — termsAcceptanceSnapshot mirror.
const mockUserDocSet = jest.fn().mockResolvedValue(undefined);
// Phase 36.1 (D-01 · D-02) — collection(name).doc(id) 호출 기록. 등록 tx ·
// 약관 기록이 어느 uid 문서에 썼는지(새 uid · 익명 uid) 단언하는 데 쓴다.
const mockDocIds: Array<[string, string | undefined]> = [];
jest.mock("firebase-admin/firestore", () => {
  const idxRef = {
    get: (...args: unknown[]) => mockIdxGet(...args),
    label: "idxRef",
  };
  const userRef = {
    label: "userRef",
    set: (...args: unknown[]) => mockUserDocSet(...args),
  };
  return {
    Firestore: class MockFirestore {},
    getFirestore: jest.fn(() => ({
      collection: (name: string) => ({
        doc: (id?: string) => {
          mockDocIds.push([name, id]);
          return name === "identity_index" ? idxRef : userRef;
        },
        where: (...args: unknown[]) => {
          mockIdxWhere(...args);
          return {get: (...a: unknown[]) => mockIdxWhereGet(...a)};
        },
      }),
      runTransaction: (fn: (t: unknown) => Promise<unknown>) =>
        fn({get: mockTxGet, set: mockTxSet, update: mockTxUpdate}),
    })),
    FieldValue: {
      serverTimestamp: () => "MOCK_TIMESTAMP",
      arrayUnion: (item: unknown) => ({mockArrayUnion: item}),
    },
    // Phase 16 D-13/D-14 — Timestamp.fromDate sentinel.
    Timestamp: {
      fromDate: (d: Date) => ({_kind: "MOCK_TIMESTAMP", iso: d.toISOString()}),
    },
  };
});

// 위 mock 셋업 이후에 testEnv + src import.
// eslint-disable-next-line import/first
import functionsTest from "firebase-functions-test";
// eslint-disable-next-line import/first
import * as logger from "firebase-functions/logger";
// eslint-disable-next-line import/first
import {HttpsError} from "firebase-functions/https";
// eslint-disable-next-line import/first
import * as jose from "jose";

const testEnv = functionsTest();

// eslint-disable-next-line import/first
import * as myFunctions from "../../src/index";
// eslint-disable-next-line import/first
import {
  anonymousCallerAuth,
  signedInCallerAuth,
} from "../mocks/caller_auth";
// resolveIdentity call-through spy 용 namespace import — LUW 가 endpoint 가
// helper 에 넘긴 userInfo 모양을 확인한다 (quick 260928-luw). 구현은 바꾸지
// 않는다.
// eslint-disable-next-line import/first
import * as identityIndex from "../../src/auth/identity_index";
// eslint-disable-next-line import/first
import {serializeLogCalls} from "../mocks/log_calls";

const infoMock = logger.info as unknown as jest.Mock;
const warnMock = logger.warn as unknown as jest.Mock;
const errorMock = logger.error as unknown as jest.Mock;
// WR-02 회귀 가드 — debug/log 도 PII sentinel 검사 배열 (allLogCalls) 에 포함.
// production code 가 현재 logger.debug / logger.log 미사용이지만 향후 디버그
// 목적 추가 시 PII 회귀를 sentinel 이 감지 못 하는 약점 차단.
const debugMock = logger.debug as unknown as jest.Mock;
const logMock = logger.log as unknown as jest.Mock;

afterAll(() => testEnv.cleanup());

/**
 * mockServerEmbedNonce — 실 LINE 서버의 nonce embed 동작에 대한 정적
 * 사실 (raw 그대로 embed) 의 docstring-assertion. 본 fixture 는 Test
 * 1-14 의 mock payload 구성에 functional plug-in 되지 않으며 (verifier
 * helper 자체가 jest.mock 으로 가로채여 payload.nonce 값이 caller code-
 * path 에서 소비되지 않기 때문 — functional 분리의 실효성이 illusory),
 * helper 의 nonceHashing 가정 변경 시 향후 contributor 가 본 sentinel 의
 * describe 블록 (line 218-) RED 로 인해 의도 발견 + 4-source verbatim
 * 재확인을 강제받게 하는 문서적 tripwire 역할이다. 진짜 보호장치 두 가지는
 * (1) 본 docstring + describe 블록 (2) 실 단말 backend tier UAT
 * (.planning/phases/14-line-login/14-HUMAN-UAT.md §A1). functional mock
 * separation 은 Phase 15+ 진입 시 (helper 가 payload.nonce 를 실제로 caller
 * 외부에서 검증하는 형태로 재설계) 별도 PR 로 도입 가능.
 *
 * Phase 14.1 D-14.1-02 cross-verified: line-sdk-android LineIdToken.java
 * verbatim "the same value as in the authentication request" + line-sdk-
 * ios-swift LoginProcess.swift verbatim → raw 그대로 embed.
 *
 * @param {string} rawNonce client 가 SDK 에 전달한 raw nonce.
 * @return {string} LINE 서버가 ID Token nonce claim 에 embed 할 값 (raw 동일).
 */
const mockServerEmbedNonce = (rawNonce: string): string => rawNonce;

describe(
  "mockServerEmbedNonce fixture (Phase 14.1 self-reference 회피 sentinel)",
  () => {
    // eslint-disable-next-line max-len
    it("raw nonce 그대로 반환 — line-sdk-android LineIdToken.java verbatim mirror", () => {
      const raw = "test-raw-nonce-xyz";
      expect(mockServerEmbedNonce(raw)).toBe(raw);
    });
  },
);

describe("lineCustomToken onCall — Task 1 (Test 1-9)", () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockCreateCustomToken.mockResolvedValue("MOCK_LINE_TOKEN");
    mockCreateUser.mockResolvedValue({uid: "new-uid-line-pre"});
    mockGetUserByEmail.mockReset();
    mockGetUserByEmail.mockRejectedValue(
      Object.assign(new Error("not found"), {code: "auth/user-not-found"}),
    );
    // Plan 16-17 default — 역조회 후보 0 (Custom Token 기존 계정 없음).
    mockIdxWhere.mockReset();
    mockIdxWhereGet.mockReset();
    mockIdxWhereGet.mockResolvedValue({docs: []});
    mockDocIds.length = 0;
  });

  // eslint-disable-next-line max-len
  it("Test 1: 정상 검증 (익명 호출자) → 사전 createUser uid 로 Identity Index 신규 등록 + Custom Token 발급", async () => {
    mockVerifyLineIdToken.mockResolvedValue({
      sub: "U_line_user_1",
      name: "Taro",
      picture: "https://line.example.com/p.png",
    });
    mockIdxGet.mockResolvedValue({exists: false});
    mockTxGet.mockResolvedValue({exists: false});

    const wrapped = testEnv.wrap(myFunctions.lineCustomToken);
    const result = (await wrapped({
      auth: anonymousCallerAuth("anon-uid-line-1"),
      app: {appId: "test"},
      data: {idToken: "FAKE_LINE_JWT", nonce: "client-raw-nonce"},
    } as never)) as {
      customToken: string;
      uid: string;
      isNewUser: boolean;
    };

    expect(result.customToken).toBe("MOCK_LINE_TOKEN");
    // D-02 — 익명 호출은 미인증 호출과 같다: 사전 createUser uid 로 가입.
    expect(result.uid).toBe("new-uid-line-pre");
    expect(result.isNewUser).toBe(true);
    expect(mockCreateUser).toHaveBeenCalledTimes(1);
    // helper 호출 인자 검증 — caller 가 idToken + raw nonce 만 전달.
    expect(mockVerifyLineIdToken).toHaveBeenCalledWith(
      "FAKE_LINE_JWT",
      "client-raw-nonce",
    );
    // payload 에 email 없음(채널 email 권한 없음과 같은 상태) → 1-인자 호출
    // 유지 (quick 260928-luw D-2).
    expect(mockCreateCustomToken).toHaveBeenCalledWith("new-uid-line-pre");
    // PII 금지 sentinel — info 호출 1회 이상.
    expect(infoMock.mock.calls.length).toBeGreaterThanOrEqual(1);
  });

  it("Test 2: iss mismatch → unauthenticated HttpsError", async () => {
    const ErrCtor = jose.errors.JOSEError as unknown as new (
      m: string
    ) => Error;
    const err = new ErrCtor("unexpected iss");
    (err as unknown as {code: string}).code =
      "ERR_JWT_CLAIM_VALIDATION_FAILED";
    mockVerifyLineIdToken.mockRejectedValue(err);

    const wrapped = testEnv.wrap(myFunctions.lineCustomToken);
    const promise = wrapped({
      app: {appId: "test"},
      data: {idToken: "BAD_ISS_JWT", nonce: "n"},
    } as never);
    await expect(promise).rejects.toBeInstanceOf(HttpsError);
    // WR-01 (Phase 15 리뷰): IdP 가 토큰을 거부한 상황은 4 endpoint 공용
    // 매핑 표에서 `unauthenticated` 로 통일됐다 (gRPC 표준 의미론).
    await expect(promise).rejects.toMatchObject({
      code: "unauthenticated",
      message: "errorInvalidCredentials",
    });
    expect(warnMock).toHaveBeenCalledWith(
      expect.any(String),
      expect.objectContaining({event: "line_jwt_verify_failed"}),
    );
  });

  it("Test 3: aud mismatch → unauthenticated HttpsError", async () => {
    const ErrCtor = jose.errors.JWTClaimValidationFailed as unknown as new (
      m: string
    ) => Error;
    const err = new ErrCtor("unexpected aud");
    mockVerifyLineIdToken.mockRejectedValue(err);

    const wrapped = testEnv.wrap(myFunctions.lineCustomToken);
    const promise = wrapped({
      app: {appId: "test"},
      data: {idToken: "BAD_AUD_JWT", nonce: "n"},
    } as never);
    await expect(promise).rejects.toBeInstanceOf(HttpsError);
    // WR-01 (Phase 15 리뷰): IdP 가 토큰을 거부한 상황은 4 endpoint 공용
    // 매핑 표에서 `unauthenticated` 로 통일됐다 (gRPC 표준 의미론).
    await expect(promise).rejects.toMatchObject({
      code: "unauthenticated",
      message: "errorInvalidCredentials",
    });
    expect(warnMock).toHaveBeenCalledWith(
      expect.any(String),
      expect.objectContaining({
        event: "line_jwt_verify_failed",
        code: "ERR_JWT_CLAIM_VALIDATION_FAILED",
      }),
    );
  });

  it("Test 4: exp 만료 → unauthenticated HttpsError", async () => {
    const ErrCtor = jose.errors.JWTExpired as unknown as new (
      m: string
    ) => Error;
    const err = new ErrCtor("token has expired");
    mockVerifyLineIdToken.mockRejectedValue(err);

    const wrapped = testEnv.wrap(myFunctions.lineCustomToken);
    const promise = wrapped({
      app: {appId: "test"},
      data: {idToken: "EXPIRED_JWT", nonce: "n"},
    } as never);
    await expect(promise).rejects.toBeInstanceOf(HttpsError);
    // WR-01 (Phase 15 리뷰): IdP 가 토큰을 거부한 상황은 4 endpoint 공용
    // 매핑 표에서 `unauthenticated` 로 통일됐다 (gRPC 표준 의미론).
    await expect(promise).rejects.toMatchObject({
      code: "unauthenticated",
      message: "errorInvalidCredentials",
    });
    expect(warnMock).toHaveBeenCalledWith(
      expect.any(String),
      expect.objectContaining({
        event: "line_jwt_verify_failed",
        code: "ERR_JWT_EXPIRED",
      }),
    );
  });

  // Test 5: helper 가 raw !== claim.nonce 검사 후 JWTClaimValidationFailed
  // throw 시뮬레이션 (Phase 14.1 D-14.1-02 — LINE nonceHashing="none" raw
  // 비교 mode). caller 는 jose error 를 공용 매핑 표로 분류한다.
  // eslint-disable-next-line max-len
  it("Test 5: nonce raw mismatch → unauthenticated HttpsError", async () => {
    const ErrCtor = jose.errors.JWTClaimValidationFailed as unknown as new (
      m: string
    ) => Error;
    const err = new ErrCtor("unexpected nonce");
    (err as unknown as {claim: string; reason: string}).claim = "nonce";
    (err as unknown as {claim: string; reason: string}).reason = "check_failed";
    mockVerifyLineIdToken.mockRejectedValue(err);

    const wrapped = testEnv.wrap(myFunctions.lineCustomToken);
    const promise = wrapped({
      app: {appId: "test"},
      data: {idToken: "FAKE_JWT", nonce: "raw-nonce-mismatch"},
    } as never);
    await expect(promise).rejects.toBeInstanceOf(HttpsError);
    // WR-01 (Phase 15 리뷰): IdP 가 토큰을 거부한 상황은 4 endpoint 공용
    // 매핑 표에서 `unauthenticated` 로 통일됐다 (gRPC 표준 의미론).
    await expect(promise).rejects.toMatchObject({
      code: "unauthenticated",
      message: "errorInvalidCredentials",
    });
    expect(warnMock).toHaveBeenCalledWith(
      expect.any(String),
      expect.objectContaining({
        event: "line_jwt_verify_failed",
        code: "ERR_JWT_CLAIM_VALIDATION_FAILED",
      }),
    );
  });

  // Test 6: JWKSNoMatchingKey (kid 부재) 는 JWKS 도달 자체는 성공한
  // 상황이므로 transient 가 아니라 자격증명 축이다 → unauthenticated.
  // (JWKS *도달* 실패 = JWKSTimeout / non-200 은 WR-02 케이스에서
  //  별도로 unavailable 로 분류된다.)
  // eslint-disable-next-line max-len
  it("Test 6: JWKS fetch 실패 (JWKSNoMatchingKey) → unauthenticated", async () => {
    const ErrCtor = jose.errors.JWKSNoMatchingKey as unknown as new (
      m: string
    ) => Error;
    const err = new ErrCtor("no matching key");
    mockVerifyLineIdToken.mockRejectedValue(err);

    const wrapped = testEnv.wrap(myFunctions.lineCustomToken);
    const promise = wrapped({
      app: {appId: "test"},
      data: {idToken: "FAKE_JWT", nonce: "n"},
    } as never);
    await expect(promise).rejects.toBeInstanceOf(HttpsError);
    // WR-01 (Phase 15 리뷰): IdP 가 토큰을 거부한 상황은 4 endpoint 공용
    // 매핑 표에서 `unauthenticated` 로 통일됐다 (gRPC 표준 의미론).
    await expect(promise).rejects.toMatchObject({
      code: "unauthenticated",
      message: "errorInvalidCredentials",
    });
    expect(warnMock).toHaveBeenCalledWith(
      expect.any(String),
      expect.objectContaining({
        event: "line_jwt_verify_failed",
        code: "ERR_JWKS_NO_MATCHING_KEY",
      }),
    );
  });

  // eslint-disable-next-line max-len
  it(
    // eslint-disable-next-line max-len
    "Test 7: 익명 호출자 + identity_index 미등록 → 사전 createUser uid 로 새 계정 · users 문서도 새 uid (익명 uid 미사용)",
    async () => {
      mockVerifyLineIdToken.mockResolvedValue({
        sub: "U_line_anon",
        name: "Hanako",
      });
      mockIdxGet.mockResolvedValue({exists: false});
      mockTxGet.mockResolvedValue({exists: false});
      mockUserDocSet.mockClear();

      const snapshot = {
        version: 1,
        service: true,
        privacy: true,
        marketing: false,
        acceptedAt: "2026-05-29T13:00:00.000Z",
      };

      const wrapped = testEnv.wrap(myFunctions.lineCustomToken);
      const result = (await wrapped({
        auth: anonymousCallerAuth("anon-seed-uid-line"),
        app: {appId: "test"},
        data: {
          idToken: "FAKE",
          nonce: "n",
          termsAcceptanceSnapshot: snapshot,
        },
      } as never)) as {customToken: string; uid: string; isNewUser: boolean};

      // D-02 · D-09 — 익명 호출은 미인증 호출과 같다: 사전 createUser uid 로
      // 가입한다 (LINE 실기기 첫 가입을 대신하는 callable 수준 증거).
      expect(result.uid).toBe("new-uid-line-pre");
      expect(result.isNewUser).toBe(true);
      expect(mockCreateUser).toHaveBeenCalledTimes(1);
      expect(mockCreateCustomToken).toHaveBeenCalledTimes(1);
      expect(mockCreateCustomToken.mock.calls[0][0]).toBe("new-uid-line-pre");
      // D-01 — 둘러보기 익명 계정은 지우지도 고치지도 않는다.
      expect(mockDeleteUser).not.toHaveBeenCalled();
      expect(mockUpdateUser).not.toHaveBeenCalled();
      // 약관 기록 1회 — 등록 tx · 약관 기록 모두 새 uid 문서다.
      expect(mockUserDocSet).toHaveBeenCalledTimes(1);
      const userDocIds = mockDocIds
        .filter(([name]) => name === "users")
        .map(([, id]) => id);
      expect(userDocIds.length).toBeGreaterThanOrEqual(1);
      expect(userDocIds.every((id) => id === "new-uid-line-pre")).toBe(true);
      expect(userDocIds).not.toContain("anon-seed-uid-line");
    },
  );

  it(
    // eslint-disable-next-line max-len
    "reauth-login-auto-merge: 비익명 호출자 + 미등록 identity → permission-denied (caller_identity_mismatch) + 발급 · 등록 · 프로필 변경 0",
    async () => {
      mockVerifyLineIdToken.mockResolvedValue({
        sub: "U_line_unlinked",
        name: "PII IdP Name",
        picture: "https://idp.example.com/PII_photo.jpg",
      });
      mockIdxGet.mockResolvedValue({exists: false});
      mockTxGet.mockResolvedValue({exists: false});

      const wrapped = testEnv.wrap(myFunctions.lineCustomToken);
      const call = wrapped({
        auth: signedInCallerAuth("signed-in-U", "google.com"),
        app: {appId: "test"},
        data: {idToken: "FAKE", nonce: "n"},
      } as never);

      // debug reauth-login-auto-merge — 정식 사용자(재인증 화면)가 자기 계정에
      // 매핑되지 않은 identity 로 호출하면 부작용 전에 거부한다.
      await expect(call).rejects.toMatchObject({
        code: "permission-denied",
        details: {reason: "caller_identity_mismatch"},
      });
      expect(mockCreateCustomToken).not.toHaveBeenCalled();
      expect(mockTxSet).not.toHaveBeenCalled();
      expect(mockTxUpdate).not.toHaveBeenCalled();
      expect(mockUpdateUser).not.toHaveBeenCalled();
      expect(mockUserDocSet).not.toHaveBeenCalled();
    },
  );

  it("Test 8: 미인증 호출자 + 미등록 → preCreatedUid 경로로 새 UID 자동 생성", async () => {
    mockVerifyLineIdToken.mockResolvedValue({
      sub: "U_line_new",
      name: "Yamada",
    });
    mockIdxGet.mockResolvedValue({exists: false});
    mockTxGet.mockResolvedValue({exists: false});

    const wrapped = testEnv.wrap(myFunctions.lineCustomToken);
    const result = (await wrapped({
      app: {appId: "test"},
      data: {idToken: "FAKE", nonce: "n"},
    } as never)) as {customToken: string; uid: string; isNewUser: boolean};

    expect(result.uid).toBe("new-uid-line-pre");
    expect(result.isNewUser).toBe(true);
    expect(mockCreateUser).toHaveBeenCalledTimes(1);
  });

  it("Test 9: identity_index 기존 매핑 → 그 firebaseUid 재사용 (정상 path)", async () => {
    mockVerifyLineIdToken.mockResolvedValue({
      sub: "U_line_existing",
      name: "Suzuki",
    });
    mockIdxGet.mockResolvedValue({exists: true});
    mockTxGet.mockResolvedValue({
      exists: true,
      data: () => ({firebaseUid: "existing-line-uid-9"}),
    });

    const wrapped = testEnv.wrap(myFunctions.lineCustomToken);
    const result = (await wrapped({
      // auth 없음 — 미인증 (재로그인) 호출.
      app: {appId: "test"},
      data: {idToken: "FAKE", nonce: "n"},
    } as never)) as {customToken: string; uid: string; isNewUser: boolean};

    expect(result.uid).toBe("existing-line-uid-9");
    expect(result.isNewUser).toBe(false);
    // payload 에 email 없음(채널 email 권한 없음과 같은 상태) → 1-인자 호출
    // 유지 (quick 260928-luw D-2).
    expect(mockCreateCustomToken).toHaveBeenCalledWith("existing-line-uid-9");
  });

  // WR-01 회귀 가드 (Wave 2 carry-over) — happy-path 에서 logger 가 payload
  // 본문 (name / picture / idToken / raw nonce) 을 누출하지 않음을 명시 검증.
  // 현재 production code (line_custom_token.ts:222-226) 는 {event, uid,
  // isNewUser} 만 logger.info 호출 → 실질 누출 0 이지만, 향후 contributor 가
  // 진단 목적으로 lineDisplayName / linePictureUrl 변수를 logger payload 에
  // 추가하면 happy-path 회귀가 silently merge 될 수 있다 → 본 sentinel 이
  // RED 로 차단.
  // eslint-disable-next-line max-len
  it("Test 9.5: happy-path PII 금지 — logger 에 name/picture/idToken/nonce 본문 미노출", async () => {
    mockVerifyLineIdToken.mockResolvedValue({
      sub: "U_line_pii",
      name: "PII_LINE_DISPLAY_NAME",
      picture: "https://line.example.com/PII_PIC.png",
    });
    mockIdxGet.mockResolvedValue({exists: false});
    mockTxGet.mockResolvedValue({exists: false});

    const wrapped = testEnv.wrap(myFunctions.lineCustomToken);
    await wrapped({
      auth: anonymousCallerAuth("anon-pii-line"),
      app: {appId: "test"},
      data: {idToken: "JWT_LINE_BODY", nonce: "raw-PII-nonce"},
    } as never);

    // WR-02 mirror — debug/log 도 sentinel 배열 포함.
    const allLogCalls = [
      ...infoMock.mock.calls,
      ...warnMock.mock.calls,
      ...errorMock.mock.calls,
      ...debugMock.mock.calls,
      ...logMock.mock.calls,
    ];
    const logged = serializeLogCalls(allLogCalls);
    expect(logged).not.toContain("PII_LINE_DISPLAY_NAME");
    expect(logged).not.toContain("PII_PIC.png");
    expect(logged).not.toContain("JWT_LINE_BODY");
    expect(logged).not.toContain("raw-PII-nonce");
  });
});

// Task 2 — 잔여 Test 10-14 (conflictKind + PII regression).
// Phase 12 kakao_custom_token.test.ts 의 conflict 시나리오 + PII regression
// 패턴 직접 mirror. email_in_use 충돌 분기는 LINE ID token 에 email 이 있을
// 때(채널 email 권한 + 사용자 동의) 실제로 도달한다 — 실제 발화는 LUW-4 ·
// LUW-5 · 아래 CT-existing 케이스가 잠근다 (quick 260928-luw).
describe("lineCustomToken onCall — Task 2 (Test 10-14)", () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockCreateCustomToken.mockResolvedValue("MOCK_LINE_TOKEN");
    mockCreateUser.mockResolvedValue({uid: "new-uid-line-pre"});
    mockGetUserByEmail.mockReset();
    mockGetUserByEmail.mockRejectedValue(
      Object.assign(new Error("not found"), {code: "auth/user-not-found"}),
    );
    // Plan 16-17 default — 역조회 후보 0 (Custom Token 기존 계정 없음).
    mockIdxWhere.mockReset();
    mockIdxWhereGet.mockReset();
    mockIdxWhereGet.mockResolvedValue({docs: []});
    mockDocIds.length = 0;
  });

  // Test 10: conflictKind=email_in_use → already-exists HttpsError.
  // helper level conflictKind injection — !callerUid 분기의 createUser
  // auth/email-already-exists rejection 으로 trigger 시뮬레이션.
  // eslint-disable-next-line max-len
  it("Test 10: conflictKind=email_in_use → already-exists HttpsError", async () => {
    mockVerifyLineIdToken.mockResolvedValue({
      sub: "U_line_collision",
      name: "Tanaka",
    });
    mockIdxGet.mockResolvedValue({exists: false});
    mockCreateUser.mockRejectedValueOnce(
      Object.assign(new Error("email exists"), {
        code: "auth/email-already-exists",
      }),
    );

    const wrapped = testEnv.wrap(myFunctions.lineCustomToken);
    const promise = wrapped({
      app: {appId: "test"},
      data: {idToken: "FAKE", nonce: "n"},
    } as never);
    await expect(promise).rejects.toBeInstanceOf(HttpsError);
    await expect(promise).rejects.toMatchObject({
      code: "already-exists",
      message: "errorAccountExistsWithDifferentCredential",
    });
    // 16-13: details.existingProvider 전달. payload 에 email 이 없으면
    // createUser 경로가 기존 provider 를 추론할 수 없어 'unknown' — email 이
    // 있으면 LUW-5 처럼 추론한다.
    await expect(promise).rejects.toMatchObject({
      details: {existingProvider: "unknown"},
    });
    expect(warnMock).toHaveBeenCalledWith(
      expect.any(String),
      expect.objectContaining({event: "line_email_collision"}),
    );
  });

  // Plan 16-17 (A4 매트릭스) — LINE caller 가 다른 Custom Token 기존 계정
  // (providerData 비어 있음)을 identity_index 역조회로 정확히 라벨링하는지
  // 검증. payload 에 email 이 있으면 endpoint 스스로 CT-existing 충돌을
  // 발화한다 — 16-17 OPT-OUT 해소 (quick 260928-luw). 이전에는
  // resolveIdentity 를 stub 해 배선만 검증했다. kakao_custom_token.test.ts 의
  // Kakao CT-existing 매트릭스 mirror.
  it(
    // eslint-disable-next-line max-len
    "T-16-17-LINE-CT-EXISTING-01: 익명 첫 가입 + 기존 kakao Custom Token 계정 이메일 → createUser 중복 이메일 → details.existingProvider='kakao' (실제 발화)",
    async () => {
      const email = "PII_LINE_CT_EXISTING_email@line.example";
      const existingUid = "PII_LINE_CT_EXISTING_UID";
      mockVerifyLineIdToken.mockResolvedValue({
        sub: "U_line_ct_existing",
        name: "Tanaka",
        email,
      });
      mockIdxGet.mockResolvedValue({exists: false});
      // D-02 · D-12 — 익명 첫 가입은 사전 createUser 를 지나고, 같은 이메일
      // 주인이 있으면 Admin SDK 가 auth/email-already-exists 로 거부한다.
      mockCreateUser.mockRejectedValueOnce(
        Object.assign(new Error("email exists"), {
          code: "auth/email-already-exists",
        }),
      );
      // Custom Token 계정 — providerData 비어 있음 (라이브 관측 사실).
      mockGetUserByEmail.mockReset();
      mockGetUserByEmail.mockResolvedValueOnce({
        uid: existingUid,
        providerData: [],
      });
      mockIdxWhereGet.mockResolvedValueOnce({
        docs: [{data: () => ({provider: "kakao"})}],
      });

      const wrapped = testEnv.wrap(myFunctions.lineCustomToken);
      const promise = wrapped({
        auth: anonymousCallerAuth("anon-uid-line-ct"),
        app: {appId: "test"},
        data: {idToken: "FAKE", nonce: "n"},
      } as never);
      await expect(promise).rejects.toBeInstanceOf(HttpsError);
      await expect(promise).rejects.toMatchObject({
        code: "already-exists",
        message: "errorAccountExistsWithDifferentCredential",
        details: {existingProvider: "kakao"},
      });
      expect(mockIdxWhere).toHaveBeenCalledWith(
        "firebaseUid",
        "==",
        existingUid,
      );
      expect(warnMock).toHaveBeenCalledWith(
        expect.any(String),
        expect.objectContaining({event: "line_email_collision"}),
      );
      expect(mockCreateCustomToken).not.toHaveBeenCalled();

      // PII regression sentinel — email / 기존 uid 본문 미노출.
      const allLogCalls = [
        ...infoMock.mock.calls,
        ...warnMock.mock.calls,
        ...errorMock.mock.calls,
        ...debugMock.mock.calls,
        ...logMock.mock.calls,
      ];
      const logged = serializeLogCalls(allLogCalls);
      expect(logged).not.toContain(email);
      expect(logged).not.toContain(existingUid);
      const details = await promise.catch((e: HttpsError) => e.details);
      const detailsStr = JSON.stringify(details);
      expect(detailsStr).not.toContain(email);
      expect(detailsStr).not.toContain(existingUid);
    },
  );

  // Test 11: 익명 + 기존 LINE identity → 매핑 uid 로 재로그인 (D-03 셋째 행).
  it(
    // eslint-disable-next-line max-len
    "Test 11: anonymous + existing LINE identity → 매핑 uid 로그인 (already-exists 아님 · 게스트 데이터 미이전)",
    async () => {
      mockVerifyLineIdToken.mockResolvedValue({
        sub: "U_line_existing_b",
        name: "Sato",
      });
      // 익명 사용자 'anon-A' 가 기존 LINE identity 'existing-B' 로 로그인 시도.
      mockIdxGet.mockResolvedValue({exists: true});
      mockTxGet.mockResolvedValue({
        exists: true,
        data: () => ({firebaseUid: "existing-line-B"}),
      });

      const wrapped = testEnv.wrap(myFunctions.lineCustomToken);
      const result = (await wrapped({
        auth: anonymousCallerAuth("anon-A-line"),
        app: {appId: "test"},
        data: {idToken: "FAKE", nonce: "n"},
      } as never)) as {customToken: string; uid: string; isNewUser: boolean};

      // D-03 — 익명 호출은 미인증 호출과 같다: 기존 매핑 uid 로 로그인한다.
      expect(result.customToken).toBe("MOCK_LINE_TOKEN");
      expect(result.uid).toBe("existing-line-B");
      expect(result.isNewUser).toBe(false);
      expect(mockCreateCustomToken).toHaveBeenCalledTimes(1);
      expect(mockCreateCustomToken.mock.calls[0][0]).toBe("existing-line-B");
      // 새 계정 · 이메일 조회 · 익명 계정 정리 모두 없다.
      expect(mockCreateUser).not.toHaveBeenCalled();
      expect(mockGetUserByEmail).not.toHaveBeenCalled();
      expect(mockDeleteUser).not.toHaveBeenCalled();
      // 충돌 · 가드 경고 없음 — 재로그인은 정상 경로다. (이 mock 의 users
      // 문서에는 get 이 없어 프로필 갱신 읽기 실패 warn 은 best-effort 로 남는다.)
      const warnEvents = warnMock.mock.calls.map(
        (args) => (args[1] as {event?: string} | undefined)?.event,
      );
      expect(warnEvents).not.toContain("line_email_collision");
      expect(warnEvents).not.toContain("line_caller_identity_mismatch");
      const userDocIds = mockDocIds
        .filter(([name]) => name === "users")
        .map(([, id]) => id);
      expect(userDocIds).not.toContain("anon-A-line");
    },
  );

  // Test 12: resolveIdentity throw → internal HttpsError + logger.error.
  // eslint-disable-next-line max-len
  it("Test 12: resolveIdentity throw → internal HttpsError + logger.error", async () => {
    mockVerifyLineIdToken.mockResolvedValue({
      sub: "U_line_fail",
      name: "Ito",
    });
    // helper 의 idxRef.get() 이 firestore 오류 throw — caller 가 catch 하여
    // internal 매핑.
    mockIdxGet.mockRejectedValueOnce(new Error("firestore unavailable"));

    const wrapped = testEnv.wrap(myFunctions.lineCustomToken);
    const promise = wrapped({
      app: {appId: "test"},
      data: {idToken: "FAKE", nonce: "n"},
    } as never);
    await expect(promise).rejects.toBeInstanceOf(HttpsError);
    await expect(promise).rejects.toMatchObject({
      code: "internal",
      message: "errorUnknown",
    });
    expect(errorMock).toHaveBeenCalledWith(
      expect.any(String),
      expect.objectContaining({event: "identity_index_failed"}),
    );
    // PII 회귀 — err.message ('firestore unavailable') 본문 logger 미노출.
    // WR-02 — error 만이 아닌 info/warn/debug/log 전체 sentinel 검사.
    // 직렬화는 inspect(serializeLogCalls) — payload 의 Error 원문도 본다.
    const allLogCalls = [
      ...infoMock.mock.calls,
      ...warnMock.mock.calls,
      ...errorMock.mock.calls,
      ...debugMock.mock.calls,
      ...logMock.mock.calls,
    ];
    expect(serializeLogCalls(allLogCalls)).not.toContain(
      "firestore unavailable",
    );
  });

  // Test 13: createCustomToken throw → internal + err.message PII 미노출.
  // eslint-disable-next-line max-len
  it("Test 13: createCustomToken throw → internal + err.message 미노출", async () => {
    mockVerifyLineIdToken.mockResolvedValue({
      sub: "U_line_token_fail",
      name: "Watanabe",
    });
    mockIdxGet.mockResolvedValue({exists: false});
    mockTxGet.mockResolvedValue({exists: false});
    // admin SDK throw 시뮬레이션 — err.message 에 PII sentinel 삽입.
    // GAP 4 — firebase-admin 은 원인을 err.code 에 싣는다 (name 은 "Error").
    const sdkErr = Object.assign(
      new Error("PII_SENTINEL_LINE_TOKEN_FAIL_MSG"),
      {code: "auth/insufficient-permission"},
    );
    mockCreateCustomToken.mockRejectedValueOnce(sdkErr);

    const wrapped = testEnv.wrap(myFunctions.lineCustomToken);
    const promise = wrapped({
      app: {appId: "test"},
      data: {idToken: "FAKE", nonce: "n"},
    } as never);
    await expect(promise).rejects.toBeInstanceOf(HttpsError);
    await expect(promise).rejects.toMatchObject({
      code: "internal",
      message: "errorUnknown",
    });
    expect(errorMock).toHaveBeenCalledWith(
      expect.any(String),
      expect.objectContaining({
        event: "line_custom_token_create_failed",
        code: "auth/insufficient-permission",
      }),
    );
    // GAP 4 — 발급 실패 때 identity_index · users 쓰기 0 · 미리 만든 사용자 삭제.
    expect(mockTxSet).not.toHaveBeenCalled();
    expect(mockDeleteUser).toHaveBeenCalledWith("new-uid-line-pre");
    // PII 회귀 — err.message 본문 logger 미노출.
    // WR-02 — debug/log 도 sentinel 배열 포함.
    const allLogCalls = [
      ...infoMock.mock.calls,
      ...warnMock.mock.calls,
      ...errorMock.mock.calls,
      ...debugMock.mock.calls,
      ...logMock.mock.calls,
    ];
    expect(serializeLogCalls(allLogCalls)).not.toContain(
      "PII_SENTINEL_LINE_TOKEN_FAIL_MSG",
    );
  });

  // Test 14: PII regression sentinel — logger 어디에도 PII sentinel 미노출.
  // jose error message 에 LINE PII 모형 문자열 삽입 → caller 의 catch 가
  // err.code / err.name 만 fingerprint 노출하므로 sentinel 어디에도 등장 0.
  // eslint-disable-next-line max-len
  it("Test 14: PII regression — JOSEError.message PII sentinel 미노출", async () => {
    const piiSentinel = "PII_SENTINEL_secret_line_account_PII_NICK";
    const ErrCtor = jose.errors.JWTClaimValidationFailed as unknown as new (
      m: string
    ) => Error;
    const err = new ErrCtor(piiSentinel);
    (err as unknown as {code: string}).code =
      "ERR_JWT_CLAIM_VALIDATION_FAILED";
    mockVerifyLineIdToken.mockRejectedValue(err);

    const wrapped = testEnv.wrap(myFunctions.lineCustomToken);
    await expect(
      wrapped({
        app: {appId: "test"},
        data: {idToken: "JWT_BODY_LINE", nonce: "n"},
      } as never),
    ).rejects.toBeInstanceOf(Error);

    // 모든 logger 호출에서 sentinel + 분해 토큰 미포함 검증.
    // WR-02 — debug/log 도 sentinel 배열 포함.
    const allLogCalls = [
      ...infoMock.mock.calls,
      ...warnMock.mock.calls,
      ...errorMock.mock.calls,
      ...debugMock.mock.calls,
      ...logMock.mock.calls,
    ];
    const logged = serializeLogCalls(allLogCalls);
    expect(logged).not.toContain(piiSentinel);
    expect(logged).not.toContain("secret_line_account");
    expect(logged).not.toContain("PII_NICK");
    expect(logged).not.toContain("JWT_BODY_LINE");
  });

  // Phase 16 D-13/D-14 (Plan 16-03 Task 3.2) — termsAcceptanceSnapshot arg
  // add-only. snapshot=undefined 시 기존 11 case 회귀 0 보장 (C1) + snapshot
  // present 시 5 필드 atomic mirror (C2).
  it(
    // eslint-disable-next-line max-len
    "C1: termsAcceptanceSnapshot=undefined → 익명 첫 가입도 약관 기록 0 (users/{uid} 직접 set 호출 0 · 사전 uid 가입)",
    async () => {
      mockVerifyLineIdToken.mockResolvedValue({
        sub: "line-C1",
        nonce: "n",
      });
      mockIdxGet.mockResolvedValue({exists: false});
      mockTxGet.mockResolvedValue({exists: false});
      mockUserDocSet.mockClear();

      const wrapped = testEnv.wrap(myFunctions.lineCustomToken);
      const result = (await wrapped({
        auth: anonymousCallerAuth("anon-line-C1"),
        app: {appId: "test"},
        data: {idToken: "FAKE", nonce: "n"},
      } as never)) as {customToken: string; uid: string; isNewUser: boolean};

      // D-02 — 익명 호출도 사전 createUser uid 로 가입한다.
      expect(result.uid).toBe("new-uid-line-pre");
      expect(result.isNewUser).toBe(true);
      expect(mockUserDocSet).not.toHaveBeenCalled();
    },
  );

  it(
    // eslint-disable-next-line max-len
    "C2: termsAcceptanceSnapshot present → users/{uid}.termsAccepted 5 필드 atomic mirror (merge:true)",
    async () => {
      mockVerifyLineIdToken.mockResolvedValue({
        sub: "line-C2",
        nonce: "n",
      });
      mockIdxGet.mockResolvedValue({exists: false});
      mockTxGet.mockResolvedValue({exists: false});
      mockUserDocSet.mockClear();

      const snapshot = {
        // endpoint 별 fixture 구분은 acceptedAt / marketing 이 담당한다.
        version: 1,
        service: true,
        privacy: true,
        marketing: false,
        acceptedAt: "2026-05-29T14:00:00.000Z",
      };

      const wrapped = testEnv.wrap(myFunctions.lineCustomToken);
      await wrapped({
        auth: anonymousCallerAuth("anon-line-C2"),
        app: {appId: "test"},
        data: {
          idToken: "FAKE",
          nonce: "n",
          termsAcceptanceSnapshot: snapshot,
        },
      } as never);

      expect(mockUserDocSet).toHaveBeenCalledTimes(1);
      const [payload, options] = mockUserDocSet.mock.calls[0] as [
        {termsAccepted: Record<string, unknown>},
        {merge: boolean},
      ];
      expect(payload.termsAccepted.version).toBe(1);
      expect(typeof payload.termsAccepted.version).toBe("number");
      expect(payload.termsAccepted.service).toBe(true);
      expect(payload.termsAccepted.privacy).toBe(true);
      expect(payload.termsAccepted.marketing).toBe(false);
      const acceptedAt = payload.termsAccepted.acceptedAt as {
        _kind: string;
        iso: string;
      };
      expect(acceptedAt._kind).toBe("MOCK_TIMESTAMP");
      expect(acceptedAt.iso).toBe("2026-05-29T14:00:00.000Z");
      expect(options).toEqual({merge: true});
      const termsMirrorInfoCalls = infoMock.mock.calls.filter((args) => {
        const ev = (args[1] as {terms_mirrored?: boolean})?.terms_mirrored;
        return ev === true;
      });
      expect(termsMirrorInfoCalls.length).toBeGreaterThanOrEqual(1);
    },
  );

  // 앱이 약관 버전을 올린 빌드의 첫 가입 — 서버는 1 이상 정수면 상한 없이
  // 그 버전으로 동의를 기록한다.
  it(
    // eslint-disable-next-line max-len
    "NUU-SRV-07 약관 버전 2 snapshot → 새 계정 users/{uid}.termsAccepted.version === 2",
    async () => {
      mockVerifyLineIdToken.mockResolvedValue({
        sub: "line-NUU-07",
        nonce: "n",
      });
      mockIdxGet.mockResolvedValue({exists: false});
      mockTxGet.mockResolvedValue({exists: false});
      mockUserDocSet.mockClear();

      const wrapped = testEnv.wrap(myFunctions.lineCustomToken);
      const result = (await wrapped({
        auth: anonymousCallerAuth("anon-line-NUU-07"),
        app: {appId: "test"},
        data: {
          idToken: "FAKE",
          nonce: "n",
          termsAcceptanceSnapshot: {
            version: 2,
            service: true,
            privacy: true,
            marketing: false,
            acceptedAt: "2026-05-29T14:00:00.000Z",
          },
        },
      } as never)) as {customToken: string; uid: string; isNewUser: boolean};

      expect(result.isNewUser).toBe(true);
      expect(mockUserDocSet).toHaveBeenCalledTimes(1);
      const [payload] = mockUserDocSet.mock.calls[0] as [
        {termsAccepted: Record<string, unknown>},
      ];
      expect(payload.termsAccepted.version).toBe(2);
    },
  );

  // WR-01 (2차 리뷰): isNewUser 게이트 회귀 가드 — kakao C3 mirror.
  //
  // 게이트가 없으면 device-local 동의가 남은 기기의 재로그인이 서버의
  // 권위 있는 termsAccepted (marketing opt-in / version 포함) 를 덮어쓴다.
  it(
    // eslint-disable-next-line max-len
    "C3 (WR-01): 기존 사용자 재로그인 (isNewUser=false) + snapshot present → mirror skip (users/{uid} set 0)",
    async () => {
      mockVerifyLineIdToken.mockResolvedValue({
        sub: "line-C3",
        nonce: "n",
      });
      // 기존 identity_index 매핑 존재 + 미인증 호출 → conflictKind null,
      // isNewUser=false (재로그인).
      mockIdxGet.mockResolvedValue({exists: true});
      mockTxGet.mockResolvedValue({
        exists: true,
        data: () => ({firebaseUid: "existing-uid-C3"}),
      });
      mockUserDocSet.mockClear();

      const wrapped = testEnv.wrap(myFunctions.lineCustomToken);
      const result = (await wrapped({
        app: {appId: "test"},
        data: {
          idToken: "FAKE",
          nonce: "n",
          termsAcceptanceSnapshot: {
            version: 1,
            service: true,
            privacy: true,
            marketing: false,
            acceptedAt: "2026-05-29T12:00:00.000Z",
          },
        },
      } as never)) as {customToken: string; uid: string; isNewUser: boolean};

      expect(result.isNewUser).toBe(false);
      // 핵심 — 기존 사용자 문서는 건드리지 않는다.
      expect(mockUserDocSet).not.toHaveBeenCalled();
    },
  );
});

// quick 260928-luw — LINE email (D-1 · D-2). 클라이언트가 email scope 를
// 요청하고, 채널에 email 권한 + 사용자 동의가 있으면 ID token 에 `email` 이
// 실린다. 서버는 이를 verified 로 취급해 userInfo · developerClaims 에 싣고
// (Naver 선례), 없으면 이전과 같다 (userInfo.email 없음 · 1-인자 호출).
// 이메일-있음 경로는 실기기 미검증 (dev 채널 email 권한 없음 — D-3) — 본
// describe 가 서버 계약을 보장한다.
describe("lineCustomToken — quick 260928-luw LINE email (D-1 · D-2)", () => {
  const lineEmail = "PII_LINE_email@line.example";

  // info · warn · error · debug · log 다섯 mock 호출 전부 (PII sentinel 검사용).
  const collectLogCalls = (): unknown[][] => [
    ...infoMock.mock.calls,
    ...warnMock.mock.calls,
    ...errorMock.mock.calls,
    ...debugMock.mock.calls,
    ...logMock.mock.calls,
  ];

  beforeEach(() => {
    jest.clearAllMocks();
    mockCreateCustomToken.mockResolvedValue("MOCK_LINE_TOKEN");
    mockCreateUser.mockResolvedValue({uid: "new-uid-line-pre"});
    mockGetUserByEmail.mockReset();
    mockGetUserByEmail.mockRejectedValue(
      Object.assign(new Error("not found"), {code: "auth/user-not-found"}),
    );
    mockIdxWhere.mockReset();
    mockIdxWhereGet.mockReset();
    mockIdxWhereGet.mockResolvedValue({docs: []});
    mockDocIds.length = 0;
  });

  it(
    // eslint-disable-next-line max-len
    "LUW-1: 익명 caller + email 있음 → userInfo verified · 사전 createUser({emailVerified: true, email}) · developerClaims {email, email_verified: true}",
    async () => {
      mockVerifyLineIdToken.mockResolvedValue({
        sub: "U_line_luw_1",
        name: "Taro",
        email: lineEmail,
      });
      mockIdxGet.mockResolvedValue({exists: false});
      mockTxGet.mockResolvedValue({exists: false});
      // call-through spy — 구현을 바꾸지 않고 endpoint 가 넘긴 인자만 본다.
      const spy = jest.spyOn(identityIndex, "resolveIdentity");

      try {
        const wrapped = testEnv.wrap(myFunctions.lineCustomToken);
        const result = (await wrapped({
          auth: anonymousCallerAuth("anon-uid-luw-1"),
          app: {appId: "test"},
          data: {idToken: "FAKE", nonce: "n"},
        } as never)) as {customToken: string; uid: string; isNewUser: boolean};

        // D-02 — 익명 호출도 사전 createUser uid 로 가입한다.
        expect(result.uid).toBe("new-uid-line-pre");
        expect(result.isNewUser).toBe(true);
        expect(spy).toHaveBeenCalledTimes(1);
        expect(spy.mock.calls[0][1].userInfo).toEqual({
          email: lineEmail,
          emailVerified: true,
          displayName: "Taro",
        });
        // Auth record verified — 새 계정을 verified 로 만든다 (auth_guard
        // 분기 (4) (/verify-email) 미발동). 익명 계정은 고치지 않는다(D-01).
        expect(mockCreateUser).toHaveBeenCalledTimes(1);
        expect(mockCreateUser).toHaveBeenCalledWith(
          expect.objectContaining({emailVerified: true, email: lineEmail}),
        );
        expect(mockUpdateUser).not.toHaveBeenCalled();
        expect(mockDeleteUser).not.toHaveBeenCalled();
        // developerClaims strict — Naver 와 같은 「email 있으면 verified」.
        expect(mockCreateCustomToken).toHaveBeenCalledWith("new-uid-line-pre", {
          email: lineEmail,
          email_verified: true,
        });
        expect(serializeLogCalls(collectLogCalls())).not.toContain(lineEmail);
      } finally {
        spy.mockRestore();
      }
    },
  );

  it(
    // eslint-disable-next-line max-len
    "LUW-2: 미인증 caller + email 있음 → createUser({emailVerified: true, email}) + developerClaims",
    async () => {
      mockVerifyLineIdToken.mockResolvedValue({
        sub: "U_line_luw_2",
        name: "Hanako",
        email: lineEmail,
      });
      mockIdxGet.mockResolvedValue({exists: false});
      mockTxGet.mockResolvedValue({exists: false});

      const wrapped = testEnv.wrap(myFunctions.lineCustomToken);
      const result = (await wrapped({
        // auth 없음 — 재설치 후 첫 진입.
        app: {appId: "test"},
        data: {idToken: "FAKE", nonce: "n"},
      } as never)) as {customToken: string; uid: string; isNewUser: boolean};

      expect(result.uid).toBe("new-uid-line-pre");
      expect(mockCreateUser).toHaveBeenCalledWith(
        expect.objectContaining({emailVerified: true, email: lineEmail}),
      );
      expect(mockCreateCustomToken).toHaveBeenCalledWith("new-uid-line-pre", {
        email: lineEmail,
        email_verified: true,
      });
      expect(serializeLogCalls(collectLogCalls())).not.toContain(lineEmail);
    },
  );

  it.each([
    ["email 키 없음", {}],
    ["빈 문자열", {email: ""}],
    ["비문자열 12345", {email: 12345}],
  ])(
    // eslint-disable-next-line max-len
    "LUW-3 (%s): email 없음으로 처리 → userInfo 에 email 없음 · getUserByEmail 0 · 사전 uid 로 createCustomToken 1-인자",
    async (_label: string, emailField: Record<string, unknown>) => {
      mockVerifyLineIdToken.mockResolvedValue({
        sub: "U_line_luw_3",
        name: "Jiro",
        ...emailField,
      });
      mockIdxGet.mockResolvedValue({exists: false});
      mockTxGet.mockResolvedValue({exists: false});
      const spy = jest.spyOn(identityIndex, "resolveIdentity");

      try {
        const wrapped = testEnv.wrap(myFunctions.lineCustomToken);
        await wrapped({
          auth: anonymousCallerAuth("anon-uid-luw-3"),
          app: {appId: "test"},
          data: {idToken: "FAKE", nonce: "n"},
        } as never);

        expect(mockGetUserByEmail).not.toHaveBeenCalled();
        const userInfo = spy.mock.calls[0][1].userInfo;
        expect(userInfo).not.toHaveProperty("email");
        expect(userInfo).not.toHaveProperty("emailVerified");
        // 이메일 없음 경로 — developerClaims 인자 자체가 없다. 익명 호출도
        // 사전 createUser uid 로 가입한다 (D-02).
        expect(mockCreateCustomToken.mock.calls[0]).toEqual([
          "new-uid-line-pre",
        ]);
        expect(mockCreateCustomToken.mock.calls[0]).toHaveLength(1);
      } finally {
        spy.mockRestore();
      }
    },
  );

  it(
    // eslint-disable-next-line max-len
    "LUW-4: 익명 caller + email 있음 + 같은 이메일 Google 계정 → 첫 가입 createUser 중복 이메일 → already-exists · existingProvider 'google'",
    async () => {
      const existingUid = "PII_LINE_LUW4_EXISTING_UID";
      const platformUid = "PII_LINE_LUW4_google_platform_uid";
      mockVerifyLineIdToken.mockResolvedValue({
        sub: "U_line_luw_4",
        name: "Saburo",
        email: lineEmail,
      });
      mockIdxGet.mockResolvedValue({exists: false});
      // D-02 · D-12 — 익명 첫 가입도 사전 createUser 를 지나고, 같은 이메일
      // 주인이 있으면 auth/email-already-exists 로 거부된다.
      mockCreateUser.mockRejectedValueOnce(
        Object.assign(new Error("email exists"), {
          code: "auth/email-already-exists",
        }),
      );
      mockGetUserByEmail.mockReset();
      mockGetUserByEmail.mockResolvedValueOnce({
        uid: existingUid,
        providerData: [{providerId: "google.com", uid: platformUid}],
      });

      const wrapped = testEnv.wrap(myFunctions.lineCustomToken);
      const promise = wrapped({
        auth: anonymousCallerAuth("anon-uid-luw-4"),
        app: {appId: "test"},
        data: {idToken: "FAKE", nonce: "n"},
      } as never);
      await expect(promise).rejects.toBeInstanceOf(HttpsError);
      await expect(promise).rejects.toMatchObject({
        code: "already-exists",
        message: "errorAccountExistsWithDifferentCredential",
        details: {existingProvider: "google"},
      });
      expect(warnMock).toHaveBeenCalledWith(
        expect.any(String),
        expect.objectContaining({event: "line_email_collision"}),
      );
      expect(mockCreateCustomToken).not.toHaveBeenCalled();

      const logged = serializeLogCalls(collectLogCalls());
      expect(logged).not.toContain(lineEmail);
      expect(logged).not.toContain(existingUid);
      expect(logged).not.toContain(platformUid);
      const details = await promise.catch((e: HttpsError) => e.details);
      const detailsStr = JSON.stringify(details);
      expect(detailsStr).not.toContain(lineEmail);
      expect(detailsStr).not.toContain(existingUid);
      expect(detailsStr).not.toContain(platformUid);
    },
  );

  it(
    // eslint-disable-next-line max-len
    "LUW-5: 미인증 caller + email 있음 + createUser email-already-exists → existingProvider 'google' 추론",
    async () => {
      const existingUid = "PII_LINE_LUW5_EXISTING_UID";
      const platformUid = "PII_LINE_LUW5_google_platform_uid";
      mockVerifyLineIdToken.mockResolvedValue({
        sub: "U_line_luw_5",
        name: "Shiro",
        email: lineEmail,
      });
      mockIdxGet.mockResolvedValue({exists: false});
      mockCreateUser.mockRejectedValueOnce(
        Object.assign(new Error("email exists"), {
          code: "auth/email-already-exists",
        }),
      );
      mockGetUserByEmail.mockReset();
      mockGetUserByEmail.mockResolvedValueOnce({
        uid: existingUid,
        providerData: [{providerId: "google.com", uid: platformUid}],
      });

      const wrapped = testEnv.wrap(myFunctions.lineCustomToken);
      const promise = wrapped({
        app: {appId: "test"},
        data: {idToken: "FAKE", nonce: "n"},
      } as never);
      await expect(promise).rejects.toBeInstanceOf(HttpsError);
      // 이메일 없는 Test 10 의 'unknown' 과 대비 — email 이 있으면 추론된다.
      await expect(promise).rejects.toMatchObject({
        code: "already-exists",
        message: "errorAccountExistsWithDifferentCredential",
        details: {existingProvider: "google"},
      });
      expect(warnMock).toHaveBeenCalledWith(
        expect.any(String),
        expect.objectContaining({event: "line_email_collision"}),
      );
      expect(mockCreateCustomToken).not.toHaveBeenCalled();

      const logged = serializeLogCalls(collectLogCalls());
      expect(logged).not.toContain(lineEmail);
      expect(logged).not.toContain(existingUid);
      expect(logged).not.toContain(platformUid);
      const details = await promise.catch((e: HttpsError) => e.details);
      const detailsStr = JSON.stringify(details);
      expect(detailsStr).not.toContain(lineEmail);
      expect(detailsStr).not.toContain(existingUid);
      expect(detailsStr).not.toContain(platformUid);
    },
  );
});
