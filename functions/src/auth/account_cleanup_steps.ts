// Phase 37 — see ROADMAP.md (D-10). 탈퇴 callable 과 Auth 삭제 트리거가 함께
// 부르는 단계별 정리 helper.
//
// helper 는 로그를 남기지 않는다 — 호출부가 자기 이벤트 이름으로 남긴다
// (callable `delete_user_*` · 트리거 `cleanup_deleted_account_*`). 그래야
// 트리거 로그와 callable 로그가 섞이지 않는다(D-03 판별 꼴).
import type {Firestore} from "firebase-admin/firestore";
import {getStorage} from "firebase-admin/storage";

import {fingerprintError} from "../shared/error_fingerprint";

/**
 * Firestore transaction 1건이 수행할 수 있는 write 상한 (WR-09).
 *
 * Firestore 제약은 500 이며, identity_index 문서들 + `users/{uid}` 1건을
 * 함께 지우므로 청크 크기는 여기서 1을 뺀 값을 쓴다.
 */
const MAX_DELETES_PER_TRANSACTION = 500;

/**
 * Cloud Storage 오류가 HTTP 404(대상 없음)인지 판정한다 (Phase 17 리뷰 WR-01).
 *
 * `@google-cloud/storage` 7.x 의 `ApiError` 는 `code` 에 HTTP 상태를
 * **숫자** 로 싣는다 (`nodejs-common/util.js` — `statusCode` 또는 응답 본문
 * `error.code`). 문자열 code(`firebase-admin` 류)와 섞이지 않도록 숫자
 * 404 만 인정한다.
 *
 * @param {unknown} err reject 값 하나.
 * @return {boolean} 404 이면 true.
 */
function isStorageNotFound(err: unknown): boolean {
  if (!(err instanceof Error)) return false;
  return (err as Error & {code?: unknown}).code === 404;
}

/**
 * 문서 ID 배열을 [size] 이하 청크로 나눈다 (입력이 비면 빈 청크 1개).
 *
 * 입력이 비어 있어도 **빈 청크 1개** 를 돌려준다 — 호출부가 identity_index
 * 문서가 하나도 없을 때에도 `users/{uid}` 삭제를 반드시 수행해야 하기
 * 때문이다.
 *
 * @param {Array<string>} docIds 삭제 대상 문서 ID 목록.
 * @param {number} size 청크 최대 크기 (1 이상).
 * @return {Array<Array<string>>} 최소 1개 이상의 청크.
 */
function chunkDocIds(docIds: string[], size: number): string[][] {
  if (docIds.length === 0) return [[]];
  const chunks: string[][] = [];
  for (let i = 0; i < docIds.length; i += size) {
    chunks.push(docIds.slice(i, i + size));
  }
  return chunks;
}

/** Storage prefix 삭제 결과 — 404 두 경우와 실패를 호출부가 가른다. */
export type StorageCleanupResult =
  | {status: "done"}
  | {status: "bucket_missing"}
  | {status: "already_gone"; failedCount: number}
  | {status: "failed"; code: string; failedCount: number};

/**
 * Cloud Storage `users/{uid}/` prefix 아래 객체를 전부 지운다.
 *
 * 단일 404(기본 버킷 없음)는 `bucket_missing`, 전부 404 인 배열(목록 조회 뒤
 * 이미 지워짐)은 `already_gone`, 404 와 다른 오류가 하나라도 섞이면
 * `failed`(대표 code = 404 아닌 첫 항목)다. throw 하지 않는다.
 *
 * @param {string} uid 대상 uid.
 * @return {Promise<StorageCleanupResult>} 결과.
 */
export async function deleteUserStoragePrefix(
  uid: string,
): Promise<StorageCleanupResult> {
  try {
    await getStorage().bucket().deleteFiles({
      prefix: `users/${uid}/`,
      force: true,
    });
    return {status: "done"};
  } catch (err: unknown) {
    const failed = Array.isArray(err) ? err : [err];
    if (!Array.isArray(err) && isStorageNotFound(err)) {
      return {status: "bucket_missing"};
    }
    if (failed.length > 0 && failed.every(isStorageNotFound)) {
      return {status: "already_gone", failedCount: failed.length};
    }
    const representative =
      failed.find((e) => !isStorageNotFound(e)) ?? failed[0];
    return {
      status: "failed",
      code: fingerprintError(representative),
      failedCount: failed.length,
    };
  }
}

/**
 * `identity_index` 중 `firebaseUid == uid` 인 문서와 `users/{uid}` 를 지운다.
 *
 * 조회는 transaction 밖, transaction 안은 delete 만(Pitfall 2). 청크마다
 * transaction 하나, `users/{uid}` 는 마지막 청크에서 한 번만 지운다. 실패는
 * 그대로 reject 된다.
 *
 * @param {Firestore} db Firestore 인스턴스.
 * @param {string} uid 대상 uid.
 * @return {Promise<number>} 지운 identity_index 문서 수.
 */
export async function deleteIdentityIndexAndUserDoc(
  db: Firestore,
  uid: string,
): Promise<number> {
  const userRef = db.collection("users").doc(uid);
  const idxSnaps = await db
    .collection("identity_index")
    .where("firebaseUid", "==", uid)
    .get();
  const idxDocIds = idxSnaps.docs.map((d) => d.id);
  const chunks = chunkDocIds(idxDocIds, MAX_DELETES_PER_TRANSACTION - 1);
  for (let i = 0; i < chunks.length; i += 1) {
    const chunk = chunks[i];
    const isLastChunk = i === chunks.length - 1;
    await db.runTransaction(async (tx) => {
      for (const idxDocId of chunk) {
        tx.delete(db.collection("identity_index").doc(idxDocId));
      }
      if (isLastChunk) tx.delete(userRef);
    });
  }
  return idxDocIds.length;
}

/**
 * `users/{uid}/fcmTokens` 서브컬렉션을 재귀 삭제한다. 실패는 reject 된다.
 *
 * @param {Firestore} db Firestore 인스턴스.
 * @param {string} uid 대상 uid.
 * @return {Promise<void>} 끝나면 resolve.
 */
export async function deleteFcmTokens(
  db: Firestore,
  uid: string,
): Promise<void> {
  await db.recursiveDelete(
    db.collection("users").doc(uid).collection("fcmTokens"),
  );
}
