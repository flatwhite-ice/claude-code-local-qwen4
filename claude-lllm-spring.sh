#!/usr/bin/env zsh
# LM Studio(qwen4) 로컬 모델로 Claude Code 실행 + Kotlin/Spring Boot/Gradle/Maven 명령 사전 허용
# 사용법: 작업할 프로젝트 폴더에서 실행 (Claude Code는 현재 폴더를 작업 대상으로 삼음)
#   cd qwen4 && ./claude-lllm-spring.sh [claude 인자...]
#   CTX=98304 ./claude-lllm-spring.sh      # 컨텍스트 길이 변경
#   MODEL=qwen/qwen3-coder-30b ./claude-lllm-spring.sh
#   FORCE_RELOAD=1 ./claude-lllm-spring.sh   # 설정이 같아도 모델 다시 로드
set -euo pipefail

MODEL="${MODEL:-qwen/qwen4-35b-a3b}"   # LM Studio 모델 키
ALIAS="qwen-local"                      # API에서 쓸 이름
CTX="${CTX:-131072}"                    # 모델 컨텍스트 길이
PORT="${PORT:-1234}"
LMS="$HOME/.lmstudio/bin/lms"

# 1) LM Studio 서버 기동
if ! curl -s -m 2 "http://localhost:$PORT/v1/models" >/dev/null; then
  echo "▶ LM Studio 서버 시작 (port $PORT)"
  "$LMS" server start --port "$PORT"
fi

# 2) 모델 로드: 슬롯 1개(--parallel 1)로 부가 요청이 본 요청 속도를 나눠 먹지 않게
#    이미 로드된 모델의 모델 키·컨텍스트·슬롯 수가 요청과 다르면 내리고 다시 로드
#    FORCE_RELOAD=1 이면 같아도 다시 로드
PARALLEL=1
loaded=""
if command -v jq >/dev/null 2>&1; then
  loaded=$("$LMS" ps --json 2>/dev/null | jq -r --arg id "$ALIAS" \
    '.[] | select(.identifier == $id) | "\(.modelKey) \(.selectedVariant // "") \(.contextLength) \(.parallel)"' \
    2>/dev/null || true)
elif "$LMS" ps 2>/dev/null | grep -q "$ALIAS"; then
  loaded="unknown"   # jq 없음: 로드 여부만 확인 가능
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

# 3) Claude Code 환경: 이 프로세스에만 적용 (셸에 남지 않음)
export ANTHROPIC_BASE_URL="http://localhost:$PORT"
export ANTHROPIC_AUTH_TOKEN="${LMSTUDIO_API_KEY:-lmstudio}"
unset ANTHROPIC_API_KEY
export ANTHROPIC_MODEL="$ALIAS"
export ANTHROPIC_DEFAULT_OPUS_MODEL="$ALIAS"
export ANTHROPIC_DEFAULT_SONNET_MODEL="$ALIAS"
export ANTHROPIC_DEFAULT_HAIKU_MODEL="$ALIAS"

# 압축 기준을 실제 컨텍스트에 맞춤 (불일치하면 autocompact 반복)
export CLAUDE_CODE_MAX_CONTEXT_TOKENS="$CTX"
# 출력 폭주(128k 초과) 방지
export CLAUDE_CODE_MAX_OUTPUT_TOKENS="${MAX_OUT:-32000}"
# 긴 프롬프트 처리와 긴 출력(MAX_OUT 32000)을 고려하여 5분 타임아웃 → 60분
export API_TIMEOUT_MS="${API_TIMEOUT_MS:-3600000}"
# 텔레메트리·업데이트 확인 등 부가 트래픽 끄기
export CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1

# 4) Kotlin + Spring Boot + Gradle/Maven 개발용 사전 허용 명령 (이 실행에만 적용)
#    `:*`는 접두사 일치. `&&`, `;` 등으로 이어 붙인 명령은 각각 따로 검사됨
#    삭제·푸시 등 되돌리기 어려운 명령은 일부러 넣지 않음
ALLOW_CMDS=(
  # Gradle
  "./gradlew build" "./gradlew clean" "./gradlew test" "./gradlew check"
  "./gradlew bootRun" "./gradlew bootJar" "./gradlew assemble"
  "./gradlew compileKotlin" "./gradlew compileTestKotlin"
  "./gradlew ktlintCheck" "./gradlew ktlintFormat" "./gradlew detekt"
  "./gradlew dependencies" "./gradlew tasks" "./gradlew --version"
  "./gradlew --stop"
  "gradle build" "gradle test" "gradle --version"
  # Maven (Wrapper + 전역). deploy·release처럼 외부로 내보내는 목표는 제외
  "./mvnw clean" "./mvnw compile" "./mvnw test-compile" "./mvnw test"
  "./mvnw package" "./mvnw verify" "./mvnw install"
  "./mvnw spring-boot:run" "./mvnw dependency:tree" "./mvnw -v" "./mvnw --version"
  "mvn clean" "mvn compile" "mvn test-compile" "mvn test"
  "mvn package" "mvn verify" "mvn install"
  "mvn spring-boot:run" "mvn dependency:tree" "mvn -v" "mvn --version"
  # JVM
  "java -version" "java --version" "kotlin -version" "kotlinc -version"
  # Git (읽기 + 스테이징)
  "git status" "git diff" "git log" "git show" "git branch --list" "git add"
  # 조회
  "ls" "pwd" "cat" "head" "tail" "wc" "grep" "rg" "tree" "which"
  # 로컬 서버 확인 (Spring Boot 기본 8080, actuator 등)
  "curl -s http://localhost" "curl http://localhost"
  "lsof -i"
)
allow_json=""
for c in "${ALLOW_CMDS[@]}"; do
  allow_json+="${allow_json:+,}\"Bash(${c}:*)\""
done
SETTINGS_JSON="{\"permissions\":{\"allow\":[${allow_json}]}}"

# 5) 파일 편집은 자동 승인, 위 목록 밖의 셸 명령은 확인
#    (auto 모드는 안전 판단 요청이 로컬 모델에서 시간 초과됨)
#    --allowedTools는 인자를 여러 개 받아 뒤의 프롬프트까지 삼킬 수 있어 --settings로 전달
exec claude --permission-mode acceptEdits --settings "$SETTINGS_JSON" "$@"
