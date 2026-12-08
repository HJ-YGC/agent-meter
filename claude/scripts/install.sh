#!/bin/zsh

set -euo pipefail

REPOSITORY="${CLAUDE_METER_REPOSITORY:-roblej/agent-meter}"
VERSION="${CLAUDE_METER_VERSION:-latest}"
INSTALL_DIRECTORY="${CLAUDE_METER_INSTALL_DIRECTORY:-$HOME/Applications}"
SKIP_LAUNCH="${CLAUDE_METER_SKIP_LAUNCH:-0}"
ASSET_NAME="ClaudeMeter.zip"
APP_NAME="ClaudeMeter.app"
TEMP_DIRECTORY="$(mktemp -d "${TMPDIR:-/tmp}/claude-meter-install.XXXXXX")"

cleanup() {
    rm -rf "$TEMP_DIRECTORY"
}
trap cleanup EXIT INT TERM

for command in curl ditto; do
    if ! command -v "$command" >/dev/null 2>&1; then
        echo "필요한 명령을 찾지 못했습니다: $command" >&2
        exit 1
    fi
done

if [[ "$VERSION" == "latest" ]]; then
    DOWNLOAD_URL="https://github.com/$REPOSITORY/releases/latest/download/$ASSET_NAME"
else
    DOWNLOAD_URL="https://github.com/$REPOSITORY/releases/download/$VERSION/$ASSET_NAME"
fi

ARCHIVE_PATH="$TEMP_DIRECTORY/$ASSET_NAME"
EXTRACT_DIRECTORY="$TEMP_DIRECTORY/extracted"

echo "Claude Meter 바이너리를 내려받는 중…"
if ! curl --fail --silent --show-error --location "$DOWNLOAD_URL" --output "$ARCHIVE_PATH"; then
    echo "릴리스 다운로드를 실패했습니다: $DOWNLOAD_URL" >&2
    echo "GitHub Releases에 배포된 버전이 있는지 확인해 주세요." >&2
    exit 1
fi

mkdir -p "$EXTRACT_DIRECTORY"
ditto -x -k "$ARCHIVE_PATH" "$EXTRACT_DIRECTORY"

SOURCE_APP="$EXTRACT_DIRECTORY/$APP_NAME"
if [[ ! -d "$SOURCE_APP" ]]; then
    echo "다운로드한 아카이브에서 $APP_NAME을 찾지 못했습니다." >&2
    exit 1
fi

DESTINATION_APP="$INSTALL_DIRECTORY/$APP_NAME"

if [[ -d "$DESTINATION_APP" ]] && pgrep -x ClaudeMeter >/dev/null 2>&1; then
    osascript -e 'tell application "Claude Meter" to quit' >/dev/null 2>&1 || true
    sleep 1
fi

mkdir -p "$INSTALL_DIRECTORY"
rm -rf "$DESTINATION_APP"
ditto --noextattr --norsrc "$SOURCE_APP" "$DESTINATION_APP"
xattr -cr "$DESTINATION_APP" >/dev/null 2>&1 || true
codesign --force --deep --sign - "$DESTINATION_APP" >/dev/null 2>&1 || true

echo "설치 완료: $DESTINATION_APP"
if [[ "$SKIP_LAUNCH" != "1" ]]; then
    open "$DESTINATION_APP"
fi
