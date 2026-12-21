#!/usr/bin/env zsh
# LM Studio(qwen4) 로컬 모델로 OpenCode 실행 + Kotlin/Spring Boot/Gradle 명령 사전 허용
# 사용법: 작업할 프로젝트 폴더에서 실행 (OpenCode는 현재 폴더를 작업 대상으로 삼음)
#   cd qwen4 && ./opencode-lllm-spring.sh [opencode 인자...]
#   CTX=98304 ./opencode-lllm-spring.sh      # 모델 컨텍스트 길이 변경 (LM Studio 측)
#   MODEL=qwen/qwen3-coder-30b ./opencode-lllm-spring.sh
#   FORCE_RELOAD=1 ./opencode-lllm-spring.sh   # 설정이 같아도 모델 다시 로드
set -euo pipefail

MODEL="${MODEL:-qwen/qwen4-35b-a3b}"   # LM Studio 모델 키 (lms ls 로 확인)
ALIAS="qwen-local"                      # LM Studio에서 쓸 식별자
CTX="${CTX:-131072}"                    # 모델 컨텍스트 길이 (LM Studio 측)
MAX_OUT="${MAX_OUT:-32000}"             # 출력 토큰 기본값
PORT="${PORT:-1234}"
LMS="$HOME/.lmstudio/bin/lms"
CONFIG_FILE="opencode.jsonc"            # 프로젝트 루트의 OpenCode 설정 파일

# 1) LM Studio 서버 기동
if ! curl -s -m 2 "http://localhost:$PORT/v1/models" >/dev/null; then
  echo "▶ LM Studio 서버 시작 (port $PORT)"
  "$LMS" server start --port "$PORT"
fi

# 2) 모델 로드: 슬롯 1개(--parallel 1)로 부가 요청이 본 요청 속도를 나눠 먹지 않게
PARALLEL=1
loaded=""
if command -v jq >/dev/null 2>&1; then
  loaded=$("$LMS" ps --json 2>/dev/null | jq -r --arg id "$ALIAS" \
    '.[] | select(.identifier == $id) | "\(.modelKey) \(.selectedVariant // "") \(.contextLength) \(.parallel)"' \
    2>/dev/null || true)
elif "$LMS" ps 2>/dev/null | grep -q "$ALIAS"; then
  loaded="unknown"
fi

need_load=0
if [[ -z "$loaded" ]]; then
  need_load=1
elif [[ "${FORCE_RELOAD:-0}" == 1 ]]; then
  echo "▶ FORCE_RELOAD=1: 모델을 다시 로드합니다"
  need_load=1
elif [[ "$loaded" == "unknown" ]]; then
  echo "⚠ jq가 없어 로드된 설정을 비교하지 못했습니다. 설정을 바꿨다면 FORCE_RELOAD=1 로 실행하세요"
else
  read -r cur_key cur_variant cur_ctx cur_par <<< "$loaded"
  if [[ "$MODEL" != "$cur_key" && "$MODEL" != "$cur_variant" ]] \
     || [[ "$CTX" != "$cur_ctx" ]] || [[ "$PARALLEL" != "$cur_par" ]]; then
    echo "▶ 설정 변경 감지: $cur_key (ctx=$cur_ctx, parallel=$cur_par) → $MODEL (ctx=$CTX, parallel=$PARALLEL)"
    need_load=1
  fi
fi

if (( need_load )); then
  echo "▶ $MODEL 로드 (ctx=$CTX, parallel=$PARALLEL)"
  "$LMS" unload --all >/dev/null 2>&1 || true
  "$LMS" load "$MODEL" --identifier "$ALIAS" -c "$CTX" --parallel "$PARALLEL" -y
else
  echo "▶ 로드된 모델 사용: $MODEL (ctx=$CTX, parallel=$PARALLEL)"
fi

# 3) OpenCode 설정 파일 작성 (프로젝트 루트)
#    이미 opencode.jsonc가 있으면 사용자에게 선택지를 제시합니다.
if [[ -f "$CONFIG_FILE" ]]; then
  echo "⚠ $CONFIG_FILE 파일이 이미 존재합니다."
  echo "   1) 기존 $CONFIG_FILE 내용으로 OpenCode를 엽니다 (설정 변경 없음)"
  echo "   2) 취소 (스크립트 종료)"
  echo "   참고: 스크립트 기본값으로 덮어쓰려면 $CONFIG_FILE 을 삭제한 후 다시 실행하세요."
  echo ""
  read -k 1 "?선택하세요 (1/2): " choice
  echo ""
  case "$choice" in
    1)
      echo "▶ 기존 $CONFIG_FILE 을 사용합니다."
      ;;
    2)
      echo "▶ 사용자 취소로 스크립트를 종료합니다."
      exit 1
      ;;
    *)
      echo "▶ 잘못된 입력입니다. 스크립트를 종료합니다."
      exit 1
      ;;
  esac
else
  #    OpenCode 2는 http://127.0.0.1:1234 에서 LM Studio를 자동 발견하므로
  #    별도 provider 블록이 없어도 되지만, 명시적으로 baseURL을 지정해 둡니다.
  #    권한 규칙은 opencode.jsonc의 permissions 배열에 정의합니다.
  cat > "$CONFIG_FILE" <<EOF
{
  "\$schema": "https://opencode.ai/config.json",
  "model": "lmstudio/${MODEL}",
  "providers": {
    "lmstudio": {
      "settings": {
        "baseURL": "http://localhost:${PORT}/v1"
      },
      "models": {
        "${MODEL}": {
          "limit": {
            "context": ${CTX},
            "input": ${CTX},
            "output": ${MAX_OUT}
          }
        }
      }
    }
  },
  "permissions": [
    { "action": "shell", "resource": "*", "effect": "ask" },
    { "action": "shell", "resource": "./gradlew build *", "effect": "allow" },
    { "action": "shell", "resource": "./gradlew clean *", "effect": "allow" },
    { "action": "shell", "resource": "./gradlew test *", "effect": "allow" },
    { "action": "shell", "resource": "./gradlew check *", "effect": "allow" },
    { "action": "shell", "resource": "./gradlew bootRun *", "effect": "allow" },
    { "action": "shell", "resource": "./gradlew bootJar *", "effect": "allow" },
    { "action": "shell", "resource": "./gradlew assemble *", "effect": "allow" },
    { "action": "shell", "resource": "./gradlew compileKotlin *", "effect": "allow" },
    { "action": "shell", "resource": "./gradlew compileTestKotlin *", "effect": "allow" },
    { "action": "shell", "resource": "./gradlew ktlintCheck *", "effect": "allow" },
    { "action": "shell", "resource": "./gradlew ktlintFormat *", "effect": "allow" },
    { "action": "shell", "resource": "./gradlew detekt *", "effect": "allow" },
    { "action": "shell", "resource": "./gradlew dependencies *", "effect": "allow" },
    { "action": "shell", "resource": "./gradlew tasks *", "effect": "allow" },
    { "action": "shell", "resource": "./gradlew --version *", "effect": "allow" },
    { "action": "shell", "resource": "./gradlew --stop *", "effect": "allow" },
    { "action": "shell", "resource": "gradle build *", "effect": "allow" },
    { "action": "shell", "resource": "gradle test *", "effect": "allow" },
    { "action": "shell", "resource": "gradle --version *", "effect": "allow" },
    { "action": "shell", "resource": "java -version *", "effect": "allow" },
    { "action": "shell", "resource": "java --version *", "effect": "allow" },
    { "action": "shell", "resource": "kotlin -version *", "effect": "allow" },
    { "action": "shell", "resource": "kotlinc -version *", "effect": "allow" },
    { "action": "shell", "resource": "git status *", "effect": "allow" },
    { "action": "shell", "resource": "git diff *", "effect": "allow" },
    { "action": "shell", "resource": "git log *", "effect": "allow" },
    { "action": "shell", "resource": "git show *", "effect": "allow" },
    { "action": "shell", "resource": "git branch *", "effect": "allow" },
    { "action": "shell", "resource": "git add *", "effect": "allow" },
    { "action": "shell", "resource": "ls *", "effect": "allow" },
    { "action": "shell", "resource": "pwd *", "effect": "allow" },
    { "action": "shell", "resource": "cat *", "effect": "allow" },
    { "action": "shell", "resource": "head *", "effect": "allow" },
    { "action": "shell", "resource": "tail *", "effect": "allow" },
    { "action": "shell", "resource": "wc *", "effect": "allow" },
    { "action": "shell", "resource": "grep *", "effect": "allow" },
    { "action": "shell", "resource": "rg *", "effect": "allow" },
    { "action": "shell", "resource": "tree *", "effect": "allow" },
    { "action": "shell", "resource": "which *", "effect": "allow" },
    { "action": "shell", "resource": "curl -s http://localhost *", "effect": "allow" },
    { "action": "shell", "resource": "curl http://localhost *", "effect": "allow" },
    { "action": "shell", "resource": "lsof -i *", "effect": "allow" },
    { "action": "edit", "resource": "*", "effect": "ask" }
  ]
}
EOF
  echo "▶ 설정 파일 작성: $CONFIG_FILE (모델: lmstudio/${MODEL})"
fi

# 4) OpenCode 실행 (권한 자동 승인: --auto)
#    opencode run은 메시지를 반드시 요구하므로, 대화형 세션 연속을 위해
#    opencode(TUI) 명령어를 사용합니다. 모델은 opencode.jsonc에서 지정됩니다.
exec opencode --auto "$@"
