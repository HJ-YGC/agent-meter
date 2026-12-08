# Agent Meter

macOS 메뉴 막대에서 AI 코딩 에이전트(Codex, Claude Code, Antigravity)의 사용량과 남은 한도를 확인하는 네이티브 Swift 앱 모음입니다.

## 구성

| 앱 | 디렉터리 | 설명 |
| --- | --- | --- |
| **Codex Meter** | [`codex/`](codex/) | Codex 한도 사용률/남은 비율, 초기화 남은 시간, 일일/누적 토큰 확인 ([README](codex/README.md)) |
| **Claude Meter** | [`claude/`](claude/) | Claude Code 5시간/주간 한도 남은 비율, 모델별 한도, 추가 사용량 상태 확인 ([README](claude/README.md)) |
| **Agy Meter** | [`agy/`](agy/) | Antigravity(`agy`) 모델 그룹별 5시간/주간 한도 사용률 및 남은 비율 확인 ([README](agy/README.md)) |

## 요구 사항

- macOS 13 이상 (Apple Silicon / Intel 공용 바이너리)
- 각 에이전트 CLI 로그인 (`codex`, `claude`, `agy`)

## 설치 및 실행

GitHub Releases에 미리 빌드된 앱 바이너리를 내려받아 `~/Applications`에 설치하므로 Xcode가 필요하지 않습니다.

### Codex Meter

```bash
curl -fsSL https://raw.githubusercontent.com/roblej/agent-meter/main/codex/scripts/install.sh | zsh
```

### Claude Meter

```bash
curl -fsSL https://raw.githubusercontent.com/roblej/agent-meter/main/claude/scripts/install.sh | zsh
```

> **키체인 접근 안내**: 최초 실행 시 macOS에서 `Claude Code-credentials` 키체인 접근 허용 팝업이 표시될 수 있습니다. Codex(`codex app-server`)·Agy(`agy usage --json`)와 달리 Claude Code CLI는 비대화형 한도 조회 명령을 제공하지 않아, `ClaudeMeter`가 macOS 키체인에 저장된 Claude Code OAuth 토큰을 읽기 전용으로 가져와 Anthropic 공식 한도 API(`api.anthropic.com`)를 직접 호출하기 때문입니다. 요청 앱이 `ClaudeMeter`인지 확인한 뒤 **항상 허용**을 선택해 주세요.

### Agy Meter

```bash
curl -fsSL https://raw.githubusercontent.com/roblej/agent-meter/main/agy/scripts/install.sh | zsh
```

## 릴리스 배포

`v*` 태그(예: `v0.1.0`)를 푸시하거나 GitHub Actions의 `Release` 워크플로를 수동 실행하면 3개 앱의 Universal 바이너리(`.zip`)를 자동 빌드해 GitHub Releases에 업로드합니다.

자세한 사용 방법과 동작 방식은 각 폴더의 `README.md`를 참고하세요.
