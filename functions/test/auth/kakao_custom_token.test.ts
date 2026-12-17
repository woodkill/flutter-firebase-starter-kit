/**
 * kakaoCustomToken onCall 회귀 테스트 (Phase 12 Task 3).
 *
 * RESEARCH Pattern D 의 6 케이스 (성공 / JWT 실패 / 미인증+미등록 /
 * 익명+미등록 seed / 기존 매핑 / 충돌 first-write-wins) + Pitfall 1/7
 * PII 회귀 1 케이스.
 *
 * 모든 jest.mock 호출은 hoist 되므로 src import 보다 먼저 정의되어야 한다
 * (firebase-functions-test 공식 권장 패턴 — ping.test.ts 와 동일).
 */

// firebase-functions/logger mock — read-only export 라 jest.spyOn 미동작.
jest.mock("firebase-functions/logger", () => ({
  info: jest.fn(),
  warn: jest.fn(),
  error: jest.fn(),
  debug: jest.fn(),
  log: jest.fn(),
}));

// OIDC 사용자 정보(userinfo) 호출용 전역 fetch mock — 이 시험 파일에만 걸린다.
// 바깥 describe 의 beforeEach 가 mockReset 으로 Once 대기열까지 비운다.
const fetchMock = jest.fn();
global.fetch = fetchMock as unknown as typeof fetch;

// secret 주입 — 배포 환경 의존 제거.
jest.mock("firebase-functions/params", () => ({
  defineSecret: () => ({value: () => "fake-rest-api-key"}),
}));

// jose — Phase 14 D-LINE-02 retroactive 마이그 후 caller 가 jose.jwtVerify 를
// 직접 호출하지 않는다. errors 클래스만 보존 (R5 PII regression / Phase 9.2 Gap B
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
// 단일 mock 함수가 resolve(payload) / reject(joseError) 로 14 시나리오 모두
// 시뮬레이션 가능. RESEARCH Pitfall 3 — 의도적 nonce mismatch 케이스가 mock
// 가로채기로 silently PASS 되지 않도록 reject path 도 명시.
const mockVerifyKakaoIdToken = jest.fn();
jest.mock("../../src/shared/oidc_verifier", () => ({
  createOidcVerifier: jest.fn(() => mockVerifyKakaoIdToken),
}));

// firebase-admin/auth — getAuth().createCustomToken / createUser
// / deleteUser / updateUser (정식 caller 자기 매핑 재로그인의 emailVerified
// 보상 · 가입 수단 재로그인 프로필 갱신이 helper 에서 호출) /
// getUserByEmail (정식 caller 이메일 블록 · 첫 가입 중복 이메일의 기존 수단
// 추론).
const mockCreateCustomToken = jest.fn().mockResolvedValue("MOCK_CUSTOM_TOKEN");
const mockCreateUser = jest.fn().mockResolvedValue({uid: "new-uid-pre"});
const mockDeleteUser = jest.fn().mockResolvedValue(undefined);
const mockUpdateUser = jest.fn().mockResolvedValue(undefined);
// Phase 9.2 Gap B — default: auth/user-not-found (lookup 시 충돌 없음 의도).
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
// Phase 16 D-13/D-14 (Plan 16-03 Task 3.2) — termsAcceptanceSnapshot mirror
// 의 users/{uid}.set 호출 mock. transaction 외부의 직접 set merge — endpoint
// 본체 마지막 단계 (createCustomToken 성공 후).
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
    // Phase 16 D-13/D-14 — Timestamp.fromDate sentinel — 5 필드 mirror 의
    // acceptedAt 변환 검증용 mock. ISO 문자열 round-trip 검증.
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
// eslint-disable-next-line import/first
import {serializeLogCalls} from "../mocks/log_calls";

const infoMock = logger.info as unknown as jest.Mock;
const warnMock = logger.warn as unknown as jest.Mock;
const errorMock = logger.error as unknown as jest.Mock;
// WR-02 mirror (from LINE Phase 14 review) — debug/log 도 PII sentinel
// 검사 배열 (allLogCalls) 에 포함. mock 선언 (line 17-18) 에 이미 등록되어
// 있으나 sentinel 배열에는 누락되어 있었다 — production code 가 향후
// logger.debug / log 추가 시 PII 회귀 silently merge 차단.
const debugMock = logger.debug as unknown as jest.Mock;
const logMock = logger.log as unknown as jest.Mock;
// Phase 14 D-LINE-02 — caller 는 createOidcVerifier 가 반환한 verifier 함수만
// 호출. `mockVerifyKakaoIdToken.mockResolvedValue(payload)` 로 검증된 payload
// 시뮬레이션 + `.mockRejectedValue(joseError)` 로 JWT 검증 실패 시뮬레이션.

afterAll(() => testEnv.cleanup());

// 카카오 공식 문서 「OIDC: 사용자 정보 조회」 의 성공 응답 예제 본문을 글자
// 그대로 옮긴 fixture (https://developers.kakao.com/docs/ko/kakaologin/rest-api).
const KAKAO_USERINFO_EXAMPLE: Record<string, unknown> = {
  "sub": "123456789",
  "name": "홍길동",
  "nickname": "홍길동",
  "picture": "${IMAGE_PATH}",
  "email": "sample@sample.com",
  "email_verified": true,
  "gender": "male",
  "birthdate": "2002-11-30",
  "phone_number": "+82 00-0000-0000",
  "phone_number_verified": true,
};

/**
 * userinfo fetch mock — 200 + 주어진 JSON 본문.
 *
 * @param {unknown} body `resp.json()` 이 돌려줄 본문.
 */
function mockUserinfoOk(body: unknown) {
  fetchMock.mockResolvedValueOnce({
    ok: true,
    status: 200,
    json: async () => body,
  });
}

/**
 * userinfo fetch mock — 임의 status (4xx/5xx). 본문은 공식 예제 그대로.
 *
 * @param {number} status HTTP status 코드.
 */
function mockUserinfoStatus(status: number) {
  fetchMock.mockResolvedValueOnce({
    ok: status >= 200 && status < 300,
    status,
    json: async () => KAKAO_USERINFO_EXAMPLE,
  });
}

/**
 * 주어진 name 을 가진 Error 를 만든다 (TimeoutError · SyntaxError 흉내).
 *
 * @param {string} name `err.name` 값.
 * @return {Error} name 이 바뀐 Error.
 */
function namedError(name: string): Error {
  const err = new Error(`simulated ${name}`);
  err.name = name;
  return err;
}

/**
 * userinfo fetch mock — fetch 자체가 reject (헤더 전 timeout · 네트워크).
 *
 * @param {string} name reject 하는 Error 의 name.
 */
function mockUserinfoReject(name: string) {
  fetchMock.mockRejectedValueOnce(namedError(name));
}

/**
 * userinfo fetch mock — 200 이지만 `resp.json()` 이 reject (본문 읽기
 * timeout · JSON parse 실패).
 *
 * @param {string} name `resp.json()` 이 reject 하는 Error 의 name.
 */
function mockUserinfoJsonReject(name: string) {
  fetchMock.mockResolvedValueOnce({
    ok: true,
    status: 200,
    json: async () => {
      throw namedError(name);
    },
  });
}

describe("kakaoCustomToken onCall", () => {
  beforeEach(() => {
    jest.clearAllMocks();
    // clearAllMocks 는 mockResolvedValueOnce 대기열을 비우지 않는다.
    fetchMock.mockReset();
    mockCreateCustomToken.mockResolvedValue("MOCK_CUSTOM_TOKEN");
    mockCreateUser.mockResolvedValue({uid: "new-uid-pre"});
    // Phase 9.2 Gap B default — auth/user-not-found (lookup 시 충돌 없음).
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
  it("성공: ID Token 검증 + 익명 호출자 사전 createUser uid 로 Identity Index 신규 등록 + Custom Token 발급", async () => {
    mockVerifyKakaoIdToken.mockResolvedValue({
      sub: "kakao-user-456",
      nonce: "client-nonce",
    });
    mockIdxGet.mockResolvedValue({exists: false});
    mockTxGet.mockResolvedValue({exists: false});

    const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
    const result = (await wrapped({
      auth: anonymousCallerAuth("anon-uid-1"),
      app: {appId: "test"},
      data: {idToken: "FAKE_JWT", nonce: "client-nonce"},
    } as never)) as {
      customToken: string;
      uid: string;
      isNewUser: boolean;
    };

    expect(result.customToken).toBe("MOCK_CUSTOM_TOKEN");
    // D-02 — 익명 호출은 미인증 호출과 같다: 사전 createUser uid 로 가입.
    expect(result.uid).toBe("new-uid-pre");
    expect(result.isNewUser).toBe(true);
    expect(mockCreateUser).toHaveBeenCalledTimes(1);
    // Phase 14 D-LINE-02 — helper 호출 인자 검증 (caller 가 idToken + raw nonce
    // 만 전달, issuer/aud/alg 은 module-level factory 호출에서 lock).
    expect(mockVerifyKakaoIdToken).toHaveBeenCalledWith(
      "FAKE_JWT",
      "client-nonce",
    );
    // Phase 9.2 Gap B 옵션 C — email 부재 시 두 번째 인자 undefined.
    expect(mockCreateCustomToken).toHaveBeenCalledWith(
      "new-uid-pre",
      undefined,
    );
    // PII 금지 sentinel — info 호출 payload 에 토큰 본문 미포함.
    const infoCalls = infoMock.mock.calls;
    expect(infoCalls.length).toBeGreaterThanOrEqual(1);
  });

  it("ID Token 검증 실패 → 공용 매핑 표로 분류", async () => {
    mockVerifyKakaoIdToken.mockRejectedValue(
      new (jose.errors.JOSEError as new (m: string) => Error)("bad signature"),
    );
    const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
    await expect(
      wrapped({
        app: {appId: "test"},
        data: {idToken: "BAD", nonce: "n"},
      } as never),
    ).rejects.toBeInstanceOf(HttpsError);
    // 분기 진입 검증 — warn mock 으로 catch 블록 도달 확인.
    expect(warnMock).toHaveBeenCalledWith(
      expect.any(String),
      expect.objectContaining({event: "kakao_jwt_verify_failed"}),
    );
  });

  it("미인증 + 미등록 → preCreatedUid 경로로 새 UID 자동 생성", async () => {
    mockVerifyKakaoIdToken.mockResolvedValue({
      sub: "kakao-user-new",
      nonce: "n",
    });
    mockIdxGet.mockResolvedValue({exists: false});
    mockTxGet.mockResolvedValue({exists: false});

    const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
    const result = (await wrapped({
      app: {appId: "test"},
      data: {idToken: "FAKE", nonce: "n"},
    } as never)) as {customToken: string; uid: string; isNewUser: boolean};

    expect(result.uid).toBe("new-uid-pre");
    expect(result.isNewUser).toBe(true);
    expect(mockCreateUser).toHaveBeenCalledTimes(1);
  });

  it(
    // eslint-disable-next-line max-len
    "T-36.1-CT-KAKAO-01: 익명 호출자 + 미등록 → 사전 createUser uid 로 새 계정 · 등록 · 약관 기록이 새 uid 문서 (익명 uid 미사용)",
    async () => {
      mockVerifyKakaoIdToken.mockResolvedValue({
        sub: "kakao-anon",
        nonce: "n",
      });
      mockIdxGet.mockResolvedValue({exists: false});
      mockTxGet.mockResolvedValue({exists: false});
      mockUserDocSet.mockClear();

      const snapshot = {
        version: 1,
        service: true,
        privacy: true,
        marketing: false,
        acceptedAt: "2026-05-29T12:00:00.000Z",
      };

      const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
      const result = (await wrapped({
        auth: anonymousCallerAuth("anon-seed-uid"),
        app: {appId: "test"},
        data: {
          idToken: "FAKE",
          nonce: "n",
          termsAcceptanceSnapshot: snapshot,
        },
      } as never)) as {customToken: string; uid: string; isNewUser: boolean};

      // D-02 — 익명 호출은 미인증 호출과 같다: 사전 createUser uid 로 가입.
      expect(result.uid).toBe("new-uid-pre");
      expect(result.isNewUser).toBe(true);
      expect(mockCreateUser).toHaveBeenCalledTimes(1);
      expect(mockCreateCustomToken.mock.calls[0][0]).toBe("new-uid-pre");
      // D-01 — 둘러보기 익명 계정은 지우지도 고치지도 않는다.
      expect(mockDeleteUser).not.toHaveBeenCalled();
      expect(mockUpdateUser).not.toHaveBeenCalled();
      // 약관 기록 1회 — 등록 tx · 약관 기록 모두 새 uid 문서다.
      expect(mockUserDocSet).toHaveBeenCalledTimes(1);
      const userDocIds = mockDocIds
        .filter(([name]) => name === "users")
        .map(([, id]) => id);
      expect(userDocIds.length).toBeGreaterThanOrEqual(1);
      expect(userDocIds.every((id) => id === "new-uid-pre")).toBe(true);
      expect(userDocIds).not.toContain("anon-seed-uid");
    },
  );

  it(
    // eslint-disable-next-line max-len
    "reauth-login-auto-merge: 비익명 호출자 + 미등록 identity → permission-denied (caller_identity_mismatch) + 발급 · 등록 · 프로필 변경 0",
    async () => {
      mockVerifyKakaoIdToken.mockResolvedValue({
        sub: "kakao-unlinked",
        nonce: "n",
        email: "PII_IDP_EMAIL@example.com",
        email_verified: true,
        nickname: "PII IdP Nick",
        picture: "https://idp.example.com/PII_photo.jpg",
      });
      mockIdxGet.mockResolvedValue({exists: false});
      mockTxGet.mockResolvedValue({exists: false});

      const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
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

  it(
    // eslint-disable-next-line max-len
    "reauth-login-auto-merge: 비익명 호출자 + 다른 계정에 매핑된 identity → permission-denied (시트용 already-exists 아님)",
    async () => {
      mockVerifyKakaoIdToken.mockResolvedValue({
        sub: "kakao-unlinked",
        nonce: "n",
        email: "PII_IDP_EMAIL@example.com",
        email_verified: true,
        nickname: "PII IdP Nick",
        picture: "https://idp.example.com/PII_photo.jpg",
      });
      mockIdxGet.mockResolvedValue({
        exists: true,
        data: () => ({firebaseUid: "other-V"}),
      });
      mockTxGet.mockResolvedValue({
        exists: true,
        data: () => ({firebaseUid: "other-V"}),
      });

      const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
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

  it(
    "기존 매핑 + 미인증 호출자 → 그 firebaseUid 재사용 (정상 path, R3 conflictKind null)",
    async () => {
      // 미인증 호출 + 기존 매핑 → conflictKind null → 정상 customToken 발급
      // (익명 호출도 같은 결과 — Phase 36.1 D-03).
      // 이 케이스가 "기존 매핑 정상 재사용" 의 진짜 시나리오 (재로그인 등).
      mockVerifyKakaoIdToken.mockResolvedValue({
        sub: "kakao-existing",
        nonce: "n",
      });
      mockIdxGet.mockResolvedValue({exists: true});
      mockTxGet.mockResolvedValue({
        exists: true,
        data: () => ({firebaseUid: "existing-uid-9"}),
      });

      const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
      const result = (await wrapped({
        // auth 없음 — 미인증 (재로그인) 호출.
        app: {appId: "test"},
        data: {idToken: "FAKE", nonce: "n"},
      } as never)) as {customToken: string; uid: string; isNewUser: boolean};

      expect(result.uid).toBe("existing-uid-9");
      expect(result.isNewUser).toBe(false);
      // Phase 9.2 Gap B 옵션 C — email 부재 시 두 번째 인자 undefined.
      expect(mockCreateCustomToken).toHaveBeenCalledWith(
        "existing-uid-9",
        undefined,
      );
    },
  );

  it(
    // eslint-disable-next-line max-len
    "기존 매핑 + 동일 callerUid (재로그인) → 그 firebaseUid 재사용 (D-12, R3 conflictKind null)",
    async () => {
      // R3 (Plan 12.1-06): callerUid === existing.firebaseUid 면 충돌 아님 →
      // conflictKind null → 정상 customToken 발급. 이 시나리오는 *재로그인* —
      // 동일 사용자가 idle 후 재진입, 같은 UID 보존.
      mockVerifyKakaoIdToken.mockResolvedValue({
        sub: "kakao-rerun",
        nonce: "n",
      });
      // reauth-login-auto-merge: 비익명 caller 가드가 비-tx 스냅샷의
      // firebaseUid 를 읽으므로 실제 문서 shape (data 포함) 로 둔다.
      mockIdxGet.mockResolvedValue({
        exists: true,
        data: () => ({firebaseUid: "existing-uid-9"}),
      });
      mockTxGet.mockResolvedValue({
        exists: true,
        data: () => ({firebaseUid: "existing-uid-9"}),
      });

      const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
      const result = (await wrapped({
        // 동일 UID 재로그인 — 정식 로그인 세션 (자기 매핑이라 가드 통과).
        auth: signedInCallerAuth("existing-uid-9"),
        app: {appId: "test"},
        data: {idToken: "FAKE", nonce: "n"},
      } as never)) as {customToken: string; uid: string; isNewUser: boolean};

      // first-write-wins — identity_index 의 firebaseUid 가 우선.
      expect(result.uid).toBe("existing-uid-9");
      expect(result.isNewUser).toBe(false);
    },
  );

  it(
    // eslint-disable-next-line max-len
    "PII 금지 — logger 에 idToken / payload.email / kakao_account 본문 미노출 (Pitfall 1/7)",
    async () => {
      mockVerifyKakaoIdToken.mockResolvedValue({
        sub: "kakao-456",
        email: "secret@test.com",
        kakao_account: {profile: {nickname: "secret-nickname"}},
        nonce: "n",
      });
      mockIdxGet.mockResolvedValue({exists: false});
      mockTxGet.mockResolvedValue({exists: false});

      const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
      await wrapped({
        auth: anonymousCallerAuth("anon-pii"),
        app: {appId: "test"},
        data: {idToken: "JWT_BODY", nonce: "n"},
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
      expect(logged).not.toContain("secret@test.com");
      expect(logged).not.toContain("secret-nickname");
      expect(logged).not.toContain("JWT_BODY");
      expect(logged).not.toContain("kakao_account");
    },
  );

  // R3 (Plan 12.1-06 / BL-04 + WR-06) — D-32 caller throw responsibility.
  // helper 가 conflictKind 로 detect → caller 가 try/catch + switch 로 안전한
  // already-exists HttpsError 변환 (email enumeration 차단 + 사용자 recovery
  // 가능). helper 의 unexpected throw 는 internal 매핑.
  it(
    // eslint-disable-next-line max-len
    "R3: email collision (createUser auth/email-already-exists) → already-exists HttpsError + logger.warn",
    async () => {
      mockVerifyKakaoIdToken.mockResolvedValue({
        sub: "kakao-collision",
        email: "collision@example.com",
        nonce: "n",
      });
      // helper 의 idxRef.get() 가 미존재 + 미인증 → createUser 호출 → email
      // collision rejection. helper 가 conflictKind: 'email_in_use' 반환,
      // caller 가 already-exists throw.
      mockIdxGet.mockResolvedValue({exists: false});
      mockCreateUser.mockRejectedValueOnce(
        Object.assign(new Error("email exists"), {
          code: "auth/email-already-exists",
        }),
      );

      const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
      // firebase-functions/https HttpsError — code 는 prefix 없는 형식
      // ("already-exists"), message 는 두 번째 인자 그대로 (.message 속성).
      const promise = wrapped({
        app: {appId: "test"},
        data: {idToken: "FAKE", nonce: "n"},
      } as never);
      await expect(promise).rejects.toBeInstanceOf(HttpsError);
      await expect(promise).rejects.toMatchObject({
        code: "already-exists",
      });
      // 16-13: details.existingProvider 전달. createUser path + getUserByEmail
      // default(auth/user-not-found) → provider 추론 실패 → 'unknown' fallback.
      await expect(promise).rejects.toMatchObject({
        details: {existingProvider: "unknown"},
      });
      try {
        await promise;
      } catch (err: unknown) {
        expect((err as HttpsError).code).toBe("already-exists");
        expect((err as HttpsError).message).toBe(
          "errorAccountExistsWithDifferentCredential",
        );
      }

      expect(warnMock).toHaveBeenCalledWith(
        expect.any(String),
        expect.objectContaining({event: "kakao_email_collision"}),
      );
      // PII 회귀 — collision email 본문이 logger payload 에 미노출.
      // WR-02 mirror — debug/log 도 sentinel 배열 포함.
      const allLogCalls = [
        ...infoMock.mock.calls,
        ...warnMock.mock.calls,
        ...errorMock.mock.calls,
        ...debugMock.mock.calls,
        ...logMock.mock.calls,
      ];
      const logged = serializeLogCalls(allLogCalls);
      expect(logged).not.toContain("collision@example.com");
    },
  );

  it(
    // eslint-disable-next-line max-len
    "R3: anonymous + existing kakao identity → 매핑 uid 로그인 (already-exists 아님 · 게스트 데이터 미이전)",
    async () => {
      mockVerifyKakaoIdToken.mockResolvedValue({
        sub: "kakao-existing",
        nonce: "n",
      });
      // 익명 사용자 'anon-A' 가 *기존* kakao identity 'existing-B' 로 로그인
      // 시도 — 익명 호출은 미인증 호출과 같아 매핑 uid 로 로그인한다(D-03).
      mockIdxGet.mockResolvedValue({exists: true});
      mockTxGet.mockResolvedValue({
        exists: true,
        data: () => ({firebaseUid: "existing-B"}),
      });

      const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
      const result = (await wrapped({
        auth: anonymousCallerAuth("anon-A"),
        app: {appId: "test"},
        data: {idToken: "FAKE", nonce: "n"},
      } as never)) as {customToken: string; uid: string; isNewUser: boolean};

      expect(result.customToken).toBe("MOCK_CUSTOM_TOKEN");
      expect(result.uid).toBe("existing-B");
      expect(result.isNewUser).toBe(false);
      expect(mockCreateCustomToken).toHaveBeenCalledTimes(1);
      expect(mockCreateCustomToken).toHaveBeenCalledWith(
        "existing-B",
        undefined,
      );
      // 새 계정 · 이메일 조회 · 익명 계정 정리 모두 없다.
      expect(mockCreateUser).not.toHaveBeenCalled();
      expect(mockGetUserByEmail).not.toHaveBeenCalled();
      expect(mockDeleteUser).not.toHaveBeenCalled();
      // 충돌 · 가드 경고 없음 — 재로그인은 정상 경로다.
      const warnEvents = warnMock.mock.calls.map(
        (args) => (args[1] as {event?: string} | undefined)?.event,
      );
      expect(warnEvents).not.toContain("kakao_email_collision");
      expect(warnEvents).not.toContain("kakao_caller_identity_mismatch");
      const userDocIds = mockDocIds
        .filter(([name]) => name === "users")
        .map(([, id]) => id);
      expect(userDocIds).not.toContain("anon-A");
    },
  );

  it(
    // eslint-disable-next-line max-len
    "R3: helper unexpected throw → internal HttpsError + logger.error (event: identity_index_failed)",
    async () => {
      mockVerifyKakaoIdToken.mockResolvedValue({sub: "kakao-fail", nonce: "n"});
      // helper 의 idxRef.get() 이 firestore 오류 throw — caller 가 catch 하여
      // internal 로 매핑.
      mockIdxGet.mockRejectedValueOnce(new Error("firestore unavailable"));

      const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
      const promise = wrapped({
        app: {appId: "test"},
        data: {idToken: "FAKE", nonce: "n"},
      } as never);
      await expect(promise).rejects.toBeInstanceOf(HttpsError);
      await expect(promise).rejects.toMatchObject({code: "internal"});
      try {
        await promise;
      } catch (err: unknown) {
        expect((err as HttpsError).message).toBe("errorUnknown");
      }

      expect(errorMock).toHaveBeenCalledWith(
        expect.any(String),
        expect.objectContaining({event: "identity_index_failed"}),
      );
      // PII 회귀 — err.message ('firestore unavailable') 본문 미노출.
      // WR-02 mirror — error 만이 아닌 info/warn/debug/log 전체 sentinel 검사.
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
    },
  );

  it(
    "R3: 정상 path (conflictKind null) → customToken 정상 발급 + throw 안 함",
    async () => {
      mockVerifyKakaoIdToken.mockResolvedValue({
        sub: "kakao-normal",
        nonce: "n",
      });
      // 미인증 + 미등록 + createUser 정상 → conflictKind null → caller 가 throw
      // 분기 미진입.
      mockIdxGet.mockResolvedValue({exists: false});
      mockTxGet.mockResolvedValue({exists: false});

      const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
      const result = (await wrapped({
        app: {appId: "test"},
        data: {idToken: "FAKE", nonce: "n"},
      } as never)) as {customToken: string; uid: string; isNewUser: boolean};

      expect(result.customToken).toBe("MOCK_CUSTOM_TOKEN");
      expect(result.uid).toBe("new-uid-pre");
      expect(result.isNewUser).toBe(true);
      // R3 throw 분기에 미진입 — kakao_email_collision warn 호출 0회.
      const r3WarnCalls = warnMock.mock.calls.filter((args) => {
        const ev = (args[1] as {event?: string})?.event;
        return ev === "kakao_email_collision";
      });
      expect(r3WarnCalls.length).toBe(0);
    },
  );

  // R5 (Plan 12.1-07 / WR-03, D-40) — jose 에러 code 비-PII 로깅.
  // catch 블록 (line 91-101) 이 err.code ?? err.name 만 logger.warn 의 code
  // 필드로 노출. err.message / err.payload 본문 절대 미포함 (Pitfall 7).
  // jose 6.x JOSEError.code 는 stable public property
  // ([VERIFIED via Context7] panva/jose).
  it(
    // eslint-disable-next-line max-len
    "R5: JWTClaimValidationFailed → logger.warn 의 code 필드 = ERR_JWT_CLAIM_VALIDATION_FAILED",
    async () => {
      // ErrCtor cast — 실제 jose 의 생성자는 (message, payload, claim?,
      // reason?) 다인자이지만 본 파일 상단 jose mock factory 는 단일 인자.
      // code 필드는 mock constructor 가 자동 설정한다 (jose 6.x 의
      // stable public property 의미론 그대로).
      const ErrCtor = jose.errors.JWTClaimValidationFailed as unknown as new (
        m: string
      ) => Error;
      const err = new ErrCtor("bad nonce");
      mockVerifyKakaoIdToken.mockRejectedValue(err);

      const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
      await expect(
        wrapped({
          app: {appId: "test"},
          data: {idToken: "FAKE", nonce: "n"},
        } as never),
      ).rejects.toMatchObject({
        // WR-01 (Phase 15 리뷰): IdP 자격증명 거부 = `unauthenticated`.
        code: "unauthenticated",
        message: "errorInvalidCredentials",
      });

      expect(warnMock).toHaveBeenCalledWith(
        expect.any(String),
        expect.objectContaining({
          event: "kakao_jwt_verify_failed",
          code: "ERR_JWT_CLAIM_VALIDATION_FAILED",
        }),
      );
    },
  );

  it(
    "R5: PII regression — JOSEError.message PII sentinel 미노출 (Pitfall 7)",
    async () => {
      const sentinel =
        "PII_SENTINEL_secret@example.com_kakao_account_nickname";
      const ErrCtor = jose.errors.JWTClaimValidationFailed as unknown as new (
        m: string
      ) => Error;
      const err = new ErrCtor(sentinel);
      mockVerifyKakaoIdToken.mockRejectedValue(err);

      const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
      await expect(
        wrapped({
          app: {appId: "test"},
          data: {idToken: "FAKE", nonce: "n"},
        } as never),
      ).rejects.toBeInstanceOf(Error);

      // 모든 log call 에서 sentinel + 분해 토큰 미포함 검증.
      // WR-02 mirror — debug/log 도 sentinel 배열 포함.
      const allLogCalls = [
        ...infoMock.mock.calls,
        ...warnMock.mock.calls,
        ...errorMock.mock.calls,
        ...debugMock.mock.calls,
        ...logMock.mock.calls,
      ];
      const logged = serializeLogCalls(allLogCalls);
      expect(logged).not.toContain(sentinel);
      expect(logged).not.toContain("secret@example.com");
      expect(logged).not.toContain("nickname");
    },
  );

  it(
    "R5: 비-jose Error 도 err.name fallback (errCode = Error.name)",
    async () => {
      // TypeError 같은 일반 Error throw → err instanceof Error 분기 →
      // errCode = err.name = 'TypeError'.
      //
      // WR-02 (Phase 15 리뷰): 비-JOSEError 는 fetch 계열 실패 (DNS /
      // ECONNREFUSED) 가 대부분이므로 `unavailable` (transient) 로 매핑한다.
      // 이전에는 이 경로만 `internal` 로 빠져 한 가지 장애 계열이 세 갈래로
      // 흩어졌다 (Naver 는 같은 계열을 `unavailable` 하나로 모은다).
      const err = new TypeError("unrelated type error");
      mockVerifyKakaoIdToken.mockRejectedValue(err);

      const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
      await expect(
        wrapped({
          app: {appId: "test"},
          data: {idToken: "FAKE", nonce: "n"},
        } as never),
      ).rejects.toMatchObject({
        code: "unavailable",
        message: "errorServiceUnavailable",
      });

      expect(warnMock).toHaveBeenCalledWith(
        expect.any(String),
        expect.objectContaining({
          event: "kakao_jwt_verify_failed",
          code: "TypeError",
        }),
      );
    },
  );

  // Phase 13 — see ROADMAP.md
  // D-54 retroactive — RESEARCH Example C 패턴 verbatim 인용 (line 1442-1461).
  // 기존 R5 PII regression (line 503-537) 가 sentinel
  // "PII_SENTINEL_secret@example.com_kakao_account_nickname" 으로 검증 중인데,
  // 본 케이스는 다른 sentinel 분해 토큰 (email@test.com / PII_NICK) 으로 추가
  // 검증 — Phase 13 fetch + Phase 12 jose retroactive 의 sentinel 통일성 + by-
  // construction 한계 보강 (catch 메시지에 logger 추가 시 RED).
  it(
    // eslint-disable-next-line max-len
    "T-13-PII-KAKAO-RETRO-01: D-54 retroactive — jose error message PII sentinel 강화",
    async () => {
      const sentinel =
        "PII_SENTINEL_email@test.com_kakao_account_PII_NICK";
      const ErrCtor = jose.errors.JWTClaimValidationFailed as unknown as new (
        m: string
      ) => Error;
      const err = new ErrCtor(sentinel);
      mockVerifyKakaoIdToken.mockRejectedValue(err);

      const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
      await expect(
        wrapped({
          app: {appId: "test"},
          data: {idToken: "FAKE", nonce: "n"},
        } as never),
      ).rejects.toBeInstanceOf(Error);

      // Phase 13 신규 sentinel — 모든 logger call (info/warn/error) 에서
      // sentinel + 분해 토큰 미노출 검증.
      // WR-02 mirror — debug/log 도 sentinel 배열 포함.
      const allLogCalls = [
        ...infoMock.mock.calls,
        ...warnMock.mock.calls,
        ...errorMock.mock.calls,
        ...debugMock.mock.calls,
        ...logMock.mock.calls,
      ];
      const logged = serializeLogCalls(allLogCalls);
      expect(logged).not.toContain(sentinel);
      expect(logged).not.toContain("email@test.com");
      expect(logged).not.toContain("PII_NICK");
    },
  );

  // CR-01 (Phase 13 review carry-forward): createCustomToken throw → internal
  // + errorUnknown 매핑 회귀 가드. err.message 본문은 logger 에 미노출
  // (PII 금지 D-08).
  it(
    // eslint-disable-next-line max-len
    "T-13-PII-KAKAO-RETRO-02: createCustomToken throw → internal + errorUnknown + err.message 미노출",
    async () => {
      // 정상 JWT 검증 통과 → resolveIdentity 통과 시뮬레이션.
      mockVerifyKakaoIdToken.mockResolvedValue({
        sub: "kakao-uid-token-fail",
        nonce: "n",
      });
      mockIdxGet.mockResolvedValue({exists: false});
      mockTxGet.mockResolvedValue({exists: false});
      // admin SDK throw 시뮬레이션 — err.message 에 PII sentinel 삽입.
      const sdkErr = Object.assign(
        new Error("PII_SENTINEL_KAKAO_TOKEN_FAIL_MSG"),
        {name: "FirebaseAuthError"},
      );
      mockCreateCustomToken.mockRejectedValueOnce(sdkErr);

      const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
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
          event: "kakao_custom_token_create_failed",
          code: "FirebaseAuthError",
        }),
      );
      // GAP 4 (debug kakao-custom-token-create-fail) — 발급이 쓰기보다
      // 먼저라 identity_index · users 쓰기 0, 미리 만든 Auth 사용자는 지운다.
      expect(mockTxSet).not.toHaveBeenCalled();
      expect(mockDeleteUser).toHaveBeenCalledWith("new-uid-pre");
      // PII 회귀 — err.message 본문 logger 미노출.
      // WR-02 mirror — debug/log 도 sentinel 배열 포함.
      // Phase 20 리뷰 WR-07 — 직렬화는 운영 logger message 를 포함하는(상한
      // 없는) inspect(serializeLogCalls). 운영은 inspect 기본 옵션(depth 2 ·
      // 문자열 10000자 · 배열 100개)으로 자른다. payload 에 Error 객체가
      // 실려도 원문이 보인다.
      const allLogCalls = [
        ...infoMock.mock.calls,
        ...warnMock.mock.calls,
        ...errorMock.mock.calls,
        ...debugMock.mock.calls,
        ...logMock.mock.calls,
      ];
      expect(serializeLogCalls(allLogCalls)).not.toContain(
        "PII_SENTINEL_KAKAO_TOKEN_FAIL_MSG",
      );
    },
  );

  // GAP 4 (debug kakao-custom-token-create-fail · 20-16) — 익명 caller 의
  // 신규 identity 에서 서명 권한 거부. 실패 문서 0 · 로그 code = err.code.
  it(
    // eslint-disable-next-line max-len
    "GAP4-KAKAO: 익명 caller 신규 등록 중 발급 실패 → 사전 uid 정리 (deleteUser) · identity_index · users 쓰기 0 · code=err.code",
    async () => {
      mockVerifyKakaoIdToken.mockResolvedValue({sub: "kakao-gap4", nonce: "n"});
      mockIdxGet.mockResolvedValue({exists: false});
      mockTxGet.mockResolvedValue({exists: false});
      mockCreateCustomToken.mockRejectedValueOnce(
        Object.assign(new Error("PII_SENTINEL_GAP4_MSG"), {
          code: "auth/insufficient-permission",
        }),
      );

      const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
      await expect(
        wrapped({
          auth: anonymousCallerAuth("anon-gap4"),
          app: {appId: "test"},
          data: {idToken: "FAKE", nonce: "n"},
        } as never),
      ).rejects.toMatchObject({code: "internal", message: "errorUnknown"});

      // D-02 — 익명 호출도 사전 createUser uid 로 가입을 시도한다.
      expect(mockCreateUser).toHaveBeenCalledTimes(1);
      expect(mockCreateCustomToken).toHaveBeenCalledWith(
        "new-uid-pre",
        undefined,
      );
      expect(mockTxSet).not.toHaveBeenCalled();
      expect(mockTxUpdate).not.toHaveBeenCalled();
      expect(mockUpdateUser).not.toHaveBeenCalled();
      // 이 호출이 만든 사전 uid 만 정리한다 — 익명 caller 는 지우지 않는다(D-01).
      expect(mockDeleteUser).toHaveBeenCalledTimes(1);
      expect(mockDeleteUser).toHaveBeenCalledWith("new-uid-pre");
      expect(mockDeleteUser).not.toHaveBeenCalledWith("anon-gap4");
      expect(errorMock).toHaveBeenCalledTimes(1);
      expect(errorMock).toHaveBeenCalledWith(
        expect.any(String),
        {
          event: "kakao_custom_token_create_failed",
          code: "auth/insufficient-permission",
        },
      );
      // IN-11 — 같은 catch 에 다른 logger 메서드로 원문이 새도 잡도록 다섯
      // 메서드 전부를 훑는다 (RETRO-02 의 allLogCalls 와 같은 꼴). 직렬화는
      // serializeLogCalls(inspect) — Error 의 message · stack 은 열거 불가라
      // JSON.stringify 로는 Error 객체째 실린 원문이 보이지 않는다.
      const allLogCalls = [
        ...infoMock.mock.calls,
        ...warnMock.mock.calls,
        ...errorMock.mock.calls,
        ...debugMock.mock.calls,
        ...logMock.mock.calls,
      ];
      expect(serializeLogCalls(allLogCalls)).not.toContain(
        "PII_SENTINEL_GAP4_MSG",
      );
    },
  );

  // Phase 9.2 Gap B (HUMAN-UAT 2026-05-11) — Kakao Custom Token 익명(= 미인증)
  // 첫 가입의 email collision detect integration — 사전 createUser 가 중복
  // 이메일로 거부되면 already-exists 로 끝난다(Phase 36.1).
  // Naver 와 동일 결함 사전 차단 — Custom Token architecture 동일
  // (resolveIdentity helper 공유). 회귀 가드 의무.
  it(
    // eslint-disable-next-line max-len
    "T-12-KAKAO-CT-COLLISION-A1: 익명 첫 가입 + Kakao email + Google 가입자 → createUser 중복 이메일 → already-exists + createCustomToken 미호출",
    async () => {
      mockVerifyKakaoIdToken.mockResolvedValue({
        sub: "kakao-user-collision",
        nonce: "kakao-nonce-test",
        email: "PII_COLLISION_email@kakao.com",
      });
      mockIdxGet.mockResolvedValue({exists: false});
      // D-02 · D-12 — 익명 첫 가입도 사전 createUser 를 지나고, 같은 이메일
      // 주인이 있으면 auth/email-already-exists 로 거부된다.
      mockCreateUser.mockRejectedValueOnce(
        Object.assign(new Error("email exists"), {
          code: "auth/email-already-exists",
        }),
      );
      // Gap B 핵심 — admin.auth().getUserByEmail 가 Google 가입자 반환.
      mockGetUserByEmail.mockReset();
      mockGetUserByEmail.mockResolvedValueOnce({
        uid: "google-uid-existing",
        providerData: [
          {providerId: "google.com", uid: "google-platform-id-PII"},
        ],
      });

      const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
      const promise = wrapped({
        auth: anonymousCallerAuth("anon-uid-test"), // 익명 첫 가입 시나리오.
        app: {appId: "test"},
        data: {idToken: "kakao-token-test", nonce: "kakao-nonce-test"},
      } as never);
      await expect(promise).rejects.toBeInstanceOf(HttpsError);
      await expect(promise).rejects.toMatchObject({
        code: "already-exists",
        message: "errorAccountExistsWithDifferentCredential",
      });
      // 16-13: createUser catch (getUserByEmail providerData google) →
      // details.existingProvider = 'google' (mapProviderDataToProviderId 매핑).
      await expect(promise).rejects.toMatchObject({
        details: {existingProvider: "google"},
      });

      // caller switch 분기 logger event 발동 검증.
      expect(warnMock).toHaveBeenCalledWith(
        expect.any(String),
        expect.objectContaining({event: "kakao_email_collision"}),
      );
      // 옵션 C 의 미도달 invariant — early throw → createCustomToken 미발급.
      expect(mockCreateCustomToken).not.toHaveBeenCalled();

      // PII regression sentinel — email / IdP user_id 본문 logger 미노출.
      // WR-02 mirror — debug/log 도 sentinel 배열 포함.
      const allLogCalls = [
        ...infoMock.mock.calls,
        ...warnMock.mock.calls,
        ...errorMock.mock.calls,
        ...debugMock.mock.calls,
        ...logMock.mock.calls,
      ];
      const logged = serializeLogCalls(allLogCalls);
      expect(logged).not.toContain("PII_COLLISION_email@kakao.com");
      expect(logged).not.toContain("google-platform-id-PII");
      // 16-13: throw details 직렬화에 email/platform-uid 본문 미포함
      // (slug-only invariant). 'google' slug 만 노출.
      const thrownDetails = await promise.catch((e: HttpsError) => e.details);
      const detailsStr = JSON.stringify(thrownDetails);
      expect(detailsStr).not.toContain("PII_COLLISION_email@kakao.com");
      expect(detailsStr).not.toContain("google-platform-id-PII");
    },
  );

  // Plan 16-17 (A4 finding 2026-06-11) — CT↔CT 매트릭스. Kakao caller 가
  // 다른 Custom Token 기존 계정(providerData 비어 있음)을 identity_index
  // 역조회로 정확히 라벨링한다. A4 시나리오의 양방향 중 Naver→Kakao 방향
  // (naver_custom_token.test.ts 의 T-16-17-NAVER-CT-EXISTING-01 이 반대 방향).
  it.each([
    ["naver", "PII_NAVER_UID_EXISTING"],
    ["line", "PII_LINE_UID_EXISTING"],
  ])(
    // eslint-disable-next-line max-len
    "T-16-17-KAKAO-CT-EXISTING (A4 매트릭스): 익명 첫 가입 + 기존 %s Custom Token 계정 이메일 → createUser 중복 이메일 → details.existingProvider 가 그 slug",
    async (existingProvider: string, existingUid: string) => {
      mockVerifyKakaoIdToken.mockResolvedValue({
        sub: `kakao-ct-${existingProvider}`,
        nonce: "kakao-nonce-test",
        email: "PII_CT_MATRIX_email@kakao.com",
      });
      mockIdxGet.mockResolvedValue({exists: false});
      // D-02 · D-12 — 첫 가입 createUser 가 같은 이메일로 거부된다.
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
        docs: [{data: () => ({provider: existingProvider})}],
      });

      const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
      const promise = wrapped({
        auth: anonymousCallerAuth("anon-uid-ct-matrix"),
        app: {appId: "test"},
        data: {idToken: "kakao-token-ct", nonce: "kakao-nonce-test"},
      } as never);
      await expect(promise).rejects.toBeInstanceOf(HttpsError);
      await expect(promise).rejects.toMatchObject({
        code: "already-exists",
        message: "errorAccountExistsWithDifferentCredential",
        details: {existingProvider},
      });
      expect(mockIdxWhere).toHaveBeenCalledWith(
        "firebaseUid",
        "==",
        existingUid,
      );
      expect(warnMock).toHaveBeenCalledWith(
        expect.any(String),
        expect.objectContaining({event: "kakao_email_collision"}),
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
      expect(logged).not.toContain("PII_CT_MATRIX_email@kakao.com");
      expect(logged).not.toContain(existingUid);
      const ctDetails = await promise.catch((e: HttpsError) => e.details);
      const ctDetailsStr = JSON.stringify(ctDetails);
      expect(ctDetailsStr).not.toContain("PII_CT_MATRIX_email@kakao.com");
      expect(ctDetailsStr).not.toContain(existingUid);
    },
  );

  it(
    // eslint-disable-next-line max-len
    "T-12-KAKAO-CT-COLLISION-A2: 익명 첫 가입 + Kakao email 부재 → getUserByEmail 미호출 + 사전 uid 로 정상 customToken + developerClaims undefined",
    async () => {
      // 동의 비활성 — payload.email 부재. lookup skip + 정상 customToken 발급.
      mockVerifyKakaoIdToken.mockResolvedValue({
        sub: "kakao-user-no-email",
        nonce: "kakao-nonce-test",
      });
      mockIdxGet.mockResolvedValue({exists: false});
      mockTxGet.mockResolvedValue({exists: false});

      const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
      const result = (await wrapped({
        auth: anonymousCallerAuth("anon-uid-test"),
        app: {appId: "test"},
        data: {idToken: "FAKE", nonce: "kakao-nonce-test"},
      } as never)) as {customToken: string; uid: string; isNewUser: boolean};

      // 핵심 — userInfo.email 부재 → getUserByEmail lookup skip.
      expect(mockGetUserByEmail).not.toHaveBeenCalled();
      expect(result.customToken).toBe("MOCK_CUSTOM_TOKEN");
      // 옵션 C — email 부재 시 developerClaims undefined.
      expect(result.uid).toBe("new-uid-pre");
      expect(mockCreateCustomToken).toHaveBeenCalledWith(
        "new-uid-pre",
        undefined,
      );

      // PII regression sentinel.
      // WR-02 mirror — debug/log 도 sentinel 배열 포함.
      const allLogCalls = [
        ...infoMock.mock.calls,
        ...warnMock.mock.calls,
        ...errorMock.mock.calls,
        ...debugMock.mock.calls,
        ...logMock.mock.calls,
      ];
      expect(serializeLogCalls(allLogCalls)).not.toContain(
        "kakao-user-no-email",
      );
    },
  );

  it(
    // eslint-disable-next-line max-len
    "T-12-KAKAO-CT-OPTC-K1: 정상 happy-path (익명 첫 가입 · 충돌 0 + email validated) → 사전 uid createCustomToken developerClaims sentinel",
    async () => {
      // Plan 08 의 Dart-side propagation 단언 부재의 대체 — functions jest
      // sentinel 로 createCustomToken 호출 인자에 developerClaims 포함 검증.
      // 이메일 인증 여부는 ID 토큰이 아니라 OIDC 사용자 정보(userinfo)의
      // email_verified 로 정한다 — 앱이 보낸 accessToken 으로 공식 예제
      // 응답(sub · email 이 ID 토큰과 같고 email_verified true)을 받는 케이스.
      mockVerifyKakaoIdToken.mockResolvedValue({
        sub: "123456789",
        nonce: "kakao-nonce-test",
        email: "sample@sample.com",
      });
      mockUserinfoOk(KAKAO_USERINFO_EXAMPLE);
      mockIdxGet.mockResolvedValue({exists: false});
      mockTxGet.mockResolvedValue({exists: false});
      // 충돌 0 — auth/user-not-found (default beforeEach 가 이미 설정).
      mockGetUserByEmail.mockReset();
      mockGetUserByEmail.mockRejectedValueOnce(
        Object.assign(new Error("not found"), {
          code: "auth/user-not-found",
        }),
      );

      const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
      const result = (await wrapped({
        auth: anonymousCallerAuth("anon-uid-optc"),
        app: {appId: "test"},
        data: {
          idToken: "FAKE",
          nonce: "kakao-nonce-test",
          accessToken: "KAKAO_AT",
        },
      } as never)) as {customToken: string; uid: string; isNewUser: boolean};

      expect(result.customToken).toBe("MOCK_CUSTOM_TOKEN");
      // 옵션 C 핵심 — developerClaims propagate (strict object match).
      expect(result.uid).toBe("new-uid-pre");
      expect(mockCreateCustomToken).toHaveBeenCalledWith("new-uid-pre", {
        email: "sample@sample.com",
        email_verified: true,
      });
      // 새 계정도 verified 로 만든다 (사전 createUser 인자).
      expect(mockCreateUser).toHaveBeenCalledWith(
        expect.objectContaining({emailVerified: true}),
      );

      // PII regression sentinel — logger 어디에도 email 본문 미노출.
      expect(serializeLogCalls(infoMock.mock.calls)).not.toContain(
        "sample@sample.com",
      );
      expect(serializeLogCalls(warnMock.mock.calls)).not.toContain(
        "sample@sample.com",
      );
    },
  );

  it(
    // eslint-disable-next-line max-len -- IN-04 testcase 라벨 verbatim
    "T-12-KAKAO-CT-OPTC-K2 (IN-04): email claim 만 있고 email_verified 부재 → 사전 uid 로 email_verified=false 보수 매핑",
    async () => {
      // ID 토큰에는 이메일 인증 여부 claim 이 없고 accessToken 도 없으면
      // (옛 앱 빌드) userinfo 를 부르지 못해 보수적으로 false 매핑 —
      // Firebase Auth 의 verified email 로 잘못 propagate 되는 회귀 차단.
      mockVerifyKakaoIdToken.mockResolvedValue({
        sub: "kakao-user-no-verify-claim",
        nonce: "kakao-nonce-test",
        email: "PII_OPTC_unverified@kakao.com",
        // email_verified intentionally omitted
      });
      mockIdxGet.mockResolvedValue({exists: false});
      mockTxGet.mockResolvedValue({exists: false});
      mockGetUserByEmail.mockReset();
      mockGetUserByEmail.mockRejectedValueOnce(
        Object.assign(new Error("not found"), {
          code: "auth/user-not-found",
        }),
      );

      const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
      await wrapped({
        auth: anonymousCallerAuth("anon-uid-optc-k2"),
        app: {appId: "test"},
        data: {idToken: "FAKE", nonce: "kakao-nonce-test"},
      } as never);

      // 핵심 회귀 가드 — email_verified=false 보수 매핑.
      expect(mockCreateCustomToken).toHaveBeenCalledWith("new-uid-pre", {
        email: "PII_OPTC_unverified@kakao.com",
        email_verified: false,
      });
      // 새 계정도 unverified 로 만든다 (사전 createUser 인자).
      expect(mockCreateUser).toHaveBeenCalledWith(
        expect.objectContaining({emailVerified: false}),
      );
    },
  );

  // Phase 16 D-13/D-14 (Plan 16-03 Task 3.2) — termsAcceptanceSnapshot arg
  // add-only. snapshot=undefined 시 기존 11 case 회귀 0 보장 (C1) + snapshot
  // present 시 5 필드 atomic mirror (C2). Phase 14.1 A6 termsAccepted flip
  // bug root cause fix 의 Custom Token side.
  it(
    // eslint-disable-next-line max-len
    "C1: termsAcceptanceSnapshot=undefined → 익명 첫 가입도 약관 기록 0 (users/{uid} 직접 set 호출 0 · 사전 uid 가입)",
    async () => {
      mockVerifyKakaoIdToken.mockResolvedValue({
        sub: "kakao-C1",
        nonce: "n",
      });
      mockIdxGet.mockResolvedValue({exists: false});
      mockTxGet.mockResolvedValue({exists: false});
      mockUserDocSet.mockClear();

      const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
      const result = (await wrapped({
        auth: anonymousCallerAuth("anon-C1"),
        app: {appId: "test"},
        data: {idToken: "FAKE", nonce: "n"},
        // termsAcceptanceSnapshot 미전달 — 기존 11 case 회귀 보존.
      } as never)) as {customToken: string; uid: string; isNewUser: boolean};

      expect(result.customToken).toBe("MOCK_CUSTOM_TOKEN");
      // D-02 — 익명 호출도 사전 createUser uid 로 가입한다.
      expect(result.uid).toBe("new-uid-pre");
      expect(result.isNewUser).toBe(true);
      // 핵심 — users/{uid} 직접 set 호출 0 (transaction 내부 tx.set 만).
      expect(mockUserDocSet).not.toHaveBeenCalled();
    },
  );

  it(
    // eslint-disable-next-line max-len
    "C2: termsAcceptanceSnapshot present → users/{uid}.termsAccepted 5 필드 atomic mirror (merge:true)",
    async () => {
      mockVerifyKakaoIdToken.mockResolvedValue({
        sub: "kakao-C2",
        nonce: "n",
      });
      mockIdxGet.mockResolvedValue({exists: false});
      mockTxGet.mockResolvedValue({exists: false});
      mockUserDocSet.mockClear();

      const snapshot = {
        version: 1,
        service: true,
        privacy: true,
        marketing: false,
        acceptedAt: "2026-05-29T12:00:00.000Z",
      };

      const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
      const result = (await wrapped({
        auth: anonymousCallerAuth("anon-C2"),
        app: {appId: "test"},
        data: {
          idToken: "FAKE",
          nonce: "n",
          termsAcceptanceSnapshot: snapshot,
        },
      } as never)) as {customToken: string; uid: string; isNewUser: boolean};

      // Phase 36.1 D-02 — 익명 호출자도 사전 createUser uid 로 가입한다.
      expect(result.uid).toBe("new-uid-pre");
      // 핵심 — users/{uid}.set 1회 호출 (Custom Token issue 이후).
      expect(mockUserDocSet).toHaveBeenCalledTimes(1);
      // 등록 tx · 약관 기록 모두 새 uid 문서다 (익명 uid 문서 0).
      const userDocIds = mockDocIds
        .filter(([name]) => name === "users")
        .map(([, id]) => id);
      expect(userDocIds.length).toBeGreaterThanOrEqual(1);
      expect(userDocIds.every((id) => id === "new-uid-pre")).toBe(true);
      const [payload, options] = mockUserDocSet.mock.calls[0] as [
        {termsAccepted: Record<string, unknown>},
        {merge: boolean},
      ];
      // 5 필드 verbatim mirror (Pitfall 4 schema sentinel).
      expect(payload.termsAccepted.version).toBe(1);
      expect(typeof payload.termsAccepted.version).toBe("number");
      expect(payload.termsAccepted.service).toBe(true);
      expect(payload.termsAccepted.privacy).toBe(true);
      expect(payload.termsAccepted.marketing).toBe(false);
      // acceptedAt 은 Timestamp.fromDate(new Date(ISO)) — mock 가 _kind sentinel.
      const acceptedAt = payload.termsAccepted.acceptedAt as {
        _kind: string;
        iso: string;
      };
      expect(acceptedAt._kind).toBe("MOCK_TIMESTAMP");
      expect(acceptedAt.iso).toBe("2026-05-29T12:00:00.000Z");
      // merge:true 의무 (기존 users/{uid} 필드 보존).
      expect(options).toEqual({merge: true});
      // info log — terms_mirrored sentinel (version 만 노출, 본체 미노출).
      const termsMirrorInfoCalls = infoMock.mock.calls.filter((args) => {
        const ev = (args[1] as {terms_mirrored?: boolean})?.terms_mirrored;
        return ev === true;
      });
      expect(termsMirrorInfoCalls.length).toBeGreaterThanOrEqual(1);
    },
  );

  // WR-01 (2차 리뷰): isNewUser 게이트 회귀 가드.
  //
  // 16-14 로 client 가 매 Custom Token 로그인마다 snapshot 을 보내기
  // 시작했으므로, 게이트가 없으면 기기에 device-local 동의가 남은 상태의
  // 재로그인이 서버의 권위 있는 termsAccepted (marketing opt-in / version
  // 포함) 를 덮어쓴다. client TermsNotifier.mirrorToFirestore 의
  // pre-read + skip (Plan 10-12 multi-user invariant) 과 대칭.
  it(
    // eslint-disable-next-line max-len
    "C3 (WR-01): 기존 사용자 재로그인 (isNewUser=false) + snapshot present → mirror skip (users/{uid} set 0)",
    async () => {
      mockVerifyKakaoIdToken.mockResolvedValue({
        sub: "kakao-C3",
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

      const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
      const result = (await wrapped({
        app: {appId: "test"},
        data: {
          idToken: "FAKE",
          nonce: "n",
          termsAcceptanceSnapshot: {
            version: 1,
            service: true,
            privacy: true,
            // 덮어쓰기가 일어나면 서버의 marketing opt-in 이 뒤집힌다.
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

  // WR-02 (2차 리뷰): 신뢰할 수 없는 snapshot 의 런타임 검증 — endpoint level.
  //
  // 검증이 없으면 파싱 불가 acceptedAt 하나로 Timestamp.fromDate 가 throw →
  // HttpsError('internal') → 로그인 전체가 실패한다 (payload 형태 하나로
  // 자기 계정 로그인 영구 차단). fail-open 정책: 필드는 무시하고 로그인 계속.
  it(
    // eslint-disable-next-line max-len
    "C4 (WR-02): 형식 위반 snapshot → mirror skip + 로그인 성공 (fail-open)",
    async () => {
      mockVerifyKakaoIdToken.mockResolvedValue({
        sub: "kakao-C4",
        nonce: "n",
      });
      mockIdxGet.mockResolvedValue({exists: false});
      mockTxGet.mockResolvedValue({exists: false});
      mockUserDocSet.mockClear();

      const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
      const result = (await wrapped({
        auth: anonymousCallerAuth("anon-C4"),
        app: {appId: "test"},
        data: {
          idToken: "FAKE",
          nonce: "n",
          termsAcceptanceSnapshot: {
            // 계약 위반 — 정수가 아니다.
            version: 1.5,
            // 계약 위반 — boolean 이어야 한다.
            service: "yes",
            privacy: true,
            marketing: false,
            // 계약 위반 — 파싱 불가 (Invalid Date).
            acceptedAt: "not-a-date",
          },
        },
      } as never)) as {customToken: string; uid: string; isNewUser: boolean};

      // 로그인은 성공한다 (throw 0).
      expect(result.customToken).toBe("MOCK_CUSTOM_TOKEN");
      // 오염된 값이 users/{uid} 에 착지하지 않는다.
      expect(mockUserDocSet).not.toHaveBeenCalled();
    },
  );

  // 앱이 약관 버전을 올린 빌드의 첫 가입 — 서버는 1 이상 정수면 상한 없이
  // 그 버전으로 동의를 기록한다.
  it(
    // eslint-disable-next-line max-len
    "NUU-SRV-04 약관 버전 2 snapshot → 새 계정 users/{uid}.termsAccepted.version === 2",
    async () => {
      mockVerifyKakaoIdToken.mockResolvedValue({
        sub: "kakao-NUU-04",
        nonce: "n",
      });
      mockIdxGet.mockResolvedValue({exists: false});
      mockTxGet.mockResolvedValue({exists: false});
      mockUserDocSet.mockClear();

      const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
      const result = (await wrapped({
        auth: anonymousCallerAuth("anon-NUU-04"),
        app: {appId: "test"},
        data: {
          idToken: "FAKE",
          nonce: "n",
          termsAcceptanceSnapshot: {
            version: 2,
            service: true,
            privacy: true,
            marketing: false,
            acceptedAt: "2026-05-29T12:00:00.000Z",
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

  // KU-01 ~ KU-12 — 이메일 인증 여부는 ID 토큰이 아니라 OIDC 사용자
  // 정보(userinfo) 응답의 email_verified 로 정한다. 아래 fetch mock 들은
  // 카카오 공식 문서의 응답 계약(sub · email · email_verified)을 옮긴 자기
  // 참조 fixture 다 — 실제 카카오 응답과 맞는지는 dev 로그인 확인으로 본다.
  describe("OIDC userinfo email_verified", () => {
    const USERINFO_URL = "https://kapi.kakao.com/v1/oidc/userinfo";
    // ID 토큰 email 은 공식 예제 응답의 email 과 같다 — 주소가 같을 때만
    // 그 응답의 email_verified 를 쓰므로(KU-12 가 다른 주소를 본다).
    const ID_TOKEN_EMAIL = "sample@sample.com";
    // KU-12 의 다른 주소 — 로그에 나오면 안 되는 PII sentinel 이기도 하다.
    const OTHER_EMAIL = "PII_KU_other_email@kakao.com";
    const EVENT = "kakao_userinfo_email_verified";

    type KakaoResult = {customToken: string; uid: string; isNewUser: boolean};

    /**
     * 미인증 호출자 · 새 identity 로 kakaoCustomToken 을 부른다.
     *
     * ID 토큰 기본 payload 는 sub `"123456789"`(공식 예제와 같은 회원번호)
     * · email 있음이고, `idTokenClaims` 로 덮어쓴다.
     *
     * @param {object} input `idTokenClaims`(ID 토큰 claim 덮어쓰기 · 선택)
     *     와 `data`(callable data 덮어쓰기).
     * @return {Promise<KakaoResult>} callable 응답.
     */
    async function callNewSignup(input: {
      idTokenClaims?: Record<string, unknown>;
      data: Record<string, unknown>;
    }): Promise<KakaoResult> {
      mockVerifyKakaoIdToken.mockResolvedValue({
        sub: "123456789",
        nonce: "ku-nonce",
        email: ID_TOKEN_EMAIL,
        ...input.idTokenClaims,
      });
      mockIdxGet.mockResolvedValue({exists: false});
      mockTxGet.mockResolvedValue({exists: false});
      const wrapped = testEnv.wrap(myFunctions.kakaoCustomToken);
      return (await wrapped({
        app: {appId: "test"},
        data: {idToken: "FAKE", nonce: "ku-nonce", ...input.data},
      } as never)) as KakaoResult;
    }

    /**
     * Auth record(createUser)와 custom claim(developerClaims)이 같은 값인지 본다.
     *
     * @param {boolean} value 기대하는 이메일 인증 여부.
     */
    function expectEmailVerified(value: boolean) {
      expect(mockCreateUser).toHaveBeenCalledWith(
        expect.objectContaining({emailVerified: value}),
      );
      expect(mockCreateCustomToken).toHaveBeenCalledWith("new-uid-pre", {
        email: ID_TOKEN_EMAIL,
        email_verified: value,
      });
    }

    /**
     * 다섯 logger mock 호출 전부를 inspect 로 이어 붙인다 (PII sentinel 용).
     *
     * @return {string} 직렬화된 logger 호출.
     */
    function serializeAllLogs(): string {
      return serializeLogCalls([
        ...infoMock.mock.calls,
        ...warnMock.mock.calls,
        ...errorMock.mock.calls,
        ...debugMock.mock.calls,
        ...logMock.mock.calls,
      ]);
    }

    /**
     * 공식 예제 본문에서 키 하나를 뺀 사본.
     *
     * @param {string} key 뺄 키.
     * @return {Record<string, unknown>} 키가 빠진 본문.
     */
    function exampleWithout(key: string): Record<string, unknown> {
      const body = {...KAKAO_USERINFO_EXAMPLE};
      delete body[key];
      return body;
    }

    // fetch 0 단언은 `toHaveBeenCalledTimes(0)` 로 쓴다 — `not.toHaveBeenCalled`
    // 는 실패 시 호출 인자(Authorization 헤더의 토큰)를 출력에 싣는다.

    it(
      // eslint-disable-next-line max-len
      "KU-01 공식 예제 응답(sub 일치 · email_verified true) → createUser · developerClaims 둘 다 true",
      async () => {
        const timeoutSpy = jest.spyOn(AbortSignal, "timeout");
        try {
          mockUserinfoOk(KAKAO_USERINFO_EXAMPLE);

          const result = await callNewSignup({
            data: {accessToken: "KAKAO_AT"},
          });

          expect(result.customToken).toBe("MOCK_CUSTOM_TOKEN");
          expectEmailVerified(true);
          expect(fetchMock).toHaveBeenCalledTimes(1);
          expect(fetchMock).toHaveBeenCalledWith(
            USERINFO_URL,
            expect.objectContaining({
              method: "GET",
              headers: {Authorization: "Bearer KAKAO_AT"},
              signal: expect.any(AbortSignal),
            }),
          );
          expect(timeoutSpy).toHaveBeenCalledWith(3000);
          expect(infoMock).toHaveBeenCalledWith(
            expect.any(String),
            expect.objectContaining({event: EVENT, outcome: "verified"}),
          );
        } finally {
          timeoutSpy.mockRestore();
        }
      },
    );

    it("KU-02 email_verified false → 두 자리 false · unverified", async () => {
      mockUserinfoOk({...KAKAO_USERINFO_EXAMPLE, email_verified: false});

      const result = await callNewSignup({data: {accessToken: "KAKAO_AT"}});

      expect(result.customToken).toBe("MOCK_CUSTOM_TOKEN");
      expectEmailVerified(false);
      expect(infoMock).toHaveBeenCalledWith(
        expect.any(String),
        expect.objectContaining({event: EVENT, outcome: "unverified"}),
      );
    });

    it("KU-03 email_verified 키 없음 → 두 자리 false · claim_absent", async () => {
      mockUserinfoOk(exampleWithout("email_verified"));

      const result = await callNewSignup({data: {accessToken: "KAKAO_AT"}});

      expect(result.customToken).toBe("MOCK_CUSTOM_TOKEN");
      expectEmailVerified(false);
      expect(infoMock).toHaveBeenCalledWith(
        expect.any(String),
        expect.objectContaining({event: EVENT, outcome: "claim_absent"}),
      );
    });

    it(
      "KU-04 email_verified 문자열 \"true\" → 두 자리 false · claim_invalid",
      async () => {
        mockUserinfoOk({...KAKAO_USERINFO_EXAMPLE, email_verified: "true"});

        const result = await callNewSignup({data: {accessToken: "KAKAO_AT"}});

        expect(result.customToken).toBe("MOCK_CUSTOM_TOKEN");
        expectEmailVerified(false);
        expect(warnMock).toHaveBeenCalledWith(
          expect.any(String),
          expect.objectContaining({event: EVENT, outcome: "claim_invalid"}),
        );
      },
    );

    // 실패 갈래 — 본문은 모두 email_verified true 를 담는다(값이 fixture 가
    // 아니라 판정 단계에서 false 가 되는지를 본다).
    type FailureRow = {
      label: string;
      arrange: () => void;
      fields: Record<string, unknown>;
    };
    it.each<FailureRow>([
      {
        label: "http_status_401",
        arrange: () => mockUserinfoStatus(401),
        fields: {outcome: "http_status", status: 401},
      },
      {
        label: "http_status_503",
        arrange: () => mockUserinfoStatus(503),
        fields: {outcome: "http_status", status: 503},
      },
      {
        label: "fetch_failed_timeout",
        arrange: () => mockUserinfoReject("TimeoutError"),
        fields: {outcome: "fetch_failed", code: "TimeoutError"},
      },
      {
        label: "fetch_failed_body_timeout",
        arrange: () => mockUserinfoJsonReject("TimeoutError"),
        fields: {outcome: "fetch_failed", code: "TimeoutError"},
      },
      {
        label: "parse_failed",
        arrange: () => mockUserinfoJsonReject("SyntaxError"),
        fields: {outcome: "parse_failed", code: "SyntaxError"},
      },
      {
        label: "sub_mismatch",
        arrange: () =>
          mockUserinfoOk({...KAKAO_USERINFO_EXAMPLE, sub: "987654321"}),
        fields: {outcome: "sub_mismatch"},
      },
      {
        label: "sub_invalid_number",
        arrange: () =>
          mockUserinfoOk({...KAKAO_USERINFO_EXAMPLE, sub: 123456789}),
        fields: {outcome: "sub_invalid"},
      },
      {
        label: "sub_invalid_missing",
        arrange: () => mockUserinfoOk(exampleWithout("sub")),
        fields: {outcome: "sub_invalid"},
      },
      {
        label: "sub_invalid_null_body",
        arrange: () => mockUserinfoOk(null),
        fields: {outcome: "sub_invalid"},
      },
    ])(
      "KU-05 $label → 두 자리 false · 로그인 계속 · 재시도 0",
      async ({arrange, fields}) => {
        arrange();

        const result = await callNewSignup({data: {accessToken: "KAKAO_AT"}});

        expect(result.customToken).toBe("MOCK_CUSTOM_TOKEN");
        expectEmailVerified(false);
        expect(fetchMock).toHaveBeenCalledTimes(1);
        expect(warnMock).toHaveBeenCalledWith(
          expect.any(String),
          expect.objectContaining({event: EVENT, ...fields}),
        );
      },
    );

    it(
      // eslint-disable-next-line max-len
      "KU-06 fetch 가 Response 아닌 undefined 로 resolve → 로그인 계속 · false · unexpected_error",
      async () => {
        fetchMock.mockResolvedValueOnce(undefined);

        const result = await callNewSignup({data: {accessToken: "KAKAO_AT"}});

        expect(result.customToken).toBe("MOCK_CUSTOM_TOKEN");
        expectEmailVerified(false);
        expect(warnMock).toHaveBeenCalledWith(
          expect.any(String),
          expect.objectContaining({
            event: EVENT,
            outcome: "unexpected_error",
            code: "TypeError",
          }),
        );
      },
    );

    it(
      // eslint-disable-next-line max-len
      "KU-07 ID 토큰 claim email_verified true + accessToken 없음 → fetch 0 · 두 자리 false · access_token_absent",
      async () => {
        const result = await callNewSignup({
          idTokenClaims: {email_verified: true},
          data: {},
        });

        expect(result.customToken).toBe("MOCK_CUSTOM_TOKEN");
        expect(fetchMock).toHaveBeenCalledTimes(0);
        expectEmailVerified(false);
        expect(infoMock).toHaveBeenCalledWith(
          expect.any(String),
          expect.objectContaining({
            event: EVENT,
            outcome: "access_token_absent",
          }),
        );
      },
    );

    it.each<{label: string; accessToken: unknown}>([
      {label: "number", accessToken: 12345},
      {label: "empty", accessToken: ""},
      {label: "crlf", accessToken: "tok\r\nInjected: x"},
      {label: "nul", accessToken: "tok\u0000en"},
      {label: "over_length", accessToken: "a".repeat(8193)},
    ])(
      // eslint-disable-next-line max-len
      "KU-08 $label accessToken → fetch 0 · invalid-argument 없이 로그인 · false · access_token_invalid",
      async ({accessToken}) => {
        const result = await callNewSignup({data: {accessToken}});

        expect(result.customToken).toBe("MOCK_CUSTOM_TOKEN");
        expect(fetchMock).toHaveBeenCalledTimes(0);
        expectEmailVerified(false);
        expect(warnMock).toHaveBeenCalledWith(
          expect.any(String),
          expect.objectContaining({
            event: EVENT,
            outcome: "access_token_invalid",
          }),
        );
      },
    );

    it(
      // eslint-disable-next-line max-len
      "KU-09 ID 토큰에 email 없음 + accessToken 있음 → fetch 0 · developerClaims undefined · 이벤트 로그 0",
      async () => {
        const result = await callNewSignup({
          idTokenClaims: {email: undefined},
          data: {accessToken: "KAKAO_AT"},
        });

        expect(result.customToken).toBe("MOCK_CUSTOM_TOKEN");
        expect(fetchMock).toHaveBeenCalledTimes(0);
        expect(mockCreateCustomToken).toHaveBeenCalledWith(
          "new-uid-pre",
          undefined,
        );
        const eventCalls = [
          ...infoMock.mock.calls,
          ...warnMock.mock.calls,
        ].filter((args) => (args[1] as {event?: string})?.event === EVENT);
        expect(eventCalls).toHaveLength(0);
      },
    );

    it(
      // eslint-disable-next-line max-len
      "KU-10 PII — 성공 갈래: 토큰 · userinfo 본문 · email · sub 가 다섯 logger 어디에도 없다",
      async () => {
        mockUserinfoOk(KAKAO_USERINFO_EXAMPLE);

        const result = await callNewSignup({
          data: {
            idToken: "PII_SENTINEL_KAKAO_ID_TOKEN",
            accessToken: "PII_SENTINEL_KAKAO_ACCESS_TOKEN",
          },
        });

        // 갈래 고정 — 성공 갈래를 지났는지 먼저 본다.
        expect(result.customToken).toBe("MOCK_CUSTOM_TOKEN");
        expect(infoMock).toHaveBeenCalledWith(
          expect.any(String),
          expect.objectContaining({event: EVENT, outcome: "verified"}),
        );
        expect(mockCreateCustomToken).toHaveBeenCalledWith("new-uid-pre", {
          email: ID_TOKEN_EMAIL,
          email_verified: true,
        });
        const logs = serializeAllLogs();
        for (const sentinel of [
          "PII_SENTINEL_KAKAO_ACCESS_TOKEN",
          "PII_SENTINEL_KAKAO_ID_TOKEN",
          "sample@sample.com",
          "홍길동",
          "+82 00-0000-0000",
          "123456789",
          ID_TOKEN_EMAIL,
        ]) {
          expect(logs).not.toContain(sentinel);
        }
      },
    );

    it(
      // eslint-disable-next-line max-len
      "KU-11 PII — sub 불일치 갈래: 두 sub · 토큰 · email 이 다섯 logger 어디에도 없다",
      async () => {
        mockUserinfoOk({...KAKAO_USERINFO_EXAMPLE, sub: "987654321"});

        const result = await callNewSignup({
          data: {
            idToken: "PII_SENTINEL_KAKAO_ID_TOKEN",
            accessToken: "PII_SENTINEL_KAKAO_ACCESS_TOKEN",
          },
        });

        // 갈래 고정 — sub 불일치로 false 가 됐는지 먼저 본다.
        expect(result.customToken).toBe("MOCK_CUSTOM_TOKEN");
        expectEmailVerified(false);
        expect(warnMock).toHaveBeenCalledWith(
          expect.any(String),
          expect.objectContaining({event: EVENT, outcome: "sub_mismatch"}),
        );
        const logs = serializeAllLogs();
        for (const sentinel of [
          "PII_SENTINEL_KAKAO_ACCESS_TOKEN",
          "PII_SENTINEL_KAKAO_ID_TOKEN",
          "123456789",
          "987654321",
          "sample@sample.com",
          ID_TOKEN_EMAIL,
        ]) {
          expect(logs).not.toContain(sentinel);
        }
      },
    );

    // 응답 email 이 ID 토큰 email 과 다르면(없음 · 문자열 아님 포함) 그
    // 응답의 email_verified(true)를 ID 토큰 이메일에 옮기지 않는다.
    it.each<{label: string; body: Record<string, unknown>}>([
      {
        label: "different",
        body: {...KAKAO_USERINFO_EXAMPLE, email: OTHER_EMAIL},
      },
      {label: "missing", body: exampleWithout("email")},
      {label: "not_string", body: {...KAKAO_USERINFO_EXAMPLE, email: 12345}},
    ])(
      // eslint-disable-next-line max-len
      "KU-12 $label userinfo email → 두 자리 false · 로그인 계속 · email_mismatch · 두 주소 로그 0",
      async ({body}) => {
        mockUserinfoOk(body);

        const result = await callNewSignup({
          data: {
            idToken: "PII_SENTINEL_KAKAO_ID_TOKEN",
            accessToken: "PII_SENTINEL_KAKAO_ACCESS_TOKEN",
          },
        });

        expect(result.customToken).toBe("MOCK_CUSTOM_TOKEN");
        expectEmailVerified(false);
        expect(fetchMock).toHaveBeenCalledTimes(1);
        expect(warnMock).toHaveBeenCalledWith(
          expect.any(String),
          expect.objectContaining({event: EVENT, outcome: "email_mismatch"}),
        );
        const logs = serializeAllLogs();
        for (const sentinel of [
          ID_TOKEN_EMAIL,
          OTHER_EMAIL,
          "PII_SENTINEL_KAKAO_ACCESS_TOKEN",
          "PII_SENTINEL_KAKAO_ID_TOKEN",
          "123456789",
        ]) {
          expect(logs).not.toContain(sentinel);
        }
      },
    );
  });
});
