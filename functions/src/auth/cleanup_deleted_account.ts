// Phase 37 — see ROADMAP.md (D-01 · D-03 · D-07 · D-08 · D-11).
//
// 1세대 Auth 삭제 트리거. 콘솔 · Admin 단건 `deleteUser` 로 계정이 지워져도
// 회원탈퇴 callable 과 같은 다섯 가지를 지운다.
import type {UserRecord} from "firebase-admin/auth";
import {getFirestore} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import * as functionsV1 from "firebase-functions/v1";

import {fingerprintError} from "../shared/error_fingerprint";
import {deleteUidRateLimitDocs} from "../shared/rate_limit";
import {REGION} from "../shared/region";
import {
  deleteFcmTokens,
  deleteIdentityIndexAndUserDoc,
  deleteUserStoragePrefix,
} from "./account_cleanup_steps";

/** 하루(밀리초). */
const MS_PER_DAY = 24 * 60 * 60 * 1000;

/**
 * 시각 문자열로부터 지난 일수(정수, 내림)를 구한다. 읽을 수 없으면 null.
 *
 * @param {string | null | undefined} time UserRecord metadata 시각 문자열.
 * @param {Date} now 기준 시각.
 * @return {number | null} 지난 일수 또는 null.
 */
function daysSince(time: string | null | undefined, now: Date): number | null {
  if (!time) return null;
  const ms = Date.parse(time);
  if (Number.isNaN(ms)) return null;
  return Math.floor((now.getTime() - ms) / MS_PER_DAY);
}

/**
 * 삭제 이벤트의 UserRecord 로 다섯 가지를 지운다 (D-08 순서 · D-07 단계 독립).
 *
 * 순서: identity_index + users → Storage → fcmTokens → uid 축 rate_limits.
 * 단계마다 따로 try 하고 throw 하지 않는다 — 실패한 단계는 orphan error 로그.
 *
 * @param {UserRecord} user 삭제된 사용자 기록 (이벤트 payload).
 * @param {Date} now 나이 계산 기준 시각 (시험 주입용).
 * @return {Promise<void>} 끝나면 resolve (reject 없음).
 */
export async function cleanupDeletedAccountHandler(
  user: UserRecord,
  now: Date = new Date(),
): Promise<void> {
  const uid = user.uid;
  const db = getFirestore();
  const failedSteps: string[] = [];
  let identityCount = 0;

  try {
    identityCount = await deleteIdentityIndexAndUserDoc(db, uid);
  } catch (err: unknown) {
    failedSteps.push("identity_index");
    logger.error(
      "Deleted account cleanup: identity_index · users failed",
      {
        event: "cleanup_deleted_account_firestore_orphan",
        uid,
        code: fingerprintError(err),
      },
    );
  }

  const storage = await deleteUserStoragePrefix(uid);
  if (storage.status === "failed") {
    failedSteps.push("storage");
    logger.error(
      "Deleted account cleanup: Storage failed",
      {
        event: "cleanup_deleted_account_storage_orphan",
        uid,
        code: storage.code,
        failedCount: storage.failedCount,
      },
    );
  } else if (storage.status !== "done") {
    // bucket_missing(기본 버킷 없음 — 설정 문제)과 already_gone(목록 조회 뒤
    // 이미 지워짐 — 경합)을 로그로 가를 수 있게 status 를 싣는다.
    logger.warn(
      "Deleted account cleanup: Storage nothing to delete",
      {
        event: "cleanup_deleted_account_storage_not_found",
        uid,
        status: storage.status,
        ...(storage.status === "already_gone" ?
          {failedCount: storage.failedCount} :
          {}),
      },
    );
  }

  try {
    await deleteFcmTokens(db, uid);
  } catch (err: unknown) {
    failedSteps.push("fcm_tokens");
    logger.error(
      "Deleted account cleanup: fcmTokens failed",
      {
        event: "cleanup_deleted_account_fcm_tokens_orphan",
        uid,
        code: fingerprintError(err),
      },
    );
  }

  try {
    await deleteUidRateLimitDocs(db, uid);
  } catch (err: unknown) {
    failedSteps.push("uid_rate_limit_docs");
    logger.error(
      "Deleted account cleanup: rate limits failed",
      {
        event: "cleanup_deleted_account_rate_limits_orphan",
        uid,
        code: fingerprintError(err),
      },
    );
  }

  const partial = failedSteps.length > 0;
  logger.info(
    partial ? "Deleted account cleaned (partial)" : "Deleted account cleaned",
    {
      event: "cleanup_deleted_account_done",
      uid,
      hasEmail: typeof user.email === "string" && user.email.length > 0,
      providerCount: user.providerData?.length ?? 0,
      identityCount,
      failedCount: failedSteps.length,
      // 실패한 단계 이름(PII 없음) — 요약 한 줄로 어느 단계가 실패했는지 본다.
      failedSteps,
      createdDaysAgo: daysSince(user.metadata?.creationTime, now),
      lastSignInDaysAgo: daysSince(user.metadata?.lastSignInTime, now),
    },
  );
}

/**
 * Auth 계정 삭제 트리거 — 콘솔 · Admin 단건 삭제 · 회원탈퇴 callable 의
 * `deleteUser` 가 모두 이 이벤트를 낸다. 일괄 `deleteUsers` 는 내지 않는다.
 *
 * 인증 요구사항: 없음(클라이언트가 부르지 않는 이벤트 함수). 재시도는 켜지
 * 않는다(D-07). v1 은 `setGlobalOptions` 를 받지 않아 리전 · 자원 상한을 직접
 * 준다.
 */
export const cleanupDeletedAccount = functionsV1
  .region(REGION)
  .runWith({memory: "256MB", timeoutSeconds: 30, maxInstances: 10})
  .auth.user()
  .onDelete((user) => cleanupDeletedAccountHandler(user));
