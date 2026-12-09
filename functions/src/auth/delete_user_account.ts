// Phase 16 — see ROADMAP.md (Plan 16-02 Task 2.1).
//
// Pattern 3 (RESEARCH § Pattern 3 deleteUserAccount line 518~600):
//   D-06 + D-07 + D-08 — hard delete callable. fresh ID Token verify +
//   Firestore batched delete + admin.auth().deleteUser (idempotent retry-safe).
//
// 5층 안전망 §7-A/B/C:
// - §7-A: Firebase Admin SDK 공식 함수만 사용 (verifyIdToken / deleteUser /
//   runTransaction). 자체 JWT decode 0 (Pitfall 3 회피).
// - §7-B: T-16-NEW-03 (transaction order) / T-16-NEW-04 (deleteUser
//   non-idempotent) / T-16-NEW-07 (PII) mitigation.
// - §7-C: jest mock 한계 — 실 단말 backend tier UAT (Plan 16-07 A2/A5/A8)
//   가 ground truth (memory feedback_mock_transaction_constraint mirror).
//
// Phase 17 — see ROADMAP.md (D-16 · D-40). 삭제 순서는
//   검증 → Storage `users/{uid}/` (D-40 · 실패 = 탈퇴 중단 · 404 는 진행)
//   → Auth (WR-09) → Firestore → `users/{uid}/fcmTokens` 재귀 삭제 (D-02).
import {getAuth} from "firebase-admin/auth";
import {getFirestore} from "firebase-admin/firestore";
import {onCall, HttpsError} from "firebase-functions/https";
import * as logger from "firebase-functions/logger";

import {reauthenticationRequired} from "../shared/custom_token_errors";
import {deleteUidRateLimitDocs} from "../shared/rate_limit";
import {assertFreshAuth} from "../shared/reauth";
import {
  deleteFcmTokens,
  deleteIdentityIndexAndUserDoc,
  deleteUserStoragePrefix,
} from "./account_cleanup_steps";
import {fingerprintError} from "./identity_index";

type DeleteUserAccountRequest = {
  /** current Firebase user 의 fresh ID Token (5분 이내 로그인 의무). */
  idToken: string;
};

type DeleteUserAccountResponse = {
  ok: true;
};

/**
 * Storage 정리 실패로 탈퇴를 중단할 때 `HttpsError.details.reason` 값
 * (Phase 17 D-40).
 *
 * 클라이언트는 이 reason 으로 「일시적 오류 — 다시 시도」 를 구분한다
 * (`SettingsRepository._mapDeleteError` 의 reason arm → `ServiceUnavailable`
 * — Phase 17 plan 11).
 */
export const STORAGE_CLEANUP_FAILED_REASON = "storage_cleanup_failed";

/**
 * 사용자 회원탈퇴 (hard delete) callable (Phase 16 D-06/D-07/D-08).
 *
 * 흐름 (RESEARCH Pattern 3 verbatim):
 *   Step 0: input + request.auth 검증.
 *   Step 1: D-06 reauth ID Token freshness verify
 *           (`verifyIdToken(idToken, checkRevoked=true)` + auth_time 300s
 *           boundary + uid === request.auth.uid).
 *   Step 1.5: Phase 17 D-40 — Cloud Storage `users/{uid}/` prefix 삭제.
 *           실패 시 `unavailable` + `details.reason`
 *           `storage_cleanup_failed` 로 탈퇴를 **중단**한다 (Auth · Firestore
 *           무변경 → 사용자 재시도 가능). 단, 404(기본 버킷 없음 · 파일이
 *           이미 없음)는 지울 것이 없는 상태라 warn 로그 뒤 진행한다
 *           (리뷰 WR-01 — 재시도로 풀리지 않는 영구 오류로 탈퇴를 막지 않음).
 *   Step 2: D-08 admin.auth().deleteUser — idempotent retry-safe.
 *           auth/user-not-found catch 는 success path treat (Pitfall 1 회피).
 *   Step 3: D-07 Firestore cleanup — "all reads before all writes" invariant.
 *           identity_index where query 는 transaction **외부** 의무
 *           (Pitfall 2 회피, collection query 는 transaction 안 금지).
 *   Step 4: Phase 17 D-02 정정 — `users/{uid}/fcmTokens` 서브컬렉션을
 *           `db.recursiveDelete` 로 지운다. 실패해도 `ok: true` (orphan 로그 ·
 *           TTL D-33 이 30일 안에 정리). 트랜잭션 **밖** 단계라 jest mock 이
 *           reads-before-writes 를 강제하지 않는 한계(memory
 *           feedback_mock_transaction_constraint)에 새 위험을 더하지 않는다.
 *   Step 5: uid 축 rate limit counter 4종(`rate_limits/{접두사}{uid}`)을
 *           `deleteUidRateLimitDocs` 로 지운다. 실패해도 `ok: true` (orphan
 *           로그 `delete_user_rate_limits_orphan` · 남은 문서는 만료 시각 + TTL).
 *
 * **삭제 순서 (Phase 17 — see ROADMAP.md, D-16 · D-40)**: 검증 → Storage
 * (D-40 · 실패 = 중단 · 404 는 진행) → Auth (WR-09) → Firestore →
 * fcmTokens → uid 축 rate limit counter. Storage 를 Auth 뒤에 두면
 * Storage 실패 시 계정이 이미 없어 사용자가 재시도할 수 없고 개인 사진이
 * 영구 잔존하므로 Storage 는 Auth **앞**에 둔다. 사진만 지워지고 Auth 삭제가
 * 실패한 상태는 D-40 이 수용한다 (소셜 사진 fallback · 재업로드 가능).
 *
 * **WR-09 (Phase 15 리뷰) 순서 계약**: Auth 삭제가 Firestore 삭제보다 **먼저**
 * 다. Auth 삭제 실패 시에는 Firestore 가 아무것도 지워지지 않아 (Storage 는
 * Step 1.5 에서 이미 정리 — D-40 수용) 사용자가 그대로 재시도할 수 있고,
 * Firestore cleanup 실패 시에는 계정 없는 uid 를 가리키는 고아 문서만 남는다.
 * 순서를 되돌리면 "탈퇴 실패 메시지 + 데이터는 이미 소실 + 계정 분열" 이라는
 * 최악의 상태가 재현된다.
 *
 * **PII 금지 (T-16-NEW-07 mitigation)**: logger payload 는 `{event, uid}` 만.
 * idToken / decoded.email / err.message 본문 절대 노출 금지
 * (Phase 12.1 D-40 PII regression sentinel mirror).
 *
 * **삭제 범위 (IN-08, Phase 15 리뷰 · Phase 17 D-16 갱신) — 확장 시 추가
 * 의무:**
 * - Cloud Storage `users/{uid}/` prefix 아래 객체 전부 (프로필 사진 등 —
 *   Step 1.5 · 슬래시 종결 prefix 로 `users/{uid}2/…` 오매칭 방지)
 * - `identity_index` 중 `firebaseUid == uid` 인 문서 전부
 * - `users/{uid}` **문서 1건**
 * - `users/{uid}/fcmTokens/*` 서브컬렉션 (Step 4 · `recursiveDelete` · 실패 =
 *   `delete_user_fcm_tokens_orphan` 로그)
 * - `rate_limits` 의 uid 축 counter 4종(`lookupSignInMethods:` ·
 *   `sendTestPush:` · `sendVerificationMail:` · `sendPasswordResetMail:` +
 *   uid — Step 5 · `deleteUidRateLimitDocs` · 실패 =
 *   `delete_user_rate_limits_orphan` 로그).
 *
 * 이 단계들은 `account_cleanup_steps.ts` 의 helper 셋과
 * `deleteUidRateLimitDocs` 로 나뉘어 있고, Auth 삭제 트리거
 * `cleanupDeletedAccount`(`cleanup_deleted_account.ts`)가 같은 넷을 부른다.
 * 콘솔 · Admin 단건 `deleteUser` 로 지운 계정은 트리거가 정리한다. 일괄
 * `deleteUsers` 는 삭제 이벤트를 내지 않아 트리거가 돌지 않으므로, 일괄로
 * 지우는 운영자 도구는 단건으로 지우거나 그 넷을 차례로 부른다.
 *
 * 아래는 **삭제되지 않는다.**
 * - 위에 명시하지 않은 `users/{uid}` 의 **서브컬렉션** — Firestore 특성상
 *   부모 문서 삭제로 지워지지 않는다. 기능을 확장해 서브컬렉션을 추가하면
 *   조용히 고아 데이터가 남으므로 `db.recursiveDelete(...)` 단계를 여기에
 *   추가할 것.
 * - `users/{uid}/` 밖 경로의 Cloud Storage 객체 — 다른 경로에 사용자 파일을
 *   저장하도록 확장하면 Step 1.5 에 그 prefix 를 함께 추가할 것.
 * - `rate_limits` 의 해시 축 counter(IP · 이메일 해시)와 탈퇴 뒤 다시 생긴
 *   uid 축 counter — 만료 시각(`expireAt`) + Firestore TTL 정책(켠
 *   프로젝트만)이 지운다.
 *
 * 스타터킷 사용자가 데이터 모델을 확장할 때 이 항목들을 함께 갱신하지 않으면
 * 탈퇴 후에도 개인정보가 남는다. 단계를 더할 때는 helper 로 더해 callable 과
 * 트리거가 모두 부르게 한다(어느 길로 지워도 결과가 같게).
 *
 * @param {{data: DeleteUserAccountRequest, auth?: {uid: string}}} request
 *     onCall request — data 의무, auth optional (Step 0 에서 검증).
 * @return {Promise<DeleteUserAccountResponse>} `{ok: true}` on success.
 */
export const deleteUserAccount = onCall<DeleteUserAccountRequest>(
  {enforceAppCheck: true},
  async (request): Promise<DeleteUserAccountResponse> => {
    // Step 0: auth + input validation.
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "errorUnauthenticated");
    }
    const callerUid = request.auth.uid;
    const idToken = request.data?.idToken;
    if (!idToken) {
      throw new HttpsError("invalid-argument", "errorInvalidArgument");
    }

    // Step 1: D-06 — ID Token freshness verify (5분 boundary).
    let decoded;
    try {
      decoded = await getAuth().verifyIdToken(idToken, true /* checkRevoked */);
    } catch (err: unknown) {
      const errCode = fingerprintError(err);
      logger.warn(
        "verifyIdToken threw",
        {event: "delete_user_id_token_verify_failed", code: errCode},
      );
      // details.reason 으로 재로그인 분기를 표시한다 (16.9 review WR-01) —
      // 같은 code 의 IdP 거부 · App Check 차단은 reason 이 없다.
      throw reauthenticationRequired();
    }
    if (decoded.uid !== callerUid) {
      throw new HttpsError("permission-denied", "errorUnauthenticated");
    }
    // WR-11: 누락 / 미래값 / 상한을 공용 helper 로 한 번에 검사한다.
    // 이전 인라인 구현은 auth_time 이 없으면 NaN > 300 === false 로
    // **통과** 했고, 미래값(시계 오차)도 무조건 통과했다.
    assertFreshAuth(decoded.auth_time);

    // Step 1.5: Phase 17 D-40 — Cloud Storage `users/{uid}/` prefix 삭제.
    //
    // Auth 삭제 **앞**에 둔다. 여기서 실패하면 아무것도 지우지 않은 채
    // 재시도 가능한 오류로 멈춘다 — Auth 뒤에 두면 실패 시 계정이 이미 없어
    // 재시도 경로가 사라지고 개인 사진이 영구 잔존한다.
    // - prefix 는 슬래시로 끝나야 한다 (`users/<uid>2/…` 오매칭 방지).
    // - `force: true` — 첫 오류에서 멈추지 않고 전부 시도한 뒤 실패 목록을
    //   `Error[]` 로 reject 한다 (재시도 1회당 진척 최대 · 멱등).
    // - 빈 prefix (사진 없음 · 이전 시도에서 이미 삭제) 는 그대로 resolve.
    // - 404 는 「지울 것 없음」 으로 보고 진행한다 (리뷰 WR-01). 기본 버킷이
    //   아직 없는 프로젝트(콘솔 Storage 「시작하기」 미실행)는 목록 조회
    //   단계에서 **단일** 404 로 reject 되는데, 이는 재시도로 풀리지 않는
    //   영구 오류이고 지울 사진도 있을 수 없다. `force` 의 `Error[]` 가 전부
    //   404 면 목록 조회 뒤 파일이 이미 지워진 경우라 역시 진행한다. 404 와
    //   다른 오류가 하나라도 섞이면 아래 중단 분기를 그대로 탄다.
    // - `bucket.exists()` 사전 조회는 쓰지 않는다 — 함수 SA 에
    //   `storage.buckets.get` 권한과 호출 1회를 더 요구한다.
    // - PII: 로그에 파일 경로 · prefix 를 싣지 않는다 (uid · 오류 code 만).
    const storage = await deleteUserStoragePrefix(callerUid);
    if (storage.status === "done") {
      logger.info(
        "Storage user prefix deleted",
        {event: "delete_user_storage_done", uid: callerUid},
      );
    } else if (storage.status === "bucket_missing") {
      logger.warn(
        "Storage bucket not found — nothing to delete, continuing",
        {event: "delete_user_storage_bucket_missing", uid: callerUid},
      );
    } else if (storage.status === "already_gone") {
      logger.warn(
        "Storage files already gone — continuing",
        {
          event: "delete_user_storage_already_gone",
          uid: callerUid,
          failedCount: storage.failedCount,
        },
      );
    } else {
      logger.error(
        "Storage cleanup failed — withdrawal aborted",
        {
          event: "delete_user_storage_failed",
          uid: callerUid,
          code: storage.code,
          failedCount: storage.failedCount,
        },
      );
      // 이 시점에 Auth · Firestore 는 아직 온전하다 — 사용자는 재시도 가능.
      throw new HttpsError("unavailable", "errorServiceUnavailable", {
        reason: STORAGE_CLEANUP_FAILED_REASON,
      });
    }

    // Step 2: D-08 — admin.auth().deleteUser (idempotent retry-safe).
    //
    // **WR-09 (Phase 15 리뷰) — 순서 역전:** 이전에는 Firestore 삭제를 먼저
    // 커밋하고 Auth 삭제를 뒤에 했다. Auth 삭제가 실패하면 `internal` 을
    // 반환하는데 Firestore 삭제는 **이미 되돌릴 수 없었다**. 결과 상태가
    // 최악이었다.
    // - 사용자는 여전히 로그인 가능한데 (Auth user 생존) 프로필 · 약관 동의 ·
    //   연동 provider 기록이 전부 소실 — "탈퇴 실패" 메시지를 받았는데 데이터는
    //   사라진 상태 (data loss).
    // - identity_index 가 지워졌으므로 Custom Token 재로그인 시
    //   resolveIdentity 가 신규 등록 경로를 타 **또 다른 Firebase user** 를
    //   만들거나 기존 uid 에 재매핑한다 — 탈퇴 실패가 계정 분열로 이어진다.
    //
    // Auth 를 먼저 지우면 실패 시 **아무것도 지워지지 않는다** (사용자는 그대로
    // 재시도 가능). 성공 후 Firestore cleanup 이 실패하면 계정 없는 uid 를
    // 가리키는 고아 문서만 남는다 — 아래 Step 3 참조.
    //
    // Pitfall 1 (admin.auth().deleteUser non-idempotent) 회피:
    //   auth/user-not-found 의 catch 는 success path treat — 동시 호출 race
    //   (두 요청이 함께 Step 1 통과)의 두 번째 호출도 정상 진행. Cloud Logging
    //   의 delete_user_auth_already_done event 가 그 race 의 indicator.
    try {
      await getAuth().deleteUser(callerUid);
      logger.info(
        "Auth user deleted",
        {event: "delete_user_auth_done", uid: callerUid},
      );
    } catch (err: unknown) {
      const errCode = fingerprintError(err);
      if (errCode === "auth/user-not-found") {
        logger.info(
          "Auth user already deleted (idempotent retry path)",
          {event: "delete_user_auth_already_done", uid: callerUid},
        );
        // Firestore cleanup 은 계속 진행한다 — 로그 문구의 retry 는 운영 로그
        // 계약이라 두며, 실제로 닿는 경로는 동시 호출 race 다(위 Pitfall 1).
      } else {
        logger.error(
          "deleteUser threw",
          {event: "delete_user_auth_failed", uid: callerUid, code: errCode},
        );
        // 이 시점에 Firestore 는 아직 온전하다 — 사용자는 재시도 가능.
        throw new HttpsError("internal", "errorUnknown");
      }
    }

    // Step 3: D-07 — Firestore cleanup (멱등 — race 의 두 요청이 함께 돌아도 같음).
    //
    // Pitfall 2 (memory feedback_mock_transaction_constraint) 회피:
    //   identity_index where query 는 transaction 외부 실행 (collection query
    //   는 transaction 안 금지). transaction body 안은 tx.delete (write) 만.
    const db = getFirestore();
    let identityCount = 0;
    try {
      identityCount = await deleteIdentityIndexAndUserDoc(db, callerUid);
      logger.info(
        "Firestore cleaned",
        {
          event: "delete_user_firestore_done",
          uid: callerUid,
          identityCount,
        },
      );
    } catch (err: unknown) {
      // WR-09: 여기서 실패해도 **계정은 이미 삭제됐다**. 사용자 관점의 목표
      // (탈퇴) 는 달성됐고, caller 는 인증 수단을 잃어 재시도할 수도 없다.
      // 따라서 사용자에게 실패를 알리는 대신 ops 가 수거할 수 있도록 전용
      // event 로 error 로깅하고 성공을 반환한다. 남는 것은 존재하지 않는 uid
      // 를 가리키는 고아 문서뿐이다 (로그인 가능한 계정에 데이터만 사라지는
      // 이전 실패 모드보다 명확히 안전하다).
      logger.error(
        "Auth user deleted but Firestore cleanup failed — orphan docs remain",
        {
          event: "delete_user_firestore_orphan",
          uid: callerUid,
          code: fingerprintError(err),
        },
      );
    }

    // Step 4: Phase 17 D-02 정정 — `users/{uid}/fcmTokens` 서브컬렉션 재귀 삭제.
    //
    // 부모 `users/{uid}` 문서 삭제로는 서브컬렉션이 지워지지 않는다. Step 3
    // 트랜잭션 **뒤** 별도 try 로 둔다 — 토큰 삭제 실패가 더 중요한
    // identity_index · users 문서 삭제를 건너뛰게 하지 않기 위해서다
    // (RESEARCH §R-07 의 「identity_index 조회 앞」 안과 다른 위치).
    // 실패 정책은 Step 3 과 같다: 계정은 이미 삭제됐으므로 orphan 로그 +
    // `ok: true`. 남은 토큰 문서는 TTL(D-33)이 30일 안에 지운다.
    try {
      await deleteFcmTokens(db, callerUid);
    } catch (err: unknown) {
      logger.error(
        "Auth user deleted but FCM token cleanup failed — TTL will expire",
        {
          event: "delete_user_fcm_tokens_orphan",
          uid: callerUid,
          code: fingerprintError(err),
        },
      );
    }

    // Step 5: uid 축 rate limit counter 4종 삭제.
    //
    // Step 3 트랜잭션 **밖** 별도 try 로 둔다 — 청크 계산 · identity_index ·
    // users 문서 삭제와 묶지 않기 위해서다. 실패 정책은 Step 4 와 같다:
    // 계정은 이미 삭제됐으므로 orphan 로그 + `ok: true`. 남은 문서는 만료
    // 시각(`expireAt`) + TTL 이 상한이다. 동시 호출 race 로 Step 2 가
    // `auth/user-not-found` 를 받는 경로에서도 이 단계를 돈다 — 순차 재시도는
    // Step 1 `checkRevoked` 에서 `reauthenticationRequired` 로 멈추므로, 실패한
    // Step 5 의 상한은 만료 시각 + TTL 뿐이다.
    try {
      await deleteUidRateLimitDocs(db, callerUid);
    } catch (err: unknown) {
      logger.error(
        "Auth user deleted but rate limit cleanup failed — TTL will expire",
        {
          event: "delete_user_rate_limits_orphan",
          uid: callerUid,
          code: fingerprintError(err),
        },
      );
    }

    return {ok: true};
  },
);
