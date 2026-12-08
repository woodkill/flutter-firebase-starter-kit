/**
 * Identity Index helper 회귀 테스트 (Phase 12 Task 2 + Phase 12.1 R2).
 *
 * - lookup-first transaction 동작 (D-13)
 * - first-write-wins (D-12)
 * - Pitfall 4 회피 (createUser transaction 외부 1회만)
 * - Pitfall 5 회피 (linkedProviders 객체에 linkedAt 미포함)
 * - Pitfall 12 회피 (users/{uid} set-merge)
 * - R2 (BL-03 / D-31) — race-loser preCreatedUid post-tx best-effort cleanup +
 *   logger.warn (Pitfall 7 PII 미포함) + idempotent (cleanup 실패 시 outer 정상 반환)
 * - Phase 16.7 D-16 — 신규 등록 2 분기(익명 caller · preCreatedUid) users
 *   set-merge payload 에 가입 수단 동승 + line pass-through (closed union)
 * - Phase 16.7 D-18 — 재로그인(isNewUser: false) · 비익명 caller 가드는
 *   users 문서 write 0 (가입 수단 덮어쓰기 0)
 *
 * Phase 13~16 의 Custom Token provider 가 같은 helper 를 재사용하므로
 * 본 테스트가 helper 시그니처 회귀 가드 역할 (D-08).
 */

const mockCreateUser = jest.fn();
const mockDeleteUser = jest.fn(); // R2 추가 — orphan cleanup 검증용.
const mockUpdateUser = jest.fn(); // R9 추가 — emailVerified retroactive 검증용.
// Phase 9.2 Gap B (HUMAN-UAT 2026-05-11) — callerUid 분기 email collision detect.
const mockGetUserByEmail = jest.fn();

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
    createUser: mockCreateUser,
    deleteUser: mockDeleteUser, // R2 추가.
    updateUser: mockUpdateUser, // R9 추가.
    getUserByEmail: mockGetUserByEmail, // Phase 9.2 Gap B.
    getUser: mockGetUser, // CR-02 post-commit 보상 판정.
  })),
}));

jest.mock("firebase-admin/firestore", () => ({
  Firestore: class MockFirestore {},
  FieldValue: {
    serverTimestamp: () => "MOCK_TIMESTAMP",
    arrayUnion: (item: unknown) => ({mockArrayUnion: item}),
  },
}));

// R2 추가 — best-effort cleanup 의 logger.warn 호출 검증용.
jest.mock("firebase-functions/logger", () => ({
  warn: jest.fn(),
  info: jest.fn(),
  error: jest.fn(),
  // Phase 20 리뷰 IN-11 — PII sentinel 이 다섯 메서드 전부를 훑도록.
  debug: jest.fn(),
  log: jest.fn(),
}));

// helper import 는 mock 셋업 이후.
// eslint-disable-next-line import/first
import {
  CustomTokenIssueError,
  identityIndexDocId,
  profileFieldsForRefresh,
  resolveIdentity,
  type ProviderId,
} from "../../src/auth/identity_index";
// eslint-disable-next-line import/first
import * as logger from "firebase-functions/logger";
// eslint-disable-next-line import/first
import {serializeLogCalls} from "../mocks/log_calls";

const warnMock = logger.warn as jest.MockedFunction<typeof logger.warn>;
// quick 260928-jwe — 연결 수단 재로그인 skip 로그(info) 검증용.
const infoMock = logger.info as jest.MockedFunction<typeof logger.info>;
// Phase 20 리뷰 IN-11 — GAP 4 묶음의 PII sentinel 이 다섯 메서드 전부를 훑는다.
const errorMock = logger.error as jest.MockedFunction<typeof logger.error>;
const debugMock = logger.debug as jest.MockedFunction<typeof logger.debug>;
const logMock = logger.log as jest.MockedFunction<typeof logger.log>;

type MockDoc = {
  exists: boolean;
  data?: () => Record<string, unknown>;
};

type MockTx = {
  get: jest.Mock<Promise<MockDoc>, [unknown]>;
  set: jest.Mock;
  update: jest.Mock;
};

type MockDb = {
  db: never;
  tx: MockTx;
  idxRef: {label: string};
  userRef: {label: string};
  // Plan 16-17: identity_index 역조회 stub.
  where: jest.Mock;
  whereGet: jest.Mock;
  // Plan 16-17: 호출 순서 태그 배열 ("reverse-lookup" / "runTransaction").
  // quick 260928-jwe: tx 밖 로그인 계정 users read 는 "login-user-read".
  callOrder: string[];
  // quick 260928-jwe: 로그인 계정 users/{uid} 비-tx read stub.
  userGet: jest.Mock;
  // Phase 17 D-26: 가입 수단 재로그인 email mirror 의 users/{uid} 비-tx
  // set-merge stub (tx.set 과 구분 — tx 밖 write 만 기록).
  userSet: jest.Mock;
};

/**
 * 역조회 stub 이 돌려줄 identity_index 문서 shape.
 *
 * WR-03 (4차 리뷰): `providerUserId` 를 담을 수 있다. identity_index 문서 ID 가
 * `{provider}:{providerUserId}` 이므로 self 판정의 진짜 기준은 sub 이며,
 * provider slug 만 담는 fixture 는 "같은 provider 의 다른 sub" 상태를 표현할 수
 * 없었다 (T-16-17-12 가 그 상태를 잠근다).
 */
type ReverseDoc = {provider: unknown; providerUserId?: unknown};

/**
 * 4 가지 분기 (preExists / txExists 조합) 에 대한 mock Firestore + tx 빌더.
 *
 * @param {{preExists: boolean, preData: (Record<string, unknown>|undefined),
 *     txExists: boolean, txData: (Record<string, unknown>|undefined),
 *     callerUserExists: (boolean|undefined),
 *     reverseDocs: (Array<ReverseDoc>|undefined),
 *     reverseRejects: (boolean|undefined),
 *     loginUserDoc: ({exists: boolean,
 *       data: (Record<string, unknown>|undefined)}|undefined),
 *     loginUserReadRejects: (boolean|undefined)}} opts
 *     비-tx read / tx.get / identity_index 역조회 분기 설정.
 *     loginUserDoc = 재로그인 계정 users/{uid} 비-tx read 결과(기본 문서 없음).
 *     loginUserReadRejects = 그 read 실패 시뮬레이션(quick 260928-jwe).
 * @return {MockDb} mock db + tx + ref + 역조회 stub.
 */
function makeDb(opts: {
  preExists: boolean;
  preData?: Record<string, unknown>;
  txExists: boolean;
  txData?: Record<string, unknown>;
  // 소스의 R12 read 는 없다 — 이 옵션은 S2 · S8 이 변이 M2(익명 uid users
  // read 되살림)를 잡도록 남긴다. tx.get(userRef) 가 불리면 이 값으로
  // 존재 여부를 돌려준다 (기본값 true).
  callerUserExists?: boolean;
  // Plan 16-17: identity_index where('firebaseUid','==',uid).get() 결과 주입.
  // 기본값 빈 배열 — 기존 케이스 회귀 0 (역조회 후보 0 = 충돌 아님).
  // WR-03 (4차 리뷰): 문서 shape 는 ReverseDoc (sub 포함) 이다.
  reverseDocs?: Array<ReverseDoc>;
  // Plan 16-17: 역조회 쿼리 실패 시뮬레이션 (best-effort graceful 검증용).
  reverseRejects?: boolean;
  // quick 260928-jwe: 재로그인 계정 users/{uid} 의 tx 밖 read 결과
  // (signUpProviderId 판정용). 기본값 = 문서 없음.
  loginUserDoc?: {exists: boolean; data?: Record<string, unknown>};
  // quick 260928-jwe: 그 read 의 실패 시뮬레이션 (fail-closed 검증용).
  loginUserReadRejects?: boolean;
}): MockDb {
  const idxRef = {
    get: jest.fn().mockResolvedValue({
      exists: opts.preExists,
      data: opts.preData ? () => opts.preData : undefined,
    }),
    label: "idxRef",
  };
  // Plan 16-17: 호출 순서 태그 배열. quick 260928-jwe 에서 userRef.get 도
  // 태그를 남기므로 userRef 생성보다 앞에 선언한다.
  const callOrder: string[] = [];
  // quick 260928-jwe: 로그인 계정 users/{uid} 비-tx read stub. userRef 는
  // 같은 객체 인스턴스를 유지한다 (tx.get 의 ref === userRef 판정 불변).
  const loginUserExists = opts.loginUserDoc?.exists ?? false;
  const loginUserData = opts.loginUserDoc?.data;
  const userGet = jest.fn(async (): Promise<MockDoc> => {
    callOrder.push("login-user-read");
    if (opts.loginUserReadRejects) {
      throw Object.assign(new Error("PII_JWE_READ_ERR"), {
        code: "unavailable",
      });
    }
    return {
      exists: loginUserExists,
      data: loginUserData ? () => loginUserData : undefined,
    };
  });
  // Phase 17 D-26: 비-tx set-merge stub. 기본 성공 (기존 케이스 회귀 0).
  const userSet = jest.fn(async (): Promise<void> => undefined);
  const userRef = {label: "userRef", get: userGet, set: userSet};

  // WR-05 (Phase 13 review): "all reads before all writes" Firestore
  // transaction 제약 회귀 가드. firestore production 은 첫 write (set/update)
  // 발화 후 read (get) 시 FAILED_PRECONDITION 으로 reject 하지만, 본 jest mock
  // 은 phase 추적 없이 모두 받아주므로 R12 같은 회귀가 unit test 에서 GREEN
  // 통과해 버림 (13-UAT 시나리오 3 시 실 단말 노출). MockTx state machine 으로
  // first-write 이후 read 시 명시적 throw — 회귀 발생 시 RED.
  let txPhase: "read" | "write" = "read";
  const tx: MockTx = {
    // R12: tx.get(idxRef) → idxSnap, tx.get(userRef) → callerUserSnap 분기.
    // ref reference 비교로 idxRef vs userRef 식별 (mock object 동일 인스턴스).
    get: jest.fn(async (ref: unknown): Promise<MockDoc> => {
      if (txPhase === "write") {
        throw new Error(
          "Firestore transaction violation: tx.get() called after " +
            "tx.set/update. All reads must precede all writes (WR-05 mock " +
            "state-machine guard).",
        );
      }
      if (ref === userRef) {
        return {
          exists: opts.callerUserExists ?? true,
          data: undefined,
        };
      }
      const txData = opts.txData;
      return {
        exists: opts.txExists,
        data: txData ? () => txData : undefined,
      };
    }),
    set: jest.fn(() => {
      txPhase = "write";
    }),
    update: jest.fn(() => {
      txPhase = "write";
    }),
  };

  // Plan 16-17: identity_index 역조회 stub. callOrder 태그로 runTransaction
  // 대비 호출 순서를 관측 가능하게 한다 (transaction 밖 선행 read 회귀 잠금).
  const whereGet = jest.fn(async () => {
    callOrder.push("reverse-lookup");
    if (opts.reverseRejects) {
      throw Object.assign(new Error("query failed"), {
        code: "unavailable",
      });
    }
    return {
      docs: (opts.reverseDocs ?? []).map((d) => ({data: () => d})),
    };
  });
  const where = jest.fn(() => ({get: whereGet}));

  const db = {
    collection: jest.fn((name: string) => ({
      doc: jest.fn(() => (name === "identity_index" ? idxRef : userRef)),
      where,
    })),
    runTransaction: jest.fn(
      (fn: (t: MockTx) => Promise<unknown>) => {
        callOrder.push("runTransaction");
        return fn(tx);
      },
    ),
  };

  return {
    db: db as never,
    tx,
    idxRef,
    userRef,
    where,
    whereGet,
    callOrder,
    userGet,
    userSet,
  };
}

/**
 * db.collection("users").doc(...) 에 넘긴 id 목록을 돌려준다.
 *
 * Phase 36.1 — 익명 첫 가입이 사전 createUser uid 로 users 문서를 쓰고
 * 익명 uid 는 쓰지 않는지 앞쪽 describe 와 sentinel describe 가 함께 쓴다.
 * @param {unknown} db makeDb 가 만든 mock db.
 * @return {unknown[]} users 문서 id 목록(호출 순서).
 */
function usersDocIds(db: unknown): unknown[] {
  const col = (db as {collection: jest.Mock}).collection;
  const ids: unknown[] = [];
  col.mock.calls.forEach((c: unknown[], i: number) => {
    if (c[0] !== "users") return;
    const ref = col.mock.results[i].value as {doc: jest.Mock};
    ref.doc.mock.calls.forEach((d: unknown[]) => ids.push(d[0]));
  });
  return ids;
}

describe("identityIndexDocId", () => {
  it("provider:providerUserId 형식으로 키 생성 (D-09)", () => {
    expect(identityIndexDocId("kakao", "abc123")).toBe("kakao:abc123");
    expect(identityIndexDocId("naver", "456")).toBe("naver:456");
  });
});

// WR-05 (Phase 13 review): MockTx state-machine sanity — mock 가드 자체가
// "all reads before all writes" 위반을 detect 하는지 self-test. 회귀 가드의
// 가드 (meta-test) — 향후 makeDb 가 변경돼서 phase tracker 가 무력화되면
// 본 case 가 RED 로 회귀를 알린다.
describe("MockTx phase tracker (WR-05 meta-test)", () => {
  it("first-write 후 read → 명시 throw (R12 회귀 시뮬레이션)", async () => {
    const {tx, idxRef, userRef} = makeDb({
      preExists: true,
      txExists: true,
      txData: {firebaseUid: "x"},
    });

    // 정상 read.
    await tx.get(idxRef);
    // 명시적 write — phase 전환.
    tx.update(idxRef, {lastSeenAt: "T"});
    // write 후 read 시도 → 명시 throw (Firestore production 동작 미러).
    await expect(tx.get(userRef)).rejects.toThrow(
      /Firestore transaction violation/,
    );
  });
});

describe("resolveIdentity (Phase 12 lookup-first)", () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockCreateUser.mockReset();
    mockDeleteUser.mockReset();
    mockUpdateUser.mockReset();
    mockUpdateUser.mockResolvedValue(undefined); // R9 — default success.
    mockGetUserByEmail.mockReset();
    // Phase 9.2 Gap B default — auth/user-not-found (lookup 시 충돌 없음 의도).
    mockGetUserByEmail.mockRejectedValue(
      Object.assign(new Error("not found"), {code: "auth/user-not-found"}),
    );
    // CR-02 default — 보상 불필요 상태 (Custom Token 계정 + 이미 verified).
    mockGetUser.mockReset();
    mockGetUser.mockResolvedValue({emailVerified: true, providerData: []});
    warnMock.mockReset();
  });

  it("기존 매핑 존재 → first-write-wins (D-12)", async () => {
    const {db, tx, idxRef} = makeDb({
      preExists: true,
      txExists: true,
      txData: {firebaseUid: "existing-uid-9"},
    });

    const res = await resolveIdentity(db, {
      provider: "kakao",
      providerUserId: "kakao-456",
      callerUid: "different-uid",
      callerIsAnonymous: true,
    });

    expect(res).toMatchObject({uid: "existing-uid-9", isNewUser: false});
    // 기존 매핑은 lastSeenAt 만 update — set 호출 0회.
    expect(tx.update).toHaveBeenCalledWith(
      idxRef,
      expect.objectContaining({lastSeenAt: expect.anything()}),
    );
    // Phase 16.7 D-18 — 재로그인(isNewUser: false) 은 users 문서 write 0 이라
    // 가입 수단(signUpProviderId) 을 구조적으로 덮어쓰지 않는다.
    expect(tx.set).not.toHaveBeenCalled();
    // Pitfall 4 회피 — 기존 매핑이면 createUser 미호출.
    expect(mockCreateUser).not.toHaveBeenCalled();
  });

  // Phase 36.1 D-01 · D-02 — 익명 호출은 미인증 호출과 같다. 첫 가입은
  // 사전 createUser 가 만든 새 uid 로 등록하고 익명 uid 는 쓰지 않는다.
  it(
    "미존재 + 익명 호출자 → 사전 createUser uid 로 등록 (익명 uid 미사용)",
    async () => {
      mockCreateUser.mockResolvedValueOnce({uid: "new-uid-seed"});
      const {db, tx, userRef} = makeDb({
        preExists: false,
        txExists: false,
      });

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-789",
        callerUid: "anon-uid-1",
        callerIsAnonymous: true,
      });

      expect(res).toMatchObject({uid: "new-uid-seed", isNewUser: true});
      // Pitfall 4 — createUser 는 transaction 밖에서 단 1회.
      expect(mockCreateUser).toHaveBeenCalledTimes(1);
      expect(mockUpdateUser).not.toHaveBeenCalled();
      expect(mockDeleteUser).not.toHaveBeenCalled();
      expect(usersDocIds(db)).toEqual(["new-uid-seed"]);
      // Pitfall 12 회귀 — userRef set 시 {merge: true} 의무.
      const userSetCall = tx.set.mock.calls.find((c) => c[0] === userRef);
      expect(userSetCall?.[2]).toEqual({merge: true});
      // Phase 16.7 D-16 — 새 uid 등록도 가입 수단을 같은 write 에 싣는다.
      expect(userSetCall?.[1]).toMatchObject({signUpProviderId: "kakao"});
    },
  );

  it(
    "미존재 + 미인증 호출자 → Pitfall 4 회피 (createUser 외부 1회 + tx 내부 0회)",
    async () => {
      mockCreateUser.mockResolvedValueOnce({uid: "new-uid-pre"});
      const {db, tx, userRef} = makeDb({
        preExists: false,
        txExists: false,
      });

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-999",
        callerUid: undefined,
      });

      expect(res.uid).toBe("new-uid-pre");
      expect(res.isNewUser).toBe(true);
      // 핵심 — createUser 는 transaction 외부에서 단 1회만 호출.
      expect(mockCreateUser).toHaveBeenCalledTimes(1);
      // Phase 16.7 D-16 — preCreatedUid 신규 등록도 가입 수단을 같은 write 에 싣는다.
      const userSetCall = tx.set.mock.calls.find((c) => c[0] === userRef);
      expect(userSetCall?.[1]).toMatchObject({signUpProviderId: "kakao"});
      expect(userSetCall?.[2]).toEqual({merge: true});
    },
  );

  it(
    // eslint-disable-next-line max-len
    "D-16: line pass-through — provider line 익명 첫 가입(사전 uid) → users payload signUpProviderId === \"line\"",
    async () => {
      mockCreateUser.mockResolvedValueOnce({uid: "new-uid-line"});
      const {db, tx, userRef} = makeDb({
        preExists: false,
        txExists: false,
      });

      const res = await resolveIdentity(db, {
        provider: "line",
        providerUserId: "line-new-1",
        callerUid: "anon-uid-2",
        callerIsAnonymous: true,
      });

      expect(res).toMatchObject({uid: "new-uid-line", isNewUser: true});
      expect(mockCreateUser).toHaveBeenCalledTimes(1);
      expect(mockUpdateUser).not.toHaveBeenCalled();
      expect(mockDeleteUser).not.toHaveBeenCalled();
      expect(usersDocIds(db)).toEqual(["new-uid-line"]);
      // closed union ProviderId 를 그대로 따라간다
      // (값 형식 = linkedProviders[].providerId).
      const userSetCall = tx.set.mock.calls.find((c) => c[0] === userRef);
      expect(userSetCall?.[1]).toMatchObject({signUpProviderId: "line"});
      expect(userSetCall?.[2]).toEqual({merge: true});
    },
  );

  it(
    "Pitfall 5 회피 — linkedProviders 객체에 linkedAt 미포함 (익명 첫 가입 · 사전 uid)",
    async () => {
      mockCreateUser.mockResolvedValueOnce({uid: "new-uid-p5"});
      const {db, tx, userRef} = makeDb({
        preExists: false,
        txExists: false,
      });

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-555",
        callerUid: "anon-1",
        callerIsAnonymous: true,
      });

      expect(res).toMatchObject({uid: "new-uid-p5", isNewUser: true});
      expect(mockUpdateUser).not.toHaveBeenCalled();
      expect(usersDocIds(db)).toEqual(["new-uid-p5"]);
      const userSetCall = tx.set.mock.calls.find((c) => c[0] === userRef);
      expect(userSetCall).toBeDefined();
      if (!userSetCall) return;
      const data = userSetCall[1] as Record<string, unknown>;

      // arrayUnion 객체 스키마 = {providerId, providerUserId} 만.
      // mock 환경에서는 FieldValue.arrayUnion 가 단순 객체 — JSON 직렬화로 검증.
      const stringified = JSON.stringify(data.linkedProviders);
      expect(stringified).not.toContain("linkedAt");
      expect(stringified).toContain("providerId");
      expect(stringified).toContain("providerUserId");

      // linkedAt 은 별도 providerLinkedAt map 에 저장.
      expect(data.providerLinkedAt).toBeDefined();
    },
  );

  it(
    "R2: race-loser orphan 시 deleteUser cleanup 호출 (uid mismatch)",
    async () => {
      // race window 시뮬레이션:
      // - 비-tx read 시점: idx 미존재 (preExists: false) → createUser
      //   1회 호출 → 'B' 받음.
      // - transaction 내부 tx.get 시점: 다른 호출자가 먼저 commit 해서
      //   idx 존재 (txExists: true) → 기존 매핑 'A' 가 first-write-winner.
      //   우리가 만든 'B' 는 race-loser orphan.
      mockCreateUser.mockResolvedValueOnce({uid: "B"});
      const {db} = makeDb({
        preExists: false,
        txExists: true,
        txData: {firebaseUid: "A"},
      });

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-456",
        callerUid: undefined,
        userInfo: undefined,
      });

      expect(mockDeleteUser).toHaveBeenCalledTimes(1);
      expect(mockDeleteUser).toHaveBeenCalledWith("B");
      expect(res).toMatchObject({uid: "A", isNewUser: false});
    },
  );

  it(
    "R2: cleanup 실패 시 outer call 정상 반환 + logger.warn 호출 (idempotent)",
    async () => {
      mockCreateUser.mockResolvedValueOnce({uid: "B"});
      mockDeleteUser.mockRejectedValueOnce(
        Object.assign(new Error("user not found"), {
          code: "auth/user-not-found",
        }),
      );
      const {db} = makeDb({
        preExists: false,
        txExists: true,
        txData: {firebaseUid: "A"},
      });

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-456",
        callerUid: undefined,
        userInfo: undefined,
      });

      // outer call 정상 반환 — cleanup 실패가 outer path 를 차단하지 않음.
      expect(res).toMatchObject({uid: "A", isNewUser: false});

      // logger.warn 1회 호출, payload 에 event/uid/code 포함.
      expect(warnMock).toHaveBeenCalledTimes(1);
      expect(warnMock).toHaveBeenCalledWith(
        expect.any(String),
        expect.objectContaining({
          event: "identity_index_orphan_cleanup_failed",
          uid: "B",
          code: "auth/user-not-found",
        }),
      );

      // PII 회귀 (Pitfall 7) — err.message 본문 ('user not found') 미노출 검증.
      expect(serializeLogCalls(warnMock.mock.calls)).not.toContain(
        "user not found",
      );
    },
  );

  // R3 (Plan 12.1-06) → Phase 36.1 D-02 · D-03 셋째 행 — 익명 호출은 미인증
  // 호출과 같아서 기존 identity 면 매핑 계정으로 로그인한다. 게스트 데이터는
  // 옮기지 않고 충돌 종류도 돌려주지 않는다.
  it(
    // eslint-disable-next-line max-len
    "R3: anonymous + existing kakao identity → 매핑 uid 로그인 (conflictKind null · 게스트 데이터 미이전)",
    async () => {
      const {db, tx, userRef} = makeDb({
        preExists: true,
        preData: {firebaseUid: "existing-B"},
        txExists: true,
        txData: {firebaseUid: "existing-B"},
      });

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-456",
        callerUid: "anon-A",
        callerIsAnonymous: true,
        userInfo: undefined,
      });

      expect(res).toMatchObject({
        uid: "existing-B",
        isNewUser: false,
        conflictKind: null,
      });
      // transaction 안에서 익명 계정 users 문서를 읽지 않는다.
      expect(tx.get.mock.calls.filter((c) => c[0] === userRef)).toHaveLength(
        0,
      );
      expect(mockCreateUser).not.toHaveBeenCalled();
      expect(mockDeleteUser).not.toHaveBeenCalled();
    },
  );

  it(
    // eslint-disable-next-line max-len
    "R3: createUser email collision detect → conflictKind 'email_in_use' (caller throw)",
    async () => {
      // 비-tx read 시점에 idx 미존재 + 미인증 → createUser 호출.
      // createUser 가 'auth/email-already-exists' throw → helper 가 detect.
      mockCreateUser.mockRejectedValueOnce(
        Object.assign(new Error("email exists"), {
          code: "auth/email-already-exists",
        }),
      );
      const {db} = makeDb({preExists: false, txExists: false});

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-789",
        callerUid: undefined,
        userInfo: {email: "test@example.com"},
      });

      // helper 는 throw 하지 않음 — caller 가 conflictKind 로 already-exists 매핑.
      expect(res).toMatchObject({
        uid: "",
        isNewUser: false,
        conflictKind: "email_in_use",
      });
    },
  );

  it(
    "R3: 정상 매핑 (충돌 없음) → conflictKind null",
    async () => {
      const {db} = makeDb({
        preExists: true,
        txExists: true,
        txData: {firebaseUid: "user-A"},
      });

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-456",
        callerUid: undefined,
        userInfo: undefined,
      });

      expect(res).toMatchObject({
        uid: "user-A",
        isNewUser: false,
        conflictKind: null,
      });
    },
  );

  it(
    "R3: createUser 가 email-already-exists 외 에러 throw 시 그대로 rethrow",
    async () => {
      // helper 는 'auth/email-already-exists' 만 detect — 다른 에러는 caller
      // 가 catch 하여 internal 매핑.
      mockCreateUser.mockRejectedValueOnce(
        Object.assign(new Error("internal"), {code: "auth/internal-error"}),
      );
      const {db} = makeDb({preExists: false, txExists: false});

      await expect(
        resolveIdentity(db, {
          provider: "kakao",
          providerUserId: "kakao-rethrow",
          callerUid: undefined,
          userInfo: {email: "rethrow@example.com"},
        }),
      ).rejects.toMatchObject({code: "auth/internal-error"});
    },
  );

  it(
    "R3: 미인증 + 미등록 + 정상 createUser 시 conflictKind null + isNewUser true",
    async () => {
      // 기존 Pitfall 4 회귀 케이스의 R3 변형 — conflictKind 필드 명시 검증.
      mockCreateUser.mockResolvedValueOnce({uid: "new-uid-pre-r3"});
      const {db} = makeDb({preExists: false, txExists: false});

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-fresh",
        callerUid: undefined,
        userInfo: undefined,
      });

      expect(res).toMatchObject({
        uid: "new-uid-pre-r3",
        isNewUser: true,
        conflictKind: null,
      });
    },
  );

  // R9 (Phase 13 retroactive — Pitfall 9 두 번째 path):
  // anonymous callerUid + 신규 identity 등록 시 anonymous user record 의
  // emailVerified=false 가 그대로 남아 client-side router 의 verify-email
  // gate (auth_guard 분기 4) 가 잘못 트리거되는 회귀. fix: transaction 후
  // updateUser({emailVerified: true}) 호출. Phase 12 UAT 가 "재로그인" path
  // 만 검증해서 buggy "anonymous→소셜 첫 로그인" path 가 가려졌던 회귀.
  // helper 자체에 fix → kakao + naver + Phase 14~16 자동 상속 (D-08).
  // Phase 36.1 D-01 — 익명 첫 가입은 사전 createUser 가 emailVerified 를
  // 처음부터 싣는다. 익명 uid 에 updateUser 로 덧칠하지 않는다.
  it(
    // eslint-disable-next-line max-len
    "R9: 익명 callerUid + 신규 identity → createUser({emailVerified: true}) · updateUser 0",
    async () => {
      mockCreateUser.mockResolvedValueOnce({uid: "new-uid-r9-anon"});
      const {db} = makeDb({preExists: false, txExists: false});

      const res = await resolveIdentity(db, {
        provider: "naver",
        providerUserId: "naver-anon-r9",
        callerUid: "anon-uid-r9",
        callerIsAnonymous: true,
        userInfo: undefined,
      });

      expect(res).toMatchObject({uid: "new-uid-r9-anon", isNewUser: true});
      // R9 핵심 — emailVerified: true 는 createUser 인자로 처음부터 set.
      expect(mockCreateUser).toHaveBeenCalledTimes(1);
      expect(mockCreateUser).toHaveBeenCalledWith({emailVerified: true});
      expect(mockUpdateUser).not.toHaveBeenCalled();
      expect(mockDeleteUser).not.toHaveBeenCalled();
    },
  );

  it(
    "R9: 기존 identity (isNewUser=false) → updateUser 미호출 (멱등성)",
    async () => {
      // 재로그인 path — 이미 emailVerified=true 인 user 재사용.
      const {db} = makeDb({
        preExists: true,
        txExists: true,
        txData: {firebaseUid: "existing-r9"},
      });

      const res = await resolveIdentity(db, {
        provider: "naver",
        providerUserId: "naver-456",
        callerUid: undefined,
        userInfo: undefined,
      });

      expect(res).toMatchObject({uid: "existing-r9", isNewUser: false});
      expect(mockUpdateUser).not.toHaveBeenCalled();
    },
  );

  it(
    "R9: 미인증 호출 (createUser path) → updateUser 미호출 (이미 set)",
    async () => {
      // !callerUid path — createUser({emailVerified: true}) 가 처음부터 set.
      // updateUser 추가 호출 불필요 (멱등성 + 비용 절감).
      mockCreateUser.mockResolvedValueOnce({uid: "new-uid-r9"});
      const {db} = makeDb({preExists: false, txExists: false});

      const res = await resolveIdentity(db, {
        provider: "naver",
        providerUserId: "naver-789",
        callerUid: undefined,
        userInfo: undefined,
      });

      expect(res).toMatchObject({uid: "new-uid-r9", isNewUser: true});
      expect(mockCreateUser).toHaveBeenCalledTimes(1);
      expect(mockUpdateUser).not.toHaveBeenCalled();
    },
  );

  // R10 (Phase 13 retroactive): IdP 가 제공한 nickname/email/profile_image
  // 를 Firebase Auth user record (displayName/email/photoURL) 에 propagate.
  // !callerUid path 의 createUser + callerUid path 의 updateUser 양쪽 모두.
  // 12-UAT 가 nickname/email/photo UI 표시 명시 검증 누락 → Phase 13 시나리오 2
  // 에서 첫 노출. helper 자체에 fix → kakao + naver + Phase 14~16 자동 상속.
  it(
    // eslint-disable-next-line max-len
    "R10: 익명 callerUid + 신규 + userInfo → createUser 가 모든 필드 set · updateUser 0",
    async () => {
      mockCreateUser.mockResolvedValueOnce({uid: "new-uid-r10-anon"});
      const {db} = makeDb({preExists: false, txExists: false});

      const res = await resolveIdentity(db, {
        provider: "naver",
        providerUserId: "naver-r10",
        callerUid: "anon-r10",
        callerIsAnonymous: true,
        userInfo: {
          email: "user@example.com",
          // WR-04: email 이 있으면 IdP 의 검증 상태를 명시해야 한다.
          // 생략 시 보수적으로 false 로 간주된다 (아래 WR-04 케이스 참조).
          emailVerified: true,
          displayName: "홍길동",
          photoURL: "https://example.com/pic.jpg",
        },
      });

      // Phase 36.1 D-01 — 익명 첫 가입도 미인증 첫 가입과 같이 프로필 칸 ·
      // emailVerified 를 사전 createUser 한 번에 싣는다.
      expect(res).toMatchObject({uid: "new-uid-r10-anon", isNewUser: true});
      expect(mockCreateUser).toHaveBeenCalledTimes(1);
      expect(mockCreateUser).toHaveBeenCalledWith({
        emailVerified: true,
        email: "user@example.com",
        displayName: "홍길동",
        photoURL: "https://example.com/pic.jpg",
      });
      expect(mockUpdateUser).not.toHaveBeenCalled();
      expect(usersDocIds(db)).toEqual(["new-uid-r10-anon"]);
    },
  );

  it(
    "R10: !callerUid + 신규 + userInfo → createUser 가 모든 필드 set",
    async () => {
      mockCreateUser.mockResolvedValueOnce({uid: "new-r10"});
      const {db} = makeDb({preExists: false, txExists: false});

      await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-r10",
        callerUid: undefined,
        userInfo: {
          email: "user@example.com",
          // WR-04: IdP 가 verified 를 보고한 경우.
          emailVerified: true,
          displayName: "홍길동",
          photoURL: "https://example.com/pic.jpg",
        },
      });

      expect(mockCreateUser).toHaveBeenCalledWith({
        emailVerified: true,
        email: "user@example.com",
        displayName: "홍길동",
        photoURL: "https://example.com/pic.jpg",
      });
    },
  );

  // Phase 36.1 결정 02 — 익명 B 는 미인증 호출과 같아 users/<B> 문서를 읽지
  // 않고 매핑 uid 로 로그인한다. 이 시험(users 문서 부재)과 다음 시험(존재)이
  // 짝으로 users read 0 을 잠근다(변이 M2 · Q3).
  it(
    // eslint-disable-next-line max-len
    "R12: anonymous + existing identity + users/<B> 부재 → 매핑 uid 로그인 (users read 0)",
    async () => {
      const {db, tx, userRef} = makeDb({
        preExists: true,
        txExists: true,
        txData: {firebaseUid: "existing-A"},
        callerUserExists: false, // anonymous B 데이터 없음
      });

      const res = await resolveIdentity(db, {
        provider: "naver",
        providerUserId: "naver-r12-empty",
        callerUid: "anon-B",
        callerIsAnonymous: true,
        userInfo: undefined,
      });

      expect(res).toMatchObject({
        uid: "existing-A",
        isNewUser: false,
        conflictKind: null, // 정상 로그인 path
      });
      expect(tx.get.mock.calls.filter((c) => c[0] === userRef)).toHaveLength(
        0,
      );
    },
  );

  // Phase 36.1 D-02 · D-03 셋째 행 — 익명 B 에 데이터가 있어도 기존 계정으로
  // 로그인한다. transaction 안에서 users/<B> 를 읽지 않는다.
  it(
    // eslint-disable-next-line max-len
    "R12: anonymous + existing identity + users/<B> 존재 → 매핑 uid 로그인 (users read 0)",
    async () => {
      const {db, tx, userRef} = makeDb({
        preExists: true,
        preData: {firebaseUid: "existing-A"},
        txExists: true,
        txData: {firebaseUid: "existing-A"},
        callerUserExists: true, // anonymous B 가 onboarding/social 데이터 보유
      });

      const res = await resolveIdentity(db, {
        provider: "naver",
        providerUserId: "naver-r12-block",
        callerUid: "anon-B",
        callerIsAnonymous: true,
        userInfo: undefined,
      });

      expect(res).toMatchObject({
        uid: "existing-A",
        isNewUser: false,
        conflictKind: null,
      });
      expect(tx.get.mock.calls.filter((c) => c[0] === userRef)).toHaveLength(
        0,
      );
    },
  );

  // ---------------------------------------------------------------------------
  // WR-04 (Phase 15 리뷰) 회귀 가드 — emailVerified 하드코딩 제거.
  //
  // Kakao endpoint 는 IN-04 대응으로 developerClaims.email_verified 를 IdP
  // claim 그대로 보수 전파하도록 고쳤지만, 같은 요청의 Firebase Auth **user
  // record** 는 resolveIdentity 가 무조건 true 로 만들고 있었다. custom claim
  // 만 false 이고 record 는 true 이므로, record 를 신뢰하는 모든 경로 (이메일
  // 기반 병합 / 비밀번호 재설정 / auth_guard verify-email 분기) 에서 방어가
  // 사라졌다.
  // ---------------------------------------------------------------------------
  it(
    // eslint-disable-next-line max-len
    "WR-04: email + emailVerified=false → createUser 가 unverified 로 기록",
    async () => {
      mockCreateUser.mockResolvedValueOnce({uid: "new-wr04"});
      const {db} = makeDb({preExists: false, txExists: false});

      await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-wr04",
        callerUid: undefined,
        userInfo: {email: "unverified@example.com", emailVerified: false},
      });

      expect(mockCreateUser).toHaveBeenCalledWith({
        emailVerified: false,
        email: "unverified@example.com",
      });
    },
  );

  it(
    // eslint-disable-next-line max-len
    "WR-04: email 은 있고 emailVerified 미보고 → 보수적으로 unverified",
    async () => {
      mockCreateUser.mockResolvedValueOnce({uid: "new-wr04b"});
      const {db} = makeDb({preExists: false, txExists: false});

      await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-wr04b",
        callerUid: undefined,
        userInfo: {email: "unknown-state@example.com"},
      });

      expect(mockCreateUser).toHaveBeenCalledWith({
        emailVerified: false,
        email: "unknown-state@example.com",
      });
    },
  );

  it(
    // eslint-disable-next-line max-len
    "WR-04: email 미제공 provider (LINE) 는 true 유지 (gate 오트리거 방지)",
    async () => {
      mockCreateUser.mockResolvedValueOnce({uid: "new-wr04c"});
      const {db} = makeDb({preExists: false, txExists: false});

      await resolveIdentity(db, {
        provider: "line",
        providerUserId: "line-wr04c",
        callerUid: undefined,
        userInfo: {displayName: "Hanako"},
      });

      expect(mockCreateUser).toHaveBeenCalledWith({
        emailVerified: true,
        displayName: "Hanako",
      });
    },
  );

  it(
    // eslint-disable-next-line max-len
    "WR-04: unverified email 은 재시도 보상 대상이 아니다 (gate 정상 동작 보존)",
    async () => {
      // 목표값이 false 인데 current 도 false → 올릴 것이 없다.
      mockGetUser.mockResolvedValue({emailVerified: false, providerData: []});
      const {db} = makeDb({
        preExists: true,
        txExists: true,
        txData: {firebaseUid: "anon-wr04d"},
      });

      await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-wr04d",
        callerUid: "anon-wr04d",
        callerIsAnonymous: true,
        userInfo: {email: "unverified@example.com", emailVerified: false},
      });

      expect(mockUpdateUser).not.toHaveBeenCalledWith("anon-wr04d", {
        emailVerified: true,
      });
    },
  );

  // ---------------------------------------------------------------------------
  // CR-02 (Phase 15 리뷰) 회귀 가드 — post-commit 실패 보상.
  //
  // transaction 이 커밋된 뒤 updateUser 가 throw 하면 identity_index 문서는
  // 영구 커밋된 채 남는다. 재시도 시 idxSnap.exists === true 이고
  // existing.firebaseUid === callerUid 이므로 isNewUser=false 로 돌아오는데,
  // 이전 구현은 `result.isNewUser && callerUid` 조건이라 R9 블록을 통째로
  // skip 했다 → emailVerified=false 인 social user 가 그대로 통과했다.
  // ---------------------------------------------------------------------------
  it(
    // eslint-disable-next-line max-len
    "CR-02: 재시도 (isNewUser=false, 소유자 일치) + emailVerified=false → 보상 updateUser (정식 caller) (T-36.1-F1)",
    async () => {
      // Phase 36.1 D-02 — post-tx 보상은 정식 caller 의 자기 매핑 재로그인에서만
      // 돈다. 첫 시도가 post-commit 에서 실패해 idx 문서만 남은 상태의 재현.
      mockGetUser.mockResolvedValueOnce({
        emailVerified: false,
        providerData: [], // Custom Token 계정 — providerData 비어 있음.
      });
      const {db} = makeDb({
        preExists: true,
        preData: {firebaseUid: "formal-cr02"},
        txExists: true,
        txData: {firebaseUid: "formal-cr02"},
      });

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-cr02",
        callerUid: "formal-cr02",
        callerIsAnonymous: false,
        userInfo: undefined,
      });

      expect(res).toMatchObject({
        uid: "formal-cr02",
        isNewUser: false,
        conflictKind: null,
      });
      // 핵심 — 재시도에서도 보안 게이트가 반드시 다시 적용된다.
      expect(mockGetUser).toHaveBeenCalledWith("formal-cr02");
      expect(mockUpdateUser).toHaveBeenCalledTimes(1);
      expect(mockUpdateUser).toHaveBeenCalledWith("formal-cr02", {
        emailVerified: true,
      });
    },
  );

  it(
    // eslint-disable-next-line max-len
    "CR-02: 재시도 + 이미 emailVerified=true → updateUser 미호출 (멱등)",
    async () => {
      const {db} = makeDb({
        preExists: true,
        txExists: true,
        txData: {firebaseUid: "anon-cr02b"},
      });

      await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-cr02b",
        callerUid: "anon-cr02b",
        callerIsAnonymous: true,
        userInfo: undefined,
      });

      expect(mockUpdateUser).not.toHaveBeenCalled();
    },
  );

  it(
    // eslint-disable-next-line max-len
    "CR-02: native provider 연결 계정은 emailVerified 를 강제하지 않는다 (보안 강등 차단)",
    async () => {
      // password / google 등이 연결된 계정에서 emailVerified 는 그쪽 인증
      // 게이트의 근거다. 여기서 true 를 쓰면 이메일 인증을 우회시킨다.
      mockGetUser.mockResolvedValue({
        emailVerified: false,
        providerData: [{providerId: "password"}],
      });
      // reauth-login-auto-merge: 비익명 caller 가드가 비-tx 스냅샷의
      // firebaseUid 를 읽으므로 실제 문서 shape (data 포함) 로 둔다.
      const {db} = makeDb({
        preExists: true,
        preData: {firebaseUid: "native-cr02"},
        txExists: true,
        txData: {firebaseUid: "native-cr02"},
      });

      await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-cr02c",
        callerUid: "native-cr02",
        callerIsAnonymous: false,
        userInfo: undefined,
      });

      expect(mockUpdateUser).not.toHaveBeenCalled();
    },
  );

  it(
    // eslint-disable-next-line max-len
    "CR-02: 정식 caller tx 재확인 mismatch (uid 빈 문자열) → 보상 판정 자체를 하지 않는다 (getUser 0)",
    async () => {
      // Phase 36.1 리뷰 IN-04 — 정식 caller 가 tx 재확인에서 mismatch(uid 빈
      // 문자열)면 `result.uid === callerUid` 항이 보상을 막는다(변이 Q1).
      // 익명 caller 는 판정 줄에서 `callerUid` 가 비어 이 항을 시험하지 못한다.
      const {db} = makeDb({
        preExists: true,
        preData: {firebaseUid: "formal-cr02d"},
        txExists: true,
        txData: {firebaseUid: "other-owner"},
      });

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-cr02d",
        callerUid: "formal-cr02d",
        callerIsAnonymous: false,
        userInfo: undefined,
      });

      expect(res).toMatchObject({
        uid: "",
        conflictKind: "caller_identity_mismatch",
      });
      expect(mockGetUser).not.toHaveBeenCalled();
      expect(mockUpdateUser).not.toHaveBeenCalled();
    },
  );

  it(
    // eslint-disable-next-line max-len
    "CR-02 → D-14: 익명 첫 가입의 프로필 칸 오류는 사전 createUser 에서 그대로 던진다 (새 보호 없음)",
    async () => {
      // Phase 36.1 D-14 — 프로필 칸은 사전 createUser 인자로 실린다. 그
      // 오류(invalid-photo-url)는 미인증 첫 가입과 같이 그대로 던진다.
      // best-effort 처리를 되살리지 않는다(표준 먼저).
      mockCreateUser.mockRejectedValueOnce(
        Object.assign(new Error("bad photo"), {
          code: "auth/invalid-photo-url",
        }),
      );
      const {db, callOrder} = makeDb({preExists: false, txExists: false});

      await expect(
        resolveIdentity(db, {
          provider: "kakao",
          providerUserId: "kakao-cr02e",
          callerUid: "anon-cr02e",
          callerIsAnonymous: true,
          userInfo: {photoURL: "not-a-valid-url"},
        }),
      ).rejects.toMatchObject({code: "auth/invalid-photo-url"});

      expect(mockCreateUser).toHaveBeenCalledTimes(1);
      expect(mockCreateUser).toHaveBeenCalledWith({
        emailVerified: true,
        photoURL: "not-a-valid-url",
      });
      // transaction 미진입 · 정리 · 덧칠 0.
      expect(callOrder).not.toContain("runTransaction");
      expect(mockDeleteUser).not.toHaveBeenCalled();
      expect(mockUpdateUser).not.toHaveBeenCalled();
    },
  );

  it(
    // eslint-disable-next-line max-len
    "R9: updateUser 실패 시 throw (strict — caller 가 internal 매핑 · 정식 caller 보상) (T-36.1-F3)",
    async () => {
      // updateUser 실패 시 emailVerified=false 가 그대로 남아 verify-email
      // gate 가 잘못 트리거됨 → strict 정책으로 throw → caller 가
      // createCustomToken 차단 + internal 에러 매핑.
      // Phase 36.1 D-02 — 이 보상은 정식 caller 자기 매핑에서만 돈다.
      mockGetUser.mockResolvedValueOnce({
        emailVerified: false,
        providerData: [],
      });
      mockUpdateUser.mockReset();
      mockUpdateUser.mockRejectedValueOnce(
        Object.assign(new Error("update failed"), {
          code: "auth/internal-error",
        }),
      );
      const {db} = makeDb({
        preExists: true,
        preData: {firebaseUid: "formal-fail"},
        txExists: true,
        txData: {firebaseUid: "formal-fail"},
      });

      await expect(
        resolveIdentity(db, {
          provider: "naver",
          providerUserId: "naver-fail",
          callerUid: "formal-fail",
          callerIsAnonymous: false,
          userInfo: undefined,
        }),
      ).rejects.toMatchObject({code: "auth/internal-error"});
      expect(mockUpdateUser).toHaveBeenCalledWith("formal-fail", {
        emailVerified: true,
      });
    },
  );
});

// Phase 9.2 Gap B (HUMAN-UAT 2026-05-11) — callerUid 분기에서 admin.auth().
// getUserByEmail() lookup 으로 email collision detect. 지금 이 블록에 오는
// 호출은 정식 caller 의 자기 매핑 재로그인(재인증)뿐이다 — 익명 caller 는
// 판정 줄에서 미인증과 같아 오지 않고(Phase 36.1), 첫 가입의 같은 이메일
// 충돌은 사전 createUser 의 중복 이메일 오류가 잡는다.
// caller (naver/kakaoCustomToken) 의 switch 분기 unchanged —
// 기존 'errorAccountExistsWithDifferentCredential' HttpsError throw path 재사용.
// eslint-disable-next-line max-len
describe("resolveIdentity Gap B email collision (Phase 9.2, HUMAN-UAT 2026-05-11)", () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockCreateUser.mockReset();
    mockDeleteUser.mockReset();
    mockUpdateUser.mockReset();
    mockUpdateUser.mockResolvedValue(undefined);
    mockGetUserByEmail.mockReset();
    // Phase 36.1 — 정식 caller 재로그인은 post-tx 보상이 getUser 를 부른다.
    // 앞 describe 의 mock 상태를 물려받지 않게 기본값으로 되돌린다.
    mockGetUser.mockReset();
    mockGetUser.mockResolvedValue({emailVerified: true, providerData: []});
    warnMock.mockReset();
  });

  // ---------------------------------------------------------------------------
  // WR-05 (Phase 15 리뷰) 회귀 가드 — 1단(native) 분기의 self-check 부재.
  //
  // 2단(Custom Token) 분기는 `existingByEmail.uid !== callerUid` 로 자기
  // 자신을 명시 제외하는데 1단에는 같은 가드가 없었다. 이미 Google 로
  // 로그인한 정식 사용자가 같은 이메일로 Kakao Custom Token 로그인을
  // 호출하면 getUserByEmail 이 자기 자신을 돌려주고 providerData 에
  // google.com 이 있으므로 already-exists 가 던져졌다 — 사용자는 **자기
  // 계정에 대해** "이미 다른 방법으로 가입된 이메일" 안내를 받았다.
  // ---------------------------------------------------------------------------
  it(
    // eslint-disable-next-line max-len
    "WR-05: 자기 계정 재로그인 (existingByEmail.uid === callerUid) 은 충돌이 아니다",
    async () => {
      mockGetUserByEmail.mockResolvedValueOnce({
        // 핵심 — caller 자신이다.
        uid: "self-uid-wr05",
        providerData: [{providerId: "google.com", uid: "g-platform-id"}],
      });
      // debug reauth-login-auto-merge (2026-09-17): 비익명 caller 는 **자기
      // 계정에 이미 매핑된 identity** 로만 통과한다 (caller 가드). 이전 fixture
      // 는 미등록 identity 였고 그 결과 `{uid: self, isNewUser: true}` = 무동의
      // 연결 + 프로필 덮어쓰기를 계약으로 고정하고 있었다. WR-05 가 지키려던
      // "자기 email 은 충돌이 아니다" 는 도달 가능한 상태(매핑 = self)로 옮겨
      // 계속 잠근다. 미등록 identity 거부는 아래 caller 가드 describe 가 잠근다.
      const selfDoc = {firebaseUid: "self-uid-wr05"};
      const {db} = makeDb({
        preExists: true,
        preData: selfDoc,
        txExists: true,
        txData: selfDoc,
      });

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-wr05",
        callerUid: "self-uid-wr05",
        callerIsAnonymous: false,
        userInfo: {email: "me@example.com", emailVerified: true},
      });

      // 충돌이 아니라 자기 계정 재로그인으로 진행된다.
      expect(res).toMatchObject({
        uid: "self-uid-wr05",
        isNewUser: false,
        conflictKind: null,
      });
      expect(warnMock).not.toHaveBeenCalledWith(
        expect.any(String),
        expect.objectContaining({
          event: "identity_index_email_collision_caller_path",
        }),
      );
    },
  );

  it(
    // eslint-disable-next-line max-len
    "WR-05: 다른 uid 이면 기존 native 충돌 detect 는 그대로 보존된다 (정식 caller 자기 매핑 · 회귀 0)",
    async () => {
      // Phase 36.1 D-02 — 이 이메일 블록은 이제 정식 caller 의 자기 매핑
      // 재로그인에서만 돈다. 익명 호출은 미인증 호출과 같아 닿지 않는다.
      mockGetUserByEmail.mockResolvedValueOnce({
        uid: "other-uid-wr05",
        providerData: [{providerId: "google.com", uid: "g-platform-id"}],
      });
      const selfDoc = {firebaseUid: "formal-uid-wr05b"};
      const {db, callOrder} = makeDb({
        preExists: true,
        preData: selfDoc,
        txExists: true,
        txData: selfDoc,
      });

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-wr05b",
        callerUid: "formal-uid-wr05b",
        callerIsAnonymous: false,
        userInfo: {email: "someone@example.com", emailVerified: true},
      });

      expect(res).toMatchObject({
        uid: "",
        conflictKind: "email_in_use",
        existingProvider: "google",
      });
      expect(callOrder).not.toContain("runTransaction");
    },
  );

  it(
    // eslint-disable-next-line max-len
    "WR-05: native provider 를 caller 로 호출하면 self-identity 가 실제로 제외된다 (정식 caller 자기 매핑)",
    async () => {
      // 기존 `id !== provider` 비교는 좌변이 Firebase 표기, 우변이 Custom
      // Token 슬러그라 **항상 참** 이었다. 역매핑 비교로 고친 뒤에는
      // provider="google" + providerData=[google.com] 이 self 로 걸러진다
      // (Phase 16 의 native 회고 등록이 들어오면 실제로 필요한 동작).
      mockGetUserByEmail.mockResolvedValueOnce({
        uid: "other-uid-wr05c",
        providerData: [{providerId: "google.com", uid: "g-platform-id"}],
      });
      const selfDoc = {firebaseUid: "formal-uid-wr05c"};
      const {db} = makeDb({
        preExists: true,
        preData: selfDoc,
        txExists: true,
        txData: selfDoc,
      });

      const res = await resolveIdentity(db, {
        provider: "google",
        providerUserId: "google-wr05c",
        callerUid: "formal-uid-wr05c",
        callerIsAnonymous: false,
        userInfo: {email: "same-provider@example.com", emailVerified: true},
      });

      // 같은 provider 의 native 표기는 걸러져 충돌이 아니다 → 자기 계정 로그인.
      expect(res).toMatchObject({
        uid: "formal-uid-wr05c",
        isNewUser: false,
        conflictKind: null,
      });
      expect(warnMock).not.toHaveBeenCalledWith(
        expect.any(String),
        expect.objectContaining({
          event: "identity_index_email_collision_caller_path",
        }),
      );
    },
  );

  it(
    // eslint-disable-next-line max-len
    "T-IDX-COLLISION-01: 정식 callerUid(자기 매핑) + email + 다른 provider 가입자 → conflictKind email_in_use + transaction 미진입 (T-36.1-F2)",
    async () => {
      // Gap B 핵심 — 정식 caller 재로그인에서 동일 이메일의 Facebook 가입자
      // detect (Phase 36.1 D-02 — 이 블록은 정식 caller 에서만 돈다).
      mockGetUserByEmail.mockResolvedValueOnce({
        uid: "fb-uid-99",
        providerData: [{providerId: "facebook.com", uid: "fb-platform-id"}],
      });
      const selfDoc = {firebaseUid: "formal-uid-1"};
      const {db, tx} = makeDb({
        preExists: true,
        preData: selfDoc,
        txExists: true,
        txData: selfDoc,
      });
      // db.runTransaction spy — transaction 미진입 검증.
      const runTransactionSpy = jest.spyOn(
        db as unknown as {runTransaction: jest.Mock},
        "runTransaction",
      );

      const res = await resolveIdentity(db, {
        provider: "naver",
        providerUserId: "naver-user-1",
        callerUid: "formal-uid-1",
        callerIsAnonymous: false,
        userInfo: {email: "foo@naver.com"},
      });

      expect(res).toMatchObject({
        uid: "",
        isNewUser: false,
        conflictKind: "email_in_use",
      });
      // transaction 미진입 — tx.get / tx.set 호출 0.
      expect(runTransactionSpy).not.toHaveBeenCalled();
      expect(tx.get).not.toHaveBeenCalled();
      expect(tx.set).not.toHaveBeenCalled();
      expect(tx.update).not.toHaveBeenCalled();

      // logger.warn payload 검증 (event + count 만, email 본문 / IdP uid 미노출).
      expect(warnMock).toHaveBeenCalledWith(
        expect.any(String),
        expect.objectContaining({
          event: "identity_index_email_collision_caller_path",
          provider: "naver",
          conflictingProviderCount: 1,
        }),
      );
      // PII regression sentinel — email / IdP uid 본문 미노출.
      const allLogCalls = warnMock.mock.calls;
      const logged = serializeLogCalls(allLogCalls);
      expect(logged).not.toContain("foo@naver.com");
      expect(logged).not.toContain("fb-platform-id");
      expect(logged).not.toContain("fb-uid-99");
    },
  );

  it(
    // eslint-disable-next-line max-len
    "T-IDX-COLLISION-02: 정식 callerUid(자기 매핑) + email + providerData 비어있음 · 역조회 0 → conflictKind null + transaction 진입",
    async () => {
      // false-positive 차단 — Custom Token mirror 미지원으로 providerData 가
      // 비어 있고 역조회로도 수단을 못 찾으면 정식 caller 는 그대로 통과한다
      // (Phase 12.1 D-34 carry-forward · 정식의 「미식별 통과」).
      mockGetUserByEmail.mockResolvedValueOnce({
        uid: "other-uid-2",
        providerData: [],
      });
      const selfDoc = {firebaseUid: "formal-uid-2"};
      const {db, tx} = makeDb({
        preExists: true,
        preData: selfDoc,
        txExists: true,
        txData: selfDoc,
        reverseDocs: [],
      });
      const runTransactionSpy = jest.spyOn(
        db as unknown as {runTransaction: jest.Mock},
        "runTransaction",
      );

      const res = await resolveIdentity(db, {
        provider: "naver",
        providerUserId: "naver-user-2",
        callerUid: "formal-uid-2",
        callerIsAnonymous: false,
        userInfo: {email: "self@naver.com"},
      });

      expect(res).toMatchObject({
        uid: "formal-uid-2",
        isNewUser: false,
        conflictKind: null,
      });
      // 정상 path 진입 — transaction 1회 호출 (자기 매핑 재로그인).
      expect(runTransactionSpy).toHaveBeenCalledTimes(1);
      expect(tx.get).toHaveBeenCalled();

      // PII regression sentinel.
      const allLogCalls = warnMock.mock.calls;
      expect(serializeLogCalls(allLogCalls)).not.toContain("self@naver.com");
    },
  );

  it(
    // eslint-disable-next-line max-len
    "T-IDX-COLLISION-03: 정식 callerUid(자기 매핑) + email + getUserByEmail throws user-not-found → silent + 정상 path",
    async () => {
      // expected normal case — 이메일이 기존에 가입 안 되어 있음. lookup 실패
      // logger.warn 미호출 (silent).
      mockGetUserByEmail.mockRejectedValueOnce(
        Object.assign(new Error("not found"), {
          code: "auth/user-not-found",
        }),
      );
      const selfDoc = {firebaseUid: "formal-uid-3"};
      const {db, tx} = makeDb({
        preExists: true,
        preData: selfDoc,
        txExists: true,
        txData: selfDoc,
      });
      const runTransactionSpy = jest.spyOn(
        db as unknown as {runTransaction: jest.Mock},
        "runTransaction",
      );

      const res = await resolveIdentity(db, {
        provider: "naver",
        providerUserId: "naver-user-3",
        callerUid: "formal-uid-3",
        callerIsAnonymous: false,
        userInfo: {email: "same@naver.com"},
      });

      expect(res).toMatchObject({
        uid: "formal-uid-3",
        isNewUser: false,
        conflictKind: null,
      });
      expect(runTransactionSpy).toHaveBeenCalledTimes(1);
      expect(tx.get).toHaveBeenCalled();

      // lookup_failed event 미호출 (user-not-found 는 silent expected case).
      const lookupFailedCalls = warnMock.mock.calls.filter((args) => {
        const ev = (args[1] as {event?: string})?.event;
        return ev === "identity_index_email_lookup_failed";
      });
      expect(lookupFailedCalls.length).toBe(0);

      // PII regression sentinel.
      const allLogCalls = warnMock.mock.calls;
      expect(serializeLogCalls(allLogCalls)).not.toContain("same@naver.com");
    },
  );

  it(
    // eslint-disable-next-line max-len
    "T-IDX-COLLISION-04: 정식 callerUid(자기 매핑) + email + getUserByEmail throws internal-error → graceful + 정상 path + logger.warn",
    async () => {
      // graceful skip — lookup 실패가 user-facing throw 로 escalate 안 됨.
      // logger.warn 1회 호출 (event=identity_index_email_lookup_failed).
      mockGetUserByEmail.mockRejectedValueOnce(
        Object.assign(new Error("internal"), {
          code: "auth/internal-error",
        }),
      );
      const selfDoc = {firebaseUid: "formal-uid-4"};
      const {db, tx} = makeDb({
        preExists: true,
        preData: selfDoc,
        txExists: true,
        txData: selfDoc,
      });
      const runTransactionSpy = jest.spyOn(
        db as unknown as {runTransaction: jest.Mock},
        "runTransaction",
      );

      const res = await resolveIdentity(db, {
        provider: "naver",
        providerUserId: "naver-user-4",
        callerUid: "formal-uid-4",
        callerIsAnonymous: false,
        userInfo: {email: "transient@naver.com"},
      });

      expect(res).toMatchObject({
        uid: "formal-uid-4",
        isNewUser: false,
        conflictKind: null,
      });
      expect(runTransactionSpy).toHaveBeenCalledTimes(1);
      expect(tx.get).toHaveBeenCalled();

      // logger.warn 1회 — event + code (PII 미포함).
      expect(warnMock).toHaveBeenCalledWith(
        expect.any(String),
        expect.objectContaining({
          event: "identity_index_email_lookup_failed",
          code: "auth/internal-error",
        }),
      );

      // PII regression sentinel — email 본문 미노출.
      // (err.code = 'auth/internal-error' 는 의도된 fingerprint, PII 아님.)
      const allLogCalls = warnMock.mock.calls;
      const logged = serializeLogCalls(allLogCalls);
      expect(logged).not.toContain("transient@naver.com");
    },
  );

  it(
    // eslint-disable-next-line max-len
    "T-IDX-COLLISION-05: callerUid=undefined + email → getUserByEmail 미호출 (기존 !callerUid 분기 unchanged)",
    async () => {
      // !callerUid path 는 기존 createUser try/catch 분기에서 email collision
      // detect — 신규 lookup skip (중복 lookup 회피). 정상 createUser 성공
      // 시뮬레이션.
      mockCreateUser.mockResolvedValueOnce({uid: "new-uid-no-caller"});
      const {db} = makeDb({preExists: false, txExists: false});

      await resolveIdentity(db, {
        provider: "naver",
        providerUserId: "naver-user-5",
        callerUid: undefined,
        userInfo: {email: "foo@naver.com"},
      });

      // 핵심 — !callerUid 분기에서 신규 getUserByEmail lookup skip.
      expect(mockGetUserByEmail).not.toHaveBeenCalled();
      // 기존 path 진입 — createUser 1회 호출.
      expect(mockCreateUser).toHaveBeenCalledTimes(1);

      // PII regression sentinel.
      const allLogCalls = warnMock.mock.calls;
      expect(serializeLogCalls(allLogCalls)).not.toContain("foo@naver.com");
    },
  );
});

// R10-FOLLOWUP (2026-05-08 — T-13-UAT-NAVER-A1 발견):
// 재로그인 시 (isNewUser=false path) IdP 측 프로필 변경 (displayName/photoURL)
// 을 Firebase Auth user record 에 propagate. PROFILE_REFRESH_POLICY 정책 분기.
// email 은 sign-in 식별자라 정책 무관 항상 preserve.
describe("profileFieldsForRefresh (R10-FOLLOWUP — pure helper)", () => {
  it("truth-of-source: 모든 필드 제공 → 모든 필드 update 객체", () => {
    const r = profileFieldsForRefresh("truth-of-source", {
      email: "u@example.com",
      displayName: "닉네임",
      photoURL: "https://x/p.jpg",
    });
    expect(r).toEqual({
      email: "u@example.com",
      displayName: "닉네임",
      photoURL: "https://x/p.jpg",
    });
  });

  it(
    "truth-of-source: photoURL 부재 → photoURL=null clear (displayName 동일)",
    () => {
      const r = profileFieldsForRefresh("truth-of-source", {
        email: "u@example.com",
        displayName: "닉네임",
      });
      expect(r).toEqual({
        email: "u@example.com",
        displayName: "닉네임",
        photoURL: null,
      });
    },
  );

  it(
    "truth-of-source: 모든 필드 부재 → email 미포함 + displayName/photoURL=null",
    () => {
      const r = profileFieldsForRefresh("truth-of-source", {});
      expect(r).toEqual({
        displayName: null,
        photoURL: null,
      });
    },
  );

  it("preserve: 응답에 있는 것만 update (photoURL 부재 → 미포함 = 보존)", () => {
    const r = profileFieldsForRefresh("preserve", {
      email: "u@example.com",
      displayName: "닉네임",
    });
    expect(r).toEqual({
      email: "u@example.com",
      displayName: "닉네임",
    });
    expect(r).not.toHaveProperty("photoURL");
  });

  it(
    "preserve: 모든 필드 부재 → 빈 객체 (caller 가 updateUser 호출 skip 시그널)",
    () => {
      const r = profileFieldsForRefresh("preserve", {});
      expect(r).toEqual({});
    },
  );

  it(
    "email 은 정책 무관 항상 preserve — clear 시 sign-in 식별자 손실 위험",
    () => {
      // truth-of-source 모드에서도 email 부재 시 미포함 (null 미clear).
      const ts = profileFieldsForRefresh("truth-of-source", {
        displayName: "x",
      });
      expect(ts).not.toHaveProperty("email");
      // preserve 모드에서도 email 부재 시 미포함 (동일 동작).
      const pr = profileFieldsForRefresh("preserve", {displayName: "x"});
      expect(pr).not.toHaveProperty("email");
    },
  );
});

describe("resolveIdentity R10-FOLLOWUP — 재로그인 IdP 프로필 propagate", () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockCreateUser.mockReset();
    mockDeleteUser.mockReset();
    mockUpdateUser.mockReset();
    mockUpdateUser.mockResolvedValue(undefined);
    mockGetUserByEmail.mockReset();
    mockGetUserByEmail.mockRejectedValue(
      Object.assign(new Error("not found"), {code: "auth/user-not-found"}),
    );
    warnMock.mockReset();
  });

  it(
    "재로그인 + userInfo 제공 → updateUser 호출 (truth-of-source default)",
    async () => {
      const {db} = makeDb({
        preExists: true,
        txExists: true,
        txData: {firebaseUid: "existing-fol1"},
        loginUserDoc: {exists: true, data: {signUpProviderId: "naver"}},
      });

      await resolveIdentity(db, {
        provider: "naver",
        providerUserId: "naver-fol1",
        callerUid: undefined,
        userInfo: {
          email: "u@example.com",
          displayName: "신규닉",
          photoURL: "https://x/new.jpg",
        },
      });

      expect(mockUpdateUser).toHaveBeenCalledTimes(1);
      expect(mockUpdateUser).toHaveBeenCalledWith("existing-fol1", {
        email: "u@example.com",
        displayName: "신규닉",
        photoURL: "https://x/new.jpg",
      });
    },
  );

  it("재로그인 + userInfo 미제공 → updateUser 미호출", async () => {
    const {db} = makeDb({
      preExists: true,
      txExists: true,
      txData: {firebaseUid: "existing-fol2"},
    });

    await resolveIdentity(db, {
      provider: "naver",
      providerUserId: "naver-fol2",
      callerUid: undefined,
      userInfo: undefined,
    });

    expect(mockUpdateUser).not.toHaveBeenCalled();
  });

  it(
    "재로그인 + truth-of-source + photoURL 부재 → photoURL=null clear",
    async () => {
      const {db} = makeDb({
        preExists: true,
        txExists: true,
        txData: {firebaseUid: "existing-fol3"},
        loginUserDoc: {exists: true, data: {signUpProviderId: "naver"}},
      });

      await resolveIdentity(db, {
        provider: "naver",
        providerUserId: "naver-fol3",
        callerUid: undefined,
        userInfo: {
          email: "u@example.com",
          displayName: "닉네임",
          // photoURL 부재 — 사용자가 IdP 측에서 프로필 이미지 삭제한 시나리오.
        },
      });

      expect(mockUpdateUser).toHaveBeenCalledWith("existing-fol3", {
        email: "u@example.com",
        displayName: "닉네임",
        photoURL: null,
      });
    },
  );

  it(
    "재로그인 + updateUser 실패 → best-effort (logger.warn + 정상 반환)",
    async () => {
      mockUpdateUser.mockRejectedValueOnce(
        Object.assign(new Error("transient"), {
          code: "auth/internal-error",
        }),
      );
      const {db} = makeDb({
        preExists: true,
        txExists: true,
        txData: {firebaseUid: "existing-fol4"},
        loginUserDoc: {exists: true, data: {signUpProviderId: "naver"}},
      });

      const res = await resolveIdentity(db, {
        provider: "naver",
        providerUserId: "naver-fol4",
        callerUid: undefined,
        userInfo: {displayName: "x"},
      });

      // 정상 반환 — best-effort (R9 strict throw 와 차이).
      expect(res).toMatchObject({uid: "existing-fol4", isNewUser: false});

      // logger.warn 1회 + payload 에 event/uid/code 포함.
      expect(warnMock).toHaveBeenCalledTimes(1);
      expect(warnMock).toHaveBeenCalledWith(
        expect.any(String),
        expect.objectContaining({
          event: "identity_index_profile_refresh_failed",
          uid: "existing-fol4",
          code: "auth/internal-error",
        }),
      );

      // PII 회귀 (Pitfall 7) — err.message 본문 ('transient') 미노출.
      expect(serializeLogCalls(warnMock.mock.calls)).not.toContain("transient");
    },
  );
});

// quick 260928-jwe — 가입 수단 로그인 때만 프로필 갱신.
// 연결 수단(가입 수단이 아닌 Custom Token provider)으로 재로그인하면 Auth
// top-level email · displayName · photoURL 을 덮어쓰지 않는다 (16.9-04 R1).
// 판정 기준 = users/{uid}.signUpProviderId — tx 밖 best-effort read 1회.
// 기록 없음 · 읽기 실패는 보존(fail-closed) + logger.warn.
describe(
  // eslint-disable-next-line max-len
  "resolveIdentity quick-260928-jwe — 가입 수단 로그인 때만 프로필 갱신 (연결 수단 재로그인 보존)",
  () => {
    beforeEach(() => {
      jest.clearAllMocks();
      mockCreateUser.mockReset();
      mockDeleteUser.mockReset();
      mockUpdateUser.mockReset();
      mockUpdateUser.mockResolvedValue(undefined);
      mockGetUserByEmail.mockReset();
      mockGetUserByEmail.mockRejectedValue(
        Object.assign(new Error("not found"), {code: "auth/user-not-found"}),
      );
      mockGetUser.mockReset();
      mockGetUser.mockResolvedValue({emailVerified: true, providerData: []});
      warnMock.mockReset();
      infoMock.mockReset();
    });

    // PII sentinel — 로그 payload 에 새면 즉시 RED.
    const jweUserInfo = {
      email: "PII_JWE_EMAIL@example.com",
      displayName: "PII JWE Name",
      photoURL: "https://idp.example.com/PII_jwe.jpg",
    };

    /**
     * warn · info 호출 전체를 직렬화 — PII · 저장값 비노출 단언용.
     * 직렬화는 공용 serializeLogCalls — 운영 logger message 를 포함하는(상한
     * 없는) inspect. 운영은 inspect 기본 옵션(depth 2 · 문자열 10000자 ·
     * 배열 100개)으로 자른다.
     *
     * @return {string} 두 logger mock 의 호출 인자 inspect 문자열.
     */
    function serializeJweLogCalls(): string {
      return serializeLogCalls([
        ...warnMock.mock.calls,
        ...infoMock.mock.calls,
      ]);
    }

    it(
      // eslint-disable-next-line max-len
      "JWE-1: 가입 수단 재로그인(저장값 naver · 로그인 naver) → updateUser 1회 · users read 는 runTransaction 뒤 tx 밖 1회",
      async () => {
        const {db, tx, userGet, callOrder} = makeDb({
          preExists: true,
          preData: {firebaseUid: "U-jwe-1"},
          txExists: true,
          txData: {firebaseUid: "U-jwe-1"},
          loginUserDoc: {exists: true, data: {signUpProviderId: "naver"}},
        });

        const res = await resolveIdentity(db, {
          provider: "naver",
          providerUserId: "naver-jwe-1",
          callerUid: undefined,
          userInfo: jweUserInfo,
        });

        expect(res).toEqual({
          uid: "U-jwe-1",
          isNewUser: false,
          conflictKind: null,
        });
        expect(mockUpdateUser).toHaveBeenCalledTimes(1);
        expect(mockUpdateUser).toHaveBeenCalledWith("U-jwe-1", {
          email: "PII_JWE_EMAIL@example.com",
          displayName: "PII JWE Name",
          photoURL: "https://idp.example.com/PII_jwe.jpg",
        });
        // D-03 · Pitfall 4 — read 는 transaction 밖 · 그 뒤.
        expect(callOrder.indexOf("runTransaction")).toBeGreaterThanOrEqual(0);
        expect(callOrder.indexOf("login-user-read")).toBeGreaterThan(
          callOrder.indexOf("runTransaction"),
        );
        expect(tx.get).toHaveBeenCalledTimes(1);
        expect(userGet).toHaveBeenCalledTimes(1);
        expect(warnMock).not.toHaveBeenCalled();
      },
    );

    it(
      // eslint-disable-next-line max-len
      "JWE-2: 연결 수단 재로그인(저장값 kakao · 로그인 naver) → updateUser 0 · info skipped_linked 1회 · 로그 PII · 저장값 0",
      async () => {
        const {db} = makeDb({
          preExists: true,
          preData: {firebaseUid: "U-jwe-2"},
          txExists: true,
          txData: {firebaseUid: "U-jwe-2"},
          loginUserDoc: {exists: true, data: {signUpProviderId: "kakao"}},
        });

        const res = await resolveIdentity(db, {
          provider: "naver",
          providerUserId: "naver-jwe-2",
          callerUid: undefined,
          userInfo: jweUserInfo,
        });

        expect(res).toEqual({
          uid: "U-jwe-2",
          isNewUser: false,
          conflictKind: null,
        });
        expect(mockUpdateUser).not.toHaveBeenCalled();
        expect(warnMock).not.toHaveBeenCalled();
        expect(infoMock).toHaveBeenCalledTimes(1);
        expect(infoMock).toHaveBeenCalledWith(
          expect.any(String),
          expect.objectContaining({
            event: "identity_index_profile_refresh_skipped_linked",
            uid: "U-jwe-2",
            provider: "naver",
          }),
        );
        const logged = serializeJweLogCalls();
        expect(logged).not.toContain("PII_JWE");
        expect(logged).not.toContain("PII JWE");
        expect(logged).not.toContain("kakao");
      },
    );

    it(
      // eslint-disable-next-line max-len
      "JWE-3: native 가입 기록값(저장값 google.com · 로그인 kakao) → updateUser 0 (역방향 시나리오)",
      async () => {
        const {db} = makeDb({
          preExists: true,
          preData: {firebaseUid: "U-jwe-3"},
          txExists: true,
          txData: {firebaseUid: "U-jwe-3"},
          loginUserDoc: {exists: true, data: {signUpProviderId: "google.com"}},
        });

        const res = await resolveIdentity(db, {
          provider: "kakao",
          providerUserId: "kakao-jwe-3",
          callerUid: undefined,
          userInfo: jweUserInfo,
        });

        expect(res).toMatchObject({uid: "U-jwe-3", isNewUser: false});
        expect(mockUpdateUser).not.toHaveBeenCalled();
      },
    );

    it.each([
      ["문서 없음", undefined],
      ["필드 없음", {exists: true, data: {}}],
      ["문자열 아님", {exists: true, data: {signUpProviderId: 123}}],
    ] as const)(
      // eslint-disable-next-line max-len
      "JWE-4: 가입 수단 기록 %s → updateUser 0 + warn signup_missing 1회 (fail-closed 보존)",
      async (_label, loginUserDoc) => {
        const {db} = makeDb({
          preExists: true,
          preData: {firebaseUid: "U-jwe-4"},
          txExists: true,
          txData: {firebaseUid: "U-jwe-4"},
          loginUserDoc,
        });

        const res = await resolveIdentity(db, {
          provider: "naver",
          providerUserId: "naver-jwe-4",
          callerUid: undefined,
          userInfo: jweUserInfo,
        });

        expect(res).toMatchObject({uid: "U-jwe-4", isNewUser: false});
        expect(mockUpdateUser).not.toHaveBeenCalled();
        expect(warnMock).toHaveBeenCalledTimes(1);
        expect(warnMock).toHaveBeenCalledWith(
          expect.any(String),
          expect.objectContaining({
            event: "identity_index_profile_refresh_signup_missing",
            uid: "U-jwe-4",
            provider: "naver",
          }),
        );
        const logged = serializeJweLogCalls();
        expect(logged).not.toContain("PII_JWE");
        expect(logged).not.toContain("PII JWE");
      },
    );

    it(
      // eslint-disable-next-line max-len
      "JWE-5: users read 실패 → updateUser 0 + warn signup_read_failed(code 만) · 로그인 결과 정상",
      async () => {
        const {db} = makeDb({
          preExists: true,
          preData: {firebaseUid: "U-jwe-5"},
          txExists: true,
          txData: {firebaseUid: "U-jwe-5"},
          loginUserReadRejects: true,
        });

        const res = await resolveIdentity(db, {
          provider: "line",
          providerUserId: "line-jwe-5",
          callerUid: undefined,
          userInfo: jweUserInfo,
        });

        expect(res).toEqual({
          uid: "U-jwe-5",
          isNewUser: false,
          conflictKind: null,
        });
        expect(mockUpdateUser).not.toHaveBeenCalled();
        expect(warnMock).toHaveBeenCalledTimes(1);
        expect(warnMock).toHaveBeenCalledWith(
          expect.any(String),
          expect.objectContaining({
            event: "identity_index_profile_refresh_signup_read_failed",
            uid: "U-jwe-5",
            provider: "line",
            code: "unavailable",
          }),
        );
        // Pitfall 7 — err.message 본문 미노출.
        const logged = serializeJweLogCalls();
        expect(logged).not.toContain("PII_JWE_READ_ERR");
        expect(logged).not.toContain("PII JWE");
      },
    );

    it(
      "JWE-6: 재로그인 + userInfo 없음 → users read 0 · updateUser 0",
      async () => {
        const {db, userGet} = makeDb({
          preExists: true,
          preData: {firebaseUid: "U-jwe-6"},
          txExists: true,
          txData: {firebaseUid: "U-jwe-6"},
          loginUserDoc: {exists: true, data: {signUpProviderId: "naver"}},
        });

        await resolveIdentity(db, {
          provider: "naver",
          providerUserId: "naver-jwe-6",
          callerUid: undefined,
          userInfo: undefined,
        });

        expect(userGet).not.toHaveBeenCalled();
        expect(mockUpdateUser).not.toHaveBeenCalled();
      },
    );

    it.each(["kakao", "naver", "line"] as const)(
      // eslint-disable-next-line max-len
      "JWE-7: %s 익명 첫 가입(사전 uid)이 쓴 signUpProviderId → 같은 provider 재로그인 → updateUser 1회 (형식 일치 왕복)",
      async (p) => {
        // 1단계 — 첫 가입이 users 에 쓰는 가입 수단 값을 캡처. Phase 36.1
        // D-01 — 익명 호출도 사전 createUser 가 만든 새 uid 로 등록한다.
        const preUid = `U-jwe-${p}`;
        mockCreateUser.mockResolvedValueOnce({uid: preUid});
        const first = makeDb({preExists: false, txExists: false});
        const created = await resolveIdentity(first.db, {
          provider: p,
          providerUserId: `${p}-jwe-7`,
          callerUid: `anon-jwe-${p}`,
          callerIsAnonymous: true,
        });
        expect(created).toMatchObject({uid: preUid, isNewUser: true});
        expect(mockCreateUser).toHaveBeenCalledTimes(1);
        const userSetCall = first.tx.set.mock.calls.find(
          (c) => c[0] === first.userRef,
        );
        const written = (userSetCall?.[1] as {signUpProviderId?: unknown})
          ?.signUpProviderId;
        expect(written).toBe(p);
        expect(mockUpdateUser).not.toHaveBeenCalled();
        mockUpdateUser.mockClear();

        // 2단계 — 그 값을 그대로 저장값으로 두고, 사전 uid 로 매핑된
        // identity 로 같은 provider 재로그인.
        const second = makeDb({
          preExists: true,
          preData: {firebaseUid: preUid},
          txExists: true,
          txData: {firebaseUid: preUid},
          loginUserDoc: {exists: true, data: {signUpProviderId: written}},
        });
        await resolveIdentity(second.db, {
          provider: p,
          providerUserId: `${p}-jwe-7`,
          callerUid: undefined,
          userInfo: {displayName: "n"},
        });

        expect(mockUpdateUser).toHaveBeenCalledTimes(1);
        expect(mockUpdateUser).toHaveBeenCalledWith(preUid, {
          displayName: "n",
          photoURL: null,
        });
      },
    );
  },
);

// Phase 16 D-09 (Plan 16-03 Task 3.1) — IdentityResolution 에 add-only
// `existingProvider: ProviderId | "unknown"` 필드 추가. 기존 conflictKind union
// switch case 의 schema 보존 (회귀 0) + 신규 add-only 필드만 추가.
// Plan 16-04 의 client catch 시 conflictKind + existingProvider 로 정확한
// provider 라벨 즉시 전달 (server 추가 조회 0).
describe("resolveIdentity Phase 16 D-09 — existingProvider add-only", () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockCreateUser.mockReset();
    mockDeleteUser.mockReset();
    mockUpdateUser.mockReset();
    mockUpdateUser.mockResolvedValue(undefined);
    mockGetUserByEmail.mockReset();
    mockGetUserByEmail.mockRejectedValue(
      Object.assign(new Error("not found"), {code: "auth/user-not-found"}),
    );
    // Phase 36.1 — 앞 describe 의 getUser mock 상태를 물려받지 않는다.
    mockGetUser.mockReset();
    mockGetUser.mockResolvedValue({emailVerified: true, providerData: []});
    warnMock.mockReset();
  });

  it(
    // eslint-disable-next-line max-len
    "I1: 기존 conflictKind=null 회귀 — existingProvider 미설정 (기존 caller switch 보존)",
    async () => {
      const {db} = makeDb({
        preExists: true,
        txExists: true,
        txData: {firebaseUid: "user-I1"},
      });

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-I1",
        callerUid: undefined,
        userInfo: undefined,
      });

      expect(res).toMatchObject({
        uid: "user-I1",
        isNewUser: false,
        conflictKind: null,
      });
      // 정상 path 에는 existingProvider 필드가 노출되지 않음 (캐리어 default).
      expect(res.existingProvider).toBeUndefined();
    },
  );

  it(
    // eslint-disable-next-line max-len
    "I2: email_in_use (첫 가입 createUser 경로) + providerData=[google.com] → existingProvider='google'",
    async () => {
      // Phase 36.1 D-13 — 익명 첫 가입도 미인증과 같이 사전 createUser 가
      // auth/email-already-exists 로 충돌을 알리고, existingProvider 는 같은
      // 이메일 주인의 첫 known IdP 매핑이다.
      mockCreateUser.mockRejectedValueOnce(
        Object.assign(new Error("email exists"), {
          code: "auth/email-already-exists",
        }),
      );
      mockGetUserByEmail.mockResolvedValueOnce({
        uid: "google-uid-99",
        providerData: [{providerId: "google.com", uid: "google-platform-id"}],
      });
      const {db, callOrder} = makeDb({preExists: false, txExists: false});

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-I2",
        callerUid: "anon-I2",
        callerIsAnonymous: true,
        userInfo: {email: "i2@example.com"},
      });

      expect(res).toMatchObject({
        uid: "",
        isNewUser: false,
        conflictKind: "email_in_use",
        existingProvider: "google",
      });
      expect(mockCreateUser).toHaveBeenCalledTimes(1);
      expect(callOrder).not.toContain("runTransaction");

      // PII regression sentinel — email / IdP uid 본문 미노출.
      const logged = serializeLogCalls(warnMock.mock.calls);
      expect(logged).not.toContain("i2@example.com");
      expect(logged).not.toContain("google-platform-id");
      expect(logged).not.toContain("google-uid-99");
    },
  );

  it(
    // eslint-disable-next-line max-len
    "I3: 익명 + 기존 identity → 매핑 uid 로그인 (conflictKind null · existingProvider 미설정)",
    async () => {
      // Phase 36.1 D-02 · D-03 셋째 행 — 익명 호출은 미인증 호출과 같아서
      // 기존 identity 면 충돌이 아니라 매핑 계정 로그인이다. 정상 path 이므로
      // existingProvider 필드도 노출되지 않는다.
      const {db} = makeDb({
        preExists: true,
        preData: {firebaseUid: "existing-B"},
        txExists: true,
        txData: {firebaseUid: "existing-B"},
      });

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-I3",
        callerUid: "anon-I3",
        callerIsAnonymous: true,
        userInfo: undefined,
      });

      expect(res).toMatchObject({
        uid: "existing-B",
        isNewUser: false,
        conflictKind: null,
      });
      expect(res.existingProvider).toBeUndefined();
    },
  );

  it(
    // eslint-disable-next-line max-len
    "I4: email_in_use (첫 가입 createUser 경로) + providerData=[twitter.com] (미정의 provider) → existingProvider='unknown'",
    async () => {
      // providerData 매핑 실패 (twitter.com — NATIVE_PROVIDER_MAP 미정의) +
      // 역조회 0 → 'unknown' fallback. client 가 generic 라벨 표시 가능.
      // Phase 36.1 D-13 — 충돌은 사전 createUser 의 Admin 오류 code 로 잡는다.
      mockCreateUser.mockRejectedValueOnce(
        Object.assign(new Error("email exists"), {
          code: "auth/email-already-exists",
        }),
      );
      mockGetUserByEmail.mockResolvedValueOnce({
        uid: "x-uid-99",
        providerData: [{providerId: "twitter.com", uid: "x-platform-id"}],
      });
      const {db} = makeDb({preExists: false, txExists: false});

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-I4",
        callerUid: "anon-I4",
        callerIsAnonymous: true,
        userInfo: {email: "i4@example.com"},
      });

      expect(res).toMatchObject({
        uid: "",
        isNewUser: false,
        conflictKind: "email_in_use",
        existingProvider: "unknown",
      });
      expect(mockCreateUser).toHaveBeenCalledTimes(1);
    },
  );

  it(
    // eslint-disable-next-line max-len
    "I5:ProviderId type export — 7값 enum 보존 (Plan 16-04 Flutter mirror baseline)",
    async () => {
      // 컴파일 타임 sentinel — 본 case 는 type-level 검증. import 시점에
      // ProviderId 가 7값 literal union 인지 확인 (TS 가 강제). 본 runtime
      // 검증은 const literal 로 캐스팅 가능 여부만 sanity check.
      const providers: Array<ProviderId> = [
        "google", "apple", "facebook", "email",
        "kakao", "naver", "line",
      ];
      expect(providers.length).toBe(7);
    },
  );
});

// Plan 16-17 (A4 finding 2026-06-11 / SC3b gap closure) — Custom Token 으로
// 생성된 기존 계정은 Firebase Auth providerData 가 비어 있어
// mapProviderDataToProviderId 가 구조적으로 'unknown' 만 반환한다. identity_
// index 역조회(where firebaseUid == uid → provider)로 Custom Token
// existingProvider 를 해석하는 2단 정책의 회귀 잠금.
// eslint-disable-next-line max-len
describe("resolveIdentity Phase 16 Plan 16-17 — Custom Token existingProvider 역조회", () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockCreateUser.mockReset();
    mockDeleteUser.mockReset();
    mockUpdateUser.mockReset();
    mockUpdateUser.mockResolvedValue(undefined);
    mockGetUserByEmail.mockReset();
    mockGetUserByEmail.mockRejectedValue(
      Object.assign(new Error("not found"), {code: "auth/user-not-found"}),
    );
    // Phase 36.1 — 정식 caller 로 옮긴 시험은 post-tx 보상이 getUser 를
    // 부른다. 앞 describe 의 mock 상태를 물려받지 않게 기본값을 다시 둔다.
    mockGetUser.mockReset();
    mockGetUser.mockResolvedValue({emailVerified: true, providerData: []});
    warnMock.mockReset();
  });

  /**
   * 첫 가입(익명 = 미인증 호출)의 사전 createUser 중복 이메일 오류를 준비한다.
   *
   * Phase 36.1 — 첫 가입 이메일 충돌은 정식 이메일 블록이 아니라 사전
   * createUser 의 `auth/email-already-exists` catch 가 잡고, 그 catch 의
   * 역조회가 같은 slug 를 낸다 (D-13).
   */
  const rejectCreateUserEmailExists = (): void => {
    mockCreateUser.mockRejectedValueOnce(
      Object.assign(new Error("email exists"), {
        code: "auth/email-already-exists",
      }),
    );
  };

  /**
   * 정식 caller 자기 매핑 identity 문서 (비-tx · tx 스냅샷 공용).
   *
   * @param {string} callerUid 정식 caller uid (= 매핑 uid).
   * @param {ProviderId} provider identity provider.
   * @param {string} providerUserId identity sub.
   * @return {Record<string, unknown>} identity_index 문서 데이터.
   */
  const formalSelfDoc = (
    callerUid: string,
    provider: ProviderId,
    providerUserId: string,
  ): Record<string, unknown> => ({
    firebaseUid: callerUid,
    provider,
    providerUserId,
    linkedAt: "MOCK_TIMESTAMP",
    lastSeenAt: "MOCK_TIMESTAMP",
  });

  it(
    // eslint-disable-next-line max-len
    "T-16-17-01 (A4 tracer): Kakao Custom Token 기존 계정 + Naver 첫 가입 createUser 중복 이메일 → existingProvider='kakao'",
    async () => {
      // A4 시나리오 — Kakao 로 가입된 custom-token user (providerData 비어
      // 있음) 와 동일 email 로 Naver 첫 가입 시도. 익명 caller 는 미인증과
      // 같아 사전 createUser 가 중복 이메일로 거부되고, 그 catch 의 역조회가
      // kakao 를 낸다.
      rejectCreateUserEmailExists();
      mockGetUserByEmail.mockResolvedValueOnce({
        uid: "PII_KAKAO_UID_A",
        providerData: [],
      });
      const {db, where, whereGet, callOrder, tx} = makeDb({
        preExists: false,
        txExists: false,
        reverseDocs: [{provider: "kakao"}],
      });

      const res = await resolveIdentity(db, {
        provider: "naver",
        providerUserId: "naver-16-17-tracer",
        callerUid: "anon-16-17-tracer",
        callerIsAnonymous: true,
        userInfo: {email: "PII_TRACER_EMAIL@example.com"},
      });

      expect(res).toMatchObject({
        uid: "",
        isNewUser: false,
        conflictKind: "email_in_use",
        existingProvider: "kakao",
      });
      // 역조회 쿼리 인자 검증 — 단일 필드 equality (자동 인덱스 충족).
      expect(where).toHaveBeenCalledWith(
        "firebaseUid",
        "==",
        "PII_KAKAO_UID_A",
      );
      expect(whereGet).toHaveBeenCalledTimes(1);

      // 첫 가입 경로 — 사전 createUser 1회 · 이메일 주인 조회 1회 ·
      // transaction 미진입 (문서 · 쓰기 0).
      expect(mockCreateUser).toHaveBeenCalledTimes(1);
      expect(mockGetUserByEmail).toHaveBeenCalledWith(
        "PII_TRACER_EMAIL@example.com",
      );
      expect(callOrder).not.toContain("runTransaction");
      expect(tx.set).not.toHaveBeenCalled();
      expect(tx.update).not.toHaveBeenCalled();

      // PII regression sentinel — email / 기존 uid 본문 미노출 (D-51).
      const logged = serializeLogCalls(warnMock.mock.calls);
      expect(logged).not.toContain("PII_TRACER_EMAIL@example.com");
      expect(logged).not.toContain("PII_KAKAO_UID_A");
    },
  );

  it(
    // eslint-disable-next-line max-len
    "T-16-17-02 (경계 0건): 정식 caller 역조회 후보 0 → 충돌 아님 + 매핑 uid 로그인 진행",
    async () => {
      // false-positive 차단 정책의 회귀 잠금 (T-16-17-02) — email 만 같고
      // 어떤 provider 도 식별되지 않으면 정당한 로그인을 막지 않는다.
      // Phase 36.1 — 이 「미식별 통과」 는 정식 caller 이메일 블록의 정책이다
      // (첫 가입의 같은 준비는 `unknown` 거부 — T-36.1-S5 가 맡는다).
      // 이메일 주인은 caller 와 다른 uid 라 isSelf 단축 없이 역조회를 지난다.
      const selfDoc = formalSelfDoc(
        "formal-16-17-empty",
        "naver",
        "naver-16-17-empty",
      );
      mockGetUserByEmail.mockResolvedValueOnce({
        uid: "unknown-source-uid",
        providerData: [],
      });
      const {db, whereGet, callOrder, tx} = makeDb({
        preExists: true,
        preData: selfDoc,
        txExists: true,
        txData: selfDoc,
        reverseDocs: [],
      });

      const res = await resolveIdentity(db, {
        provider: "naver",
        providerUserId: "naver-16-17-empty",
        callerUid: "formal-16-17-empty",
        callerIsAnonymous: false,
        userInfo: {email: "empty@example.com"},
      });

      expect(res).toMatchObject({
        uid: "formal-16-17-empty",
        isNewUser: false,
        conflictKind: null,
      });
      expect(whereGet).toHaveBeenCalledTimes(1);
      // 충돌 아님 → transaction 진입 · 자기 매핑 재사용 (tx.update 만).
      expect(callOrder).toContain("runTransaction");
      expect(tx.update).toHaveBeenCalledTimes(1);
      expect(tx.set).not.toHaveBeenCalled();
      expect(mockCreateUser).not.toHaveBeenCalled();
    },
  );

  it(
    // eslint-disable-next-line max-len
    "T-16-17-03 (경계 자기자신): 정식 caller 역조회 결과가 caller 와 동일 provider · sub 1건뿐 → 충돌 아님",
    async () => {
      // 동일 provider **동일 sub** 재로그인 — self-identity 는 충돌이 아니다.
      // WR-03 (4차 리뷰) 이후 self 판정 기준이 providerUserId 이므로 fixture 도
      // caller 와 같은 sub 를 담아야 이 테스트의 의도(자기 계정 재로그인)가
      // 성립한다. sub 가 다른 경우는 T-16-17-12 가 반대 방향으로 잠근다.
      // Phase 36.1 — 「충돌 아님」 은 정식 caller 이메일 블록의 정책이다.
      // 이메일 주인은 caller 와 다른 uid 라 역조회가 실제로 돈다.
      const selfDoc = formalSelfDoc(
        "formal-16-17-self",
        "naver",
        "naver-16-17-self",
      );
      mockGetUserByEmail.mockResolvedValueOnce({
        uid: "self-source-uid",
        providerData: [],
      });
      const {db, whereGet, callOrder} = makeDb({
        preExists: true,
        preData: selfDoc,
        txExists: true,
        txData: selfDoc,
        reverseDocs: [
          {provider: "naver", providerUserId: "naver-16-17-self"},
        ],
      });

      const res = await resolveIdentity(db, {
        provider: "naver",
        providerUserId: "naver-16-17-self",
        callerUid: "formal-16-17-self",
        callerIsAnonymous: false,
        userInfo: {email: "self@example.com"},
      });

      expect(res.conflictKind).toBeNull();
      expect(res.existingProvider).toBeUndefined();
      expect(res.uid).toBe("formal-16-17-self");
      expect(whereGet).toHaveBeenCalledTimes(1);
      expect(callOrder).toContain("runTransaction");
    },
  );

  it(
    // eslint-disable-next-line max-len
    "T-16-17-04 (경계 2건 이상/결정성): 첫 가입 createUser 중복 이메일 — 문서 입력 순서를 뒤집어도 우선순위 첫 후보가 선택된다",
    async () => {
      // CUSTOM_TOKEN_PROVIDER_PRIORITY = kakao > naver > line.
      // naver 첫 가입, 기존 계정이 line + kakao 보유 → 항상 'kakao'.
      const callOrders: string[][] = [];
      const runOnce = async (
        docs: Array<{provider: unknown}>,
        suffix: string,
      ) => {
        rejectCreateUserEmailExists();
        mockGetUserByEmail.mockResolvedValueOnce({
          uid: `multi-source-uid-${suffix}`,
          providerData: [],
        });
        const {db, callOrder} = makeDb({
          preExists: false,
          txExists: false,
          reverseDocs: docs,
        });
        callOrders.push(callOrder);
        return resolveIdentity(db, {
          provider: "naver",
          providerUserId: `naver-16-17-multi-${suffix}`,
          callerUid: `anon-16-17-multi-${suffix}`,
          callerIsAnonymous: true,
          userInfo: {email: `multi-${suffix}@example.com`},
        });
      };

      const forward = await runOnce(
        [{provider: "line"}, {provider: "kakao"}],
        "fwd",
      );
      const reversed = await runOnce(
        [{provider: "kakao"}, {provider: "line"}],
        "rev",
      );

      expect(forward).toMatchObject({
        conflictKind: "email_in_use",
        existingProvider: "kakao",
      });
      // 입력 순서 무관 동일 결과 (결정성).
      expect(reversed.existingProvider).toBe(forward.existingProvider);
      // 두 번 모두 사전 createUser 경로 — transaction 미진입.
      expect(mockCreateUser).toHaveBeenCalledTimes(2);
      expect(callOrders).toHaveLength(2);
      callOrders.forEach((order) => {
        expect(order).not.toContain("runTransaction");
      });
    },
  );

  it(
    // eslint-disable-next-line max-len
    "T-16-17-05 (쿼리 실패): 정식 caller 역조회 reject → graceful null + 충돌 미보고 + PII 미노출",
    async () => {
      // Phase 36.1 — 「쿼리 실패 = 충돌 미보고」 는 정식 caller 이메일 블록의
      // 정책이다. post-tx 로그는 caller uid 를 남기므로 caller uid 에는
      // PII sentinel 이름을 쓰지 않는다.
      const selfDoc = formalSelfDoc(
        "formal-16-17-reject",
        "naver",
        "naver-16-17-reject",
      );
      mockGetUserByEmail.mockResolvedValueOnce({
        uid: "PII_REJECT_UID",
        providerData: [],
      });
      const {db, whereGet, callOrder} = makeDb({
        preExists: true,
        preData: selfDoc,
        txExists: true,
        txData: selfDoc,
        reverseRejects: true,
      });

      const res = await resolveIdentity(db, {
        provider: "naver",
        providerUserId: "naver-16-17-reject",
        callerUid: "formal-16-17-reject",
        callerIsAnonymous: false,
        userInfo: {email: "PII_REJECT_EMAIL@example.com"},
      });

      // best-effort — 쿼리 실패가 정당한 로그인을 차단하지 않는다.
      expect(res.conflictKind).toBeNull();
      expect(res.uid).toBe("formal-16-17-reject");
      expect(whereGet).toHaveBeenCalledTimes(1);
      expect(callOrder).toContain("runTransaction");
      expect(warnMock).toHaveBeenCalledWith(
        expect.any(String),
        expect.objectContaining({
          event: "identity_index_reverse_lookup_failed",
          code: "unavailable",
        }),
      );
      const logged = serializeLogCalls(warnMock.mock.calls);
      expect(logged).not.toContain("PII_REJECT_EMAIL@example.com");
      expect(logged).not.toContain("PII_REJECT_UID");
    },
  );

  it(
    // eslint-disable-next-line max-len
    "T-16-17-06 (native 회귀): 첫 가입 createUser 중복 이메일 + providerData=[google.com] → 역조회 미호출 + existingProvider='google'",
    async () => {
      // 1단(native) 해석이 성공하면 2단(Custom Token)은 진입하지 않는다 —
      // I2/I4 기대값 불변 + 불필요한 Firestore read 0.
      // Phase 36.1 — 첫 가입 충돌은 사전 createUser 중복 이메일 catch 다.
      rejectCreateUserEmailExists();
      mockGetUserByEmail.mockResolvedValueOnce({
        uid: "google-uid-16-17",
        providerData: [{providerId: "google.com", uid: "google-platform-id"}],
      });
      const {db, where, whereGet, callOrder} = makeDb({
        preExists: false,
        txExists: false,
        reverseDocs: [{provider: "kakao"}],
      });

      const res = await resolveIdentity(db, {
        provider: "naver",
        providerUserId: "naver-16-17-native",
        callerUid: "anon-16-17-native",
        callerIsAnonymous: true,
        userInfo: {email: "native@example.com"},
      });

      expect(res).toMatchObject({
        conflictKind: "email_in_use",
        existingProvider: "google",
      });
      expect(where).not.toHaveBeenCalled();
      expect(whereGet).not.toHaveBeenCalled();
      expect(mockCreateUser).toHaveBeenCalledTimes(1);
      expect(callOrder).not.toContain("runTransaction");
    },
  );

  it(
    // eslint-disable-next-line max-len
    "T-16-17-07 (미인증 caller): createUser email-already-exists + 역조회 kakao → existingProvider='kakao'",
    async () => {
      // !callerUid path — 충돌 자체는 기존에도 감지됐으나 라벨이 'unknown'
      // 으로 떨어지던 경로. 역조회 fallback 으로 정확한 slug 산출.
      mockCreateUser.mockRejectedValueOnce(
        Object.assign(new Error("email exists"), {
          code: "auth/email-already-exists",
        }),
      );
      mockGetUserByEmail.mockResolvedValueOnce({
        uid: "PII_CREATEUSER_UID",
        providerData: [],
      });
      const {db, where} = makeDb({
        preExists: false,
        txExists: false,
        reverseDocs: [{provider: "kakao"}],
      });

      const res = await resolveIdentity(db, {
        provider: "naver",
        providerUserId: "naver-16-17-createuser",
        callerUid: undefined,
        userInfo: {email: "PII_CREATEUSER_EMAIL@example.com"},
      });

      expect(res).toMatchObject({
        uid: "",
        isNewUser: false,
        conflictKind: "email_in_use",
        existingProvider: "kakao",
      });
      expect(where).toHaveBeenCalledWith(
        "firebaseUid",
        "==",
        "PII_CREATEUSER_UID",
      );
      const logged = serializeLogCalls(warnMock.mock.calls);
      expect(logged).not.toContain("PII_CREATEUSER_EMAIL@example.com");
      expect(logged).not.toContain("PII_CREATEUSER_UID");
    },
  );

  it(
    // eslint-disable-next-line max-len
    "T-16-17-08 (읽기 순서): 정식 caller 역조회 get 이 db.runTransaction 보다 먼저 호출된다",
    async () => {
      // T-16-17-03 회귀 잠금 — 역조회는 transaction *밖* 선행 read 다.
      // (WR-05 MockTx phase tracker 는 transaction *안* 순서를 담당하고,
      //  본 케이스는 transaction 밖 순서를 담당한다.)
      // Phase 36.1 — 역조회 뒤 transaction 에 들어가는 경로는 정식 caller
      // 이메일 블록의 「충돌 아님」 뿐이다 (첫 가입 catch 는 반환한다).
      const selfDoc = formalSelfDoc(
        "formal-16-17-order",
        "naver",
        "naver-16-17-order",
      );
      mockGetUserByEmail.mockResolvedValueOnce({
        uid: "order-source-uid",
        providerData: [],
      });
      const {db, callOrder, whereGet} = makeDb({
        preExists: true,
        preData: selfDoc,
        txExists: true,
        txData: selfDoc,
        reverseDocs: [],
      });

      await resolveIdentity(db, {
        provider: "naver",
        providerUserId: "naver-16-17-order",
        callerUid: "formal-16-17-order",
        callerIsAnonymous: false,
        userInfo: {email: "order@example.com"},
      });

      expect(whereGet).toHaveBeenCalledTimes(1);
      expect(callOrder).toContain("reverse-lookup");
      expect(callOrder).toContain("runTransaction");
      expect(callOrder.indexOf("reverse-lookup")).toBeLessThan(
        callOrder.indexOf("runTransaction"),
      );
    },
  );

  // Plan 16-17 — 3 caller × CT-existing 양방향 매트릭스 (helper 레벨).
  // LINE endpoint 의 실제 발화는 line_custom_token.test.ts 의 CT-existing
  // 교체본이 잠근다 (quick 260928-luw) — 여기서는 caller 종류와 무관한
  // helper 규칙 (동일 규칙으로 동작) 을 잠근다.
  // IN-07 (Phase 15 리뷰): resolveIdentity 의 provider 가 ProviderId 로
  // 좁혀졌으므로 매트릭스 fixture 도 같은 union 으로 선언한다 — 오타 슬러그가
  // 컴파일 단계에서 걸린다.
  const matrix: Array<[ProviderId, ProviderId]> = [
    ["kakao", "naver"],
    ["naver", "kakao"],
    ["line", "kakao"],
    ["line", "naver"],
  ];
  it.each(matrix)(
    // eslint-disable-next-line max-len
    "T-16-17-09 (매트릭스): 첫 가입=%s + 기존 %s Custom Token 계정 → 그 slug 산출",
    async (caller: ProviderId, existing: ProviderId) => {
      // Phase 36.1 — 첫 가입 충돌은 사전 createUser 중복 이메일 catch 의
      // 역조회가 같은 규칙으로 slug 를 낸다 (D-13).
      rejectCreateUserEmailExists();
      mockGetUserByEmail.mockResolvedValueOnce({
        uid: `matrix-uid-${caller}`,
        providerData: [],
      });
      const {db, where, callOrder} = makeDb({
        preExists: false,
        txExists: false,
        reverseDocs: [{provider: existing}],
      });

      const res = await resolveIdentity(db, {
        provider: caller,
        providerUserId: `${caller}-16-17-matrix`,
        callerUid: `anon-16-17-matrix-${caller}`,
        callerIsAnonymous: true,
        userInfo: {email: `matrix-${caller}@example.com`},
      });

      expect(res).toMatchObject({
        conflictKind: "email_in_use",
        existingProvider: existing,
      });
      expect(where).toHaveBeenCalledWith(
        "firebaseUid",
        "==",
        `matrix-uid-${caller}`,
      );
      expect(callOrder).not.toContain("runTransaction");
    },
  );

  // CR-01 / WR-06 (2차 리뷰 2026-09-09) — proactive linking
  // (linkKakaoProvider · linkLineProvider · linkNaverProvider) 성공 시마다
  // 동일 firebaseUid 로 2번째 identity_index 문서가 생기는 multi-identity
  // 계정 상태. 16-17 최초 테스트
  // 9건은 전부 reverseDocs 0~1건 단일 identity 라 이 상태를 잠그지 못했다.
  it(
    // eslint-disable-next-line max-len
    "T-16-17-10 (multi-identity): 정식 caller — 이메일 주인 계정이 caller provider · sub 를 이미 보유 → 충돌 아님 (형제 slug 미노출)",
    async () => {
      // Kakao 가입 후 설정 > 계정 연결로 LINE 을 연결한 multi-identity 계정
      // 상태. 역조회 결과에 caller 자신의 문서(provider + sub 일치)가 있으면
      // 형제 slug 'line' 을 라벨로 내보내지 않는다 — 사용자에게 쓰지도 않는
      // provider 로 로그인하라고 안내하게 되기 때문이다 (CR-01).
      // Phase 36.1 — 역조회 null 이 「충돌 아님」 으로 진행하는 자리는 정식
      // caller 이메일 블록이다. 이메일 주인 uid 를 caller(= 매핑 uid)와 다르게
      // 두어 isSelf 단축 없이 역조회의 selfMatched 단축을 지난다.
      const selfDoc = formalSelfDoc(
        "formal-16-17-multi-identity",
        "kakao",
        "kakao-16-17-multi-identity",
      );
      mockGetUserByEmail.mockResolvedValueOnce({
        uid: "U-multi-identity",
        providerData: [],
      });
      const {db, whereGet, callOrder} = makeDb({
        preExists: true,
        preData: selfDoc,
        txExists: true,
        txData: selfDoc,
        // WR-03: caller 자신의 문서는 provider + sub 가 **둘 다** 일치한다.
        reverseDocs: [
          {provider: "kakao", providerUserId: "kakao-16-17-multi-identity"},
          {provider: "line", providerUserId: "line-sub-16-17"},
        ],
      });

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-16-17-multi-identity",
        callerUid: "formal-16-17-multi-identity",
        callerIsAnonymous: false,
        userInfo: {email: "multi-identity@example.com"},
      });

      // 형제 slug('line')를 라벨로 내보내면 안 된다 (CR-01 회귀 잠금).
      expect(res.existingProvider).not.toBe("line");
      // 역조회가 null 을 돌려 충돌 아님 → transaction 에서 자기 매핑 로그인.
      expect(res).toMatchObject({
        uid: "formal-16-17-multi-identity",
        isNewUser: false,
        conflictKind: null,
      });
      expect(res.existingProvider).toBeUndefined();
      expect(whereGet).toHaveBeenCalledTimes(1);
      expect(callOrder).toContain("runTransaction");
      // custom-token 역조회 경로의 email_in_use 조기 return 미발동.
      expect(warnMock).not.toHaveBeenCalledWith(
        expect.any(String),
        expect.objectContaining({
          event: "identity_index_email_collision_custom_token_path",
        }),
      );
    },
  );

  it(
    // eslint-disable-next-line max-len
    "T-16-17-11 (multi-identity, 진짜 충돌): 첫 가입 — 이메일 주인에 caller 자신 identity 부재 → 우선순위 첫 slug",
    async () => {
      // 기존 계정이 LINE + Naver 를 보유하고 caller 는 Kakao — caller 자신의
      // identity 가 없으므로 정당한 cross-provider 충돌이다. selfMatched
      // 단축이 이 경로까지 삼키지 않음을 잠근다 (CR-01 fix 의 과잉 차단 방지).
      // Phase 36.1 — 첫 가입 충돌은 사전 createUser 중복 이메일 catch 다.
      rejectCreateUserEmailExists();
      mockGetUserByEmail.mockResolvedValueOnce({
        uid: "U-multi-conflict",
        providerData: [],
      });
      const {db, whereGet, callOrder} = makeDb({
        preExists: false,
        txExists: false,
        reverseDocs: [{provider: "line"}, {provider: "naver"}],
      });

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-16-17-multi-conflict",
        callerUid: "anon-16-17-multi-conflict",
        callerIsAnonymous: true,
        userInfo: {email: "multi-conflict@example.com"},
      });

      // CUSTOM_TOKEN_PROVIDER_PRIORITY = kakao > naver > line.
      expect(res).toMatchObject({
        uid: "",
        isNewUser: false,
        conflictKind: "email_in_use",
        existingProvider: "naver",
      });
      expect(whereGet).toHaveBeenCalledTimes(1);
      expect(callOrder).not.toContain("runTransaction");
    },
  );

  // WR-03 (4차 리뷰) — CR-01 fix 가 연 좁은 신규 경로. selfMatched 가 provider
  // slug 만 보면 "같은 provider 의 다른 sub" 를 자기 계정으로 오인한다.
  // Phase 36.1 — 첫 가입에서는 사전 createUser 가 중복 이메일로 거부되고,
  // 그 catch 의 역조회가 자기 계정으로 오인하면 라벨이 `unknown` 으로
  // 떨어진다. 다른 sub 는 다른 계정이므로 caller slug 라벨이 정확하다.
  it(
    // eslint-disable-next-line max-len
    "T-16-17-12 (동일 provider·다른 sub): 첫 가입 createUser 중복 이메일 — self 오인 없이 정당한 충돌로 차단 (WR-03)",
    async () => {
      // IdP 계정 탈퇴 후 동일 이메일로 재가입 → sub 변경 시나리오. 기존 계정
      // U 는 kakao:subA + line:subB 를 보유하고, caller 는 같은 kakao 이지만
      // sub 가 subC 다 — 즉 **다른 계정**이므로 통과시키면 안 된다.
      rejectCreateUserEmailExists();
      mockGetUserByEmail.mockResolvedValueOnce({
        uid: "U-same-provider-other-sub",
        providerData: [],
      });
      const {db, whereGet, callOrder, tx} = makeDb({
        preExists: false,
        txExists: false,
        reverseDocs: [
          {provider: "kakao", providerUserId: "subA"},
          {provider: "line", providerUserId: "subB"},
        ],
      });

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "subC",
        callerUid: "anon-16-17-other-sub",
        callerIsAnonymous: true,
        userInfo: {email: "other-sub@example.com"},
      });

      // sub 불일치 = 정당한 충돌. 라벨은 caller 와 같은 'kakao' 가 정확하다
      // (사용자가 실제로 그 계정에 도달할 때 쓰는 수단이다).
      expect(res).toMatchObject({
        uid: "",
        isNewUser: false,
        conflictKind: "email_in_use",
        existingProvider: "kakao",
      });
      // 신규 identity_index 문서가 커밋되면 안 된다 (영구 잔존 오염 차단).
      expect(res.isNewUser).toBe(false);
      expect(whereGet).toHaveBeenCalledTimes(1);
      expect(callOrder).not.toContain("runTransaction");
      expect(tx.set).not.toHaveBeenCalled();
    },
  );
});

// ---------------------------------------------------------------------------
// naver-self-email-collision (2026-09-17 debug) — 기존 identity 재로그인의
// 자기 계정 email 충돌 오판 회귀 가드.
//
// iOS batch UAT (quick 260914-wbr G6) 실측: identity_index naver 문서가 계정 U
// 를 가리키고, U 는 Custom Token 계정(customAuth) 에 apple.com 이 붙은 상태였다.
// 로그아웃 뒤 새 익명 caller 로 Naver 로그인하면 getUserByEmail 이 **U 자신**
// 을 돌려주지만, 1단 isSelf 가 callerUid(익명) 와만 비교해 apple.com 을 충돌로
// 잡았다 → HTTP 409 `identity_index_email_collision_caller_path`
// {conflictingProviderCount 1, existingProvider apple}.
//
// fixture 는 dev 원장 실측 shape 를 따른다 (email · platform uid 본문은 가짜 값).
// - identity_index 문서: {firebaseUid, provider, providerUserId, linkedAt,
//   lastSeenAt} (g5-firestore-identity-index.json 필드 5개)
// - 기존 계정: customAuth + email + providerData 1건 (ledger-g6-before-auth
//   .json 의 uBZ6 — providerUserInfo [apple.com])
// - 익명 caller 의 users 문서 404 (g5-firestore-users-cOn5-M44t.json)
// ---------------------------------------------------------------------------
// eslint-disable-next-line max-len
describe("resolveIdentity — 기존 identity 재로그인은 자기 계정 email 충돌이 아니다 (naver-self-email-collision)", () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockCreateUser.mockReset();
    mockDeleteUser.mockReset();
    mockUpdateUser.mockReset();
    mockUpdateUser.mockResolvedValue(undefined);
    mockGetUserByEmail.mockReset();
    mockGetUserByEmail.mockRejectedValue(
      Object.assign(new Error("not found"), {code: "auth/user-not-found"}),
    );
    mockGetUser.mockReset();
    mockGetUser.mockResolvedValue({emailVerified: true, providerData: []});
    warnMock.mockReset();
  });

  /**
   * identity_index 문서 실측 shape (필드 5개) 를 만든다.
   *
   * @param {ProviderId} provider provider slug.
   * @param {string} providerUserId IdP sub (문서 ID 뒤쪽과 동일).
   * @param {string} firebaseUid 매핑된 Firebase UID.
   * @return {Record<string, unknown>} identity_index 문서 data.
   */
  function indexDoc(
    provider: ProviderId,
    providerUserId: string,
    firebaseUid: string,
  ): Record<string, unknown> {
    return {
      firebaseUid,
      provider,
      providerUserId,
      linkedAt: "MOCK_TIMESTAMP",
      lastSeenAt: "MOCK_TIMESTAMP",
    };
  }

  /**
   * getUserByEmail 이 돌려주는 기존 계정 UserRecord shape — Custom Token
   * 계정에 native provider 1건이 붙은 상태.
   *
   * @param {string} uid 기존 계정 UID.
   * @param {string} nativeProviderId Firebase 표기 native providerId.
   * @return {object} admin SDK UserRecord 부분 shape.
   */
  function customTokenUserWithNative(uid: string, nativeProviderId: string) {
    return {
      uid,
      email: "PII_SELF_EMAIL@example.com",
      emailVerified: true,
      customClaims: undefined,
      providerData: [
        {
          providerId: nativeProviderId,
          uid: "PII_NATIVE_PLATFORM_UID",
          email: "PII_SELF_EMAIL@example.com",
        },
      ],
    };
  }

  const selfMatrix: Array<[ProviderId, string]> = [
    // [caller provider, 기존 계정에 붙은 native providerId]
    ["naver", "apple.com"], // G6 실측 조합.
    ["naver", "google.com"],
    ["naver", "facebook.com"],
    ["naver", "password"],
    ["kakao", "apple.com"], // 비즈 앱 email 전달 시 같은 경로.
  ];
  it.each(selfMatrix)(
    // eslint-disable-next-line max-len
    "SELF-IDX-01: caller=%s · 기존 계정(=identity 매핑 uid) 에 %s 부착 · 익명 caller → 이메일 블록 없이 매핑 uid 로 로그인 (충돌 아님)",
    async (provider, nativeProviderId) => {
      // Phase 36.1 — 익명 호출 = 미인증 호출이라 이메일 블록이 돌지 않는다.
      // 이메일 주인(= 매핑 계정) stub 을 두어도 조회되지 않음을 단언한다.
      const sub = `${provider}-self-sub`;
      const doc = indexDoc(provider, sub, "U-self-indexed");
      mockGetUserByEmail.mockResolvedValueOnce(
        customTokenUserWithNative("U-self-indexed", nativeProviderId),
      );
      const {db, tx, whereGet, userRef} = makeDb({
        preExists: true,
        preData: doc,
        txExists: true,
        txData: doc,
        // 로그아웃 뒤 새 익명 caller — users 문서 404 (G5 실측).
        callerUserExists: false,
      });

      const res = await resolveIdentity(db, {
        provider,
        providerUserId: sub,
        callerUid: "anon-after-signout",
        callerIsAnonymous: true,
        userInfo: {
          email: "PII_SELF_EMAIL@example.com",
          emailVerified: true,
          displayName: "nick",
        },
      });

      expect(res).toMatchObject({
        uid: "U-self-indexed",
        isNewUser: false,
        conflictKind: null,
      });
      expect(res.existingProvider).toBeUndefined();
      // 1단 · 2단 충돌 이벤트 모두 미발동.
      for (const event of [
        "identity_index_email_collision_caller_path",
        "identity_index_email_collision_custom_token_path",
      ]) {
        expect(warnMock).not.toHaveBeenCalledWith(
          expect.any(String),
          expect.objectContaining({event}),
        );
      }
      // 익명 재로그인에는 이메일 블록 · 역조회가 돌지 않는다.
      expect(mockGetUserByEmail).not.toHaveBeenCalled();
      expect(whereGet).not.toHaveBeenCalled();
      // transaction 안 read 는 idx 1건뿐 (익명 uid users read 0).
      expect(tx.get).toHaveBeenCalledTimes(1);
      expect(tx.get).not.toHaveBeenCalledWith(userRef);
      expect(mockCreateUser).not.toHaveBeenCalled();
      // 신규 identity 문서 커밋 0.
      expect(tx.set).not.toHaveBeenCalled();
      // PII sentinel — email · platform uid 본문 미노출.
      const logged = serializeLogCalls(warnMock.mock.calls);
      expect(logged).not.toContain("PII_SELF_EMAIL@example.com");
      expect(logged).not.toContain("PII_NATIVE_PLATFORM_UID");
    },
  );

  it(
    // eslint-disable-next-line max-len
    "SELF-IDX-02 (경계 — 다른 계정): 익명 재로그인 — identity 매핑 uid ≠ email 소유 uid 여도 매핑 uid 로 로그인 (이메일 블록 없음)",
    async () => {
      // Phase 36.1 (D-03 넷째 행) — 익명 호출 = 미인증 호출이라 이미 매핑된
      // identity 는 이메일 주인과 무관하게 매핑 uid 로 로그인한다. 매핑 uid ≠
      // 이메일 주인을 충돌로 보는 판정은 정식 caller 이메일 블록에만 남는다
      // (T-36.1-F2 가 그 자리를 잠근다).
      const doc = indexDoc("naver", "naver-other-owner", "X-indexed");
      mockGetUserByEmail.mockResolvedValueOnce(
        customTokenUserWithNative("Y-email-owner", "apple.com"),
      );
      const {db, tx, userRef} = makeDb({
        preExists: true,
        preData: doc,
        txExists: true,
        txData: doc,
        callerUserExists: false,
      });

      const res = await resolveIdentity(db, {
        provider: "naver",
        providerUserId: "naver-other-owner",
        callerUid: "anon-other-owner",
        callerIsAnonymous: true,
        userInfo: {email: "PII_SELF_EMAIL@example.com", emailVerified: true},
      });

      expect(res).toMatchObject({
        uid: "X-indexed",
        isNewUser: false,
        conflictKind: null,
      });
      expect(res.existingProvider).toBeUndefined();
      expect(mockGetUserByEmail).not.toHaveBeenCalled();
      // transaction 안 read 는 idx 1건뿐 · 신규 문서 0 · 사전 createUser 0.
      expect(tx.get).toHaveBeenCalledTimes(1);
      expect(tx.get).not.toHaveBeenCalledWith(userRef);
      expect(tx.set).not.toHaveBeenCalled();
      expect(mockCreateUser).not.toHaveBeenCalled();
    },
  );

  it(
    // eslint-disable-next-line max-len
    "SELF-IDX-03 (경계 — 데이터 있는 익명): 자기 계정 매핑이면 익명 uid 의 데이터와 무관하게 매핑 uid 로 로그인 (users read 0)",
    async () => {
      // Phase 36.1 (D-03 셋째 행) — 익명 호출 = 미인증 호출이라 익명 uid 의
      // users 문서를 읽지 않고 매핑 uid 로 로그인한다. callerUserExists: true
      // 는 익명 uid users read 가 되살아나면 tx.get 횟수로 잡히도록 둔다.
      const doc = indexDoc("naver", "naver-anon-data", "U-anon-data");
      mockGetUserByEmail.mockResolvedValueOnce(
        customTokenUserWithNative("U-anon-data", "apple.com"),
      );
      const {db, tx, userRef} = makeDb({
        preExists: true,
        preData: doc,
        txExists: true,
        txData: doc,
        callerUserExists: true,
      });

      const res = await resolveIdentity(db, {
        provider: "naver",
        providerUserId: "naver-anon-data",
        callerUid: "anon-with-data",
        callerIsAnonymous: true,
        userInfo: {email: "PII_SELF_EMAIL@example.com", emailVerified: true},
      });

      expect(res).toMatchObject({
        uid: "U-anon-data",
        isNewUser: false,
        conflictKind: null,
      });
      expect(res.existingProvider).toBeUndefined();
      expect(mockGetUserByEmail).not.toHaveBeenCalled();
      // transaction 안 read 는 idx 1건뿐 — 익명 uid users read 0.
      expect(tx.get).toHaveBeenCalledTimes(1);
      expect(tx.get).not.toHaveBeenCalledWith(userRef);
      expect(tx.set).not.toHaveBeenCalled();
      expect(tx.update).toHaveBeenCalledTimes(1);
    },
  );

  it(
    // eslint-disable-next-line max-len
    "SELF-IDX-04 (경계 — 미등록 sub): identity 문서 부재 + email 소유 계정 native 부착 → 첫 가입 createUser 중복 이메일 충돌 (신규 문서 커밋 0)",
    async () => {
      // 같은 provider 라도 sub 가 다르면 문서 ID 가 달라 매핑이 없다 —
      // 첫 가입이다. Phase 36.1 — 첫 가입 이메일 충돌은 사전 createUser 의
      // 중복 이메일 오류가 잡고, 그 catch 가 이메일 주인 providerData 로
      // 라벨을 낸다.
      mockCreateUser.mockRejectedValueOnce(
        Object.assign(new Error("email exists"), {
          code: "auth/email-already-exists",
        }),
      );
      mockGetUserByEmail.mockResolvedValueOnce(
        customTokenUserWithNative("U-existing", "apple.com"),
      );
      const {db, tx, callOrder} = makeDb({
        preExists: false,
        txExists: false,
        callerUserExists: false,
      });

      const res = await resolveIdentity(db, {
        provider: "naver",
        providerUserId: "naver-new-sub",
        callerUid: "anon-new-sub",
        callerIsAnonymous: true,
        userInfo: {email: "PII_SELF_EMAIL@example.com", emailVerified: true},
      });

      expect(res).toMatchObject({
        uid: "",
        isNewUser: false,
        conflictKind: "email_in_use",
        existingProvider: "apple",
      });
      expect(mockCreateUser).toHaveBeenCalledTimes(1);
      expect(callOrder).not.toContain("runTransaction");
      expect(tx.set).not.toHaveBeenCalled();
    },
  );
});

// ---------------------------------------------------------------------------
// debug reauth-login-auto-merge (2026-09-17) — 비익명 caller 가드.
//
// 재인증 로그인 화면이 정식 사용자로 Custom Token callable 을 부르면, 가드
// 이전에는 caller 에 매핑 안 된 identity 가 (a) caller uid 에 조용히 등록되고
// (b) email · displayName · photoURL 이 IdP 값으로 덮어써졌다 (WR-05 · R10
// 계약이 그 결과를 고정). 연결 callable(linkKakaoProvider · linkLineProvider)
// 의 익명 거부 게이트도 우회된다. 가드는 "비익명 caller 는 자기 계정에 이미 매핑된
// identity 로만 통과" 이며 부작용(등록 · updateUser · email lookup) 전에
// 거부한다. 익명 · 미인증 caller 는 불변이다.
// ---------------------------------------------------------------------------
describe("resolveIdentity — 비익명 caller 가드 (reauth-login-auto-merge)", () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockCreateUser.mockReset();
    mockDeleteUser.mockReset();
    mockUpdateUser.mockReset();
    mockUpdateUser.mockResolvedValue(undefined);
    mockGetUserByEmail.mockReset();
    mockGetUserByEmail.mockRejectedValue(
      Object.assign(new Error("not found"), {code: "auth/user-not-found"}),
    );
    mockGetUser.mockReset();
    mockGetUser.mockResolvedValue({emailVerified: true, providerData: []});
    warnMock.mockReset();
  });

  const fullUserInfo = {
    email: "PII_IDP_EMAIL@example.com",
    emailVerified: true,
    displayName: "PII IdP Name",
    photoURL: "https://idp.example.com/PII_photo.jpg",
  };

  /**
   * 부작용 0 단언 — identity 등록 · 사용자 기록 변경 · email lookup 없음.
   *
   * @param {MockTx} tx mock transaction.
   */
  function expectNoSideEffects(tx: MockTx): void {
    expect(tx.set).not.toHaveBeenCalled();
    expect(tx.update).not.toHaveBeenCalled();
    expect(mockCreateUser).not.toHaveBeenCalled();
    expect(mockUpdateUser).not.toHaveBeenCalled();
    expect(mockGetUserByEmail).not.toHaveBeenCalled();
  }

  it(
    // eslint-disable-next-line max-len
    "GUARD-01: 비익명 caller + 미등록 identity → caller_identity_mismatch, 등록 · updateUser 0 (WR-05 · R10 계약 반전)",
    async () => {
      const {db, tx} = makeDb({preExists: false, txExists: false});

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-unlinked",
        callerUid: "signed-in-U",
        callerIsAnonymous: false,
        userInfo: fullUserInfo,
      });

      expect(res).toEqual({
        uid: "",
        isNewUser: false,
        conflictKind: "caller_identity_mismatch",
      });
      expectNoSideEffects(tx);
    },
  );

  it(
    // eslint-disable-next-line max-len
    "GUARD-02: 비익명 caller + 다른 계정에 매핑된 identity → caller_identity_mismatch, lastSeenAt 갱신 0",
    async () => {
      const otherDoc = {firebaseUid: "other-V"};
      const {db, tx} = makeDb({
        preExists: true,
        preData: otherDoc,
        txExists: true,
        txData: otherDoc,
      });

      const res = await resolveIdentity(db, {
        provider: "line",
        providerUserId: "line-of-V",
        callerUid: "signed-in-U",
        callerIsAnonymous: false,
        userInfo: fullUserInfo,
      });

      expect(res.conflictKind).toBe("caller_identity_mismatch");
      expect(res.uid).toBe("");
      expectNoSideEffects(tx);
    },
  );

  it(
    // eslint-disable-next-line max-len
    "GUARD-03: 비익명 caller + 자기 계정에 매핑된 identity → 기존 재로그인 경로 그대로 (truth-of-source refresh 포함)",
    async () => {
      const selfDoc = {firebaseUid: "signed-in-U"};
      const {db, tx} = makeDb({
        preExists: true,
        preData: selfDoc,
        txExists: true,
        txData: selfDoc,
        loginUserDoc: {exists: true, data: {signUpProviderId: "naver"}},
      });

      const res = await resolveIdentity(db, {
        provider: "naver",
        providerUserId: "naver-of-U",
        callerUid: "signed-in-U",
        callerIsAnonymous: false,
        userInfo: {displayName: "IdP Name"},
      });

      expect(res).toEqual({
        uid: "signed-in-U",
        isNewUser: false,
        conflictKind: null,
      });
      expect(tx.update).toHaveBeenCalledTimes(1);
      expect(tx.set).not.toHaveBeenCalled();
      // 일반 재로그인과 같은 R10-FOLLOWUP refresh (가드가 바꾸지 않는다).
      expect(mockUpdateUser).toHaveBeenCalledWith("signed-in-U", {
        displayName: "IdP Name",
        photoURL: null,
      });
    },
  );

  it(
    // eslint-disable-next-line max-len
    "GUARD-04: callerIsAnonymous 미지정 + callerUid → fail-closed (비익명으로 간주해 거부)",
    async () => {
      const {db, tx} = makeDb({preExists: false, txExists: false});

      const res = await resolveIdentity(db, {
        provider: "line",
        providerUserId: "line-unlinked",
        callerUid: "unknown-kind-U",
        userInfo: fullUserInfo,
      });

      expect(res.conflictKind).toBe("caller_identity_mismatch");
      expectNoSideEffects(tx);
    },
  );

  it(
    // eslint-disable-next-line max-len
    "GUARD-05 (경합): 비-tx read 는 자기 매핑이었지만 tx 시점에 다른 계정 매핑 → 거부 + 쓰기 0",
    async () => {
      const {db, tx} = makeDb({
        preExists: true,
        preData: {firebaseUid: "signed-in-U"},
        txExists: true,
        txData: {firebaseUid: "other-V"},
      });

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-race",
        callerUid: "signed-in-U",
        callerIsAnonymous: false,
      });

      expect(res.conflictKind).toBe("caller_identity_mismatch");
      expect(tx.set).not.toHaveBeenCalled();
      expect(tx.update).not.toHaveBeenCalled();
      expect(mockUpdateUser).not.toHaveBeenCalled();
    },
  );

  it(
    // eslint-disable-next-line max-len
    "GUARD-06 (경합): 비-tx read 는 자기 매핑이었지만 tx 시점에 문서 부재 → 신규 등록 대신 거부",
    async () => {
      const {db, tx} = makeDb({
        preExists: true,
        preData: {firebaseUid: "signed-in-U"},
        txExists: false,
      });

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-race-deleted",
        callerUid: "signed-in-U",
        callerIsAnonymous: false,
        userInfo: fullUserInfo,
      });

      expect(res.conflictKind).toBe("caller_identity_mismatch");
      expect(tx.set).not.toHaveBeenCalled();
      expect(mockUpdateUser).not.toHaveBeenCalled();
    },
  );

  // Phase 36.1 리뷰 IN-02 — 익명 caller 는 판정 줄에서 미인증과 같아, 비-tx
  // read 뒤 문서가 지워진 경합이면 사전 createUser 없이 transaction 에 들어가
  // 방어 throw 한다. 정식 caller 판은 GUARD-06.
  it(
    // eslint-disable-next-line max-len
    "GUARD-06A (경합 · 익명 caller): 비-tx read 는 문서가 있었지만 tx 시점에 부재 → 사전 createUser 가 없어 방어 throw (callable internal · 재시도로 회복)",
    async () => {
      const {db, tx} = makeDb({
        preExists: true,
        preData: {firebaseUid: "existing-guard-06a"},
        txExists: false,
      });

      await expect(
        resolveIdentity(db, {
          provider: "kakao",
          providerUserId: "kakao-race-deleted-anon",
          callerUid: "anon-guard-06a",
          callerIsAnonymous: true,
          userInfo: fullUserInfo,
        }),
      ).rejects.toThrow("createUser pre-step missed");

      expect(mockCreateUser).not.toHaveBeenCalled();
      expect(mockGetUserByEmail).not.toHaveBeenCalled();
      expect(mockDeleteUser).not.toHaveBeenCalled();
      expect(mockUpdateUser).not.toHaveBeenCalled();
      expect(tx.set).not.toHaveBeenCalled();
      expect(tx.update).not.toHaveBeenCalled();
    },
  );

  it(
    // eslint-disable-next-line max-len
    "GUARD-07 (대조군): 익명 caller + 미등록 identity 는 가드 없이 사전 createUser uid 로 등록된다",
    async () => {
      // Phase 36.1 — 익명 caller 는 미인증과 같아 가드 대상이 아니고, 새
      // 가입은 사전 createUser uid 로 등록된다 (익명 uid 는 쓰지 않는다).
      mockCreateUser.mockResolvedValueOnce({uid: "pre-guard-07"});
      const {db, tx, idxRef} = makeDb({preExists: false, txExists: false});

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-anon-new",
        callerUid: "anon-guard-07",
        callerIsAnonymous: true,
      });

      expect(res).toEqual({
        uid: "pre-guard-07",
        isNewUser: true,
        conflictKind: null,
      });
      expect(mockCreateUser).toHaveBeenCalledTimes(1);
      expect(tx.set).toHaveBeenCalledWith(
        idxRef,
        expect.objectContaining({firebaseUid: "pre-guard-07"}),
      );
      expect(usersDocIds(db)).toEqual(["pre-guard-07"]);
    },
  );

  it(
    // eslint-disable-next-line max-len
    "GUARD-08 (PII): 거부 로그는 provider · 문서 존재 여부만 싣는다 (uid · sub · email 미포함)",
    async () => {
      const {db} = makeDb({preExists: false, txExists: false});

      await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "PII_SUB_123",
        callerUid: "PII_CALLER_UID",
        callerIsAnonymous: false,
        userInfo: fullUserInfo,
      });

      expect(warnMock).toHaveBeenCalledWith(
        expect.any(String),
        expect.objectContaining({
          event: "identity_index_caller_identity_mismatch",
          provider: "kakao",
        }),
      );
      const logged = serializeLogCalls(warnMock.mock.calls);
      expect(logged).not.toContain("PII_");
    },
  );

  it(
    // eslint-disable-next-line max-len
    "D-18: 비익명 caller + 매핑 미존재 → guardsCaller → tx.set 0 (가입 수단 덮어쓰기 0 · GUARD-01 과 같은 경로의 D-18 관점 재단언)",
    async () => {
      const {db, tx} = makeDb({preExists: false, txExists: false});

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-formal-new",
        callerUid: "formal-uid",
        callerIsAnonymous: false,
      });

      // 거부는 throw 가 아니라 결과 반환 (GUARD-01 과 같은 계약).
      expect(res).toEqual({
        uid: "",
        isNewUser: false,
        conflictKind: "caller_identity_mismatch",
      });
      // 신규 등록 분기에 도달하지 않으므로 users 문서 write 0 — 기존 가입 수단 보존.
      expect(tx.set).not.toHaveBeenCalled();
      expect(mockCreateUser).not.toHaveBeenCalled();
    },
  );
});

// ---------------------------------------------------------------------------
// Phase 16.8 D-21 — 연결 해제 뒤 같은 provider 로 다시 로그인하는 경우의 서버
// 계약. 해제로 `identity_index/{provider}:{sub}` 문서가 사라졌으므로 lookup
// 은 "미존재" 이고 caller 는 로그아웃 뒤의 익명 uid 다. 규칙(provider 공통):
// 같은 이메일 → 기존 계정 안내 시트(email_in_use + existingProvider) /
// 다른 이메일 · 이메일 없음 → 새 계정(사전 createUser uid — Phase 36.1).
//
// 이메일이 있는 Custom Token 행은 dev 실기기로 도달할 수 없다(Kakao 비즈 앱
// 미전환 · LINE email 권한 미신청) → 본 Jest 가 서버 계약을 보장한다.
// ---------------------------------------------------------------------------
// eslint-disable-next-line max-len
describe("resolveIdentity Phase 16.8 D-21 — 해제 후 재로그인 매트릭스 (이메일 있는 CT)", () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockCreateUser.mockReset();
    mockDeleteUser.mockReset();
    mockUpdateUser.mockReset();
    mockUpdateUser.mockResolvedValue(undefined);
    mockGetUserByEmail.mockReset();
    mockGetUser.mockReset();
    mockGetUser.mockResolvedValue({emailVerified: true, providerData: []});
    warnMock.mockReset();
  });

  it(
    // eslint-disable-next-line max-len
    "M1: 같은 이메일 + 남은 계정 native → 첫 가입 createUser 중복 이메일 → email_in_use + existingProvider native slug (시트 경로 A/C)",
    async () => {
      // D-21: 같은 이메일 → 기존 계정 안내 시트. 해제한 kakao 로 다시
      // 로그인해도 원 계정(google 이 남음)으로 자동 재연결되지 않는다.
      // dev 실기기 도달 불가(비즈 앱 · LINE email 권한 미신청) → Jest 가 보장.
      // Phase 36.1 — 해제된 identity 는 첫 가입이라 사전 createUser 의 중복
      // 이메일 오류가 충돌을 잡는다.
      mockCreateUser.mockRejectedValueOnce(
        Object.assign(new Error("email exists"), {
          code: "auth/email-already-exists",
        }),
      );
      mockGetUserByEmail.mockResolvedValueOnce({
        uid: "orig-uid",
        providerData: [{providerId: "google.com", uid: "g"}],
      });
      const {db, tx} = makeDb({preExists: false, txExists: false});

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-relogin-m1",
        callerUid: "anon-relogin",
        callerIsAnonymous: true,
        userInfo: {email: "same@example.com", emailVerified: true},
      });

      expect(res).toMatchObject({
        uid: "",
        isNewUser: false,
        conflictKind: "email_in_use",
        existingProvider: "google",
      });
      // tx 미진입 — 새 identity 를 등록하지 않는다.
      expect(tx.get).not.toHaveBeenCalled();
      expect(tx.set).not.toHaveBeenCalled();
      expect(mockCreateUser).toHaveBeenCalledTimes(1);
    },
  );

  it(
    // eslint-disable-next-line max-len
    "M2: 다른 이메일 → 사전 uid 신규 등록 (signUpProviderId: provider)",
    async () => {
      // D-21: 다른 이메일 → 새 계정. 원 계정과 무관한 새 가입이며 CT 새
      // 계정은 원 계정 재연결을 막으므로 새 계정 탈퇴가 필요하다(manual).
      // dev 실기기 도달 불가(비즈 앱 · LINE email 권한 미신청) → Jest 가 보장.
      // Phase 36.1 — 이메일 중복 판정은 사전 createUser 가 맡는다 (성공 =
      // 중복 아님) — 이메일 주인 조회는 돌지 않는다.
      mockCreateUser.mockResolvedValueOnce({uid: "pre-relogin-m2"});
      const {db, tx, userRef} = makeDb({preExists: false, txExists: false});

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-relogin-m2",
        callerUid: "anon-relogin",
        callerIsAnonymous: true,
        userInfo: {email: "different@example.com", emailVerified: true},
      });

      expect(res).toMatchObject({uid: "pre-relogin-m2", isNewUser: true});
      expect(mockGetUserByEmail).not.toHaveBeenCalled();
      expect(mockCreateUser).toHaveBeenCalledTimes(1);
      expect(mockCreateUser).toHaveBeenCalledWith(
        expect.objectContaining({email: "different@example.com"}),
      );
      expect(usersDocIds(db)).toEqual(["pre-relogin-m2"]);
      const userSetCall = tx.set.mock.calls.find((c) => c[0] === userRef);
      expect(userSetCall?.[1]).toMatchObject({signUpProviderId: "kakao"});
      expect(userSetCall?.[2]).toEqual({merge: true});
    },
  );

  it(
    // eslint-disable-next-line max-len
    "M3: 이메일 없음 → getUserByEmail 미호출 + 사전 uid 신규 등록 (signUpProviderId: provider)",
    async () => {
      // D-21: 이메일 없음 → 새 계정 (충돌 판정 근거가 없다). dev 의 Kakao ·
      // LINE 은 이메일이 오지 않아 이 행만 실기기로 관측된다.
      mockCreateUser.mockResolvedValueOnce({uid: "pre-relogin-m3"});
      const {db, tx, userRef} = makeDb({preExists: false, txExists: false});

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-relogin-m3",
        callerUid: "anon-relogin",
        callerIsAnonymous: true,
      });

      expect(mockGetUserByEmail).not.toHaveBeenCalled();
      expect(res).toMatchObject({uid: "pre-relogin-m3", isNewUser: true});
      expect(mockCreateUser).toHaveBeenCalledTimes(1);
      expect(usersDocIds(db)).toEqual(["pre-relogin-m3"]);
      const userSetCall = tx.set.mock.calls.find((c) => c[0] === userRef);
      expect(userSetCall?.[1]).toMatchObject({signUpProviderId: "kakao"});
      expect(userSetCall?.[2]).toEqual({merge: true});
    },
  );

  it(
    // eslint-disable-next-line max-len
    "M4: 같은 이메일 + 남은 계정 CT 전용 → 첫 가입 createUser 중복 이메일 → 역조회 existingProvider CT slug (시트 경로 B)",
    async () => {
      // D-21: 같은 이메일 → 기존 계정 안내 시트. 남은 계정이 CT 전용이라
      // providerData 가 비어 있어도 identity_index 역조회가 남은 provider
      // (line) 를 찾는다. dev 실기기 도달 불가(비즈 앱 · LINE email 권한 미신청)
      // → Jest 가 보장. Phase 36.1 — 사전 createUser 중복 이메일 catch 경로.
      mockCreateUser.mockRejectedValueOnce(
        Object.assign(new Error("email exists"), {
          code: "auth/email-already-exists",
        }),
      );
      mockGetUserByEmail.mockResolvedValueOnce({
        uid: "orig-uid",
        providerData: [],
      });
      const {db, tx, where} = makeDb({
        preExists: false,
        txExists: false,
        reverseDocs: [{provider: "line", providerUserId: "l1"}],
      });

      const res = await resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-relogin-m4",
        callerUid: "anon-relogin",
        callerIsAnonymous: true,
        userInfo: {email: "same@example.com", emailVerified: true},
      });

      expect(res).toMatchObject({
        uid: "",
        isNewUser: false,
        conflictKind: "email_in_use",
        existingProvider: "line",
      });
      expect(where).toHaveBeenCalledWith("firebaseUid", "==", "orig-uid");
      expect(tx.set).not.toHaveBeenCalled();
      expect(tx.get).not.toHaveBeenCalled();
      expect(mockCreateUser).toHaveBeenCalledTimes(1);
    },
  );
});

// Phase 17 D-26 — CT 경로 email mirror (add-only). 신규 등록 tx 의 users
// set-merge 에 `email` · `emailVerified` 2키를 더하고, 가입 수단 재로그인이
// Auth email 을 갱신할 때만 같은 2키를 tx 밖에서 set-merge 한다.
// eslint-disable-next-line max-len
describe("resolveIdentity Phase 17 D-26 — CT 경로 email mirror (T-17-MIRROR-05)", () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockCreateUser.mockReset();
    mockDeleteUser.mockReset();
    mockUpdateUser.mockReset();
    mockUpdateUser.mockResolvedValue(undefined);
    mockGetUserByEmail.mockReset();
    mockGetUserByEmail.mockRejectedValue(
      Object.assign(new Error("not found"), {code: "auth/user-not-found"}),
    );
    mockGetUser.mockReset();
    mockGetUser.mockResolvedValue({emailVerified: true, providerData: []});
    warnMock.mockReset();
    infoMock.mockReset();
  });

  // eslint-disable-next-line max-len
  it("T-17-MIRROR-05a: 신규 등록(익명 caller · 사전 uid) → users payload 에 email · emailVerified 추가 · 기존 3키 그대로", async () => {
    mockCreateUser.mockResolvedValueOnce({uid: "pre-m05a"});
    const {db, tx, userRef, userSet} = makeDb({
      preExists: false,
      txExists: false,
    });

    const res = await resolveIdentity(db, {
      provider: "naver",
      providerUserId: "naver-m05a",
      callerUid: "anon-m05a",
      callerIsAnonymous: true,
      userInfo: {email: "m05a@example.com", emailVerified: true},
    });

    expect(res).toMatchObject({uid: "pre-m05a", isNewUser: true});
    expect(usersDocIds(db)).toEqual(["pre-m05a"]);
    const userSetCall = tx.set.mock.calls.find((c) => c[0] === userRef);
    expect(userSetCall?.[2]).toEqual({merge: true});
    const payload = userSetCall?.[1] as Record<string, unknown>;
    // add-only — 기존 3키 + 추가 2키만.
    expect(Object.keys(payload).sort()).toEqual([
      "email",
      "emailVerified",
      "linkedProviders",
      "providerLinkedAt",
      "signUpProviderId",
    ]);
    expect(payload).toMatchObject({
      signUpProviderId: "naver",
      email: "m05a@example.com",
      emailVerified: true,
    });
    expect(payload.linkedProviders).toEqual({
      mockArrayUnion: {providerId: "naver", providerUserId: "naver-m05a"},
    });
    expect(payload.providerLinkedAt).toEqual({naver: "MOCK_TIMESTAMP"});
    // 신규 등록은 tx 안 write 1건이 전부 — tx 밖 users write 0.
    expect(userSet).not.toHaveBeenCalled();
  });

  // eslint-disable-next-line max-len
  it("T-17-MIRROR-05b: 신규 등록(미인증 · 이메일 없음) → email null · emailVerified false", async () => {
    mockCreateUser.mockResolvedValueOnce({uid: "new-m05b"});
    const {db, tx, userRef} = makeDb({
      preExists: false,
      txExists: false,
    });

    await resolveIdentity(db, {
      provider: "line",
      providerUserId: "line-m05b",
      callerUid: undefined,
      userInfo: {displayName: "닉"},
    });

    const userSetCall = tx.set.mock.calls.find((c) => c[0] === userRef);
    expect(userSetCall?.[1]).toMatchObject({
      signUpProviderId: "line",
      email: null,
      emailVerified: false,
    });
    // Auth record 는 기존대로 emailVerified true (verify-email gate 방지) —
    // mirror 값과 의도적으로 다르다.
    expect(mockCreateUser).toHaveBeenCalledWith(
      expect.objectContaining({emailVerified: true}),
    );
  });

  // eslint-disable-next-line max-len
  it("T-17-MIRROR-05c: 신규 등록(익명 caller · 사전 uid) · 빈 문자열 email · 미보고 emailVerified → null · false", async () => {
    mockCreateUser.mockResolvedValueOnce({uid: "pre-m05c"});
    const {db, tx, userRef} = makeDb({
      preExists: false,
      txExists: false,
    });

    const res = await resolveIdentity(db, {
      provider: "kakao",
      providerUserId: "kakao-m05c",
      callerUid: "anon-m05c",
      callerIsAnonymous: true,
      userInfo: {email: ""},
    });

    expect(res).toMatchObject({uid: "pre-m05c", isNewUser: true});
    const userSetCall = tx.set.mock.calls.find((c) => c[0] === userRef);
    expect(userSetCall?.[1]).toMatchObject({email: null, emailVerified: false});
  });

  // eslint-disable-next-line max-len
  it("T-17-MIRROR-05d: 가입 수단 재로그인 + email 갱신 → updateUser 뒤 users set-merge 1회", async () => {
    const callOrder: string[] = [];
    mockUpdateUser.mockImplementation(async () => {
      callOrder.push("updateUser");
    });
    const {db, tx, userSet} = makeDb({
      preExists: true,
      preData: {firebaseUid: "U-m05d"},
      txExists: true,
      txData: {firebaseUid: "U-m05d"},
      loginUserDoc: {exists: true, data: {signUpProviderId: "naver"}},
    });
    userSet.mockImplementation(async () => {
      callOrder.push("users-set");
    });

    const res = await resolveIdentity(db, {
      provider: "naver",
      providerUserId: "naver-m05d",
      callerUid: undefined,
      userInfo: {
        email: "m05d-new@example.com",
        emailVerified: true,
        displayName: "닉",
      },
    });

    expect(res).toEqual({uid: "U-m05d", isNewUser: false, conflictKind: null});
    expect(userSet).toHaveBeenCalledTimes(1);
    expect(userSet).toHaveBeenCalledWith(
      {email: "m05d-new@example.com", emailVerified: true},
      {merge: true},
    );
    expect(callOrder).toEqual(["updateUser", "users-set"]);
    // 재로그인은 tx 안 users write 0 (D-18 불변).
    expect(tx.set).not.toHaveBeenCalled();
    expect(warnMock).not.toHaveBeenCalled();
  });

  // eslint-disable-next-line max-len
  it("T-17-MIRROR-05e: 연결 수단 재로그인(저장값 kakao · 로그인 naver) → email 키 write 0", async () => {
    const {db, tx, userSet} = makeDb({
      preExists: true,
      preData: {firebaseUid: "U-m05e"},
      txExists: true,
      txData: {firebaseUid: "U-m05e"},
      loginUserDoc: {exists: true, data: {signUpProviderId: "kakao"}},
    });

    await resolveIdentity(db, {
      provider: "naver",
      providerUserId: "naver-m05e",
      callerUid: undefined,
      userInfo: {email: "linked@example.com", emailVerified: true},
    });

    expect(mockUpdateUser).not.toHaveBeenCalled();
    expect(userSet).not.toHaveBeenCalled();
    expect(tx.set).not.toHaveBeenCalled();
  });

  // eslint-disable-next-line max-len
  it("T-17-MIRROR-05f: 가입 수단 재로그인이지만 IdP email 미제공 → updateUser 만 · email 키 write 0", async () => {
    const {db, userSet} = makeDb({
      preExists: true,
      preData: {firebaseUid: "U-m05f"},
      txExists: true,
      txData: {firebaseUid: "U-m05f"},
      loginUserDoc: {exists: true, data: {signUpProviderId: "line"}},
    });

    await resolveIdentity(db, {
      provider: "line",
      providerUserId: "line-m05f",
      callerUid: undefined,
      userInfo: {displayName: "닉"},
    });

    expect(mockUpdateUser).toHaveBeenCalledTimes(1);
    expect(userSet).not.toHaveBeenCalled();
  });

  // eslint-disable-next-line max-len
  it("T-17-MIRROR-05g: 가입 수단 재로그인 updateUser 실패 → Auth email 불변이라 email 키 write 0", async () => {
    mockUpdateUser.mockRejectedValueOnce(
      Object.assign(new Error("transient"), {code: "auth/internal-error"}),
    );
    const {db, userSet} = makeDb({
      preExists: true,
      preData: {firebaseUid: "U-m05g"},
      txExists: true,
      txData: {firebaseUid: "U-m05g"},
      loginUserDoc: {exists: true, data: {signUpProviderId: "naver"}},
    });

    const res = await resolveIdentity(db, {
      provider: "naver",
      providerUserId: "naver-m05g",
      callerUid: undefined,
      userInfo: {email: "m05g@example.com", emailVerified: true},
    });

    expect(res).toMatchObject({uid: "U-m05g", isNewUser: false});
    expect(userSet).not.toHaveBeenCalled();
  });

  // eslint-disable-next-line max-len
  it("T-17-MIRROR-05h: email mirror write 실패 → best-effort warn(code 만) · 로그인 정상 반환", async () => {
    const {db, userSet} = makeDb({
      preExists: true,
      preData: {firebaseUid: "U-m05h"},
      txExists: true,
      txData: {firebaseUid: "U-m05h"},
      loginUserDoc: {exists: true, data: {signUpProviderId: "naver"}},
    });
    userSet.mockRejectedValueOnce(
      Object.assign(new Error("PII_M05H m05h@example.com"), {
        code: "unavailable",
      }),
    );

    const res = await resolveIdentity(db, {
      provider: "naver",
      providerUserId: "naver-m05h",
      callerUid: undefined,
      userInfo: {email: "m05h@example.com", emailVerified: true},
    });

    expect(res).toEqual({uid: "U-m05h", isNewUser: false, conflictKind: null});
    expect(warnMock).toHaveBeenCalledTimes(1);
    expect(warnMock).toHaveBeenCalledWith(
      expect.any(String),
      {
        event: "identity_index_email_mirror_failed",
        uid: "U-m05h",
        code: "unavailable",
      },
    );
    const logged = serializeLogCalls([
      ...warnMock.mock.calls,
      ...infoMock.mock.calls,
    ]);
    expect(logged).not.toContain("m05h@example.com");
    expect(logged).not.toContain("PII_M05H");
  });
});

// eslint-disable-next-line max-len
describe("resolveIdentity GAP 4 — 토큰 발급은 쓰기보다 먼저 (debug kakao-custom-token-create-fail)", () => {
  // 서명 권한 거부 (20-16 UAT 프로젝트 실측 원인) 모형 — message 는 PII 모형.
  const signErr = (): Error =>
    Object.assign(new Error("PII_GAP4_SIGN"), {
      code: "auth/insufficient-permission",
    });

  /**
   * IN-11 — 오류 원문(PII 모형)이 어느 logger 메서드에도 실리지 않았는지
   * 단언한다. helper 는 세 provider 가 공유하므로 helper 단에서 막는다.
   * 직렬화는 serializeLogCalls(inspect) — Error 의 message · stack 은 열거
   * 불가라 JSON.stringify 로는 Error 객체째 실린 원문이 보이지 않는다.
   *
   * @param {string} sentinel 실리면 안 되는 원문 (기본 = 발급 실패 message).
   */
  const expectSentinelNotLogged = (sentinel = "PII_GAP4_SIGN"): void => {
    const allLogCalls = [
      ...infoMock.mock.calls,
      ...warnMock.mock.calls,
      ...errorMock.mock.calls,
      ...debugMock.mock.calls,
      ...logMock.mock.calls,
    ];
    expect(serializeLogCalls(allLogCalls)).not.toContain(sentinel);
  };

  beforeEach(() => {
    jest.clearAllMocks();
    mockCreateUser.mockReset();
    mockDeleteUser.mockReset();
    mockUpdateUser.mockReset();
    mockUpdateUser.mockResolvedValue(undefined);
    mockGetUserByEmail.mockReset();
    mockGetUserByEmail.mockRejectedValue(
      Object.assign(new Error("not found"), {code: "auth/user-not-found"}),
    );
    mockGetUser.mockReset();
    mockGetUser.mockResolvedValue({emailVerified: true, providerData: []});
    warnMock.mockReset();
  });

  // eslint-disable-next-line max-len
  it("익명 caller 첫 가입(사전 uid) — 발급 실패면 쓰기 0 · 사후 갱신 0 · 미리 만든 사용자 삭제 · 원래 오류 보존", async () => {
    mockCreateUser.mockResolvedValueOnce({uid: "pre-gap4-anon"});
    const {db, tx} = makeDb({preExists: false, txExists: false});
    const err = signErr();
    const issue = jest.fn().mockRejectedValue(err);

    const promise = resolveIdentity(db, {
      provider: "kakao",
      providerUserId: "kakao-gap4-anon",
      callerUid: "anon-gap4",
      callerIsAnonymous: true,
      userInfo: {displayName: "PII_NICK"},
      issueCustomToken: issue,
    });
    await expect(promise).rejects.toBeInstanceOf(CustomTokenIssueError);
    await expect(promise).rejects.toMatchObject({tokenError: err});

    expect(issue).toHaveBeenCalledTimes(1);
    expect(issue).toHaveBeenCalledWith("pre-gap4-anon");
    expect(tx.set).not.toHaveBeenCalled();
    expect(mockUpdateUser).not.toHaveBeenCalled();
    // 미리 만든 사용자만 지운다 — 익명 uid 는 건드리지 않는다.
    expect(mockDeleteUser).toHaveBeenCalledTimes(1);
    expect(mockDeleteUser).toHaveBeenCalledWith("pre-gap4-anon");
    expectSentinelNotLogged();
  });

  it("미인증 신규 등록 — 발급 실패면 쓰기 0 · 미리 만든 사용자 삭제", async () => {
    mockCreateUser.mockResolvedValueOnce({uid: "pre-gap4"});
    const {db, tx} = makeDb({preExists: false, txExists: false});

    await expect(
      resolveIdentity(db, {
        provider: "line",
        providerUserId: "line-gap4",
        callerUid: undefined,
        issueCustomToken: jest.fn().mockRejectedValue(signErr()),
      }),
    ).rejects.toBeInstanceOf(CustomTokenIssueError);

    expect(tx.set).not.toHaveBeenCalled();
    expect(mockDeleteUser).toHaveBeenCalledTimes(1);
    expect(mockDeleteUser).toHaveBeenCalledWith("pre-gap4");
    expectSentinelNotLogged();
  });

  // IN-11 덤 — 토큰 실패 경로의 정리 실패도 race-loser 경로와 같은 계약:
  // `identity_index_orphan_cleanup_failed` 는 fingerprint code 만 싣고(삭제
  // 오류 message 미로깅) 던지지 않으며, 호출자에는 원래 발급 오류가 간다.
  it("미인증 신규 등록 — 미리 만든 사용자 삭제가 실패해도 원래 발급 오류 · code 만 로깅", async () => {
    mockCreateUser.mockResolvedValueOnce({uid: "pre-gap4-del"});
    mockDeleteUser.mockRejectedValueOnce(
      Object.assign(new Error("PII_GAP4_DEL"), {code: "auth/internal-error"}),
    );
    const {db, tx} = makeDb({preExists: false, txExists: false});
    const err = signErr();

    const promise = resolveIdentity(db, {
      provider: "line",
      providerUserId: "line-gap4-del",
      callerUid: undefined,
      issueCustomToken: jest.fn().mockRejectedValue(err),
    });
    await expect(promise).rejects.toBeInstanceOf(CustomTokenIssueError);
    await expect(promise).rejects.toMatchObject({tokenError: err});

    expect(tx.set).not.toHaveBeenCalled();
    expect(mockDeleteUser).toHaveBeenCalledTimes(1);
    expect(mockDeleteUser).toHaveBeenCalledWith("pre-gap4-del");
    expect(warnMock).toHaveBeenCalledTimes(1);
    expect(warnMock).toHaveBeenCalledWith(
      expect.any(String),
      {
        event: "identity_index_orphan_cleanup_failed",
        uid: "pre-gap4-del",
        code: "auth/internal-error",
      },
    );
    expectSentinelNotLogged();
    expectSentinelNotLogged("PII_GAP4_DEL");
  });

  it("기존 identity 재로그인 — 발급 실패면 lastSeenAt 쓰기 0", async () => {
    const {db, tx} = makeDb({
      preExists: true,
      preData: {firebaseUid: "U-gap4"},
      txExists: true,
      txData: {firebaseUid: "U-gap4"},
    });

    await expect(
      resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "kakao-gap4-re",
        callerUid: undefined,
        issueCustomToken: jest.fn().mockRejectedValue(signErr()),
      }),
    ).rejects.toBeInstanceOf(CustomTokenIssueError);

    expect(tx.update).not.toHaveBeenCalled();
    expect(tx.set).not.toHaveBeenCalled();
    expectSentinelNotLogged();
  });

  // eslint-disable-next-line max-len
  it("성공 — 신규(사전 uid) · 재사용(매핑 uid) 모두 결과 uid 로 1회 발급해 customToken 에 싣는다", async () => {
    mockCreateUser.mockResolvedValueOnce({uid: "pre-ok"});
    const fresh = makeDb({preExists: false, txExists: false});
    const issueNew = jest.fn().mockResolvedValue("TOKEN-NEW");
    const resNew = await resolveIdentity(fresh.db, {
      provider: "kakao",
      providerUserId: "kakao-gap4-ok",
      callerUid: "anon-ok",
      callerIsAnonymous: true,
      issueCustomToken: issueNew,
    });
    expect(issueNew).toHaveBeenCalledTimes(1);
    expect(issueNew).toHaveBeenCalledWith("pre-ok");
    expect(resNew).toMatchObject({
      uid: "pre-ok",
      isNewUser: true,
      conflictKind: null,
      customToken: "TOKEN-NEW",
    });
    expect(fresh.tx.set).toHaveBeenCalledTimes(2);

    // 익명 재로그인 — 발급 대상은 caller 가 아니라 기존 매핑 uid.
    const reuse = makeDb({
      preExists: true,
      preData: {firebaseUid: "U-old"},
      txExists: true,
      txData: {firebaseUid: "U-old"},
      callerUserExists: false,
    });
    const issueReuse = jest.fn().mockResolvedValue("TOKEN-OLD");
    const resReuse = await resolveIdentity(reuse.db, {
      provider: "kakao",
      providerUserId: "kakao-gap4-old",
      callerUid: "anon-empty",
      callerIsAnonymous: true,
      issueCustomToken: issueReuse,
    });
    expect(issueReuse).toHaveBeenCalledWith("U-old");
    expect(resReuse).toMatchObject({uid: "U-old", customToken: "TOKEN-OLD"});
  });

  it("첫 가입 충돌 · 가드 반환과 콜백 생략에는 발급하지 않는다", async () => {
    // 첫 가입 이메일 충돌 — 사전 createUser 중복 이메일 (Phase 36.1).
    mockCreateUser.mockRejectedValueOnce(
      Object.assign(new Error("email exists"), {
        code: "auth/email-already-exists",
      }),
    );
    mockGetUserByEmail.mockResolvedValueOnce({
      uid: "U-other",
      providerData: [{providerId: "google.com", uid: "g"}],
    });
    const collide = makeDb({preExists: false, txExists: false});
    const issueA = jest.fn().mockResolvedValue("T");
    const resA = await resolveIdentity(collide.db, {
      provider: "kakao",
      providerUserId: "kakao-gap4-col",
      callerUid: "anon-data",
      callerIsAnonymous: true,
      userInfo: {email: "gap4-col@example.com"},
      issueCustomToken: issueA,
    });
    expect(resA).toMatchObject({
      conflictKind: "email_in_use",
      existingProvider: "google",
    });
    expect(resA.customToken).toBeUndefined();
    expect(issueA).not.toHaveBeenCalled();
    expect(collide.callOrder).not.toContain("runTransaction");

    // caller_identity_mismatch — 비익명 caller · 미등록 identity.
    const guard = makeDb({preExists: false, txExists: false});
    const issueB = jest.fn().mockResolvedValue("T");
    const resB = await resolveIdentity(guard.db, {
      provider: "line",
      providerUserId: "line-gap4-guard",
      callerUid: "signed-in-uid",
      callerIsAnonymous: false,
      issueCustomToken: issueB,
    });
    expect(resB.conflictKind).toBe("caller_identity_mismatch");
    expect(issueB).not.toHaveBeenCalled();

    // 콜백 생략 — 기존 동작 (customToken 없음).
    mockCreateUser.mockResolvedValueOnce({uid: "pre-plain"});
    const plain = makeDb({preExists: false, txExists: false});
    const resC = await resolveIdentity(plain.db, {
      provider: "kakao",
      providerUserId: "kakao-gap4-plain",
      callerUid: "anon-plain",
      callerIsAnonymous: true,
    });
    expect(resC.customToken).toBeUndefined();
    expect(resC.uid).toBe("pre-plain");
    expect(plain.tx.set).toHaveBeenCalledTimes(2);
  });
});

// Phase 36.1 (D-01 · D-02) — 익명 호출은 미인증 호출과 같다. 새 가입은 사전
// createUser uid 로 계정을 만들고, 익명 uid 는 지우지도 고치지도 않는다.
describe("resolveIdentity — 익명 호출 = 미인증 호출 (T-36.1 sentinel)", () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockCreateUser.mockReset();
    mockDeleteUser.mockReset();
    mockUpdateUser.mockReset();
    mockUpdateUser.mockResolvedValue(undefined);
    mockGetUserByEmail.mockReset();
    mockGetUserByEmail.mockRejectedValue(
      Object.assign(new Error("not found"), {code: "auth/user-not-found"}),
    );
    mockGetUser.mockReset();
    mockGetUser.mockResolvedValue({emailVerified: true, providerData: []});
  });

  // eslint-disable-next-line max-len
  it("T-36.1-S1: 익명 + 미등록 → 사전 createUser uid 로 등록 · 익명 uid 미사용", async () => {
    mockCreateUser.mockResolvedValueOnce({uid: "new-uid-pre"});
    const {db, tx, userRef} = makeDb({preExists: false, txExists: false});
    const res = await resolveIdentity(db, {
      provider: "kakao",
      providerUserId: "k-s1",
      callerUid: "anon-s1",
      callerIsAnonymous: true,
      userInfo: {email: "s1@example.com", emailVerified: true},
    });
    expect(res).toMatchObject({
      uid: "new-uid-pre",
      isNewUser: true,
      conflictKind: null,
    });
    expect(mockCreateUser).toHaveBeenCalledTimes(1);
    expect(mockDeleteUser).not.toHaveBeenCalled();
    expect(mockUpdateUser).not.toHaveBeenCalled();
    expect(mockGetUserByEmail).not.toHaveBeenCalled();
    const userSetCall = tx.set.mock.calls.find((c) => c[0] === userRef);
    expect(userSetCall?.[1]).toMatchObject({
      signUpProviderId: "kakao",
      providerLinkedAt: {kakao: expect.anything()},
      email: "s1@example.com",
      emailVerified: true,
    });
    expect(usersDocIds(db)).toEqual(["new-uid-pre"]);
  });

  // D-02 · D-03 셋째 행 — 익명 B 에 데이터가 있어도 기존 identity 면 기존
  // 계정으로 로그인한다. transaction 안 users read(옛 R12) 는 0 이다.
  // callerUserExists: true 는 그 read 가 되살아나면 잡히도록 둔다(변이 M2).
  // eslint-disable-next-line max-len
  it("T-36.1-S2: 익명(데이터 있음) + 기존 identity → 기존 uid 로그인 · R12 read 0", async () => {
    const {db, tx, userRef} = makeDb({
      preExists: true,
      preData: {firebaseUid: "existing-A"},
      txExists: true,
      txData: {firebaseUid: "existing-A"},
      callerUserExists: true,
    });
    const res = await resolveIdentity(db, {
      provider: "naver",
      providerUserId: "n-s2",
      callerUid: "anon-B",
      callerIsAnonymous: true,
    });
    expect(res).toMatchObject({
      uid: "existing-A",
      isNewUser: false,
      conflictKind: null,
    });
    expect(tx.get.mock.calls.filter((c) => c[0] === userRef)).toHaveLength(0);
  });

  // D-02 · D-03 넷째 행 — 익명 재로그인은 IdP 이메일이 다른 계정 것이어도
  // 매핑 계정으로 로그인한다. 이메일 블록(getUserByEmail)에 닿지 않는다.
  // eslint-disable-next-line max-len
  it("T-36.1-S3: 익명 + 기존 identity(X) + IdP 이메일이 Y(native) 소유 → X 로그인 · getUserByEmail 0", async () => {
    mockGetUserByEmail.mockResolvedValue({
      uid: "Y",
      providerData: [{providerId: "apple.com"}],
    });
    const {db} = makeDb({
      preExists: true,
      preData: {firebaseUid: "X-indexed"},
      txExists: true,
      txData: {firebaseUid: "X-indexed"},
      callerUserExists: false,
    });
    const res = await resolveIdentity(db, {
      provider: "naver",
      providerUserId: "n-s3",
      callerUid: "anon-s3",
      callerIsAnonymous: true,
      userInfo: {email: "dup@example.com", emailVerified: true},
    });
    expect(res).toMatchObject({uid: "X-indexed", conflictKind: null});
    expect(mockGetUserByEmail).not.toHaveBeenCalled();
  });

  // D-13 · D-03 다섯째 행 — 익명 첫 가입 이메일 충돌은 미인증 호출과 같게
  // 사전 createUser 의 Admin 오류 code 로 잡아 email_in_use 로 끝난다.
  // eslint-disable-next-line max-len
  it("T-36.1-S4: 익명 + 미등록 + 이메일 native 소유 → createUser email-already-exists → email_in_use google", async () => {
    mockCreateUser.mockRejectedValueOnce(
      Object.assign(new Error("x"), {code: "auth/email-already-exists"}),
    );
    mockGetUserByEmail.mockResolvedValue({
      uid: "G",
      providerData: [{providerId: "google.com"}],
    });
    const {db, tx} = makeDb({preExists: false, txExists: false});
    const res = await resolveIdentity(db, {
      provider: "kakao",
      providerUserId: "k-s4",
      callerUid: "anon-s4",
      callerIsAnonymous: true,
      userInfo: {email: "dup@example.com", emailVerified: true},
    });
    expect(res).toMatchObject({
      conflictKind: "email_in_use",
      existingProvider: "google",
    });
    expect(mockCreateUser).toHaveBeenCalledTimes(1);
    expect(tx.set).not.toHaveBeenCalled();
  });

  // eslint-disable-next-line max-len
  it("T-36.1-S5: 익명 + 미등록 + 이메일 소유 계정 수단 미식별 → email_in_use unknown (지금 익명은 통과)", async () => {
    mockCreateUser.mockRejectedValueOnce(
      Object.assign(new Error("x"), {code: "auth/email-already-exists"}),
    );
    mockGetUserByEmail.mockResolvedValue({uid: "Z", providerData: []});
    const {db} = makeDb({
      preExists: false,
      txExists: false,
      reverseDocs: [],
    });
    const res = await resolveIdentity(db, {
      provider: "line",
      providerUserId: "l-s5",
      callerUid: "anon-s5",
      callerIsAnonymous: true,
      userInfo: {email: "dup@example.com", emailVerified: true},
    });
    expect(res).toMatchObject({
      conflictKind: "email_in_use",
      existingProvider: "unknown",
    });
  });

  // eslint-disable-next-line max-len
  it("T-36.1-S6: 익명 + 미등록 + 이메일 소유 CT 계정 → email_in_use 그 slug", async () => {
    mockCreateUser.mockRejectedValueOnce(
      Object.assign(new Error("x"), {code: "auth/email-already-exists"}),
    );
    mockGetUserByEmail.mockResolvedValue({uid: "CT", providerData: []});
    const {db} = makeDb({
      preExists: false,
      txExists: false,
      reverseDocs: [{provider: "naver", providerUserId: "other"}],
    });
    const res = await resolveIdentity(db, {
      provider: "kakao",
      providerUserId: "k-s6",
      callerUid: "anon-s6",
      callerIsAnonymous: true,
      userInfo: {email: "dup@example.com", emailVerified: true},
    });
    expect(res).toMatchObject({
      conflictKind: "email_in_use",
      existingProvider: "naver",
    });
  });

  // GAP 4 — 익명 첫 가입도 토큰 발급 실패면 미리 만든 사용자를 지우고
  // 쓰기 0 으로 CustomTokenIssueError 를 던진다.
  // eslint-disable-next-line max-len
  it("T-36.1-S7: 익명 + 미등록 + 발급 실패 → 미리 만든 사용자 삭제 (GAP 4)", async () => {
    mockCreateUser.mockResolvedValueOnce({uid: "new-uid-pre"});
    const {db, tx} = makeDb({preExists: false, txExists: false});
    await expect(
      resolveIdentity(db, {
        provider: "kakao",
        providerUserId: "k-s7",
        callerUid: "anon-s7",
        callerIsAnonymous: true,
        issueCustomToken: () => Promise.reject(new Error("sign")),
      }),
    ).rejects.toBeInstanceOf(CustomTokenIssueError);
    expect(mockDeleteUser).toHaveBeenCalledWith("new-uid-pre");
    expect(tx.set).not.toHaveBeenCalled();
  });

  // R2 — 익명 첫 가입의 race-loser 도 미리 만든 사용자를 지우고 winner 로
  // 로그인한다. callerUserExists: true 는 users read 가 되살아나면 잡히도록
  // 둔다(변이 M2).
  // eslint-disable-next-line max-len
  it("T-36.1-S8: 익명 + race-loser (tx 시점 다른 uid 매핑) → 미리 만든 사용자 삭제 (R2)", async () => {
    mockCreateUser.mockResolvedValueOnce({uid: "new-uid-pre"});
    const {db} = makeDb({
      preExists: false,
      txExists: true,
      txData: {firebaseUid: "winner"},
      callerUserExists: true,
    });
    const res = await resolveIdentity(db, {
      provider: "kakao",
      providerUserId: "k-s8",
      callerUid: "anon-s8",
      callerIsAnonymous: true,
    });
    expect(res).toMatchObject({uid: "winner", conflictKind: null});
    expect(mockDeleteUser).toHaveBeenCalledWith("new-uid-pre");
  });
});

describe("resolveIdentity 정식 caller 분기 보강 (T-36.1-V2 ~ V4)", () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockCreateUser.mockReset();
    mockDeleteUser.mockReset();
    mockUpdateUser.mockReset();
    mockUpdateUser.mockResolvedValue(undefined);
    mockGetUserByEmail.mockReset();
    mockGetUserByEmail.mockRejectedValue(
      Object.assign(new Error("not found"), {code: "auth/user-not-found"}),
    );
    mockGetUser.mockReset();
    mockGetUser.mockResolvedValue({emailVerified: true, providerData: []});
    warnMock.mockReset();
  });

  /**
   * 정식 caller 의 자기 매핑 문서 (pre · tx 공용).
   *
   * @param {string} uid 정식 caller uid.
   * @param {string} sub 자기 identity sub.
   * @return {Record<string, unknown>} identity_index 문서 데이터.
   */
  const selfDocOf = (uid: string, sub: string): Record<string, unknown> => ({
    firebaseUid: uid,
    provider: "naver",
    providerUserId: sub,
    linkedAt: "MOCK_TIMESTAMP",
    lastSeenAt: "MOCK_TIMESTAMP",
  });

  it(
    // eslint-disable-next-line max-len
    "T-36.1-V2: 정식 caller 자기 매핑 + 이메일 주인이 다른 uid 의 Custom Token 계정(kakao) → email_in_use(kakao) · transaction · 쓰기 없음 · PII 미노출",
    async () => {
      const selfDoc = selfDocOf("formal-v2", "naver-v2");
      mockGetUserByEmail.mockResolvedValueOnce({
        uid: "PII_OWNER_UID_V2",
        providerData: [],
      });
      const {db, whereGet, callOrder, tx} = makeDb({
        preExists: true,
        preData: selfDoc,
        txExists: true,
        txData: selfDoc,
        reverseDocs: [{provider: "kakao", providerUserId: "kakao-v2"}],
      });

      const res = await resolveIdentity(db, {
        provider: "naver",
        providerUserId: "naver-v2",
        callerUid: "formal-v2",
        callerIsAnonymous: false,
        userInfo: {email: "PII_V2_EMAIL@example.com"},
      });

      expect(res).toEqual({
        uid: "",
        isNewUser: false,
        conflictKind: "email_in_use",
        existingProvider: "kakao",
      });
      expect(whereGet).toHaveBeenCalledTimes(1);
      expect(callOrder).not.toContain("runTransaction");
      expect(mockCreateUser).not.toHaveBeenCalled();
      expect(mockUpdateUser).not.toHaveBeenCalled();
      expect(tx.set).not.toHaveBeenCalled();
      expect(tx.update).not.toHaveBeenCalled();

      const logged = serializeLogCalls(warnMock.mock.calls);
      expect(logged).toContain("identity_index_email_collision_custom_token");
      expect(logged).not.toContain("PII_V2_EMAIL@example.com");
      expect(logged).not.toContain("PII_OWNER_UID_V2");
    },
  );

  it(
    // eslint-disable-next-line max-len
    "T-36.1-V3: 정식 caller 재로그인 + IdP 이메일 미인증(emailVerified=false) + 계정도 false → 보상 updateUser 를 부르지 않는다",
    async () => {
      const selfDoc = selfDocOf("formal-v3", "naver-v3");
      mockGetUser.mockResolvedValue({emailVerified: false, providerData: []});
      const {db} = makeDb({
        preExists: true,
        preData: selfDoc,
        txExists: true,
        txData: selfDoc,
      });

      const res = await resolveIdentity(db, {
        provider: "naver",
        providerUserId: "naver-v3",
        callerUid: "formal-v3",
        callerIsAnonymous: false,
        userInfo: {email: "v3@example.com", emailVerified: false},
      });

      expect(res).toMatchObject({uid: "formal-v3", isNewUser: false});
      // 보상 블록에 실제로 들어왔다 (getUser 가 읽혔다).
      expect(mockGetUser).toHaveBeenCalledWith("formal-v3");
      expect(mockUpdateUser).not.toHaveBeenCalled();
    },
  );

  it(
    // eslint-disable-next-line max-len
    "T-36.1-V4: 정식 caller 재로그인 + IdP 이메일 인증됨 + 계정이 이미 emailVerified=true → getUser 1회 · updateUser 없음 (멱등)",
    async () => {
      const selfDoc = selfDocOf("formal-v4", "naver-v4");
      mockGetUser.mockResolvedValue({emailVerified: true, providerData: []});
      const {db} = makeDb({
        preExists: true,
        preData: selfDoc,
        txExists: true,
        txData: selfDoc,
      });

      const res = await resolveIdentity(db, {
        provider: "naver",
        providerUserId: "naver-v4",
        callerUid: "formal-v4",
        callerIsAnonymous: false,
        userInfo: {email: "v4@example.com", emailVerified: true},
      });

      expect(res).toMatchObject({uid: "formal-v4", isNewUser: false});
      expect(mockGetUser).toHaveBeenCalledTimes(1);
      expect(mockUpdateUser).not.toHaveBeenCalled();
    },
  );
});
