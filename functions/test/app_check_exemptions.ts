// App Check 를 요구하지 않는 내 callable 파일 목록 — 내 앱의 파일이다(킷 판은 빈 목록).
//
// 항목을 더하는 법과 받아들이는 단점은 `docs/guide.md`
// 「App Check 를 요구하지 않는 함수 두기」 에 있다.

import type {AppCheckExemption} from "./app_check_exemption_entry";

/** App Check 를 요구하지 않는 callable 파일 목록. */
export const APP_CHECK_EXEMPTIONS: readonly AppCheckExemption[] = [];
