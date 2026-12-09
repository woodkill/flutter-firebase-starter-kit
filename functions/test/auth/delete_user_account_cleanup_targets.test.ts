/**
 * 탈퇴 callable 의 정리 대상 uid · Storage 완료 로그 시험(Phase 37 D-10).
 *
 * 기존 `delete_user_account.test.ts` 는 건드리지 않는 대신 이 파일이
 * 삭제 ref label · Storage prefix · 완료 로그를 정확히 단언한다
 * (`where` 조회 인자는 helper 시험 `T-37-STEP-12` 가 단언한다).
 *
 *  - T-37-DEL-CT-01: identity_index 문서와 users/{callerUid} 를 지운다
 *    (callerUid 가 아닌 uid 로 새지 않는다)
 *  - T-37-DEL-CT-02: Storage 성공 시 info `delete_user_storage_done` + uid
 */
jest.mock("firebase-functions/logger", () => ({
  info: jest.fn(),
  warn: jest.fn(),
  error: jest.fn(),
  debug: jest.fn(),
  log: jest.fn(),
}));

jest.mock("firebase-functions/params", () => ({
  defineSecret: () => ({value: () => "fake-secret"}),
}));

const mockVerifyIdToken = jest.fn();
const mockDeleteUser = jest.fn();
jest.mock("firebase-admin/auth", () => ({
  getAuth: jest.fn(() => ({
    verifyIdToken: mockVerifyIdToken,
    deleteUser: (uid: string) => mockDeleteUser(uid),
  })),
}));

const mockWhereGet = jest.fn();
const mockTxDelete = jest.fn();
jest.mock("firebase-admin/firestore", () => ({
  Firestore: class MockFirestore {},
  getFirestore: jest.fn(() => ({
    collection: (name: string) => ({
      doc: (id?: string) => ({
        label: `${name}/${id ?? "?"}`,
        collection: (sub: string) => ({
          label: `${name}/${id ?? "?"}/${sub}`,
        }),
      }),
      where: () => ({get: () => mockWhereGet()}),
    }),
    runTransaction: async (fn: (t: unknown) => Promise<unknown>) =>
      fn({delete: (ref: unknown) => mockTxDelete(ref)}),
    recursiveDelete: async () => undefined,
    batch: () => ({delete: () => undefined, commit: async () => undefined}),
  })),
  FieldValue: {serverTimestamp: () => "MOCK_TIMESTAMP"},
}));

const mockDeleteFiles = jest.fn();
jest.mock("firebase-admin/storage", () => ({
  getStorage: jest.fn(() => ({
    bucket: () => ({deleteFiles: (q: unknown) => mockDeleteFiles(q)}),
  })),
}));

// eslint-disable-next-line import/first
import functionsTest from "firebase-functions-test";
// eslint-disable-next-line import/first
import * as logger from "firebase-functions/logger";

const testEnv = functionsTest();

// eslint-disable-next-line import/first
import * as myFunctions from "../../src/index";

const infoMock = logger.info as unknown as jest.Mock;

afterAll(() => testEnv.cleanup());

beforeEach(() => {
  jest.clearAllMocks();
  mockVerifyIdToken.mockReset();
  mockDeleteUser.mockReset();
  mockWhereGet.mockReset();
  mockTxDelete.mockReset();
  mockDeleteFiles.mockReset();
  mockDeleteFiles.mockResolvedValue(undefined);
  mockDeleteUser.mockResolvedValue(undefined);
  mockVerifyIdToken.mockResolvedValue({
    uid: "uid-CT",
    auth_time: Math.floor(Date.now() / 1000) - 60,
  });
  mockWhereGet.mockResolvedValue({
    docs: [{id: "naver:abc"}, {id: "kakao:def"}],
  });
});

/**
 * callable 을 wrap 해 한 번 부른다.
 *
 * @return {Promise<unknown>} callable 결과.
 */
async function callDelete(): Promise<unknown> {
  const wrapped = testEnv.wrap(myFunctions.deleteUserAccount);
  return wrapped({
    data: {idToken: "tok"},
    auth: {uid: "uid-CT"},
    app: {appId: "test"},
  } as never);
}

// eslint-disable-next-line max-len
it("T-37-DEL-CT-01: 탈퇴는 identity_index 문서와 users/{callerUid} 를 정확히 지운다", async () => {
  await callDelete();
  const labels = mockTxDelete.mock.calls.map(
    (c) => (c[0] as {label: string}).label,
  );
  expect(labels).toEqual([
    "identity_index/naver:abc",
    "identity_index/kakao:def",
    "users/uid-CT",
  ]);
  expect(mockDeleteFiles).toHaveBeenCalledWith({
    prefix: "users/uid-CT/",
    force: true,
  });
});

// eslint-disable-next-line max-len
it("T-37-DEL-CT-02: Storage 삭제 성공은 info delete_user_storage_done 과 uid 를 남긴다", async () => {
  await callDelete();
  expect(infoMock).toHaveBeenCalledWith("Storage user prefix deleted", {
    event: "delete_user_storage_done",
    uid: "uid-CT",
  });
});
