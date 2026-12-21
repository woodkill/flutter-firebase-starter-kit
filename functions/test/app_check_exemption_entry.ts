// App Check 를 요구하지 않는 callable 파일 목록의 항목 꼴 — 킷 파일이다.
//
// 목록은 `functions/test/app_check_exemptions.ts`(내 앱의 파일)가 채우고,
// `functions/test/app_check_sentinel.test.ts` 가 읽어 판정한다. 쓰는 법은
// `docs/guide.md` 「App Check 를 요구하지 않는 함수 두기」 다.

/**
 * App Check 를 요구하지 않는 callable 파일 하나.
 *
 * 킷이 칸을 더할 때는 선택 칸(`?:`)으로 더한다 — 이미 채운 목록이 그대로
 * 컴파일된다.
 */
export type AppCheckExemption = {
  /**
   * `functions/` 기준 경로 — `src/` 로 시작하는 `.ts` · `.mts` · `.cts` · `.tsx`
   * 파일(예: `src/my.ts`).
   */
  readonly file: string;
  /** 이 파일의 callable 이 App Check 를 요구하지 않는 까닭. */
  readonly reason: string;
  /** App Check 대신 지키는 것(권한 검사 · 횟수 제한 · 조치 기록 등). */
  readonly compensatingControls: string;
};
