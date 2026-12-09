/**
 * 1세대 Auth 삭제 트리거 시험(Phase 37 · D-03 · D-07 · D-08 · D-16).
 *
 * `cleanupDeletedAccountHandler` 는 삭제 이벤트의 UserRecord 로 회원탈퇴
 * callable 과 같은 다섯 가지를 지운다. Firestore · Storage 는 jest mock 이고,
 * 호출 순서는 `callOrder` 한 축에 기록한다.
 *
 *  - T-37-TRG-01: D-08 순서(identity_index + users → Storage → fcmTokens →
 *    uid 축 counter) · uid 축 counter 수 · 요약 로그 판별 값(D-03)
 *  - T-37-TRG-02: wrap 한 v1 트리거가 handler 를 부른다 · metadata 가 없으면
 *    나이 값이 null
 *  - T-37-TRG-03: 첫 단계 실패여도 나머지가 돈다 · throw 없음 · orphan error
 *    로그 payload · 요약 「(partial)」(D-07)
 *  - T-37-TRG-04: Storage(404 아님) 실패 → orphan error · 다음 단계 그대로
 *  - T-37-TRG-05: Storage 404(단일 · 전부) → warn 뒤 partial 아님 · warn
 *    payload status 로 bucket_missing · already_gone(failedCount) 을 가른다
 *  - T-37-TRG-06: fcmTokens 실패 → orphan error · uid 축 counter 단계가 돈다
 *  - T-37-TRG-07: uid 축 counter 실패 → orphan error · partial
 *  - T-37-TRG-08: 네 단계 모두 실패 → resolve · error 4 · failedCount 4 ·
 *    failedSteps 에 실패한 단계 이름이 순서대로
 *  - T-37-TRG-09: 판별 값 양방향 — 이메일 있음 · 빈 문자열 · null(D-03)
 *  - T-37-TRG-10: logger 직렬화 글에 이메일 · provider uid · 문서 id · 경로
 *    0번 · 요약 키 아홉(logger PII 규약)
 *  - T-37-TRG-11: 로그 이벤트가 트리거 여섯뿐 · callable 이벤트 0(D-03)
 *  - T-37-TRG-12: metadata 시각을 읽을 수 없으면 나이가 null
 *  - T-37-EP-01: `__endpoint` — 1세대 · 리전 · 삭제 이벤트 · 재시도 없음 ·
 *    자원 상한 · 실행 계정 지정 없음(D-07 · D-16)
 */
jest.mock("firebase-functions/logger", () => ({
  info: jest.fn(),
  warn: jest.fn(),
  error: jest.fn(),
  debug: jest.fn(),
  log: jest.fn(),
}));

const callOrder: string[] = [];
const mockWhereGet = jest.fn();
const mockRecursiveDelete = jest.fn();
const mockBatchDelete = jest.fn();
const mockBatchCommit = jest.fn();
const mockDeleteFiles = jest.fn();
const mockTxDelete = jest.fn();

jest.mock("firebase-admin/firestore", () => ({
  getFirestore: jest.fn(() => ({
    collection: (name: string) => ({
      doc: (id?: string) => ({
        label: `${name}/${id ?? "?"}`,
        collection: (sub: string) => ({label: `${name}/${id ?? "?"}/${sub}`}),
      }),
      where: () => ({
        get: () => {
          callOrder.push(`where:${name}:get`);
          return mockWhereGet();
        },
      }),
    }),
    runTransaction: async (fn: (t: unknown) => Promise<unknown>) => {
      callOrder.push("runTransaction");
      return fn({delete: (ref: unknown) => mockTxDelete(ref)});
    },
    recursiveDelete: (ref: unknown) => {
      callOrder.push("recursiveDelete");
      return mockRecursiveDelete(ref);
    },
    batch: () => ({
      // uid 축 counter 삭제 대상 ref 를 기록한다(T-37-TRG-01).
      delete: (ref: unknown) => {
        mockBatchDelete(ref);
      },
      commit: async () => {
        callOrder.push("batch.commit");
        return mockBatchCommit();
      },
    }),
  })),
}));

jest.mock("firebase-admin/storage", () => ({
  getStorage: jest.fn(() => ({
    bucket: () => ({
      deleteFiles: (q: unknown) => {
        callOrder.push("storage.deleteFiles");
        return mockDeleteFiles(q);
      },
    }),
  })),
}));

// eslint-disable-next-line import/first
import {inspect} from "node:util";
// eslint-disable-next-line import/first
import type {UserRecord} from "firebase-admin/auth";
// eslint-disable-next-line import/first
import * as logger from "firebase-functions/logger";
// eslint-disable-next-line import/first
import functionsTest from "firebase-functions-test";
// eslint-disable-next-line import/first
import {
  cleanupDeletedAccount,
  cleanupDeletedAccountHandler,
} from "../../src/auth/cleanup_deleted_account";
// eslint-disable-next-line import/first
import {UID_RATE_LIMIT_DOC_PREFIXES} from "../../src/shared/rate_limit";
// eslint-disable-next-line import/first
import {REGION} from "../../src/shared/region";

const testEnv = functionsTest();
afterAll(() => testEnv.cleanup());

const infoMock = logger.info as unknown as jest.Mock;
const errorMock = logger.error as unknown as jest.Mock;
const warnMock = logger.warn as unknown as jest.Mock;

/** 1세대 함수의 배포 설정을 읽기 위한 최소 endpoint 모양. */
type V1EndpointCarrier = {
  __endpoint: {
    platform?: string;
    region?: string[];
    eventTrigger?: {eventType?: string; retry?: boolean};
    availableMemoryMb?: number;
    timeoutSeconds?: number;
    maxInstances?: number;
    serviceAccountEmail?: unknown;
  };
};

/**
 * 시험용 UserRecord 를 만든다.
 *
 * @param {Partial<UserRecord>} over 덮어쓸 필드.
 * @return {UserRecord} 사용자 기록.
 */
function buildUser(over: Partial<UserRecord>): UserRecord {
  return {
    uid: "uid-T",
    email: undefined,
    providerData: [],
    metadata: {
      creationTime: "2026-11-01T00:00:00Z",
      lastSignInTime: "2026-11-08T00:00:00Z",
    },
    ...over,
  } as unknown as UserRecord;
}

beforeEach(() => {
  jest.clearAllMocks();
  callOrder.length = 0;
  mockWhereGet.mockResolvedValue({docs: [{id: "naver:abc"}]});
  mockDeleteFiles.mockResolvedValue(undefined);
  mockRecursiveDelete.mockResolvedValue(undefined);
  mockBatchCommit.mockResolvedValue(undefined);
});

// eslint-disable-next-line max-len
it("T-37-TRG-01: D-08 순서로 다섯 가지를 지우고 요약 로그에 판별 값을 남긴다", async () => {
  await cleanupDeletedAccountHandler(
    buildUser({}),
    new Date("2026-12-09T00:00:00Z"),
  );
  expect(callOrder).toEqual([
    "where:identity_index:get",
    "runTransaction",
    "storage.deleteFiles",
    "recursiveDelete",
    "batch.commit",
  ]);
  const batchLabels = mockBatchDelete.mock.calls.map(
    (c) => (c[0] as {label: string}).label,
  );
  expect(batchLabels).toHaveLength(
    Object.values(UID_RATE_LIMIT_DOC_PREFIXES).length,
  );
  expect(batchLabels.every((l) => l.endsWith("uid-T"))).toBe(true);
  expect(infoMock).toHaveBeenCalledTimes(1);
  expect(infoMock).toHaveBeenCalledWith("Deleted account cleaned", {
    event: "cleanup_deleted_account_done",
    uid: "uid-T",
    hasEmail: false,
    providerCount: 0,
    identityCount: 1,
    failedCount: 0,
    failedSteps: [],
    createdDaysAgo: 38,
    lastSignInDaysAgo: 31,
  });
});

// eslint-disable-next-line max-len
it("T-37-TRG-02: wrap 한 v1 트리거도 handler 를 부르고 metadata 가 없으면 나이가 null", async () => {
  const wrapped = testEnv.wrap(cleanupDeletedAccount);
  await wrapped(buildUser({metadata: undefined}));
  expect(infoMock).toHaveBeenCalledTimes(1);
  const payload = infoMock.mock.calls[0][1] as Record<string, unknown>;
  expect(payload.event).toBe("cleanup_deleted_account_done");
  expect(payload.createdDaysAgo).toBeNull();
  expect(payload.lastSignInDaysAgo).toBeNull();
});

// eslint-disable-next-line max-len
it("T-37-TRG-03: 첫 단계가 실패해도 나머지 단계가 돌고 throw 없이 (partial) 로 끝난다", async () => {
  mockWhereGet.mockRejectedValue(
    Object.assign(new Error("x"), {code: 7}),
  );
  await expect(
    cleanupDeletedAccountHandler(buildUser({}), new Date()),
  ).resolves.toBeUndefined();
  expect(callOrder).toEqual([
    "where:identity_index:get",
    "storage.deleteFiles",
    "recursiveDelete",
    "batch.commit",
  ]);
  expect(errorMock).toHaveBeenCalledTimes(1);
  expect(errorMock).toHaveBeenCalledWith(expect.any(String), {
    event: "cleanup_deleted_account_firestore_orphan",
    uid: "uid-T",
    code: "7",
  });
  expect(infoMock).toHaveBeenCalledTimes(1);
  expect(infoMock.mock.calls[0][0]).toBe("Deleted account cleaned (partial)");
  const payload = infoMock.mock.calls[0][1] as Record<string, unknown>;
  expect(payload.failedCount).toBe(1);
  expect(payload.identityCount).toBe(0);
});

// eslint-disable-next-line max-len
it("T-37-EP-01: 1세대 · 리전 · 삭제 이벤트 · 재시도 없음 · 자원 상한 · 실행 계정 지정 없음", () => {
  const ep = (cleanupDeletedAccount as unknown as V1EndpointCarrier)
    .__endpoint;
  expect(ep.platform).toBe("gcfv1");
  expect(ep.region).toEqual([REGION]);
  expect(ep.eventTrigger?.eventType).toBe(
    "providers/firebase.auth/eventTypes/user.delete",
  );
  expect(ep.eventTrigger?.retry).toBe(false);
  expect(ep.availableMemoryMb).toBe(256);
  expect(ep.timeoutSeconds).toBe(30);
  expect(ep.maxInstances).toBe(10);
  // 지정하지 않은 옵션은 `ResetValue` 객체로 남고 배포 manifest 직렬화에서
  // null 이 된다 — 배포 도구가 읽는 꼴(JSON)로 비교한다.
  const serviceAccount: unknown = JSON.parse(
    JSON.stringify(ep.serviceAccountEmail ?? null),
  );
  expect(serviceAccount).toBeNull();
});

/** D-08 순서로 다섯 가지를 모두 부른 호출 순서(T-37-TRG-01 과 같다). */
const FULL_ORDER = [
  "where:identity_index:get",
  "runTransaction",
  "storage.deleteFiles",
  "recursiveDelete",
  "batch.commit",
];

/** 트리거가 남기는 로그 이벤트 여섯(D-03 판별 꼴 · callable 과 다름). */
const TRIGGER_EVENTS = [
  "cleanup_deleted_account_done",
  "cleanup_deleted_account_firestore_orphan",
  "cleanup_deleted_account_storage_orphan",
  "cleanup_deleted_account_storage_not_found",
  "cleanup_deleted_account_fcm_tokens_orphan",
  "cleanup_deleted_account_rate_limits_orphan",
];

/**
 * code 를 가진 오류 하나를 만든다.
 *
 * @param {number} code 숫자 code(Storage HTTP 상태 · gRPC status).
 * @param {string} message 오류 message.
 * @return {Error} code 를 가진 오류.
 */
function codedError(code: number, message = "x"): Error {
  return Object.assign(new Error(message), {code});
}

/**
 * 한 시험 안에서 실행을 나눌 때 mock 기록과 호출 순서를 비운다.
 * (구현 · 기본 resolve 값은 그대로 남는다.)
 */
function clearRun(): void {
  jest.clearAllMocks();
  callOrder.length = 0;
}

/**
 * 네 단계가 모두 [err] 로 실패하도록 한 번씩 주입한다.
 *
 * @param {Error} err 주입할 오류.
 */
function failAllSteps(err: Error): void {
  mockWhereGet.mockRejectedValueOnce(err);
  mockDeleteFiles.mockRejectedValueOnce(err);
  mockRecursiveDelete.mockRejectedValueOnce(err);
  mockBatchCommit.mockRejectedValueOnce(err);
}

/**
 * logger 다섯 mock 의 모든 호출에서 payload `event` 를 모은다.
 *
 * @return {Array<string>} 이벤트 이름 목록(호출 순서 무관).
 */
function collectLoggedEvents(): string[] {
  const levels = ["info", "warn", "error", "debug", "log"] as const;
  return levels.flatMap((level) =>
    (logger[level] as unknown as jest.Mock).mock.calls.map(
      (c) => (c[1] as {event?: unknown} | undefined)?.event,
    ),
  ).filter((e): e is string => typeof e === "string");
}

// eslint-disable-next-line max-len
it("T-37-TRG-04: Storage 가 404 아닌 오류로 실패해도 다음 단계가 돌고 orphan error 를 남긴다", async () => {
  mockDeleteFiles.mockRejectedValueOnce(codedError(503));
  await expect(
    cleanupDeletedAccountHandler(buildUser({}), new Date()),
  ).resolves.toBeUndefined();
  expect(callOrder).toEqual(FULL_ORDER);
  expect(errorMock).toHaveBeenCalledTimes(1);
  expect(errorMock).toHaveBeenCalledWith(expect.any(String), {
    event: "cleanup_deleted_account_storage_orphan",
    uid: "uid-T",
    code: "503",
    failedCount: 1,
  });
  expect(warnMock).not.toHaveBeenCalled();
  expect(infoMock).toHaveBeenCalledTimes(1);
  expect(infoMock.mock.calls[0][0]).toBe("Deleted account cleaned (partial)");
  const payload = infoMock.mock.calls[0][1] as Record<string, unknown>;
  expect(payload.failedCount).toBe(1);
});

// eslint-disable-next-line max-len
it("T-37-TRG-05: Storage 404(단일 · 전부 404 배열)는 warn 뒤 partial 이 아니고 status 로 둘을 가른다", async () => {
  // 단일 404 = 기본 버킷 없음(failedCount 없음), 전부 404 배열 = 이미 지워짐
  // (failedCount = 배열 길이).
  const notFoundCases: Array<{
    rejection: unknown;
    payload: Record<string, unknown>;
  }> = [
    {
      rejection: codedError(404),
      payload: {
        event: "cleanup_deleted_account_storage_not_found",
        uid: "uid-T",
        status: "bucket_missing",
      },
    },
    {
      rejection: [codedError(404), codedError(404)],
      payload: {
        event: "cleanup_deleted_account_storage_not_found",
        uid: "uid-T",
        status: "already_gone",
        failedCount: 2,
      },
    },
  ];
  for (const {rejection, payload: expected} of notFoundCases) {
    clearRun();
    mockDeleteFiles.mockRejectedValueOnce(rejection);
    await expect(
      cleanupDeletedAccountHandler(buildUser({}), new Date()),
    ).resolves.toBeUndefined();
    expect(callOrder).toEqual(FULL_ORDER);
    expect(warnMock).toHaveBeenCalledTimes(1);
    expect(warnMock).toHaveBeenCalledWith(expect.any(String), expected);
    // 키 집합까지 고정한다 — bucket_missing 에 failedCount 가 붙지 않는다.
    expect(
      Object.keys(warnMock.mock.calls[0][1] as Record<string, unknown>).sort(),
    ).toEqual(Object.keys(expected).sort());
    expect(errorMock).not.toHaveBeenCalled();
    expect(infoMock).toHaveBeenCalledTimes(1);
    expect(infoMock.mock.calls[0][0]).toBe("Deleted account cleaned");
    const payload = infoMock.mock.calls[0][1] as Record<string, unknown>;
    expect(payload.failedCount).toBe(0);
  }
});

// eslint-disable-next-line max-len
it("T-37-TRG-06: fcmTokens 가 실패해도 uid 축 counter 단계가 그 뒤에 한 번 돈다", async () => {
  mockRecursiveDelete.mockRejectedValueOnce(codedError(14));
  await expect(
    cleanupDeletedAccountHandler(buildUser({}), new Date()),
  ).resolves.toBeUndefined();
  expect(callOrder).toEqual(FULL_ORDER);
  expect(callOrder.filter((c) => c === "batch.commit")).toHaveLength(1);
  expect(errorMock).toHaveBeenCalledTimes(1);
  expect(errorMock).toHaveBeenCalledWith(expect.any(String), {
    event: "cleanup_deleted_account_fcm_tokens_orphan",
    uid: "uid-T",
    code: "14",
  });
  expect(infoMock.mock.calls[0][0]).toBe("Deleted account cleaned (partial)");
  const payload = infoMock.mock.calls[0][1] as Record<string, unknown>;
  expect(payload.failedCount).toBe(1);
});

// eslint-disable-next-line max-len
it("T-37-TRG-07: uid 축 counter 삭제가 실패하면 orphan error 를 남기고 (partial)", async () => {
  mockBatchCommit.mockRejectedValueOnce(codedError(4));
  await expect(
    cleanupDeletedAccountHandler(buildUser({}), new Date()),
  ).resolves.toBeUndefined();
  expect(callOrder).toEqual(FULL_ORDER);
  expect(errorMock).toHaveBeenCalledTimes(1);
  expect(errorMock).toHaveBeenCalledWith(expect.any(String), {
    event: "cleanup_deleted_account_rate_limits_orphan",
    uid: "uid-T",
    code: "4",
  });
  expect(infoMock.mock.calls[0][0]).toBe("Deleted account cleaned (partial)");
  const payload = infoMock.mock.calls[0][1] as Record<string, unknown>;
  expect(payload.failedCount).toBe(1);
});

// eslint-disable-next-line max-len
it("T-37-TRG-08: 네 단계가 모두 실패해도 resolve 하고 error 4 · failedCount 4", async () => {
  failAllSteps(codedError(13));
  await expect(
    cleanupDeletedAccountHandler(buildUser({}), new Date()),
  ).resolves.toBeUndefined();
  expect(callOrder).toEqual([
    "where:identity_index:get",
    "storage.deleteFiles",
    "recursiveDelete",
    "batch.commit",
  ]);
  expect(errorMock).toHaveBeenCalledTimes(4);
  expect(infoMock).toHaveBeenCalledTimes(1);
  expect(infoMock.mock.calls[0][0]).toBe("Deleted account cleaned (partial)");
  const payload = infoMock.mock.calls[0][1] as Record<string, unknown>;
  expect(payload.failedCount).toBe(4);
  expect(payload.failedSteps).toEqual([
    "identity_index",
    "storage",
    "fcm_tokens",
    "uid_rate_limit_docs",
  ]);
  expect(payload.identityCount).toBe(0);
});

// eslint-disable-next-line max-len
it("T-37-TRG-09: 판별 값 — 이메일 있음 · 수단 2 · idx 2 는 true · 2 · 2, 빈 문자열 · null 은 false", async () => {
  mockWhereGet.mockResolvedValueOnce({
    docs: [{id: "google:one"}, {id: "apple:two"}],
  });
  await cleanupDeletedAccountHandler(
    buildUser({
      email: "someone@example.com",
      providerData: [
        {providerId: "google.com"},
        {providerId: "apple.com"},
      ] as unknown as UserRecord["providerData"],
    }),
    new Date(),
  );
  expect(infoMock).toHaveBeenCalledTimes(1);
  const withEmail = infoMock.mock.calls[0][1] as Record<string, unknown>;
  expect(withEmail.hasEmail).toBe(true);
  expect(withEmail.providerCount).toBe(2);
  expect(withEmail.identityCount).toBe(2);

  const emptyEmails: unknown[] = ["", null];
  for (const email of emptyEmails) {
    clearRun();
    await cleanupDeletedAccountHandler(
      buildUser({email: email as string}),
      new Date(),
    );
    expect(infoMock).toHaveBeenCalledTimes(1);
    const payload = infoMock.mock.calls[0][1] as Record<string, unknown>;
    expect(payload.hasEmail).toBe(false);
  }
});

// eslint-disable-next-line max-len
it("T-37-TRG-10: logger 직렬화 글에 이메일 · provider uid · 문서 id · 경로가 없고 요약 키가 아홉", async () => {
  const user = buildUser({
    email: "pii-sentinel@example.com",
    providerData: [
      {
        uid: "pii-provider-uid",
        providerId: "google.com",
        email: "pii-sentinel@example.com",
      },
    ] as unknown as UserRecord["providerData"],
  });
  mockWhereGet.mockResolvedValueOnce({docs: [{id: "naver:pii-doc-id"}]});
  await cleanupDeletedAccountHandler(user, new Date());

  const err = codedError(7, "pii-sentinel@example.com");
  failAllSteps(err);
  await cleanupDeletedAccountHandler(user, new Date());

  // 오류 message 는 inspect 직렬화에 실린다 — 단언이 공허하지 않음을 보인다.
  expect(inspect(err, {depth: null})).toContain("pii-sentinel");
  expect(errorMock).toHaveBeenCalledTimes(4);
  expect(infoMock).toHaveBeenCalledTimes(2);

  const text = inspect(
    [infoMock.mock.calls, warnMock.mock.calls, errorMock.mock.calls],
    {depth: null},
  );
  for (const sentinel of [
    "pii-sentinel",
    "pii-provider-uid",
    "pii-doc-id",
    "users/uid-T/",
  ]) {
    expect(text).not.toContain(sentinel);
  }
  for (const call of infoMock.mock.calls) {
    expect(Object.keys(call[1] as Record<string, unknown>).sort()).toEqual([
      "createdDaysAgo",
      "event",
      "failedCount",
      "failedSteps",
      "hasEmail",
      "identityCount",
      "lastSignInDaysAgo",
      "providerCount",
      "uid",
    ]);
  }
});

// eslint-disable-next-line max-len
it("T-37-TRG-11: 성공 · 네 단계 실패 · Storage 404 의 로그 이벤트가 트리거 여섯뿐이다", async () => {
  await cleanupDeletedAccountHandler(buildUser({}), new Date());
  failAllSteps(codedError(13));
  await cleanupDeletedAccountHandler(buildUser({}), new Date());
  mockDeleteFiles.mockRejectedValueOnce(codedError(404));
  await cleanupDeletedAccountHandler(buildUser({}), new Date());

  const events = collectLoggedEvents();
  expect([...new Set(events)].sort()).toEqual([...TRIGGER_EVENTS].sort());
  expect(events.filter((e) => e.startsWith("delete_user_"))).toEqual([]);
});

// eslint-disable-next-line max-len
it("T-37-TRG-12: metadata 시각을 읽을 수 없으면 생성 · 마지막 로그인 나이가 null", async () => {
  await cleanupDeletedAccountHandler(
    buildUser({
      metadata: {
        creationTime: "not-a-date",
        lastSignInTime: "",
      } as unknown as UserRecord["metadata"],
    }),
    new Date("2026-12-09T00:00:00Z"),
  );
  expect(infoMock).toHaveBeenCalledTimes(1);
  const payload = infoMock.mock.calls[0][1] as Record<string, unknown>;
  expect(payload.createdDaysAgo).toBeNull();
  expect(payload.lastSignInDaysAgo).toBeNull();
});

// 머리 목록 뒤에 더한 시험:
//
//  - T-37-TRG-13: 이벤트 uid 를 identity · Storage · fcmTokens 단계에 그대로
//    넘긴다
//  - T-37-TRG-14: 요약 로그 나이는 내림 — 38.75 일 → 38 · 30.25 일 → 30
//  - T-37-TRG-15: wrap 한 트리거는 실제 현재 시각 기준으로 나이를 센다
//  - T-37-TRG-16: Storage 가 [404, 503] 배열로 실패 → orphan error 의
//    failedCount 2 · code 503
//  - T-37-TRG-17: Storage 성공 경로 → warn 0 · storage_not_found 이벤트 없음

/**
 * 호출된 tx.delete 의 ref label 목록.
 *
 * @return {Array<string>} label 목록.
 */
function txDeleteLabels(): string[] {
  return mockTxDelete.mock.calls.map((c) => (c[0] as {label: string}).label);
}

// eslint-disable-next-line max-len
it("T-37-TRG-13: 트리거는 이벤트 uid 를 identity · Storage · fcmTokens 단계에 그대로 넘긴다", async () => {
  await cleanupDeletedAccountHandler(buildUser({}), new Date());
  // identity 단계: 조회된 문서와 users/{이벤트 uid}.
  expect(txDeleteLabels()).toEqual(["identity_index/naver:abc", "users/uid-T"]);
  // Storage 단계: prefix 에 이벤트 uid.
  expect(mockDeleteFiles).toHaveBeenCalledTimes(1);
  expect(mockDeleteFiles).toHaveBeenCalledWith({
    prefix: "users/uid-T/",
    force: true,
  });
  // fcmTokens 단계: users/{이벤트 uid}/fcmTokens.
  expect(mockRecursiveDelete).toHaveBeenCalledTimes(1);
  expect(
    (mockRecursiveDelete.mock.calls[0][0] as {label: string}).label,
  ).toBe("users/uid-T/fcmTokens");
});

// eslint-disable-next-line max-len
it("T-37-TRG-14: 요약 로그 나이는 내림이다 — 38.75 일 → 38 · 30.25 일 → 30 (올림 · 반올림과 구별)", async () => {
  const now = new Date("2026-12-09T00:00:00Z");
  const dayMs = 24 * 60 * 60 * 1000;
  await cleanupDeletedAccountHandler(
    buildUser({
      metadata: {
        creationTime: new Date(now.getTime() - 38.75 * dayMs).toISOString(),
        lastSignInTime: new Date(now.getTime() - 30.25 * dayMs).toISOString(),
      } as unknown as UserRecord["metadata"],
    }),
    now,
  );
  const payload = infoMock.mock.calls[0][1] as Record<string, unknown>;
  // ceil 은 39 · 31, round 는 39 · 30 이라 두 값이 함께 내림만 통과시킨다.
  expect(payload.createdDaysAgo).toBe(38);
  expect(payload.lastSignInDaysAgo).toBe(30);
});

// eslint-disable-next-line max-len
it("T-37-TRG-15: wrap 한 트리거는 실제 현재 시각 기준으로 나이를 센다 — 3.5 일 → 3 · 1.25 일 → 1", async () => {
  const nowMs = Date.now();
  const dayMs = 24 * 60 * 60 * 1000;
  const wrapped = testEnv.wrap(cleanupDeletedAccount);
  await wrapped(buildUser({
    metadata: {
      creationTime: new Date(nowMs - 3.5 * dayMs).toISOString(),
      lastSignInTime: new Date(nowMs - 1.25 * dayMs).toISOString(),
    } as unknown as UserRecord["metadata"],
  }));
  const payload = infoMock.mock.calls[0][1] as Record<string, unknown>;
  // 기준 시각이 1970 이면 음수가 된다 — 정수 경계에서 0.25 일 이상 떨어져 있다.
  expect(payload.createdDaysAgo).toBe(3);
  expect(payload.lastSignInDaysAgo).toBe(1);
});

// eslint-disable-next-line max-len
it("T-37-TRG-16: Storage 가 [404, 503] 배열로 실패하면 orphan error 의 failedCount 는 2 · code 는 503", async () => {
  mockDeleteFiles.mockRejectedValueOnce([codedError(404), codedError(503)]);
  await cleanupDeletedAccountHandler(buildUser({}), new Date());
  const storageErrors = errorMock.mock.calls.filter(
    (c) =>
      (c[1] as Record<string, unknown>).event ===
      "cleanup_deleted_account_storage_orphan",
  );
  expect(storageErrors).toHaveLength(1);
  const payload = storageErrors[0][1] as Record<string, unknown>;
  expect(payload.failedCount).toBe(2);
  expect(payload.code).toBe("503");
  expect(payload.uid).toBe("uid-T");
  // 실패 분기는 not_found warn 을 함께 남기지 않는다.
  expect(warnMock).not.toHaveBeenCalled();
});

// eslint-disable-next-line max-len
it("T-37-TRG-17: Storage 성공 경로에서는 warn 이 한 번도 불리지 않고 storage_not_found 이벤트도 없다", async () => {
  await cleanupDeletedAccountHandler(buildUser({}), new Date());
  expect(warnMock).not.toHaveBeenCalled();
  expect(collectLoggedEvents()).not.toContain(
    "cleanup_deleted_account_storage_not_found",
  );
  expect(errorMock).not.toHaveBeenCalled();
});
