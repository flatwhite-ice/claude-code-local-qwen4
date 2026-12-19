# Claude Code를 로컬 LLM(qwen4)으로 사용하기

Claude Code를 Anthropic 서버 대신 내 Mac에서 돌아가는 모델에 붙여 쓰는 방법을 정리한 문서입니다. 처음 설정하는 과정부터 스크립트가 하는 일, 설정을 바꾸는 법, 문제가 생겼을 때 확인할 것까지 작성하였습니다. (바로 실행이 필요한 경우 루트의 `README.md` 확인)

## 동작 방식

```
Claude Code ── Anthropic API 형식 ──▶ LM Studio (localhost:1234) ──▶ qwen4-35b-a3b
```

Claude Code는 원래 Anthropic 서버로 요청을 보냅니다. 스크립트가 이 요청 주소를 LM Studio로 바꿔 주고, LM Studio는 받은 요청을 로컬 모델에 넘깁니다. 코드와 대화 내용은 내 컴퓨터 밖으로 노출되지 않습니다.

## 파일 구성

```
qwen4/
├── README.md                       프로젝트 소개
├── claude-llm.sh                   Claude Code 실행 스크립트
├── claude-llm-spring.sh            위 스크립트 + Spring 개발용 사전 허용 명령
├── claude-local-llm-guide.html     이 문서의 HTML 버전
├── qwen4-local/
│   ├── claude-local-llm-guide.md   이 문서
│   ├── qwen4-chat-template.jinja
│   └── build-guide-html.py         이 문서로 HTML 버전을 만드는 스크립트
└── build.gradle.kts, src/ …        실습용 Kotlin + Spring Boot 프로젝트
```

이 문서를 고친 뒤에는 `qwen4` 폴더에서 `python3 qwen4-local/build-guide-html.py`를 실행해 HTML 버전도 다시 만들어 주세요.

## 준비

### Mac 사양

32GB M1 Pro에서 기본 설정(Q4_K_M, 컨텍스트 131,072)으로 돌아가는 것을 확인했습니다. 모델 파일이 약 37GB라 메모리보다 커서, 일부는 디스크에서 읽어 오면서 동작합니다. 실행하는 동안에는 브라우저나 IDE처럼 메모리를 많이 쓰는 앱을 줄여 두는 것이 좋습니다. 디스크는 40GB 정도 비워 두세요.

모델을 올리기 전에 메모리가 얼마나 필요한지 미리 확인할 수 있습니다.

```bash
~/.lmstudio/bin/lms load qwen/qwen4-35b-a3b -c 131072 --estimate-only
```

### Claude Code 설치

```bash
curl -fsSL https://claude.ai/install.sh | bash
claude --version
```

### LM Studio 설치

[lmstudio.ai](https://lmstudio.ai)에서 받아 설치한 뒤 앱을 한 번 실행합니다. 처음 실행할 때 명령줄 도구 `lms`가 `~/.lmstudio/bin/lms`에 설치됩니다. 스크립트는 이 경로를 그대로 쓰기 때문에 PATH에 넣지 않아도 됩니다. 터미널에서 `lms`만 쳐서 쓰고 싶다면 아래 명령을 실행하고 새 터미널을 실행합니다.

```bash
~/.lmstudio/bin/lms bootstrap
```

Claude Code는 Anthropic API 형식(`/v1/messages`)으로 요청을 보냅니다. 이 형식을 받으려면 LM Studio가 최신 버전이어야 합니다.

### 모델 내려받기

스크립트는 모델이 이미 있다고 보고 동작하므로, 처음 한 번은 직접 내려 받아야 합니다.

```bash
~/.lmstudio/bin/lms get qwen/qwen4-35b-a3b
```

MLX와 GGUF 중에 고르라고 나오면 기본 선택을 그대로 사용하면 됩니다. LM Studio 앱의 Discover 화면에서 `qwen4-35b-a3b`를 검색해서 받아도 됩니다. 다 받은 뒤 `~/.lmstudio/bin/lms ls`를 실행해 목록에 모델이 보이는지 확인하세요.

### 채팅 템플릿 바꾸기

Claude Code와 함께 쓰려면 이 모델의 채팅 템플릿을 `qwen4-local/qwen4-chat-template.jinja`로 수정해야 합니다. 이 단계를 건너뛰면 도구 호출이 제대로 되지 않을 수 있습니다.

1. LM Studio 앱에서 `qwen/qwen4-35b-a3b` 모델의 설정을 엽니다.
2. Advanced → Chat Template에 있는 내용을 지우고 템플릿 파일 내용을 붙여 넣습니다. `qwen4` 폴더에서 아래 명령을 실행하면 클립보드에 복사됩니다.

   ```bash
   pbcopy < qwen4-local/qwen4-chat-template.jinja
   ```

3. 저장한 뒤 모델을 다시 올립니다.

   ```bash
   FORCE_RELOAD=1 ./claude-llm.sh
   ```

메뉴 이름은 LM Studio 버전에 따라 조금 다를 수 있습니다. 템플릿은 모델 설정에 저장되므로 실행할 때마다 붙여 넣을 필요는 없습니다.

템플릿이 하는 일은 다음과 같습니다.

- 도구 정의를 `<tools>` 태그 안에 JSON으로 나열합니다.
- 도구 호출을 `<tool_call>`, `<function=이름>`, `<parameter=인자>` 형태의 XML로 바꿉니다. 인자는 객체(dict)만 받습니다.
- 도구 결과는 `tool_call_id`로 짝이 맞으면 호출한 순서대로 정렬합니다.
- 추론 강도 기본값은 `high`이고, `reasoning_effort`(xhigh, high, low, off)로 바꿀 수 있습니다. 이전 턴의 추론 내용은 지우지 않고 남겨 둡니다.
- 역할은 system, developer(system으로 처리), user, assistant, tool만 받고, 그 밖의 역할이 오면 오류를 냅니다.

## 실행

```bash
cd qwen4
./claude-llm.sh            # 기본
./claude-llm-spring.sh     # Gradle, Maven, Git 조회 명령은 묻지 않고 실행
```

Claude Code는 실행한 폴더를 작업 대상으로 잡습니다. 그러니 작업할 프로젝트 폴더에서 실행하세요. 다른 프로젝트에서 쓸 때는 그 폴더로 이동한 뒤 스크립트 경로를 지정하면 됩니다.

```bash
cd ~/work/my-app
~/dev/qwen4/claude-llm-spring.sh
```

처음 실행할 때는 모델을 메모리에 올리느라 시간이 걸립니다. 그다음부터는 올라가 있는 모델을 그대로 사용합니다.

## 스크립트가 하는 일

두 스크립트는 거의 같습니다. 다른 점은 `claude-llm-spring.sh`가 Claude Code를 띄울 때 사전 허용 명령 목록을 함께 넘기는 것뿐입니다.

### LM Studio 서버 켜기

`http://localhost:1234/v1/models`가 응답하지 않으면 `lms server start`로 서버를 기동시킵니다. 이미 켜져 있으면 건너뜁니다.

### 모델 올리기

`qwen-local`이라는 이름으로 올라간 모델이 없으면 다른 모델을 모두 내리고 새로 올립니다. 이미 있으면 모델, 컨텍스트 길이, 슬롯 수를 지금 요청한 값과 비교해서, 하나라도 다를 때만 다시 올립니다.

```
▶ 설정 변경 감지: qwen/qwen4-35b-a3b (ctx=131072, parallel=1) → qwen/qwen4-35b-a3b (ctx=65536, parallel=1)
▶ qwen/qwen4-35b-a3b 로드 (ctx=65536, parallel=1)
```

비교할 때 `jq`를 씁니다. macOS 15부터는 기본으로 들어 있습니다. `jq`가 없으면 경고만 띄우고 넘어가므로, 설정을 바꿨다면 `FORCE_RELOAD=1`을 붙여 실행하세요.

모델을 올릴 때 쓰는 옵션은 세 가지입니다.

- `--identifier qwen-local`: API에서 쓰는 모델 이름입니다. 실제 모델을 바꿔도 Claude Code는 이 이름만 인식되면 됩니다.
- `-c 131072`: 컨텍스트 길이입니다. `CTX`로 바꿀 수 있습니다.
- `--parallel 1`: 동시 처리 슬롯을 하나만 둡니다. Claude Code는 본 요청 말고도 부가 요청을 보내는데, 슬롯이 여러 개면 둘이 처리 속도를 나눠 씁니다. 직접 비교해 보니 1일 때가 더 안정적이었습니다.

### Claude Code 환경 변수

아래 값은 스크립트가 띄운 Claude Code에만 적용됩니다. 터미널에도, 평소 쓰는 Claude Code 설정에도 남지 않습니다.

| 환경 변수 | 값 | 이유 |
|---|---|---|
| `ANTHROPIC_BASE_URL` | `http://localhost:1234` | 요청을 LM Studio로 보냄 |
| `ANTHROPIC_AUTH_TOKEN` | `$LMSTUDIO_API_KEY`, 없으면 `lmstudio` | LM Studio 서버 인증용. 인증을 켜지 않았다면 아무 값이나 됨 |
| `ANTHROPIC_API_KEY` | 해제 | 기존 Anthropic 키가 섞여 쓰이지 않게 |
| `ANTHROPIC_MODEL`, `ANTHROPIC_DEFAULT_{OPUS,SONNET,HAIKU}_MODEL` | `qwen-local` | Claude Code가 어떤 모델을 찾든 로컬 모델로 연결 |
| `CLAUDE_CODE_MAX_CONTEXT_TOKENS` | `$CTX` | 자동 압축 기준을 실제 컨텍스트 길이에 맞춤. 다르면 압축이 계속 반복됨 |
| `CLAUDE_CODE_MAX_OUTPUT_TOKENS` | `16000` | 출력이 끝없이 길어지는 것을 막음 |
| `API_TIMEOUT_MS` | `1800000` (30분) | 로컬 모델은 긴 프롬프트를 느리게 읽어서 기본값 5분으로는 부족함 |
| `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` | `1` | 텔레메트리, 업데이트 확인 같은 부가 요청을 끔 |

### 권한 모드

Claude Code는 `acceptEdits` 모드로 실행합니다. 파일 수정은 바로 하고, 셸 명령은 실행하기 전에 물어봅니다.

auto 모드를 사용하지 않은 데는 이유가 있습니다. auto 모드는 도구를 사용할 때마다 그 동작이 안전한지 모델에게 따로 물어봅니다. 로컬에서는 이 질문도 같은 모델로 가는데, 슬롯이 하나라서 그때마다 본 대화의 KV 캐시가 밀려납니다. 그러면 긴 프롬프트를 매번 처음부터 다시 읽어야 하고, 결국 시간 초과가 발생합니다.

### claude-llm-spring.sh의 사전 허용 명령

Spring 개발에서 자주 쓰는 명령은 묻지 않고 실행합니다. 모두 64개입니다.

| 분류 | 명령 |
|---|---|
| Gradle | `./gradlew` build, clean, test, check, bootRun, bootJar, assemble, compileKotlin, compileTestKotlin, ktlintCheck, ktlintFormat, detekt, dependencies, tasks, --version, --stop / `gradle` build, test, --version |
| Maven | `./mvnw`, `mvn` 각각 clean, compile, test-compile, test, package, verify, install, spring-boot:run, dependency:tree, -v, --version |
| JVM | `java -version`, `java --version`, `kotlin -version`, `kotlinc -version` |
| Git | status, diff, log, show, branch --list, add |
| 파일 조회 | ls, pwd, cat, head, tail, wc, grep, rg, tree, which |
| 로컬 서버 확인 | `curl http://localhost…`, `curl -s http://localhost…`, `lsof -i` |

명령의 앞부분만 매칭되면 됩니다. 그래서 `./gradlew test --tests "UserControllerTest"`도 바로 실행됩니다. `&&`나 `;`로 이어 붙인 명령은 하나씩 따로 검사하기 때문에, 허용된 명령 뒤에 다른 명령을 붙여서 확인을 건너뛸 수는 없습니다.

일부러 뺀 명령도 존재합니다. `rm`, `find`(`-delete`, `-exec`를 쓸 수 있어서), `git commit`, `git push`처럼 되돌리기 어려운 명령과, Maven의 `deploy`, `release`처럼 결과물을 밖으로 내보내는 목표입니다. 브랜치는 `git branch --list`만 허용해서 삭제할 때는 확인을 거칩니다. Maven `install`은 로컬 저장소(`~/.m2`)에만 쓰기 때문에 넣었습니다.

앞부분이 맞지 않아서 확인 창이 뜨는 경우도 있습니다. `./mvnw -q test`처럼 목표 앞에 옵션을 붙이거나, `./gradlew :app:test`처럼 서브프로젝트를 지정할 때입니다. 멀티모듈 프로젝트라면 `"./gradlew"`나 `"./mvnw"` 하나만 넣어서 전부 허용하는 방법도 있습니다.

목록은 스크립트의 `ALLOW_CMDS` 배열에서 고칩니다. `--settings` 옵션으로 넘기기 때문에 개인 설정 파일 `~/.claude/settings.json`은 건드리지 않습니다.

```zsh
ALLOW_CMDS=(
  ...
  "./gradlew jacocoTestReport"   # 이렇게 추가
  "docker ps"
)
```

## 설정 바꾸기

명령 앞에 `변수=값`을 붙이면 그 실행에만 적용됩니다. `MODEL`이나 `CTX`를 바꾸면 스크립트가 알아서 모델을 다시 올리므로 `lms unload`를 따로 할 필요는 없습니다.

| 변수 | 기본값 | 설명 |
|---|---|---|
| `MODEL` | `qwen/qwen4-35b-a3b` | LM Studio 모델 키 (`lms ls`로 확인) |
| `CTX` | `131072` | 컨텍스트 길이(토큰) |
| `PORT` | `1234` | LM Studio 서버 포트 |
| `MAX_OUT` | `16000` | 한 번에 출력하는 최대 토큰 수 |
| `API_TIMEOUT_MS` | `1800000` | 요청 제한 시간(ms) |
| `LMSTUDIO_API_KEY` | `lmstudio` | LM Studio 서버에 인증을 켰을 때 쓸 토큰 |
| `FORCE_RELOAD` | `0` | `1`이면 설정이 같아도 모델을 다시 올림 |

자주 쓰는 예는 이렇습니다.

```bash
# 메모리가 부족하거나 느릴 때. 32GB라면 이것부터 해 보세요
CTX=65536 ./claude-llm.sh

# 더 작은 모델로 바꾸기 (Qwen3 Coder 30B, 약 17GB). 처음 한 번은 내려받기부터
~/.lmstudio/bin/lms get qwen/qwen3-coder-30b
MODEL=qwen/qwen3-coder-30b CTX=65536 ./claude-llm.sh

# 1234 포트를 다른 프로그램이 쓰고 있을 때
PORT=8234 ./claude-llm.sh

# 출력 길이와 제한 시간 늘리기
MAX_OUT=32000 API_TIMEOUT_MS=3600000 ./claude-llm-spring.sh

# 설정은 그대로 두고 모델만 다시 올리기
FORCE_RELOAD=1 ./claude-llm.sh

# 여러 개를 한꺼번에
MODEL=qwen/qwen3-coder-30b CTX=98304 PORT=8234 ./claude-llm-spring.sh
```

### Claude Code 옵션 넘기기

스크립트 뒤에 붙인 인자는 그대로 `claude`에 전달됩니다.

```bash
./claude-llm.sh --continue      # 마지막 대화 이어서 하기
./claude-llm.sh --resume        # 지난 대화 중에서 골라 이어서 하기
./claude-llm-spring.sh "UserService에 이메일 중복 검사를 추가하고 테스트를 돌려줘"
./claude-llm-spring.sh -p "./gradlew test 결과를 요약해줘"   # 대화창 없이 한 번만 실행
```

`--permission-mode`는 스크립트가 이미 지정하므로 따로 넘기지 마세요. 권한 모드를 바꾸려면 스크립트 마지막 줄의 `exec claude ...`를 고치면 됩니다.

## 문제 해결

| 증상 | 확인할 것 |
|---|---|
| `lms: no such file or directory` | LM Studio 앱을 한 번 실행했는지 확인. 실행하면 `~/.lmstudio/bin/lms`가 생김 |
| 모델을 올리지 못함 | `lms ls`에 모델이 있는지 확인하고 없으면 내려받기. 메모리가 부족하면 `CTX`를 줄이기 |
| 도구 호출이 실패하거나 응답에 `<tool_call>` 같은 태그가 그대로 보임 | 채팅 템플릿을 바꿨는지 확인하고 `FORCE_RELOAD=1`로 다시 올리기 |
| 설정을 바꿨는데 그대로임 | `which jq`로 `jq`가 있는지 확인. 없으면 `FORCE_RELOAD=1`로 실행 |
| 응답이 너무 느리거나 시간 초과 | `CTX` 줄이기. 대화가 길어졌다면 `/compact`나 `/clear`. 안 되면 더 작은 모델로 |
| 지금 상태를 보고 싶음 | `lms ps`로 올라간 모델, `curl http://localhost:1234/v1/models`로 서버 응답 확인 |
| 요청과 응답을 직접 보고 싶음 | 다른 터미널에서 `~/.lmstudio/bin/lms log stream` |

## 사용종료

Claude Code를 종료해도 LM Studio 서버와 모델은 그대로 남아 있습니다. 모델이 메모리를 많이 차지하므로, 32GB Mac이라면 다른 작업을 하기 전에 내려 두세요.

```bash
~/.lmstudio/bin/lms unload --all
~/.lmstudio/bin/lms server stop
```
