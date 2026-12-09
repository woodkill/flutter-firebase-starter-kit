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
