# Agent Meter

macOS 메뉴 막대에서 AI 코딩 에이전트(Codex, Claude Code, Antigravity)의 사용량과 남은 한도를 확인하는 네이티브 Swift 앱 모음입니다.

## 구성

| 앱 | 디렉터리 | 설명 |
| --- | --- | --- |
| **Codex Meter** | [`codex/`](codex/) | Codex 한도 사용률/남은 비율, 초기화 남은 시간, 일일/누적 토큰 확인 ([README](codex/README.md)) |
| **Claude Meter** | [`claude/`](claude/) | Claude Code 5시간/주간 한도 남은 비율, 모델별 한도, 추가 사용량 상태 확인 ([README](claude/README.md)) |
| **Agy Meter** | [`agy/`](agy/) | Antigravity(`agy`) 모델 그룹별 5시간/주간 한도 사용률 및 남은 비율 확인 ([README](agy/README.md)) |

## 요구 사항

- macOS 13 이상
- Xcode 15 이상 또는 호환되는 Swift 툴체인
- 각 에이전트 CLI 로그인 (`codex`, `claude`, `agy`)

## 빌드 및 실행

원하는 앱 폴더로 이동한 뒤 빌드하고 실행합니다.

### Codex Meter

```bash
cd codex
make test
make app
open dist/CodexMeter.app
```

또는 한 줄 설치:

```bash
curl -fsSL https://raw.githubusercontent.com/roblej/agent-meter/main/codex/scripts/install.sh | zsh
```

### Claude Meter

```bash
cd claude
make test
make app
open dist/ClaudeMeter.app
```

또는 한 줄 설치:

```bash
curl -fsSL https://raw.githubusercontent.com/roblej/agent-meter/main/claude/scripts/install.sh | zsh
```

### Agy Meter

```bash
cd agy
make test
make app
open dist/AgyMeter.app
```

또는 한 줄 설치:

```bash
curl -fsSL https://raw.githubusercontent.com/roblej/agent-meter/main/agy/scripts/install.sh | zsh
```

자세한 사용 방법과 동작 방식은 각 폴더의 `README.md`를 참고하세요.
