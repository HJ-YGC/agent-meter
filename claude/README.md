# Claude Meter

macOS 메뉴 막대에서 Claude Code 사용량(남은 한도)을 확인하는 네이티브 Swift 앱입니다. 메뉴 막대의 Claude 아이콘을 클릭하면 다음 정보를 보여줍니다.

- 5시간 / 주간 한도 남은 비율과 초기화까지 남은 시간
- 모델별 주간 한도(Sonnet / Opus, 사용 내역이 있을 때 표시)
- 추가 사용량(Extra Usage) 활성화 상태
- 앱 실행 즉시 조회, 5분 자동 갱신, 수동 새로고침, 로그인 시 자동 실행

## 한 줄 설치

```bash
curl -fsSL https://raw.githubusercontent.com/roblej/agent-meter/main/claude/scripts/install.sh | zsh
```

최신 GitHub Releases에서 미리 빌드된 Universal 바이너리를 내려받아 `~/Applications/ClaudeMeter.app`에 설치하고 실행합니다. Xcode가 필요하지 않으며, 기존 앱이 실행 중이면 종료한 뒤 새 버전으로 교체합니다.

## 요구 사항

- macOS 13 이상
- Claude Code CLI (`claude`) 로그인
- (소스에서 직접 빌드할 경우에만) Xcode 15 이상

## 직접 빌드와 실행

```bash
make test
make app
open dist/ClaudeMeter.app
```

생성된 앱은 `dist/ClaudeMeter.app`에 있습니다. 계속 사용하려면 앱을 `/Applications` 또는 `~/Applications`로 옮긴 뒤, 팝오버의 더보기 메뉴에서 **로그인 시 실행**을 켜세요.

## 사용량을 가져오는 방식

앱은 Claude Code가 macOS 키체인(`Claude Code-credentials`) 또는 `~/.claude/.credentials.json`에 저장한 OAuth 로그인 정보를 읽기 전용으로 사용해 `https://api.anthropic.com/api/oauth/usage`에서 현재 한도 정보를 조회합니다.

최초 실행 시 macOS 키체인 접근 허용 팝업이 표시되면 **항상 허용**을 선택해 주세요.
