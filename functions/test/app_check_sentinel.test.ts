/**
 * App Check enforcement sentinel.
 *
 * 배포되는 callable 은 `enforceAppCheck: true` 를 선언한다. 앱이 일부러 App
 * Check 를 요구하지 않는 callable 은 `functions/test/app_check_exemptions.ts`
 * 에 파일 · 까닭 · 대신 지키는 것을 적은 파일에만 둔다. 적는 법과 받아들이는
 * 단점은 `docs/guide.md` 「App Check 를 요구하지 않는 함수 두기」 에 있다.
 *
 * **왜 런타임 metadata 가 아니라 소스 검사인가:** `enforceAppCheck` 는
 * `onCall` 이 반환한 함수의 `__endpoint` / `__trigger` 어디에도 노출되지 않고
 * (firebase-functions 7.x 확인), 실제 강제는 `testEnv.wrap()` 이 우회하는
 * HTTP 핸들러 안에서 일어난다. 따라서 **선언 자체** 를 잠그는 것이 이 불변식을
 * 검증할 수 있는 유일한 지점이다.
 *
 * **판정:** 주석을 지운 소스에서 파일마다 `onCall` 호출 수 · `enforceAppCheck:
 * true` 수 · `enforceAppCheck: false` 수를 센다. 예외가 아닌 파일은 `true` 수
 * = 호출 수 · `false` 수 = 0 이고, 예외 파일은 `false` 수 = 호출 수 · `true`
 * 수 = 0 이다. 킷 원본 callable 파일([KIT_CALLABLE_FILES])은 예외로 둘 수 없다.
 *
 * **한계:** 판정은 구문 분석이 아니라 소스 글자를 센다. 그래서 글자가 실제
 * 호출 · 옵션과 어긋나면 양쪽으로 틀린다 — 괄호 속 꼴은 대표 예다.
 * `onCall` · `onCallGenkit` 이름 바로 뒤에(사이에는 공백 · 주석 · 제네릭
 * `<…>` 만 두고, 제네릭 안에는 앞에 영문자 · 숫자 · `_` 가 붙지 않은 `onCall` 글자가 없다) `(` 가 오지 않는
 * 호출(`onCall?.(h)` · `onCall<typeof onCallHelper>(h)` · 값으로 옮겨 부르는
 * `const f = onCall` 뒤 `f(h)` 등)은 호출로 세지 않아, 옵션 없이 그렇게 부른
 * 호출은 통과한다. 옵션을 켜고 그렇게 부른 호출은 `true` 글자만 세어 같은
 * 파일의 옵션 없는 callable 을 하나씩 가리고(통과 ·
 * `onCall?.({enforceAppCheck: true}, h)` + `onCall(h)`), 가릴 callable 이
 * 없으면 수가 어긋나 실패한다(실패 쪽). 세어진 `enforceAppCheck: true` 글자가
 * 그 호출의 실제 값이 아닌 호출(호출 밖의 `"enforceAppCheck: true"` 문자열 리터럴 ·
 * `true && isProd` · `{enforceAppCheck: true, ...opts}` 처럼 뒤에 펼친 옵션
 * 등)은 그 글자를 선언으로 세어 통과한다. 거꾸로 호출 · import 가 아닌
 * 글자도 세어 실패 쪽으로 틀린다(문자열 속 `onCall(` 을 호출로 세는 것 등).
 * 이름을 바꿔 import 한 `onCall`(`import {onCall as x}`)은 호출을 셀 수 없어
 * 그 파일을 위반으로 본다(실패 쪽). 옵션 객체를 변수로 넘기면 호출 수와 리터럴 수가 어긋나
 * 실패한다(실패 쪽 · 같은 파일의 리터럴 하나를 callable 하나에만 넘기면 통과).
 * factory 를 부르기만 하는 파일은 `onCall` 이 없어 검사 대상이 아니고 factory
 * 파일이 검사된다. `setGlobalOptions` 에 `enforceAppCheck` 를 두면
 * `src/index.ts` 의 수가 어긋나 실패한다(실패 쪽).
 *
 * **주석 제거의 한계:** `stripComments` 는 문자열 · 템플릿 리터럴을 따라가며
 * 그 밖의 줄 · 블록 주석을 지운다. 줄 끝 `//` 주석도 지우고, 문자열 속 `//` ·
 * `/*` 는 둔다. 정규식 리터럴은 따로 다루지 않는다. 정규식 속 `/*`(`/[/*]/`
 * 꼴)는 블록 주석 시작으로 잡혀 다음 블록 주석 끝 표시까지 코드를 지운다 — 그
 * 사이의 옵션을 빠뜨린 호출이 빠지는 미탐이다. 정규식 속 `//` 는 그 줄 끝까지를
 * 지운다. 정규식 속 따옴표나 템플릿 `${…}` 안의 백틱은 문자열 경계를 어긋나게
 * 해, 뒤 주석이 남아 선언으로 세이거나 뒤 코드가 지워질 수 있다.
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
import {join, relative} from "node:path";

import type {AppCheckExemption} from "./app_check_exemption_entry";
import {APP_CHECK_EXEMPTIONS} from "./app_check_exemptions";

const SRC_DIR = join(__dirname, "..", "src");

/** 유지보수자 트리 표지 — 킷 비공개 트리에만 있는 발행 규칙 파일. */
const MAINTAINER_TREE_MARKER = join(
  __dirname,
  "..",
  "..",
  ".planning",
  "release",
  "mirror-exclude-paths.txt",
);

/** 킷 원본 `onCall` 파일(`functions/` 기준) — 예외로 둘 수 없다. */
const KIT_CALLABLE_FILES: readonly string[] = [
  "src/auth/delete_user_account.ts",
  "src/auth/disconnect_facebook_provider.ts",
  "src/auth/disconnect_kakao_provider.ts",
  "src/auth/disconnect_line_provider.ts",
  "src/auth/disconnect_naver_provider.ts",
  "src/auth/kakao_custom_token.ts",
  "src/auth/line_custom_token.ts",
  "src/auth/link_naver_provider.ts",
  "src/auth/link_oidc_provider.ts",
  "src/auth/lookup_sign_in_methods.ts",
  "src/auth/mirror_account_email.ts",
  "src/auth/naver_custom_token.ts",
  "src/auth/naver_web_custom_token.ts",
  "src/auth/unlink_custom_token_provider.ts",
  "src/email/send_password_reset_mail.ts",
  "src/email/send_verification_mail.ts",
  "src/index.ts",
  "src/messaging/send_test_push.ts",
];

/** `onCall(` · `onCall<T>(` · `onCallGenkit(` 호출 — import 줄은 `(` 가 없어 빠진다. */
// eslint-disable-next-line max-len
const CALL_PATTERN = /\bonCall(?:Genkit)?\s*(?:<(?:(?!\bonCall)[\s\S])*?>)?\s*\(/g;

/** 이름을 바꾼 callable import — 호출을 셀 수 없어 위반으로 본다. */
const ALIAS_PATTERN = /\bonCall(?:Genkit)?\s+as\s/;

/** `enforceAppCheck: true` 선언. */
const TRUE_PATTERN = /\benforceAppCheck\s*:\s*true\b/g;

/** `enforceAppCheck: false` 선언. */
const FALSE_PATTERN = /\benforceAppCheck\s*:\s*false\b/g;

/** 수집 · 예외 경로가 받는 확장자 — `tsc` 가 `src/` 에서 빌드하는 TypeScript 꼴. */
const TS_SOURCE_EXTENSIONS: readonly string[] = [".ts", ".mts", ".cts", ".tsx"];

/** 예외 항목 경로 꼴 — `src/` 로 시작하는 상대 경로(확장자는 따로 본다). */
const EXEMPTION_PATH_PATTERN = /^src\/[^\\]*$/;

/** 파일 하나의 선언 수. */
type DeclarationCount = {
  calls: number;
  trueCount: number;
  falseCount: number;
};

/** 판정 입력 — 실제 `src/` 와 무관한 합성 입력도 받는다. */
type JudgeInput = {
  exemptions: readonly AppCheckExemption[];
  /** `src/…` 경로 → 주석을 지운 소스. */
  sources: ReadonlyMap<string, string>;
  kitFiles: readonly string[];
};

/**
 * 경로가 [TS_SOURCE_EXTENSIONS] 의 확장자로 끝나는지 본다.
 *
 * @param {string} path 파일 경로.
 * @return {boolean} 그 확장자로 끝나면 true.
 */
function hasTsSourceExtension(path: string): boolean {
  return TS_SOURCE_EXTENSIONS.some((ext) => path.endsWith(ext));
}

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
    } else if (hasTsSourceExtension(full)) {
      out.push(full);
    }
  }
  return out;
}

/**
 * 줄 · 블록 주석을 제거한다 — 문자열 · 템플릿 리터럴 안의 `//` · `/*` 는 둔다.
 *
 * 앞에서부터 한 번 훑으며 따옴표 상태를 따라간다. 그래서 문자열 속 `/*` 가
 * 다음 블록 주석 끝까지 코드를 지우지 않고, 줄 주석 안의 `/*` 도 블록 시작으로
 * 잡히지 않는다.
 *
 * @param {string} source TypeScript 원본.
 * @return {string} 주석이 제거된 소스.
 */
function stripComments(source: string): string {
  let out = "";
  let quote = "";
  let i = 0;
  while (i < source.length) {
    const c = source[i];
    const next = source[i + 1];
    if (quote !== "") {
      out += c;
      // 이스케이프한 글자(`\"` 등)는 문자열을 닫지 않는다.
      if (c === "\\") {
        out += next ?? "";
        i += 2;
        continue;
      }
      if (c === quote) quote = "";
      i += 1;
      continue;
    }
    if (c === "/" && next === "/") {
      // 줄 주석 — 줄바꿈은 남긴다.
      const end = source.indexOf("\n", i);
      i = end === -1 ? source.length : end;
      continue;
    }
    if (c === "/" && next === "*") {
      // 블록 주석 — 앞뒤 낱말이 붙지 않게 공백 하나로 바꾼다.
      const end = source.indexOf("*/", i + 2);
      i = end === -1 ? source.length : end + 2;
      out += " ";
      continue;
    }
    if (c === "\"" || c === "'" || c === "`") quote = c;
    out += c;
    i += 1;
  }
  return out;
}

/**
 * 주석을 지운 소스에서 호출 · 선언 수를 센다.
 *
 * @param {string} code 주석을 지운 소스.
 * @return {DeclarationCount} 호출 수 · `true` 수 · `false` 수.
 */
function countDeclarations(code: string): DeclarationCount {
  return {
    calls: (code.match(CALL_PATTERN) ?? []).length,
    trueCount: (code.match(TRUE_PATTERN) ?? []).length,
    falseCount: (code.match(FALSE_PATTERN) ?? []).length,
  };
}

/**
 * 실제 `src/` 를 `src/…` 경로 → 주석을 지운 소스로 읽는다.
 *
 * @return {Map<string, string>} 경로 → 소스.
 */
function readSources(): Map<string, string> {
  const out = new Map<string, string>();
  for (const file of collectTsFiles(SRC_DIR)) {
    out.set(
      join("src", relative(SRC_DIR, file)),
      stripComments(readFileSync(file, "utf8")),
    );
  }
  return out;
}

/**
 * 예외 목록과 소스를 대조해 위반을 `<경로>: <조건>` 꼴로 모은다.
 *
 * @param {JudgeInput} input 예외 목록 · 소스 · 킷 파일.
 * @return {Array<string>} 위반 목록(없으면 빈 배열).
 */
function judgeAppCheck(input: JudgeInput): string[] {
  const out: string[] = [];
  const seen = new Set<string>();
  const exempt = new Set<string>();
  for (const entry of input.exemptions) {
    const at = `예외 항목 ${entry.file}`;
    if (seen.has(entry.file)) {
      out.push(`${at}: 같은 파일이 두 번 있다`);
      continue;
    }
    seen.add(entry.file);
    if (
      !EXEMPTION_PATH_PATTERN.test(entry.file) ||
      !hasTsSourceExtension(entry.file) ||
      entry.file
        .split("/")
        .some((part) => part === ".." || part === "." || part === "")
    ) {
      out.push(
        `${at}: 경로가 src/ 로 시작하는 ` +
          `${TS_SOURCE_EXTENSIONS.join(" · ")} 상대 경로가 아니다`,
      );
      continue;
    }
    if (input.kitFiles.includes(entry.file)) {
      out.push(`${at}: 킷 파일은 예외로 둘 수 없다`);
      continue;
    }
    // 꼴이 맞는 항목만 예외로 친다 — 나머지는 아래에서 예외 아닌 파일로 판정된다.
    exempt.add(entry.file);
    if (entry.reason.trim() === "") {
      out.push(`${at}: 까닭(reason)이 비었다`);
    }
    if (entry.compensatingControls.trim() === "") {
      out.push(`${at}: 대신 지키는 것(compensatingControls)이 비었다`);
    }
    const code = input.sources.get(entry.file);
    if (code === undefined) {
      out.push(`${at}: 파일이 없다`);
      continue;
    }
    const count = countDeclarations(code);
    if (count.calls === 0) {
      out.push(`${at}: onCall 호출이 없다`);
      continue;
    }
    if (count.falseCount !== count.calls || count.trueCount > 0) {
      out.push(
        `${at}: onCall ${count.calls} · enforceAppCheck: false ` +
          `${count.falseCount} · true ${count.trueCount} — 모든 callable 이 ` +
          "false 여야 한다",
      );
    }
  }
  for (const [file, code] of input.sources) {
    if (ALIAS_PATTERN.test(code)) {
      out.push(`${file}: onCall 을 다른 이름으로 import 했다 — 이름 그대로 쓴다`);
    }
    if (exempt.has(file)) continue;
    const count = countDeclarations(code);
    if (count.trueCount !== count.calls || count.falseCount > 0) {
      const head =
        `${file}: onCall ${count.calls} · enforceAppCheck: true ` +
        `${count.trueCount} · false ${count.falseCount} — `;
      // 호출이 없는 파일의 리터럴은 공유 옵션 상수 꼴이라 따로 알린다.
      out.push(
        head +
          (count.calls === 0 ?
            "callable 밖에 enforceAppCheck 리터럴이 있다(옵션은 callable " +
              "호출에 바로 적는다)" :
            "모든 callable 이 true 여야 한다(예외는 app_check_exemptions.ts)"),
      );
    }
  }
  return out;
}

/**
 * 합성 판정 입력을 만든다.
 *
 * @param {Record<string, string>} sources `src/…` 경로 → 소스(주석 포함).
 * @param {Array<AppCheckExemption>} exemptions 예외 목록.
 * @return {JudgeInput} 판정 입력(킷 파일은 `src/kit.ts` 하나).
 */
function fixture(
  sources: Record<string, string>,
  exemptions: AppCheckExemption[] = [],
): JudgeInput {
  const map = new Map<string, string>();
  for (const [file, code] of Object.entries(sources)) {
    map.set(file, stripComments(code));
  }
  return {exemptions, sources: map, kitFiles: ["src/kit.ts"]};
}

/**
 * 합성 예외 항목을 만든다.
 *
 * @param {string} file 경로.
 * @return {AppCheckExemption} 칸을 채운 항목.
 */
function entry(file: string): AppCheckExemption {
  return {file, reason: "까닭", compensatingControls: "권한 검사"};
}

const ON = "onCall({enforceAppCheck: true}, () => 1);\n";
const OFF = "onCall({enforceAppCheck: false}, () => 1);\n";
const BARE = "onCall(() => 1);\n";

describe("App Check enforcement sentinel", () => {
  const sources = readSources();

  it("src/ 아래에 onCall 선언이 실제로 존재한다 (sentinel 자체 sanity)", () => {
    const withCall = [...sources.values()].filter(
      (code) => countDeclarations(code).calls > 0,
    );
    // 0이면 본 sentinel 이 아무것도 검사하지 않는 상태이므로 즉시 RED.
    expect(withCall.length).toBeGreaterThan(0);
  });

  it("onCall 을 선언한 모든 파일이 enforceAppCheck: true 를 지정한다", () => {
    expect(
      judgeAppCheck({
        exemptions: APP_CHECK_EXEMPTIONS,
        sources,
        kitFiles: KIT_CALLABLE_FILES,
      }),
    ).toEqual([]);
  });
});

const describeMaintainer = existsSync(MAINTAINER_TREE_MARKER) ?
  describe :
  describe.skip;

describeMaintainer("App Check sentinel — 킷 판 대조(유지보수자 트리)", () => {
  it("킷 callable 파일 상수 == src/ 의 onCall 파일 집합", () => {
    const actual = [...readSources()]
      .filter(([, code]) => countDeclarations(code).calls > 0)
      .map(([file]) => file)
      .sort();
    expect(actual).toEqual([...KIT_CALLABLE_FILES].sort());
  });

  it("킷 판 예외 목록은 비었다", () => {
    expect(APP_CHECK_EXEMPTIONS).toEqual([]);
  });
});

describe("App Check sentinel 판정 함수 — 합성 입력", () => {
  it("SENT-J01: 예외 없음 · 모두 true → 통과", () => {
    expect(judgeAppCheck(fixture({"src/a.ts": ON + ON}))).toEqual([]);
  });

  it("SENT-J02: 예외 아닌 파일에 true 와 false 가 섞이면 실패", () => {
    expect(judgeAppCheck(fixture({"src/a.ts": ON + OFF}))).toEqual([
      expect.stringContaining(
        "src/a.ts: onCall 2 · enforceAppCheck: true 1 · false 1",
      ),
    ]);
  });

  it("SENT-J03: 예외 아닌 파일에 옵션을 빠뜨린 callable 이 있으면 실패", () => {
    expect(judgeAppCheck(fixture({"src/a.ts": ON + BARE}))).toEqual([
      expect.stringContaining(
        "src/a.ts: onCall 2 · enforceAppCheck: true 1 · false 0",
      ),
    ]);
  });

  it("SENT-J04: 예외 아닌 파일의 false 하나도 실패", () => {
    expect(judgeAppCheck(fixture({"src/a.ts": OFF}))).toEqual([
      expect.stringContaining(
        "src/a.ts: onCall 1 · enforceAppCheck: true 0 · false 1",
      ),
    ]);
  });

  it("SENT-J05: 예외 파일의 callable 이 모두 false → 통과", () => {
    expect(
      judgeAppCheck(fixture({"src/a.ts": OFF + OFF}, [entry("src/a.ts")])),
    ).toEqual([]);
  });

  it("SENT-J06: 적은 파일이 없으면 실패", () => {
    expect(
      judgeAppCheck(fixture({"src/b.ts": ON}, [entry("src/a.ts")])),
    ).toEqual(["예외 항목 src/a.ts: 파일이 없다"]);
  });

  it("SENT-J07: 적은 파일에 onCall 호출이 없으면 실패", () => {
    expect(
      judgeAppCheck(
        fixture({"src/a.ts": "// onCall(\nexport const x = 1;\n"}, [
          entry("src/a.ts"),
        ]),
      ),
    ).toEqual(["예외 항목 src/a.ts: onCall 호출이 없다"]);
  });

  it("SENT-J08: 예외 파일에 옵션을 빠뜨린 callable 이 있으면 실패", () => {
    expect(
      judgeAppCheck(fixture({"src/a.ts": OFF + BARE}, [entry("src/a.ts")])),
    ).toEqual([
      expect.stringContaining(
        "예외 항목 src/a.ts: onCall 2 · enforceAppCheck: false 1 · true 0",
      ),
    ]);
  });

  it("SENT-J09: 예외 파일에 true 가 있으면 실패", () => {
    expect(
      judgeAppCheck(fixture({"src/a.ts": OFF + ON}, [entry("src/a.ts")])),
    ).toEqual([
      expect.stringContaining(
        "예외 항목 src/a.ts: onCall 2 · enforceAppCheck: false 1 · true 1",
      ),
    ]);
  });

  it("SENT-J09b: 예외 파일에 호출 없는 true 리터럴이 있어도 실패", () => {
    const stray = "const o = {enforceAppCheck: true};\n";
    expect(
      judgeAppCheck(fixture({"src/a.ts": OFF + stray}, [entry("src/a.ts")])),
    ).toEqual([
      expect.stringContaining(
        "예외 항목 src/a.ts: onCall 1 · enforceAppCheck: false 1 · true 1",
      ),
    ]);
  });

  it("SENT-J04b: 예외 아닌 파일에 호출 없는 false 리터럴이 있어도 실패", () => {
    const stray = "const o = {enforceAppCheck: false};\n";
    expect(judgeAppCheck(fixture({"src/a.ts": ON + stray}))).toEqual([
      expect.stringContaining(
        "src/a.ts: onCall 1 · enforceAppCheck: true 1 · false 1",
      ),
    ]);
  });

  it("SENT-J10: 까닭 · 대신 지키는 것이 공백뿐이면 각각 실패", () => {
    const blank = {file: "src/a.ts", reason: " ", compensatingControls: "\t"};
    expect(judgeAppCheck(fixture({"src/a.ts": OFF}, [blank]))).toEqual([
      "예외 항목 src/a.ts: 까닭(reason)이 비었다",
      "예외 항목 src/a.ts: 대신 지키는 것(compensatingControls)이 비었다",
    ]);
  });

  it("SENT-J11: 같은 파일이 두 번 있으면 실패", () => {
    expect(
      judgeAppCheck(
        fixture({"src/a.ts": OFF}, [entry("src/a.ts"), entry("src/a.ts")]),
      ),
    ).toEqual(["예외 항목 src/a.ts: 같은 파일이 두 번 있다"]);
  });

  it.each([
    "functions/src/a.ts",
    "./src/a.ts",
    "src/../src/a.ts",
    "src/./a.ts",
    "src//a.ts",
    "/abs/src/a.ts",
    "src/a.js",
    "src\\a.ts",
    "src/sub\\a.ts",
    "a.ts",
  ])("SENT-J12: 경로 꼴이 아니면 실패 — %s", (file) => {
    expect(judgeAppCheck(fixture({"src/a.ts": ON}, [entry(file)]))).toEqual([
      `예외 항목 ${file}: 경로가 src/ 로 시작하는 ` +
        ".ts · .mts · .cts · .tsx 상대 경로가 아니다",
    ]);
  });

  it.each(["src/x.mts", "src/x.cts", "src/x.tsx", "src/sub/x.mts"])(
    "SENT-J23: 예외 경로는 .ts 밖의 수집 확장자도 받는다 — %s",
    (file) => {
      expect(judgeAppCheck(fixture({[file]: OFF}, [entry(file)]))).toEqual([]);
    },
  );

  it.each(["src/x.mjs", "src/x.jsx", "src/x_ts", "src/x.ts.bak"])(
    "SENT-J24: 예외 경로는 수집 확장자 밖을 받지 않는다 — %s",
    (file) => {
      expect(judgeAppCheck(fixture({"src/a.ts": ON}, [entry(file)]))).toEqual([
        `예외 항목 ${file}: 경로가 src/ 로 시작하는 ` +
          ".ts · .mts · .cts · .tsx 상대 경로가 아니다",
      ]);
    },
  );

  it("SENT-J14: 문자열 속 /* 뒤의 옵션을 빠뜨린 callable 도 실패", () => {
    const code =
      "const MIME = \"image/*\";\n" +
      "export const b = onCall(async () => 1);\n" +
      "/** 켠 callable. */\n" +
      "export const a = onCall({enforceAppCheck: true}, h);\n";
    expect(judgeAppCheck(fixture({"src/a.ts": code}))).toEqual([
      expect.stringContaining("src/a.ts: onCall 2 · enforceAppCheck: true 1"),
    ]);
  });

  it("SENT-J15: 줄 끝 주석 속 /* 뒤의 옵션을 빠뜨린 callable 도 실패", () => {
    const code =
      "export const a = onCall({enforceAppCheck: true}, h); // assets/*.png\n" +
      "export const b = onCall(async () => 1);\n" +
      "/** doc */\n";
    expect(judgeAppCheck(fixture({"src/a.ts": code}))).toEqual([
      expect.stringContaining("src/a.ts: onCall 2 · enforceAppCheck: true 1"),
    ]);
  });

  it("SENT-J16: callable 하나뿐인 파일도 문자열 속 /* 뒤에서 실패", () => {
    const code =
      "import {onCall} from \"firebase-functions/https\";\n" +
      "const ACCEPT = \"image/*\";\n" +
      "export const b = onCall(async () => 1);\n" +
      "/** doc */\n";
    expect(judgeAppCheck(fixture({"src/a.ts": code}))).toEqual([
      expect.stringContaining("src/a.ts: onCall 1 · enforceAppCheck: true 0"),
    ]);
  });

  // 별칭 첫 글자는 ASCII 낱말 글자가 아닐 수도 있다(`$` · 비ASCII).
  it.each(["defineCallable", "$call", "콜"])(
    "SENT-J17: onCall 을 다른 이름으로 import 하면 실패 — %s",
    (alias) => {
      const code =
        `import {onCall as ${alias}} from "firebase-functions/https";\n` +
        `export const b = ${alias}(async () => 1);\n`;
      expect(judgeAppCheck(fixture({"src/a.ts": code}))).toEqual([
        "src/a.ts: onCall 을 다른 이름으로 import 했다 — 이름 그대로 쓴다",
      ]);
    },
  );

  it("SENT-J18: 예외 아닌 파일에 호출보다 true 가 많으면 실패", () => {
    const extra = "setGlobalOptions({enforceAppCheck: true});\n";
    expect(judgeAppCheck(fixture({"src/a.ts": extra + ON}))).toEqual([
      expect.stringContaining("src/a.ts: onCall 1 · enforceAppCheck: true 2"),
    ]);
  });

  it("SENT-J19: 예외 파일에 호출보다 false 가 많으면 실패", () => {
    const stray = "const o = {enforceAppCheck: false};\n";
    expect(
      judgeAppCheck(fixture({"src/a.ts": OFF + stray}, [entry("src/a.ts")])),
    ).toEqual([expect.stringContaining("onCall 1 · enforceAppCheck: false 2")]);
  });

  it("SENT-J20: 없는 예외 파일 뒤에도 다른 파일을 판정한다", () => {
    expect(
      judgeAppCheck(fixture({"src/b.ts": BARE}, [entry("src/a.ts")])),
    ).toEqual([
      "예외 항목 src/a.ts: 파일이 없다",
      expect.stringContaining("src/b.ts: onCall 1 · enforceAppCheck: true 0"),
    ]);
  });

  it("SENT-J21: callable 없는 파일의 enforceAppCheck 리터럴은 따로 알린다", () => {
    const opts = "export const OPTS = {enforceAppCheck: true} as const;\n";
    expect(judgeAppCheck(fixture({"src/opts.ts": opts}))).toEqual([
      "src/opts.ts: onCall 0 · enforceAppCheck: true 1 · false 0 — " +
        "callable 밖에 enforceAppCheck 리터럴이 있다(옵션은 callable 호출에 " +
        "바로 적는다)",
    ]);
  });

  it("SENT-J22: 같은 파일의 옵션 상수를 callable 둘에 넘기면 실패", () => {
    const code =
      "import {onCall} from \"firebase-functions/https\";\n" +
      "const OPTS = {enforceAppCheck: true};\n" +
      "export const a = onCall(OPTS, h1);\n" +
      "export const b = onCall(OPTS, h2);\n";
    expect(judgeAppCheck(fixture({"src/a.ts": code}))).toEqual([
      "src/a.ts: onCall 2 · enforceAppCheck: true 1 · false 0 — " +
        "모든 callable 이 true 여야 한다(예외는 app_check_exemptions.ts)",
    ]);
  });

  it("SENT-J13: 킷 파일은 false 여도 예외로 둘 수 없다", () => {
    expect(
      judgeAppCheck(fixture({"src/kit.ts": OFF}, [entry("src/kit.ts")])),
    ).toEqual([
      "예외 항목 src/kit.ts: 킷 파일은 예외로 둘 수 없다",
      expect.stringContaining("src/kit.ts: onCall 1"),
    ]);
  });

  it("SENT-J25: 옵션을 켠 옵셔널 체이닝 호출이 옵션 없는 callable 을 가린다", () => {
    const masked = "onCall?.({enforceAppCheck: true}, h);\n";
    expect(judgeAppCheck(fixture({"src/a.ts": masked + BARE}))).toEqual([]);
  });

  it("SENT-J26: 가릴 callable 이 없는 옵셔널 체이닝 호출은 실패", () => {
    const masked = "onCall?.({enforceAppCheck: true}, h);\n";
    expect(judgeAppCheck(fixture({"src/a.ts": masked}))).toEqual([
      "src/a.ts: onCall 0 · enforceAppCheck: true 1 · false 0 — " +
        "callable 밖에 enforceAppCheck 리터럴이 있다(옵션은 callable 호출에 " +
        "바로 적는다)",
    ]);
  });

  it("SENT-J27: 옵셔널 체이닝 호출 하나는 옵션 없는 callable 하나만 가린다", () => {
    const masked = "onCall?.({enforceAppCheck: true}, h);\n";
    expect(judgeAppCheck(fixture({"src/a.ts": masked + BARE + BARE}))).toEqual([
      "src/a.ts: onCall 2 · enforceAppCheck: true 1 · false 0 — " +
        "모든 callable 이 true 여야 한다(예외는 app_check_exemptions.ts)",
    ]);
  });

  it("SENT-J28: 제네릭 안에 괄호가 든 켠 callable 은 통과", () => {
    const code =
      "onCall<Req, Promise<(A | B)[]>>({enforceAppCheck: true}, h);\n";
    expect(judgeAppCheck(fixture({"src/a.ts": code}))).toEqual([]);
  });

  it("SENT-J29: 제네릭 안에 괄호가 든 끈 callable 도 예외 파일로 통과", () => {
    const code =
      "onCall<Req, Promise<(A | B)[]>>({enforceAppCheck: false}, h);\n";
    expect(
      judgeAppCheck(fixture({"src/a.ts": code}, [entry("src/a.ts")])),
    ).toEqual([]);
  });

  it("SENT-J30: 제네릭 안에 괄호가 든 켠 callable 은 옵션 없는 callable 을 가리지 않는다", () => {
    const code = "onCall<(A | B)[]>({enforceAppCheck: true}, h);\n";
    expect(judgeAppCheck(fixture({"src/a.ts": code + BARE}))).toEqual([
      "src/a.ts: onCall 2 · enforceAppCheck: true 1 · false 0 — " +
        "모든 callable 이 true 여야 한다(예외는 app_check_exemptions.ts)",
    ]);
  });

  it("SENT-J31: 이름 가운데 onCall 글자가 든 제네릭의 켠 callable 은 통과", () => {
    const code =
      "onCall<FunctionCallRequest>({enforceAppCheck: true}, h);\n";
    expect(judgeAppCheck(fixture({"src/a.ts": code}))).toEqual([]);
  });

  it("SENT-J32: 이름 가운데 onCall 글자가 든 제네릭의 끈 callable 도 예외 파일로 통과", () => {
    const code =
      "onCall<FunctionCallRequest>({enforceAppCheck: false}, h);\n";
    expect(
      judgeAppCheck(fixture({"src/a.ts": code}, [entry("src/a.ts")])),
    ).toEqual([]);
  });

  it("SENT-J33: 이름 가운데 onCall 글자 든 켠 callable 은 옵션 없는 callable 을 안 가린다", () => {
    const code =
      "onCall<FunctionCallRequest>({enforceAppCheck: true}, h);\n";
    expect(judgeAppCheck(fixture({"src/a.ts": code + BARE}))).toEqual([
      "src/a.ts: onCall 2 · enforceAppCheck: true 1 · false 0 — " +
        "모든 callable 이 true 여야 한다(예외는 app_check_exemptions.ts)",
    ]);
  });
});

describe("App Check sentinel 호출 · 선언 세기 — 합성 입력", () => {
  it.each<[string, string, DeclarationCount]>([
    ["제네릭", "onCall<Req>({enforceAppCheck: true}, h);",
      {calls: 1, trueCount: 1, falseCount: 0}],
    ["중첩 제네릭",
      "onCall<Record<string, Foo<Bar>>>({enforceAppCheck: true}, h);",
      {calls: 1, trueCount: 1, falseCount: 0}],
    ["문자열 속 onCall< 뒤 두 호출",
      "const s = \"onCall<Req>\";\n" + ON + BARE +
        "const m = new Map<string, number>();\n",
      {calls: 2, trueCount: 1, falseCount: 0}],
    ["한 문장 속 typeof onCall< 뒤 두 호출",
      "export const x = [typeof onCall<Req>, " +
        "onCall({enforceAppCheck: true}, h), onCall(() => (1))];",
      {calls: 2, trueCount: 1, falseCount: 0}],
    ["함수 타입 제네릭", "onCall<(x: number) => void>(h);",
      {calls: 1, trueCount: 0, falseCount: 0}],
    ["세미콜론 든 객체 타입 제네릭",
      "onCall<{a: string; b: number}>({enforceAppCheck: true}, h);",
      {calls: 1, trueCount: 1, falseCount: 0}],
    ["문자열 리터럴 타입 제네릭", "onCall<\"a\">(h);",
      {calls: 1, trueCount: 0, falseCount: 0}],
    ["괄호 든 중첩 제네릭", "onCall<R, Promise<(A | B)[]>>(h);",
      {calls: 1, trueCount: 0, falseCount: 0}],
    ["옵션 없는 세미콜론 든 객체 타입 제네릭",
      "onCall<{a: string; b: number}>(h);",
      {calls: 1, trueCount: 0, falseCount: 0}],
    ["쉼표 든 중첩 제네릭", "onCall<Map<string, number>>(h);",
      {calls: 1, trueCount: 0, falseCount: 0}],
    ["여러 줄 제네릭", "onCall<\n  Req,\n  (A | B)[]\n>(h);",
      {calls: 1, trueCount: 0, falseCount: 0}],
    ["Genkit 괄호 든 제네릭", "onCallGenkit<(A | B)[]>(h);",
      {calls: 1, trueCount: 0, falseCount: 0}],
    ["닫는 괄호 든 제네릭", "onCall<\")\">(h);",
      {calls: 1, trueCount: 0, falseCount: 0}],
    ["여는 괄호 든 제네릭", "onCall<\"(\">(h);",
      {calls: 1, trueCount: 0, falseCount: 0}],
    ["제네릭 안 onCall 글자", "onCall<typeof onCallHelper>(h);",
      {calls: 0, trueCount: 0, falseCount: 0}],
    ["이름 가운데 onCall 글자 든 제네릭", "onCall<FunctionCallRequest>(h);",
      {calls: 1, trueCount: 0, falseCount: 0}],
    ["밑줄 뒤 onCall 글자 든 제네릭", "onCall<typeof _onCallHelper>(h);",
      {calls: 1, trueCount: 0, falseCount: 0}],
    ["점 뒤 onCall 글자 든 제네릭", "onCall<typeof x.onCallHelper>(h);",
      {calls: 0, trueCount: 0, falseCount: 0}],
    ["제네릭 안 Call 글자", "onCall<CallRequest>(h);",
      {calls: 1, trueCount: 0, falseCount: 0}],
    ["제네릭 안 낱말 첫 nCall 글자", "onCall<typeof nCallX>(h);",
      {calls: 1, trueCount: 0, falseCount: 0}],
    ["제네릭 안 onCal 글자", "onCall<typeof onCalc>(h);",
      {calls: 1, trueCount: 0, falseCount: 0}],
    ["여러 줄 옵션",
      "onCall(\n  {\n    enforceAppCheck: true,\n    secrets: [S],\n" +
        "  },\n  h,\n);",
      {calls: 1, trueCount: 1, falseCount: 0}],
    ["import 줄",
      "import {onCall, HttpsError} from \"firebase-functions/https\";",
      {calls: 0, trueCount: 0, falseCount: 0}],
    ["줄 주석", "// onCall({enforceAppCheck: false}, h);",
      {calls: 0, trueCount: 0, falseCount: 0}],
    ["블록 주석", "/** onCall({enforceAppCheck: false}, h); */",
      {calls: 0, trueCount: 0, falseCount: 0}],
    ["줄 끝 주석", "onCall({}, h); // enforceAppCheck: true",
      {calls: 1, trueCount: 0, falseCount: 0}],
    ["문자열 속 // · /*",
      "const u = \"https://x/*\"; onCall({enforceAppCheck: true}, h);",
      {calls: 1, trueCount: 1, falseCount: 0}],
    ["템플릿 속 /*", "const t = `a/*`; onCall({enforceAppCheck: true}, h);",
      {calls: 1, trueCount: 1, falseCount: 0}],
    ["이스케이프한 따옴표",
      "const s = \"a\\\"/*\"; onCall({enforceAppCheck: true}, h);",
      {calls: 1, trueCount: 1, falseCount: 0}],
    ["작은따옴표 속 /*",
      "const s = 'a/*'; onCall(h);\n/** d */\n" +
        "onCall({enforceAppCheck: true}, h);",
      {calls: 2, trueCount: 1, falseCount: 0}],
    ["블록 주석 바로 뒤 호출",
      "const f = () => {return/**/onCall({enforceAppCheck: true}, h);};",
      {calls: 1, trueCount: 1, falseCount: 0}],
    ["문자열 속", "const s = \"onCall(\";",
      {calls: 1, trueCount: 0, falseCount: 0}],
    ["다른 식별자", "onCallX({enforceAppCheck: true}, h); myonCall(h);",
      {calls: 0, trueCount: 1, falseCount: 0}],
    ["v1 꼴", "functions.https.onCall(h);",
      {calls: 1, trueCount: 0, falseCount: 0}],
    ["Genkit", "onCallGenkit({enforceAppCheck: true}, flow);",
      {calls: 1, trueCount: 1, falseCount: 0}],
    ["옵셔널 체이닝 호출", "onCall?.(h);",
      {calls: 0, trueCount: 0, falseCount: 0}],
    ["제네릭 뒤 옵셔널 체이닝 호출", "onCall<R>?.(h);",
      {calls: 0, trueCount: 0, falseCount: 0}],
    ["non-null 단언 호출", "onCall!(h);",
      {calls: 0, trueCount: 0, falseCount: 0}],
    ["공백 없음 · 콜론 앞 공백", "{enforceAppCheck:true} {enforceAppCheck : true}",
      {calls: 0, trueCount: 2, falseCount: 0}],
    ["false 여러 개", OFF + OFF + OFF,
      {calls: 3, trueCount: 0, falseCount: 3}],
    ["true 뒤 글자", "{enforceAppCheck: trueish}",
      {calls: 0, trueCount: 0, falseCount: 0}],
  ])("SENT-C: %s", (_label, source, expected) => {
    expect(countDeclarations(stripComments(source))).toEqual(expected);
  });
});

describe("App Check sentinel 파일 수집 — 임시 디렉터리", () => {
  it("SENT-F01: .ts · .mts · .cts · .tsx 를 하위 폴더까지 모으고 다른 확장자는 뺀다", () => {
    const dir = mkdtempSync(join(tmpdir(), "app-check-collect-"));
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

describe("App Check sentinel 의 stripComments — 주석 제거 순서", () => {
  it("T-32-SENT-05: 줄 주석이 먼저 지워지고 두 종류 모두 지워진다", () => {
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
