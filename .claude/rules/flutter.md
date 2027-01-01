---
paths:
  - "**/*.dart"
---

# Dart/Flutter Coding Style

## Formatting
- `dart format` 기본 설정 준수 (줄 길이 80자)
- trailing comma 사용 (위젯 트리 가독성)
- import 순서: dart: → package: → relative, 각 그룹 사이 빈 줄
- relative import 사용 (같은 패키지 내)
- Material 위젯은 `package:material_ui/material_ui.dart` 에서 import — `package:flutter/material.dart` 는 사용 중단이라 analyze 가 실패한다

## Naming
- 변수/함수/매개변수: camelCase
- 클래스/enum/typedef: PascalCase
- 상수: camelCase (`lowerCamelCase`, UPPER_SNAKE_CASE 아님)
- 파일명: snake_case (`my_widget.dart`)
- private: _single_leading_underscore
- bool 변수/getter: `is`, `has`, `should` 접두사 권장

## Dart Idioms
- `final` 기본 사용 — 재할당 필요 시에만 `var`
- `const` 생성자 적극 활용 (위젯, 값 객체)
- null safety 활용: `?.`, `??`, `?..`, `!`(최소한으로)
- `late` 사용 최소화 — 가능하면 nullable + null check
- collection literal 사용: `[]`, `{}`, `<String, int>{}`
- cascade notation (`..`) 활용
- `switch` expression 사용 (Dart 3.0+)
- pattern matching 활용 (Dart 3.0+)
- `sealed class` > abstract class (exhaustive switch용)
- extension method로 유틸리티 정리
- `typedef` > inline function type (복잡한 콜백)

## Type & Null Safety
- 타입 추론 가능해도 public API에는 명시적 타입 선언
- `dynamic` 사용 금지 — 필요 시 `Object?`
- `as` 캐스팅 최소화 — pattern matching 또는 `is` 체크
- non-nullable 기본 — `?` 는 진짜 null이 가능한 경우만

## Documentation
- 모든 public API에 doc comment (`///`) 작성
- 첫 줄: 한 문장 요약 (마침표로 끝)
- 길면 요약 + 빈 줄 + 상세
- `[]`로 다른 식별자 참조: `/// [MyWidget]을 참조`

## Structure
- 파일 당 하나의 public 클래스/위젯 권장
- part/part of 사용 금지 — 별도 파일로 분리
- barrel file (`export`) 남용 금지 — 필요한 곳에서 직접 import

## Error Handling
- `catch (e)` 보다 구체적 예외 타입 사용
- `rethrow` > `throw e` (스택 트레이스 보존)
- Result 패턴 또는 sealed class로 에러 모델링 권장

# Flutter Widget Guidelines

## Widget 구조
- StatelessWidget 우선 — 상태 필요 시 ConsumerWidget(Riverpod)
- 위젯 트리 깊이 줄이기 — 메서드 추출보다 별도 위젯 클래스로 분리
- `build()` 메서드는 가볍게 — 로직은 provider 또는 별도 클래스로
- `const` 생성자 적극 사용 (불필요한 리빌드 방지)

## Key 사용
- ListView/GridView 아이템에 `ValueKey` 필수
- 동적 위젯 교체 시 `Key` 명시

## Performance
- `const` 위젯으로 리빌드 범위 최소화
- 큰 리스트: `ListView.builder` / `GridView.builder` 사용
- 무거운 연산: `compute()` 또는 Isolate 사용
- 이미지: `cached_network_image` 사용

## Common UI Patterns
- 에러: 재시도 버튼이 포함된 에러 위젯 사용
- 빈 상태: 빈 상태 전용 위젯 제공
- AsyncValue: `.when()` 사용, `.value!` 직접 접근 금지

# Project Structure

## Feature-First Architecture
- 한 feature 안에서만 사용되는 provider/widget은 해당 feature 내에 배치
- feature 간 공유 필요 시 shared/ 또는 core/로 이동
- feature 간 직접 import 최소화 — core/ 또는 shared/를 통해 연결

## Routing
- go_router 사용 (Navigator 2.0 직접 사용 금지)
- 라우트 정의: `lib/core/router/`에 집중

## Data Modeling
- 불변 모델: freezed 사용 (`@freezed` class)
- JSON 직렬화: json_serializable (`@JsonSerializable`)
- 모델 파일 위치: 해당 feature의 data/ 또는 domain/
- toJson/fromJson은 generated 코드 사용 — 수동 작성 금지

# Riverpod

## Provider 정의
- riverpod_generator (`@riverpod`) 사용 — 수동 Provider 선언 금지
- Provider 파일 위치: feature별 디렉토리에 배치

## Provider 종류 (generated)
- `@riverpod` 함수 → 자동으로 AutoDispose 적용
- `@Riverpod(keepAlive: true)` → 앱 생명주기 동안 유지할 때만
- class 기반 `@riverpod` → 상태 변경 메서드가 필요할 때

## 상태 관리 패턴
- UI 로직: Provider에 위임 — Widget에 비즈니스 로직 금지
- AsyncValue 패턴: `.when(data:, loading:, error:)` 사용
- ref.watch (build 내) / ref.listen (사이드 이펙트) / ref.read (이벤트 핸들러)
- ref.read는 build 내에서 사용 금지

## 네이밍
- Provider 함수명: 역할 기반 (`fetchUser`, `userList`, `authState`) — 전역 규칙 「함수명은 동사로 시작」 의 **예외** (생성되는 `xxxProvider` 이름이 상태를 가리키는 Riverpod 관례). provider 가 아닌 일반 함수 · 메서드는 동사 규칙을 따른다.
- generated provider 변수: 함수명 + `Provider` (자동 생성)

## 테스트
- `ProviderContainer`로 provider 단위 테스트
- `overrides`로 의존성 주입/목킹

# Flutter Runtime & Tooling (FVM)

## Runtime
- Flutter 버전 관리: FVM (시스템 Flutter 직접 사용 금지)
- 프로젝트 Flutter 버전: `.fvmrc` 파일로 고정
- Flutter 명령 실행: `fvm flutter <command>`
- Dart 명령 실행: `fvm dart <command>`

## dart MCP 사용 범위
- 심볼 · 타입 · 문서 조회는 dart MCP 우선 — `lsp` 도구의 `resolveWorkspaceSymbol` · `hover` · `signatureHelp` 명령. 도구가 deferred 목록에만 보이면 ToolSearch `select:mcp__dart__lsp` 로 먼저 로드한 뒤 호출한다.
- 식별자 이름이 불확실할 때 `grep` 보다 정확하다: 심볼 검색은 부분 일치 · 대소문자 무시로 찾고, `hover` 는 `.pub-cache` 의 패키지 선언까지 해석한다.
- 빌드 · analyze · test · format · build_runner 는 기존대로 `fvm` Bash 명령을 쓴다 — 게이트 판정이 종료 코드 기준이므로 MCP 결과로 대체하지 않는다.
- dart MCP 서버는 `.mcp.json` 에서 `.fvm/flutter_sdk/bin/dart mcp-server` 로 실행된다 — FVM 이 관리하는 SDK 그대로이므로 아래 「금지 사항」 과 충돌하지 않는다.
- GSD subagent 는 `tools:` 허용 목록에 dart MCP 가 없어 호출할 수 없다 — subagent 는 Bash 경로를 그대로 쓴다.

## 코드 생성 (build_runner)
- Riverpod, Freezed, json_serializable 등 코드 생성 시:
  `fvm dart run build_runner build --delete-conflicting-outputs`
- 개발 중: `fvm dart run build_runner watch --delete-conflicting-outputs`
- 생성 파일(`*.g.dart`, `*.freezed.dart`, `*.gr.dart`, `*.gen.dart`)은 절대 직접 읽거나 수정 금지
- 생성 파일에 문제가 있으면 원본 소스를 수정 후 build_runner 재실행
- 생성 파일은 코드 리뷰/분석 대상에서 제외
- 생성 파일은 커밋하지 않는다 (.gitignore 대상)

## Linting
- 커스텀 lint 패키지: `woody_lints` — 공개 GitHub 저장소 `https://github.com/woodkill/woody_lints.git`, `pubspec.yaml` 에 `ref: v2.0.0`(tag)으로 고정
- `analysis_options.yaml` 은 `include: package:woody_lints/recommended.yaml` (기본 규칙 · riverpod_lint plugin · 코드 생성 설정) — riverpod_lint 는 프리셋의 `plugins:` 로 받으므로 `dev_dependencies` 에 따로 두지 않는다
- 프로젝트별 끄기: 규칙은 `linter: rules:` 에 `<규칙>: false`(맵 문법), plugin 진단은 최상위 `plugins:` → `riverpod_lint:` 에 `version` 과 `diagnostics:` 를 함께(`version` 없으면 무시됨)
- 무시 주석은 바로 윗줄에 이유 주석을 둔다(`document_ignores`) · plugin 진단은 `riverpod_lint/<규칙>` 접두사
- 자동 수정: `fvm dart fix --apply` (riverpod_lint 진단은 고치지 않음)
- lint 규칙 자체를 수정하려면 `woody_lints` 저장소에서 새 tag → 킷 `ref:` 를 그 tag 로 → `fvm flutter pub get` → `pubspec.lock` 과 함께 커밋
- 검사: `fvm flutter analyze` 와 `fvm dart analyze` 둘 다 0 — `fvm dart analyze` 는 info 가 있어도 종료 코드가 0 이므로 `No issues found!` 줄로 판정한다

## FlutterFire CLI
- `flutterfire` 명령을 직접 실행하지 않는다 — PATH에 `~/.pub-cache/bin`을 추가하지 않음
- FVM이 관리하는 Dart를 통해 실행: `fvm dart pub global run flutterfire_cli:flutterfire`
- 프로젝트에 alias가 등록되어 있음: `fff` = `fvm dart pub global run flutterfire_cli:flutterfire`
- FlutterFire configure 실행 시: `fff configure --project=<id> --out=<path> ...`
- FlutterFire CLI 설치/업데이트: `fvm dart pub global activate flutterfire_cli`

## 금지 사항
- 시스템 Flutter 직접 사용 금지 — 항상 `fvm flutter`
- `dart pub` 직접 사용 금지 — 항상 `fvm dart`
- `flutterfire` 직접 실행 금지 — 항상 `fff` alias 사용 (FVM Dart 경유)
- `.fvm/` 디렉토리 커밋 금지 (`.gitignore`에 추가)
