# Agy Meter

macOS 메뉴 막대에서 Antigravity(`agy`) 사용량을 확인하는 네이티브 Swift 앱입니다. 메뉴 막대 아이콘을 클릭하면 다음 정보를 보여줍니다.

- 모델 그룹별(Gemini Models, Claude and GPT models 등) 5시간 / 주간 한도 사용률과 남은 비율
- 각 한도 초기화까지 남은 시간
- 메뉴 막대에 가장 많이 사용한 한도 비율 표시
- 앱 실행 즉시 조회, 5분 자동 갱신, 수동 새로고침, 로그인 시 자동 실행

## 한 줄 설치

```bash
curl -fsSL https://raw.githubusercontent.com/roblej/agent-meter/main/agy/scripts/install.sh | zsh
```

최신 GitHub Releases에서 미리 빌드된 Universal 바이너리를 내려받아 `~/Applications/AgyMeter.app`에 설치하고 실행합니다. Xcode가 필요하지 않으며, 기존 앱이 실행 중이면 종료한 뒤 새 버전으로 교체합니다.

## 요구 사항

- macOS 13 이상
- Antigravity CLI (`agy`) 설치 및 로그인
- (소스에서 직접 빌드할 경우에만) Xcode 15 이상

## 직접 빌드와 실행

```bash
make test
make app
open dist/AgyMeter.app
```

생성된 앱은 `dist/AgyMeter.app`에 있습니다. 계속 사용하려면 앱을 `/Applications` 또는 `~/Applications`로 옮긴 뒤, 팝오버의 더보기 메뉴에서 **로그인 시 실행**을 켜세요.

## 사용량을 가져오는 방식

앱은 로컬에 설치된 `agy usage --json` 명령을 실행하여 계정 한도 정보를 읽어옵니다.

인증 토큰이나 설정 파일을 앱이 직접 읽거나 저장하지 않으며, `agy` CLI의 로그인 상태를 그대로 사용합니다.

`agy` 실행 파일을 자동으로 찾지 못하면 앱을 실행할 때 `AGY_PATH` 환경 변수로 경로를 지정할 수 있습니다.
