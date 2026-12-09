/**
 * 정리 helper 시험 — Phase 37 D-09 · D-10.
 *
 * 탈퇴 callable 과 Auth 삭제 트리거가 함께 부르는 helper 셋을 직접 부른다.
 * db 는 인자로 넘기는 가짜 객체(`buildFakeDb`)이고, Storage 는
 * `firebase-admin/storage` mock 이다. 겹쳐 돌아도 결과가 같도록(멱등) 빈
 * 조회 · 빈 prefix · 404 를 성공으로 끝내는지와 청크 경계를 고정한다.
 *
 *  - T-37-STEP-01: Storage 빈 prefix → done · prefix · force 인자
 *  - T-37-STEP-02: Storage 단일 404 → bucket_missing
 *  - T-37-STEP-03: Storage 전부 404 배열 → already_gone(+수)
 *  - T-37-STEP-04: Storage 404 와 다른 오류가 섞인 배열 → failed
 *  - T-37-STEP-05: Storage 단일 다른 오류 → failed
 *  - T-37-STEP-06: idx 0건 → 트랜잭션 1 · users 만 지움 · 0 반환
 *  - T-37-STEP-07: idx 499건 → 트랜잭션 1 · delete 500
 *  - T-37-STEP-08: idx 500건 → 트랜잭션 2 · users 는 마지막에 1번
 *  - T-37-STEP-09: idx 조회 실패 → reject · 트랜잭션 0
 *  - T-37-STEP-10: fcmTokens 재귀 삭제 대상 ref · 실패면 reject
 *  - T-37-STEP-11: helper 는 logger 를 부르지 않는다
 */
jest.mock("firebase-functions/logger", () => ({
  info: jest.fn(),
  warn: jest.fn(),
  error: jest.fn(),
  debug: jest.fn(),
  log: jest.fn(),
}));

const mockDeleteFiles = jest.fn();

jest.mock("firebase-admin/storage", () => ({
  getStorage: jest.fn(() => ({
    bucket: () => ({
      deleteFiles: (q: unknown) => mockDeleteFiles(q),
    }),
  })),
}));

// eslint-disable-next-line import/first
import type {Firestore} from "firebase-admin/firestore";
// eslint-disable-next-line import/first
import * as logger from "firebase-functions/logger";
// eslint-disable-next-line import/first
import {
  deleteFcmTokens,
  deleteIdentityIndexAndUserDoc,
  deleteUserStoragePrefix,
} from "../../src/auth/account_cleanup_steps";

/** 시험 대상 uid. */
const UID = "uid-S";

/** `users/{uid}` 문서 ref 의 label. */
const USER_LABEL = `users/${UID}`;

/** 가짜 Firestore ref — 경로를 label 로 싣는다. */
type FakeRef = {label: string};

/** `buildFakeDb` 의 반환 — db 와 호출 기록. */
type FakeDb = {
  /** helper 에 넘길 db. */
  db: Firestore;
  /** 트랜잭션마다 `tx.delete` 로 받은 ref label 목록. */
  txDeletes: string[][];
  /** `recursiveDelete` 가 받은 ref label 목록. */
  recursiveDeleteLabels: string[];
  /** `where().get()` mock — 호출 수 = 조회 수 · reject 주입용. */
  whereGet: jest.Mock;
  /** `recursiveDelete` mock — reject 주입용. */
  recursiveDelete: jest.Mock;
};

/**
 * helper 시험용 가짜 Firestore 를 만든다.
 *
 * `collection(name).doc(id)` 는 `name/id` label 을 가진 ref,
 * `where().get()` 은 [idxDocIds] 를 문서로 돌려주고, `runTransaction` 은
 * 호출마다 `tx.delete` label 을 따로 모은다.
 *
 * @param {Array<string>} idxDocIds 조회가 돌려줄 identity_index 문서 id.
 * @return {FakeDb} db 와 호출 기록.
 */
function buildFakeDb(idxDocIds: string[]): FakeDb {
  const txDeletes: string[][] = [];
  const recursiveDeleteLabels: string[] = [];
  const whereGet = jest.fn().mockResolvedValue({
    docs: idxDocIds.map((id) => ({id})),
  });
  const recursiveDelete = jest.fn().mockResolvedValue(undefined);
  const db = {
    collection: (name: string) => ({
      doc: (id: string) => ({
        label: `${name}/${id}`,
        collection: (sub: string) => ({label: `${name}/${id}/${sub}`}),
      }),
      where: () => ({get: () => whereGet()}),
    }),
    runTransaction: async (
      fn: (tx: {delete: (ref: FakeRef) => void}) => Promise<unknown>,
    ) => {
      const labels: string[] = [];
      txDeletes.push(labels);
      return fn({delete: (ref) => labels.push(ref.label)});
    },
    recursiveDelete: (ref: FakeRef) => {
      recursiveDeleteLabels.push(ref.label);
      return recursiveDelete(ref);
    },
  };
  return {
    db: db as unknown as Firestore,
    txDeletes,
    recursiveDeleteLabels,
    whereGet,
    recursiveDelete,
  };
}

/**
 * Storage 오류 하나를 만든다 (`code` 는 HTTP 상태 숫자).
 *
 * @param {number} code HTTP 상태.
 * @return {Error} code 를 가진 오류.
 */
function storageError(code: number): Error {
  return Object.assign(new Error("x"), {code});
}

/**
 * 문서 id [count] 개를 만든다.
 *
 * @param {number} count 개수.
 * @return {Array<string>} 문서 id 목록.
 */
function buildIdxIds(count: number): string[] {
  return Array.from({length: count}, (_, i) => `naver:id-${i}`);
}

/**
 * label 목록에서 `users/{uid}` 의 수를 센다.
 *
 * @param {Array<string>} labels label 목록.
 * @return {number} 수.
 */
function countUserLabel(labels: string[]): number {
  return labels.filter((l) => l === USER_LABEL).length;
}

beforeEach(() => {
  jest.clearAllMocks();
  mockDeleteFiles.mockResolvedValue(undefined);
});

it("T-37-STEP-01: Storage 빈 prefix 는 done · prefix 끝 슬래시 · force", async () => {
  await expect(deleteUserStoragePrefix(UID)).resolves.toEqual({
    status: "done",
  });
  expect(mockDeleteFiles).toHaveBeenCalledTimes(1);
  expect(mockDeleteFiles).toHaveBeenCalledWith({
    prefix: "users/uid-S/",
    force: true,
  });
});

it("T-37-STEP-02: Storage 단일 404 는 bucket_missing", async () => {
  mockDeleteFiles.mockRejectedValueOnce(storageError(404));
  await expect(deleteUserStoragePrefix(UID)).resolves.toEqual({
    status: "bucket_missing",
  });
});

it("T-37-STEP-03: Storage 전부 404 인 배열은 already_gone 과 수", async () => {
  mockDeleteFiles.mockRejectedValueOnce([
    storageError(404),
    storageError(404),
  ]);
  await expect(deleteUserStoragePrefix(UID)).resolves.toEqual({
    status: "already_gone",
    failedCount: 2,
  });
});

// eslint-disable-next-line max-len
it("T-37-STEP-04: Storage 404 와 다른 오류가 섞인 배열은 failed · 404 아닌 첫 code", async () => {
  mockDeleteFiles.mockRejectedValueOnce([
    storageError(404),
    storageError(503),
  ]);
  await expect(deleteUserStoragePrefix(UID)).resolves.toEqual({
    status: "failed",
    code: "503",
    failedCount: 2,
  });
});

it("T-37-STEP-05: Storage 단일 다른 오류는 failed · 수 1", async () => {
  mockDeleteFiles.mockRejectedValueOnce(storageError(403));
  await expect(deleteUserStoragePrefix(UID)).resolves.toEqual({
    status: "failed",
    code: "403",
    failedCount: 1,
  });
});

// eslint-disable-next-line max-len
it("T-37-STEP-06: idx 0건이면 트랜잭션 1 안에서 users 만 지우고 0 을 돌려준다", async () => {
  const fake = buildFakeDb([]);
  await expect(deleteIdentityIndexAndUserDoc(fake.db, UID)).resolves.toBe(0);
  expect(fake.whereGet).toHaveBeenCalledTimes(1);
  expect(fake.txDeletes).toEqual([[USER_LABEL]]);
});

// eslint-disable-next-line max-len
it("T-37-STEP-07: idx 499건이면 트랜잭션 1 · delete 500(idx 499 + users)", async () => {
  const fake = buildFakeDb(buildIdxIds(499));
  await expect(deleteIdentityIndexAndUserDoc(fake.db, UID)).resolves.toBe(
    499,
  );
  expect(fake.txDeletes).toHaveLength(1);
  expect(fake.txDeletes[0]).toHaveLength(500);
  expect(countUserLabel(fake.txDeletes[0])).toBe(1);
  expect(fake.txDeletes[0][499]).toBe(USER_LABEL);
});

// eslint-disable-next-line max-len
it("T-37-STEP-08: idx 500건이면 트랜잭션 2 · users 는 마지막 트랜잭션에서 1번", async () => {
  const ids = buildIdxIds(500);
  const fake = buildFakeDb(ids);
  await expect(deleteIdentityIndexAndUserDoc(fake.db, UID)).resolves.toBe(
    500,
  );
  expect(fake.txDeletes).toHaveLength(2);
  expect(fake.txDeletes[0]).toHaveLength(499);
  expect(countUserLabel(fake.txDeletes[0])).toBe(0);
  expect(fake.txDeletes[1]).toHaveLength(2);
  expect(fake.txDeletes[1][0].endsWith(`/${ids[499]}`)).toBe(true);
  expect(fake.txDeletes[1][1]).toBe(USER_LABEL);
  expect(countUserLabel(fake.txDeletes.flat())).toBe(1);
});

it("T-37-STEP-09: idx 조회가 실패하면 같은 오류로 reject · 트랜잭션 0", async () => {
  const fake = buildFakeDb(buildIdxIds(1));
  const err = Object.assign(new Error("x"), {code: 14});
  fake.whereGet.mockRejectedValueOnce(err);
  await expect(deleteIdentityIndexAndUserDoc(fake.db, UID)).rejects.toBe(
    err,
  );
  expect(fake.txDeletes).toHaveLength(0);
});

// eslint-disable-next-line max-len
it("T-37-STEP-10: fcmTokens 는 users/{uid}/fcmTokens 를 한 번 재귀 삭제 · 실패면 reject", async () => {
  const fake = buildFakeDb([]);
  await expect(deleteFcmTokens(fake.db, UID)).resolves.toBeUndefined();
  expect(fake.recursiveDelete).toHaveBeenCalledTimes(1);
  expect(fake.recursiveDeleteLabels).toEqual([`${USER_LABEL}/fcmTokens`]);

  const err = Object.assign(new Error("x"), {code: 14});
  fake.recursiveDelete.mockRejectedValueOnce(err);
  await expect(deleteFcmTokens(fake.db, UID)).rejects.toBe(err);
});

// eslint-disable-next-line max-len
it("T-37-STEP-11: helper 셋은 성공 · 실패 어느 쪽에서도 logger 를 부르지 않는다", async () => {
  const fake = buildFakeDb(buildIdxIds(2));
  await deleteUserStoragePrefix(UID);
  await deleteIdentityIndexAndUserDoc(fake.db, UID);
  await deleteFcmTokens(fake.db, UID);

  mockDeleteFiles.mockRejectedValueOnce(storageError(404));
  await deleteUserStoragePrefix(UID);
  mockDeleteFiles.mockRejectedValueOnce([storageError(404)]);
  await deleteUserStoragePrefix(UID);
  mockDeleteFiles.mockRejectedValueOnce(storageError(503));
  await deleteUserStoragePrefix(UID);
  const err = Object.assign(new Error("x"), {code: 14});
  fake.whereGet.mockRejectedValueOnce(err);
  await expect(deleteIdentityIndexAndUserDoc(fake.db, UID)).rejects.toBe(
    err,
  );
  fake.recursiveDelete.mockRejectedValueOnce(err);
  await expect(deleteFcmTokens(fake.db, UID)).rejects.toBe(err);

  for (const level of ["info", "warn", "error", "debug", "log"] as const) {
    expect(logger[level] as unknown as jest.Mock).not.toHaveBeenCalled();
  }
});

// 머리 목록 뒤에 더한 시험:
//
//  - T-37-STEP-12: identity_index 조회는 firebaseUid == uid 한 가지뿐이고
//    지우는 대상은 그 문서들과 users/{uid} 뿐

/** G1 가짜 db 의 조회 · 삭제 기록. */
type QueryRecordingDb = {
  /** helper 에 넘길 db. */
  db: Firestore;
  /** `where(field, op, value)` 호출을 `[컬렉션, field, op, value]` 로 기록. */
  queries: unknown[][];
  /** `tx.delete` 로 받은 ref label 전부. */
  deleted: string[];
};

/**
 * `where` 인자를 버리지 않고 기록하는 가짜 Firestore 를 만든다.
 *
 * @param {Array<string>} idxDocIds 조회가 돌려줄 identity_index 문서 id.
 * @return {QueryRecordingDb} db 와 호출 기록.
 */
function buildQueryRecordingDb(idxDocIds: string[]): QueryRecordingDb {
  const queries: unknown[][] = [];
  const deleted: string[] = [];
  const db = {
    collection: (name: string) => ({
      doc: (id: string) => ({label: `${name}/${id}`}),
      where: (field: unknown, op: unknown, value: unknown) => {
        queries.push([name, field, op, value]);
        return {
          get: async () => ({docs: idxDocIds.map((id) => ({id}))}),
        };
      },
    }),
    runTransaction: async (
      fn: (tx: {delete: (ref: FakeRef) => void}) => Promise<unknown>,
    ) => fn({delete: (ref) => deleted.push(ref.label)}),
  };
  return {db: db as unknown as Firestore, queries, deleted};
}

// eslint-disable-next-line max-len
it("T-37-STEP-12: identity_index 조회는 firebaseUid == uid 한 가지뿐이고 지우는 대상은 그 문서들과 users/{uid} 뿐이다", async () => {
  const ids = ["naver:a", "kakao:b"];
  const fake = buildQueryRecordingDb(ids);
  await deleteIdentityIndexAndUserDoc(fake.db, UID);
  // 조회 인자 전부(컬렉션 · 필드 · 연산자 · 값)가 정확히 같아야 한다.
  expect(fake.queries).toEqual([["identity_index", "firebaseUid", "==", UID]]);
  // 삭제 label 은 컬렉션 이름까지 정확해야 한다(users 로 새면 안 된다).
  expect(fake.deleted).toEqual([
    "identity_index/naver:a",
    "identity_index/kakao:b",
    USER_LABEL,
  ]);
});
