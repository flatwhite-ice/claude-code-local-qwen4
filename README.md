# qwen4와 LM Studio를 이용한 Claude Code 로컬 실행 환경

이 저장소는 Claude Code를 Anthropic API 대신 사용자의 Mac에서 실행되는 LLM에 연결하여 사용하기 위한 설정 모음입니다. 모델은 LM Studio로 실행하는 `qwen/qwen4-35b-a3b`를 사용하며, 셸 스크립트 하나로 서버 실행, 모델 로드, Claude Code 실행까지 처리합니다.

코드가 외부로 전송되지 않으며 API 비용도 발생하지 않습니다. 다만 클라우드 모델보다 응답 속도가 느리고, 긴 작업에서는 결과의 정확도가 낮아질 수 있습니다.

폴더에 포함된 Kotlin + Spring Boot 프로젝트는 실습용 예제입니다. 이 설정에서 Claude Code가 실제 프로젝트를 대상으로 어떻게 동작하는지 확인하는 용도로 사용합니다.

## 준비 사항

- Apple Silicon Mac, 통합 메모리 32GB 이상
- 디스크 여유 공간 약 40GB (모델 파일 약 37GB)
- [LM Studio](https://lmstudio.ai)
- Claude Code (`curl -fsSL https://claude.ai/install.sh | bash`로 설치)

## 시작하기

1. LM Studio를 설치한 후 한 번 실행합니다. 이때 `lms` 명령이 `~/.lmstudio/bin/lms`에 설치됩니다.

2. 모델을 내려받습니다.

   ```bash
   ~/.lmstudio/bin/lms get qwen/qwen4-35b-a3b
   ```

3. LM Studio에서 이 모델의 설정을 열고 **Advanced → Chat Template**의 내용을 `qwen4-local/qwen4-chat-template.jinja`의 내용으로 변경합니다. 이 단계를 생략하면 Claude Code의 도구 호출이 정상적으로 동작하지 않을 수 있습니다.

   ```bash
   pbcopy < qwen4-local/qwen4-chat-template.jinja
   ```

4. 작업할 프로젝트 폴더에서 스크립트를 실행합니다.

   ```bash
   ./claude-lllm.sh            # 기본 실행
   ./claude-lllm-spring.sh     # Gradle, Maven, Git 조회 명령을 승인 없이 실행
   ```

최초 실행 시에는 모델을 메모리에 로드하므로 다소 시간이 소요됩니다.

## 파일 구성

```
qwen4/
├── claude-lllm.sh                  Claude Code 실행 스크립트
├── claude-lllm-spring.sh           위 스크립트 + Spring 개발용 사전 허용 명령
├── claude-local-llm-guide.html     전체 안내서 (브라우저용)
├── qwen4-local/
│   ├── claude-local-llm-guide.md   전체 안내서 (Markdown)
│   ├── qwen4-chat-template.jinja
│   └── build-guide-html.py         안내서 HTML 생성 스크립트
└── build.gradle.kts, src/ …        실습용 Kotlin + Spring Boot 프로젝트
```

## 스크립트 동작

- LM Studio 서버가 실행 중이 아니면 서버를 실행합니다.
- 모델을 컨텍스트 131,072 토큰(하드웨어 사양에 따라 더 크게 설정 가능), 동시 처리 슬롯 1개로 로드합니다. 같은 설정으로 이미 로드되어 있으면 그대로 사용합니다.
- Claude Code가 LM Studio로 요청을 전송하도록 환경 변수를 설정합니다. 이 설정은 스크립트로 실행한 세션에만 적용되며, 평소 사용하는 Claude Code에는 영향을 주지 않습니다.
- 로컬 모델에 맞추어 요청 제한 시간을 60분으로 늘리고, 출력 길이와 자동 압축 기준을 조정합니다.
- 파일 편집은 자동으로 승인하고 셸 명령은 승인을 요청하는 `acceptEdits` 모드로 실행합니다. auto 모드는 안전 판단 요청으로 인해 로컬 모델에서 시간 초과가 발생하므로 사용하지 않습니다.

## 설정 변경

실행 시 명령 앞에 환경 변수를 지정합니다.

```bash
CTX=65536 ./claude-lllm.sh                          # 메모리가 부족하거나 응답이 느린 경우
MODEL=qwen/qwen3-coder-30b ./claude-lllm.sh         # 다른 모델 사용
FORCE_RELOAD=1 ./claude-lllm.sh                     # 모델 다시 로드
./claude-lllm.sh --continue                         # 이전 대화 이어서 진행
```

다른 프로젝트에서 사용할 때에는 해당 폴더로 이동한 후 스크립트 경로를 지정하여 실행합니다.

```bash
cd ~/work/my-app
~/dev/qwen4/claude-lllm-spring.sh
```

## 사용 종료

모델이 메모리를 많이 차지하므로, 사용이 끝나면 모델을 언로드하고 서버를 종료하시기 바랍니다.

```bash
~/.lmstudio/bin/lms unload --all
~/.lmstudio/bin/lms server stop
```

## 참고 자료

설치 과정, 각 환경 변수의 의미, 사전 허용 명령 목록, 문제 해결 방법은 [전체 안내서](qwen4-local/claude-local-llm-guide.md)에 정리되어 있습니다.
