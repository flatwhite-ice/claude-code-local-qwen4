# Claude Code를 로컬 LLM(qwen4)으로 사용하기

이 문서는 Claude Code를 Anthropic 서버 대신 사용자의 Mac에서 실행되는 모델에 연결하여 사용하는 방법을 정리한 안내서입니다. 초기 설정 과정, 스크립트의 동작, 설정 변경 방법, 문제 발생 시 확인 사항을 차례로 설명합니다. (바로 실행하려는 경우에는 루트의 `README.md`를 참고하시기 바랍니다.)

## 동작 방식

```
Claude Code ── Anthropic API 형식 ──▶ LM Studio (localhost:1234) ──▶ qwen4-35b-a3b
```

Claude Code는 기본적으로 Anthropic 서버에 요청을 전송합니다. 스크립트는 이 요청 주소를 LM Studio로 변경하며, LM Studio는 전달받은 요청을 로컬 모델에 전달합니다. 따라서 코드와 대화 내용은 사용자의 컴퓨터 외부로 노출되지 않습니다.

## 파일 구성

```
qwen4/
├── README.md                       프로젝트 소개
├── claude-lllm.sh                  Claude Code 실행 스크립트
├── claude-lllm-spring.sh           위 스크립트 + Spring 개발용 사전 허용 명령
├── claude-local-llm-guide.html     이 문서의 HTML 버전
├── qwen4-local/
│   ├── claude-local-llm-guide.md   이 문서
│   ├── qwen4-chat-template.jinja
│   └── build-guide-html.py         이 문서로 HTML 버전을 생성하는 스크립트
└── build.gradle.kts, src/ …        실습용 Kotlin + Spring Boot 프로젝트
```

## 준비

### Mac 사양

통합 메모리 32GB의 M1 Pro에서 기본 설정(Q4_K_M, 컨텍스트 131,072)으로 정상 동작하는 것을 확인하였습니다. 모델 파일은 약 37GB로 메모리 용량보다 크기 때문에, 일부를 디스크에서 읽어 오며 동작합니다. 실행 중에는 브라우저나 IDE처럼 메모리 사용량이 많은 애플리케이션을 가급적 종료하시기 바랍니다. 디스크 여유 공간은 약 40GB가 필요합니다.

모델을 로드하기 전에 필요한 메모리 용량을 미리 확인할 수 있습니다.

```bash
~/.lmstudio/bin/lms load qwen/qwen4-35b-a3b -c 131072 --estimate-only
```

### Claude Code 설치

```bash
curl -fsSL https://claude.ai/install.sh | bash
claude --version
```

### LM Studio 설치

[lmstudio.ai](https://lmstudio.ai)에서 LM Studio를 내려받아 설치한 후, 앱을 한 번 실행합니다. 최초 실행 시 명령줄 도구 `lms`가 `~/.lmstudio/bin/lms`에 설치됩니다. 스크립트는 이 경로를 직접 사용하므로 PATH에 등록하지 않아도 됩니다. 터미널에서 `lms` 명령을 바로 사용하려면 아래 명령을 실행한 후 새 터미널을 여십시오.

```bash
~/.lmstudio/bin/lms bootstrap
```

Claude Code는 Anthropic API 형식(`/v1/messages`)으로 요청을 전송합니다. 이 형식을 처리하려면 최신 버전의 LM Studio가 필요합니다.

### 모델 내려받기

스크립트는 모델이 이미 설치되어 있다는 전제로 동작하므로, 최초 1회는 모델을 직접 내려받아야 합니다.

```bash
~/.lmstudio/bin/lms get qwen/qwen4-35b-a3b
```

MLX와 GGUF 형식 중 하나를 선택하라는 안내가 표시되면 기본 선택 항목을 그대로 사용하면 됩니다. LM Studio 앱의 Discover 화면에서 `qwen4-35b-a3b`를 검색하여 내려받을 수도 있습니다. 내려받기가 끝나면 `~/.lmstudio/bin/lms ls`를 실행하여 목록에 모델이 표시되는지 확인하시기 바랍니다.

### 채팅 템플릿 변경

Claude Code와 함께 사용하려면 이 모델의 채팅 템플릿을 `qwen4-local/qwen4-chat-template.jinja`의 내용으로 변경해야 합니다. 이 단계를 생략하면 도구 호출이 정상적으로 동작하지 않을 수 있습니다.

1. LM Studio 앱에서 `qwen/qwen4-35b-a3b` 모델의 설정을 엽니다.
2. Advanced → Chat Template의 기존 내용을 삭제하고 템플릿 파일의 내용을 붙여 넣습니다. `qwen4` 폴더에서 아래 명령을 실행하면 파일 내용이 클립보드에 복사됩니다.

   ```bash
   pbcopy < qwen4-local/qwen4-chat-template.jinja
   ```

3. 설정을 저장한 후 모델을 다시 로드합니다.

   ```bash
   FORCE_RELOAD=1 ./claude-lllm.sh
   ```

메뉴 이름은 LM Studio 버전에 따라 다소 다를 수 있습니다. 템플릿은 모델 설정에 저장되므로 실행할 때마다 다시 입력할 필요는 없습니다.

템플릿의 주요 동작은 다음과 같습니다.

- 도구 정의를 `<tools>` 태그 안에 JSON 형식으로 나열합니다.
- 도구 호출을 `<tool_call>`, `<function=이름>`, `<parameter=인자>` 형태의 XML로 변환합니다. 인자는 객체(dict) 형식만 허용합니다.
- 도구 결과는 `tool_call_id`로 대응 관계가 확인되면 호출 순서대로 정렬합니다.
- 추론 강도의 기본값은 `high`이며, `reasoning_effort`(xhigh, high, low, off)로 변경할 수 있습니다. 이전 턴의 추론 내용은 삭제하지 않고 유지합니다.
- 역할은 system, developer(system으로 처리), user, assistant, tool만 허용하며, 그 밖의 역할이 입력되면 오류를 반환합니다.

## 실행

```bash
cd qwen4
./claude-lllm.sh            # 기본 실행
./claude-lllm-spring.sh     # Gradle, Maven, Git 조회 명령을 승인 없이 실행
```

Claude Code는 실행한 폴더를 작업 대상으로 인식합니다. 따라서 작업할 프로젝트 폴더에서 실행하시기 바랍니다. 다른 프로젝트에서 사용할 때에는 해당 폴더로 이동한 후 스크립트를 실행합니다.

```bash
cd ~/work/my-app
./claude-lllm-spring.sh
```

최초 실행 시에는 모델을 메모리에 로드하므로 시간이 소요됩니다. 이후 실행부터는 이미 로드된 모델을 그대로 사용합니다.

## 스크립트가 하는 일

두 스크립트는 대부분 동일합니다. 차이점은 `claude-lllm-spring.sh`가 Claude Code를 실행할 때 사전 허용 명령 목록을 함께 전달한다는 점뿐입니다.

### LM Studio 서버 실행

`http://localhost:1234/v1/models`가 응답하지 않으면 `lms server start`로 서버를 실행합니다. 서버가 이미 실행 중이면 이 단계를 건너뜁니다.

### 모델 로드

`qwen-local`이라는 이름으로 로드된 모델이 없으면 다른 모델을 모두 언로드한 후 지정한 모델을 새로 로드합니다. 이미 로드되어 있으면 모델, 컨텍스트 길이, 슬롯 수를 요청한 값과 비교하여, 하나라도 다를 경우에만 다시 로드합니다.

```
▶ 설정 변경 감지: qwen/qwen4-35b-a3b (ctx=131072, parallel=1) → qwen/qwen4-35b-a3b (ctx=65536, parallel=1)
▶ qwen/qwen4-35b-a3b 로드 (ctx=65536, parallel=1)
```

설정 비교에는 `jq`를 사용합니다. `jq`는 macOS 15부터 기본으로 포함되어 있습니다. `jq`가 없으면 경고만 표시하고 다음 단계로 진행하므로, 설정을 변경한 경우에는 `FORCE_RELOAD=1`을 지정하여 실행하시기 바랍니다.

모델을 로드할 때 사용하는 옵션은 다음 세 가지입니다.

- `--identifier qwen-local`: API에서 사용하는 모델 이름입니다. 실제 모델을 변경하더라도 Claude Code는 이 이름만 인식하면 됩니다.
- `-c 131072`: 컨텍스트 길이입니다. `CTX`로 변경할 수 있습니다.
- `--parallel 1`: 동시 처리 슬롯을 하나로 제한합니다. Claude Code는 본 요청 외에도 부가 요청을 전송하는데, 슬롯이 여러 개이면 두 요청이 처리 속도를 나누어 사용하게 됩니다. 직접 비교한 결과 `1`로 설정했을 때 더 안정적이었습니다.

### Claude Code 환경 변수

아래 값은 스크립트가 실행한 Claude Code에만 적용됩니다. 터미널 환경이나 평소 사용하는 Claude Code 설정에는 남지 않습니다.

| 환경 변수 | 값 | 목적 |
|---|---|---|
| `ANTHROPIC_BASE_URL` | `http://localhost:1234` | 요청을 LM Studio로 전송 |
| `ANTHROPIC_AUTH_TOKEN` | `$LMSTUDIO_API_KEY`, 없으면 `lmstudio` | LM Studio 서버 인증용. 인증을 사용하지 않는 경우 임의의 값 사용 가능 |
| `ANTHROPIC_API_KEY` | 해제 | 기존 Anthropic 키가 함께 사용되지 않도록 방지 |
| `ANTHROPIC_MODEL`, `ANTHROPIC_DEFAULT_{OPUS,SONNET,HAIKU}_MODEL` | `qwen-local` | Claude Code가 요청하는 모든 모델을 로컬 모델로 연결 |
| `CLAUDE_CODE_MAX_CONTEXT_TOKENS` | `$CTX` | 자동 압축 기준을 실제 컨텍스트 길이에 맞춤. 일치하지 않으면 압축이 반복됨 |
| `CLAUDE_CODE_MAX_OUTPUT_TOKENS` | `32000` | 응답 하나의 출력 상한. 추론이 길어져도 도구 호출 JSON이 잘리지 않도록 여유를 둠. 상한일 뿐이므로 짧은 응답의 속도에는 영향이 없음 |
| `API_TIMEOUT_MS` | `3600000` (60분) | 로컬 모델은 긴 프롬프트 처리와 출력 생성이 느려 기본값 5분으로는 부족함. 출력 상한 32000 토큰을 모두 생성하는 경우(약 25분)까지 고려함 |
| `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` | `1` | 텔레메트리, 업데이트 확인 등 부가 요청을 비활성화 |

### 권한 모드

Claude Code는 `acceptEdits` 모드로 실행됩니다. 파일 수정은 즉시 적용하고, 셸 명령은 실행 전에 사용자의 승인을 요청합니다.

auto 모드를 사용하지 않는 이유는 다음과 같습니다. auto 모드는 도구를 사용할 때마다 해당 동작이 안전한지 모델에게 별도로 확인합니다. 로컬 환경에서는 이 확인 요청도 같은 모델로 전송되는데, 슬롯이 하나이므로 확인 요청이 들어올 때마다 본 대화의 KV 캐시가 밀려납니다. 그 결과 긴 프롬프트를 매번 처음부터 다시 처리하게 되어 시간 초과가 발생합니다.

### claude-lllm-spring.sh의 사전 허용 명령

Spring 개발에서 자주 사용하는 명령은 승인 없이 실행됩니다. 허용된 명령은 모두 64개입니다.

| 분류 | 명령 |
|---|---|
| Gradle | `./gradlew` build, clean, test, check, bootRun, bootJar, assemble, compileKotlin, compileTestKotlin, ktlintCheck, ktlintFormat, detekt, dependencies, tasks, --version, --stop / `gradle` build, test, --version |
| Maven | `./mvnw`, `mvn` 각각 clean, compile, test-compile, test, package, verify, install, spring-boot:run, dependency:tree, -v, --version |
| JVM | `java -version`, `java --version`, `kotlin -version`, `kotlinc -version` |
| Git | status, diff, log, show, branch --list, add |
| 파일 조회 | ls, pwd, cat, head, tail, wc, grep, rg, tree, which |
| 로컬 서버 확인 | `curl http://localhost…`, `curl -s http://localhost…`, `lsof -i` |

명령의 앞부분만 일치하면 허용됩니다. 예를 들어 `./gradlew test --tests "UserControllerTest"`도 승인 없이 실행됩니다. `&&`나 `;`로 연결한 명령은 각각 따로 검사하므로, 허용된 명령 뒤에 다른 명령을 덧붙여 승인 절차를 우회할 수는 없습니다.

의도적으로 제외한 명령도 있습니다. `rm`, `find`(`-delete`, `-exec` 옵션 사용 가능), `git commit`, `git push`처럼 되돌리기 어려운 명령과, Maven의 `deploy`, `release`처럼 결과물을 외부로 배포하는 목표입니다. 브랜치는 `git branch --list`만 허용하므로 브랜치 삭제 시에는 승인 절차를 거칩니다. Maven `install`은 로컬 저장소(`~/.m2`)에만 기록하므로 허용 목록에 포함하였습니다.

명령의 앞부분이 일치하지 않아 승인 창이 표시되는 경우도 있습니다. `./mvnw -q test`처럼 목표 앞에 옵션을 지정하거나, `./gradlew :app:test`처럼 서브프로젝트를 지정하는 경우입니다. 멀티모듈 프로젝트에서는 `"./gradlew"` 또는 `"./mvnw"` 하나만 등록하여 모든 작업을 허용하는 방법도 있습니다.

허용 목록은 스크립트의 `ALLOW_CMDS` 배열에서 수정합니다. 목록은 `--settings` 옵션으로 전달되므로 개인 설정 파일 `~/.claude/settings.json`은 변경되지 않습니다.

```zsh
ALLOW_CMDS=(
  ...
  "./gradlew jacocoTestReport"   # 추가 예시
  "docker ps"
)
```

## 설정 변경

명령 앞에 `변수=값`을 지정하면 해당 실행에만 적용됩니다. `MODEL`이나 `CTX`를 변경하면 스크립트가 자동으로 모델을 다시 로드하므로, `lms unload`를 별도로 실행할 필요는 없습니다.

| 변수 | 기본값 | 설명 |
|---|---|---|
| `MODEL` | `qwen/qwen4-35b-a3b` | LM Studio 모델 키 (`lms ls`로 확인) |
| `CTX` | `131072` | 컨텍스트 길이(토큰) |
| `PORT` | `1234` | LM Studio 서버 포트 |
| `MAX_OUT` | `32000` | 한 번에 출력하는 최대 토큰 수 |
| `API_TIMEOUT_MS` | `3600000` | 요청 제한 시간(ms) |
| `LMSTUDIO_API_KEY` | `lmstudio` | LM Studio 서버의 인증을 사용하는 경우의 토큰 |
| `FORCE_RELOAD` | `0` | `1`이면 설정이 같아도 모델을 다시 로드 |

주요 사용 예시는 다음과 같습니다.

```bash
# 메모리가 부족하거나 응답이 느린 경우 (32GB 환경에서 우선 권장)
CTX=65536 ./claude-lllm.sh

# 더 작은 모델로 변경 (Qwen3 Coder 30B, 약 17GB). 최초 1회는 모델을 먼저 내려받음
~/.lmstudio/bin/lms get qwen/qwen3-coder-30b
MODEL=qwen/qwen3-coder-30b CTX=65536 ./claude-lllm.sh

# 1234 포트를 다른 프로그램이 사용 중인 경우
PORT=8234 ./claude-lllm.sh

# 출력 길이와 제한 시간 확대
MAX_OUT=64000 API_TIMEOUT_MS=5400000 ./claude-lllm-spring.sh

# 설정은 유지하고 모델만 다시 로드
FORCE_RELOAD=1 ./claude-lllm.sh

# 여러 설정을 함께 변경
MODEL=qwen/qwen3-coder-30b CTX=98304 PORT=8234 ./claude-lllm-spring.sh
```

### Claude Code 옵션 전달

스크립트 뒤에 지정한 인자는 그대로 `claude` 명령에 전달됩니다.

```bash
./claude-lllm.sh --continue      # 마지막 대화 이어서 진행
./claude-lllm.sh --resume        # 이전 대화 목록에서 선택하여 이어서 진행
./claude-lllm-spring.sh "UserService에 이메일 중복 검사를 추가하고 테스트를 돌려줘"
./claude-lllm-spring.sh -p "./gradlew test 결과를 요약해줘"   # 대화창 없이 한 번만 실행
```

`--permission-mode`는 스크립트에서 이미 지정하므로 별도로 전달하지 마십시오. 권한 모드를 변경하려면 스크립트 마지막 줄의 `exec claude ...`를 수정하시기 바랍니다.

## 문제 해결

| 증상 | 확인 사항 |
|---|---|
| `lms: no such file or directory` | LM Studio 앱을 한 번 실행했는지 확인. 실행하면 `~/.lmstudio/bin/lms`가 생성됨 |
| 모델을 로드하지 못함 | `lms ls`에 모델이 있는지 확인하고, 없으면 내려받기. 메모리가 부족하면 `CTX`를 줄임 |
| 도구 호출이 실패하거나 응답에 `<tool_call>` 같은 태그가 그대로 표시됨 | 채팅 템플릿을 변경했는지 확인하고 `FORCE_RELOAD=1`로 다시 로드 |
| 설정을 변경했는데 반영되지 않음 | `which jq`로 `jq` 설치 여부 확인. 없으면 `FORCE_RELOAD=1`로 실행 |
| 응답이 매우 느리거나 시간 초과 발생 | `CTX`를 줄임. 대화가 길어진 경우 `/compact` 또는 `/clear` 실행. 해결되지 않으면 더 작은 모델로 변경 |
| 현재 상태 확인 | `lms ps`로 로드된 모델, `curl http://localhost:1234/v1/models`로 서버 응답 확인 |
| 요청과 응답 내용 확인 | 다른 터미널에서 `~/.lmstudio/bin/lms log stream` 실행 |
| 파일 작성 중 `Failed to generate a tool call  Unterminated string in JSON` 오류 발생 | 아래 "도구 호출 JSON이 중간에 끊기는 경우" 참고 |

### 도구 호출 JSON이 중간에 끊기는 경우

모델이 Write 등의 도구를 호출하는 도중 LM Studio에 다음과 같은 오류가 기록되는 경우가 있습니다.

```
[ERROR] [qwen-local] Failed to generate a tool call  Unterminated string in JSON at position 799
Model Output:  {"file_path":".../Account.kt","content":"package ...
[ERROR] [qwen-local] Anthropic streaming error: Failed to generate a valid tool call.
```

이는 도구 호출 인자(JSON)가 완성되기 전에 모델의 출력이 중단되었다는 의미입니다. 가장 흔한 원인은 응답 하나의 출력 토큰이 `MAX_OUT`(기본값 32000)에 도달한 것입니다. Claude Code는 로컬 모델에도 추론(thinking)을 요청하므로, 모델이 추론에 출력 토큰 대부분을 사용한 뒤 파일 내용을 작성하기 시작하면 한도에 걸려 JSON이 잘립니다. 화면에 보이는 도구 호출 내용이 짧더라도 한도에 도달했을 수 있습니다.

원인은 LM Studio 서버 로그에서 확인할 수 있습니다. 로그는 `~/.lmstudio/server-logs/<연-월>/<날짜>.log`에 저장되며, 오류 직전의 `eval time` 줄에서 생성한 토큰 수를 확인합니다.

```bash
grep -n -B6 'Failed to generate a tool call' ~/.lmstudio/server-logs/*/*.log | grep -E 'eval time|stop processing'
```

결과가 다음과 같다면 출력 한도에 도달한 것입니다. 아래는 `MAX_OUT=16000`으로 실행했을 때의 예입니다.

```
eval time = 688771.50 ms / 16000 tokens        # 생성 토큰 수가 MAX_OUT과 같음
stop processing: n_tokens = 62192, truncated = 0   # 컨텍스트는 초과하지 않음
```

생성 토큰 수가 `MAX_OUT`보다 적고 `truncated = 1`이거나 `n_tokens`가 `CTX`에 가깝다면 컨텍스트 부족이 원인이며, 둘 다 해당하지 않는다면 모델이 스스로 생성을 멈춘 경우입니다.

원인별 대응 방법은 다음과 같습니다.

- 출력 한도 도달: Claude Code 안에서 `/effort`로 추론 수준을 낮추면 추론에 사용하는 토큰을 줄일 수 있습니다. 한도를 더 늘리려면 `MAX_OUT=64000 API_TIMEOUT_MS=5400000`처럼 제한 시간도 함께 늘립니다. 초당 약 20토큰을 생성하므로 32000 토큰은 약 25분, 64000 토큰은 약 50분이 걸립니다. 64000 토큰에 프롬프트 처리 시간까지 더하면 기본 제한 시간 60분에 근접하므로 90분(5400000)으로 지정합니다.
- 컨텍스트 부족: `/compact`를 실행하거나 새 세션을 시작합니다. 메모리에 여유가 있다면 `CTX`를 늘립니다.
- 모델이 생성을 멈춘 경우: 같은 요청을 다시 보내거나, 채팅 템플릿을 원래대로 되돌려 재현 여부를 확인합니다.

어느 경우든 큰 파일을 한 번에 작성하지 말고 작은 파일로 나누거나, 뼈대를 먼저 작성한 뒤 Edit로 내용을 추가하도록 요청하면 오류가 줄어듭니다.

## 사용 종료

Claude Code를 종료하더라도 LM Studio 서버와 모델은 계속 실행 중인 상태로 남아 있습니다. 모델이 메모리를 많이 차지하므로, 32GB Mac에서는 다른 작업을 시작하기 전에 모델을 언로드하시기 바랍니다.

```bash
~/.lmstudio/bin/lms unload --all
~/.lmstudio/bin/lms server stop
```
