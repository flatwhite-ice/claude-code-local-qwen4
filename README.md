# qwen4 + LM Studio로 Claude Code 로컬에서 돌리기

Claude Code를 Anthropic API 대신 내 Mac에서 돌아가는 LLM에 연결해서 쓰는 설정 모음입니다. 모델은 LM Studio로 띄운 `qwen/qwen4-35b-a3b`를 쓰고, 셸 스크립트 하나로 서버 시작부터 모델 로드, Claude Code 실행까지 처리합니다.

코드가 외부로 나가지 않고 API 비용도 필요하지 않습니다. 대신 클라우드 모델보다 느리고, 긴 작업에서는 결과가 덜 정확할 수 있습니다.

폴더 안의 Kotlin + Spring Boot 프로젝트는 실습용 예제입니다. 이 설정으로 Claude Code가 실제 프로젝트에서 어떻게 동작하는지 시험해 볼 때 씁니다.

## 준비사항

- Apple Silicon Mac, 통합 메모리 32GB 이상
- 디스크 여유 공간 약 40GB (모델 파일이 약 37GB)
- [LM Studio](https://lmstudio.ai)
- Claude Code (`curl -fsSL https://claude.ai/install.sh | bash`로 설치)

## 빠르게 시작하기

1. LM Studio를 설치하고 한 번 실행합니다. 이때 `lms` 명령이 `~/.lmstudio/bin/lms`에 설치됩니다.

2. 모델을 내려받습니다.

   ```bash
   ~/.lmstudio/bin/lms get qwen/qwen4-35b-a3b
   ```

3. LM Studio에서 이 모델의 설정을 열고 **Advanced → Chat Template** 내용을 `qwen4-local/qwen4-chat-template.jinja`로 바꿉니다. 이 단계를 빼먹으면 Claude Code의 도구 호출이 제대로 되지 않을 수 있습니다.

   ```bash
   pbcopy < qwen4-local/qwen4-chat-template.jinja
   ```

4. 작업할 프로젝트 폴더에서 스크립트를 실행합니다.

   ```bash
   ./claude-llm.sh            # 기본
   ./claude-llm-spring.sh     # Gradle, Maven, Git 조회 명령을 승인 없이 실행
   ```

처음 실행할 때는 모델을 메모리에 올리느라 시간이 좀 걸립니다.

## 파일 구성

```
qwen4/
├── claude-llm.sh                   Claude Code 실행 스크립트
├── claude-llm-spring.sh            위 스크립트 + Spring 개발용 사전 허용 명령
├── claude-local-llm-guide.html     전체 안내서 (브라우저용)
├── qwen4-local/
│   ├── claude-local-llm-guide.md   전체 안내서 (Markdown)
│   ├── qwen4-chat-template.jinja
│   └── build-guide-html.py         안내서 HTML 생성 스크립트
└── build.gradle.kts, src/ …        실습용 Kotlin + Spring Boot 프로젝트
```

## 스크립트 동작내용

- LM Studio 서버가 꺼져 있으면 실행합니다.
- 모델을 컨텍스트 131,072 토큰(또는 하드웨어 리소스에 따라 그 이상), 동시 처리 슬롯 1개로 변경합니다. 이미 같은 설정으로 올라가 있으면 그대로 사용합니다.
- Claude Code가 LM Studio로 요청을 보내도록 환경 변수를 설정합니다. 이 설정은 스크립트로 실행한 세션에만 적용되고, 평소 쓰는 Claude Code에는 영향이 없습니다.
- 로컬 모델에 맞게 타임아웃을 30분으로 늘리고, 출력 길이와 자동 압축 기준을 조정합니다.
- 파일 편집은 자동으로 승인하고 셸 명령은 확인을 받는 `acceptEdits` 모드로 실행합니다. auto 모드는 안전 판단 요청 때문에 로컬 모델에서 시간 초과가 나서 사용하지 않습니다.

## 설정 바꾸기

환경 변수를 앞에 붙여서 실행하면 됩니다.

```bash
CTX=65536 ./claude-llm.sh                          # 메모리가 부족하거나 느릴 때
MODEL=qwen/qwen3-coder-30b ./claude-llm.sh         # 다른 모델 쓰기
FORCE_RELOAD=1 ./claude-llm.sh                     # 모델 다시 올리기
./claude-llm.sh --continue                         # 지난 대화 이어서
```

다른 프로젝트에서 쓸 때는 해당 폴더로 이동해서 스크립트 경로를 지정합니다.

```bash
cd ~/work/my-app
~/dev/qwen4/claude-llm-spring.sh
```

## 사용이 완료된 후

모델이 메모리를 많이 차지하므로 종료시켜 두는 것이 좋습니다.

```bash
~/.lmstudio/bin/lms unload --all
~/.lmstudio/bin/lms server stop
```

## 추가내용

설치 과정, 환경 변수 하나하나의 의미, 사전 허용 명령 목록, 문제 해결 방법은 [전체 안내서](qwen4-local/claude-local-llm-guide.md)에 정리해 두었습니다.
