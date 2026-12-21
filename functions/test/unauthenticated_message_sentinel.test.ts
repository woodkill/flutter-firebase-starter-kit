/**
 * Phase 17 — see ROADMAP.md (D-24 · D-43) — 클라이언트 App Check 판별자의
 * 서버 불변식.
 *
 * 클라이언트 `lib/core/functions/callable_rejection.dart` 는 callable 거부가
 * `unauthenticated` · details 없음 · message `Unauthenticated` 일 때만 App Check
 * 차단(SDK 계층 검증 거부)으로 판정한다. 이 판별자가 맞으려면 두 사실이 계속
 * 참이어야 한다.
 *
 * 1. 서버 코드는 `Unauthenticated` 를 message 로 쓰지 않는다 — 서버 자체
 *    `unauthenticated` 는 모두 taxonomy 키(`errorUnauthenticated` ·
 *    `errorInvalidCredentials` · `errorReauthenticationRequired`)를 쓴다.
 * 2. firebase-functions SDK 는 ID token 무효 · App Check 무효 · App Check 부재
 *    세 경로에 `new HttpsError("unauthenticated", "Unauthenticated")` 를
 *    던진다(7.2.5 `lib/common/providers/https.js`). SDK 를 올려 이 상수가
 *    바뀌면 클라이언트 판별자도 바꿔야 하므로 설치본을 pin 한다.
 *
 * 소스 검사 방식은 `app_check_sentinel.test.ts` 와 같다 — 주석을 지운 뒤 검사해
 * 주석에 적힌 문자열이 결과를 흔들지 않게 한다.
 *
 * **주석 제거의 한계:** 줄 전체 `//` 주석을 블록 주석보다 먼저 지워, 그 안의
 * `/*` 가 코드를 삼키지 않게 한다. 정규식으로 지우므로 빈틈이 남고, 아래는
 * 확인한 꼴이다(이것이 전부는 아니다). 줄 끝 `//` 주석은 지우지 않아 오탐을
 * 낼 수 있고, 줄 끝 `//` 주석 · 문자열 리터럴 속 `/*` 는 다음 블록 주석
 * 끝까지 코드를 지워 미탐을 낼 수 있다. 정규식 리터럴 속 `/*` 도 같은 미탐을
 * 낸다. 블록 주석 안에서 `//` 로 시작하는 줄에 블록 주석 끝 표시가 있어도 그
 * 표시가 먼저 지워진다. 뒤에 끝 표시가 또 있으면 같은 미탐을, 없으면 블록 글이
 * 남아 오탐을 낼 수 있다.
 */

import {
  existsSync,
  mkdirSync,
  mkdtempSync,
  readFileSync,
  readdirSync,
  rmSync,
  statSync,
  writeFileSync,
} from "node:fs";
import {tmpdir} from "node:os";
import {dirname, join, relative} from "node:path";

const SRC_DIR = join(__dirname, "..", "src");

/** 수집하는 확장자 — `tsc` 가 `src/` 에서 빌드하는 TypeScript 꼴. */
const TS_SOURCE_EXTENSIONS: readonly string[] = [".ts", ".mts", ".cts", ".tsx"];

/** 서버가 SDK 상수 message 로 던지는 형태 (따옴표 종류 무관). */
const SDK_MESSAGE_THROW =
  /HttpsError\(\s*["']unauthenticated["'],\s*["']Unauthenticated["']/g;

/** 양성 대조 — 서버 taxonomy message 로 던지는 형태. */
const TAXONOMY_MESSAGE_THROW =
  /HttpsError\(\s*["']unauthenticated["'],\s*["']errorUnauthenticated["']/g;

/** SDK 설치본에 있어야 하는 throw 원문. */
const SDK_THROW_LITERAL =
  "new HttpsError(\"unauthenticated\", \"Unauthenticated\")";

/**
 * `src/` 아래 [TS_SOURCE_EXTENSIONS] 파일 경로를 재귀 수집한다.
 *
 * @param {string} dir 탐색 시작 디렉터리.
 * @return {Array<string>} 그 확장자 파일의 절대 경로 목록.
 */
function collectTsFiles(dir: string): string[] {
  const out: string[] = [];
  for (const entry of readdirSync(dir)) {
    const full = join(dir, entry);
    if (statSync(full).isDirectory()) {
      out.push(...collectTsFiles(full));
    } else if (TS_SOURCE_EXTENSIONS.some((ext) => full.endsWith(ext))) {
      out.push(full);
    }
  }
  return out;
}

/**
 * 블록 / 라인 주석을 제거한다 (주석 hit 로 인한 오판 차단).
 *
 * @param {string} source TypeScript 원본.
 * @return {string} 주석이 제거된 소스.
 */
function stripComments(source: string): string {
  return source
    .replace(/^[ \t]*\/\/.*$/gm, "")
    .replace(/\/\*[\s\S]*?\*\//g, "");
}

/**
 * 설치된 firebase-functions 패키지 루트를 찾는다.
 *
 * 패키지 `exports` 가 `lib/common/providers/https.js` · `package.json` 서브패스를
 * 막으므로 main entry 를 resolve 한 뒤 `name` 이 일치하는 `package.json` 까지
 * 거슬러 올라간다.
 *
 * @return {string} 패키지 루트 절대 경로.
 */
function resolveFirebaseFunctionsRoot(): string {
  let dir = dirname(require.resolve("firebase-functions"));
  for (;;) {
    const manifest = join(dir, "package.json");
    if (existsSync(manifest)) {
      const pkg: unknown = JSON.parse(readFileSync(manifest, "utf8"));
      if (
        typeof pkg === "object" &&
        pkg !== null &&
        "name" in pkg &&
        pkg.name === "firebase-functions"
      ) {
        return dir;
      }
    }
    const parent = dirname(dir);
    if (parent === dir) {
      throw new Error("firebase-functions 패키지 루트를 찾지 못했다");
    }
    dir = parent;
  }
}

/**
 * `src/` 전 파일(주석 제거)에서 [pattern] 이 나온 횟수를 센다.
 *
 * @param {RegExp} pattern global 플래그가 있는 정규식.
 * @return {number} 전체 매칭 수.
 */
function countInSources(pattern: RegExp): number {
  let count = 0;
  for (const file of collectTsFiles(SRC_DIR)) {
    const code = stripComments(readFileSync(file, "utf8"));
    count += (code.match(pattern) ?? []).length;
  }
  return count;
}

describe("unauthenticated message sentinel — Phase 17 D-24 · D-43", () => {
  it(
    "T-17-APPCHECK-06: 서버는 SDK 상수 message 'Unauthenticated' 를 " +
      "쓰지 않는다",
    () => {
      // 양성 대조 — 같은 스캔이 taxonomy throw 를 찾지 못하면 스캔 자체가
      // 고장난 것이므로 0건 단언이 공허해진다.
      expect(countInSources(TAXONOMY_MESSAGE_THROW)).toBeGreaterThanOrEqual(1);
      expect(countInSources(SDK_MESSAGE_THROW)).toBe(0);
    },
  );

  it(
    "T-17-APPCHECK-07: firebase-functions SDK 가 App Check/auth 거부에 " +
      "'Unauthenticated' 를 던진다",
    () => {
      const httpsJs = readFileSync(
        join(
          resolveFirebaseFunctionsRoot(),
          "lib",
          "common",
          "providers",
          "https.js",
        ),
        "utf8",
      );
      const occurrences = httpsJs.split(SDK_THROW_LITERAL).length - 1;
      expect(occurrences).toBe(3);
    },
  );
});

describe("unauthenticated message sentinel 파일 수집 — 임시 디렉터리", () => {
  it("UNAUTH-F01: .ts · .mts · .cts · .tsx 를 하위 폴더까지 모으고 다른 확장자는 뺀다", () => {
    const dir = mkdtempSync(join(tmpdir(), "unauth-collect-"));
    try {
      mkdirSync(join(dir, "sub"));
      for (const name of [
        "a.ts", "b.mts", "c.cts", "d.tsx", "e.js", "f.json", "g.hbs", "h_ts",
        "j.ts.bak", join("sub", "i.tsx"),
      ]) {
        writeFileSync(join(dir, name), "");
      }
      const got = collectTsFiles(dir).map((file) => relative(dir, file)).sort();
      expect(got).toEqual(
        ["a.ts", "b.mts", "c.cts", "d.tsx", join("sub", "i.tsx")].sort(),
      );
    } finally {
      rmSync(dir, {recursive: true, force: true});
    }
  });
});

describe("unauthenticated message sentinel 의 stripComments — 주석 제거 순서", () => {
  it("T-32-SENT-06: 줄 주석이 먼저 지워지고 두 종류 모두 지워진다", () => {
    // (a) 줄 주석 안의 `/*` 가 블록 시작으로 잡히면 아래 코드가 사라진다.
    const kept = stripComments(
      "  // t/*.hbs\nconst KEEP = 1;\n/** doc */\nexport const x = 1;\n",
    );
    expect(kept).toContain("const KEEP = 1;");
    // (b) 주석뿐인 입력은 줄 · 블록 어느 쪽도 남지 않는다.
    const dropped = stripComments("// DROP_LINE\n/** DROP_BLOCK */\n");
    expect(dropped).not.toContain("DROP_LINE");
    expect(dropped).not.toContain("DROP_BLOCK");
  });
});
