#!/bin/zsh
set -euo pipefail
WINDOWS=${1:-}
if [[ -n "$WINDOWS" ]]; then WINDOWS=${WINDOWS:a}; fi
cd "${0:A:h}/.."
APP="$PWD/Token额度.app"
VERSION=$(<VERSION)
[[ $(/usr/bin/plutil -extract CFBundleShortVersionString raw -o - "$APP/Contents/Info.plist") == "$VERSION" ]] || { echo "请重新构建 Mac 版"; exit 1; }
mkdir -p dist
MAC="TokenQuotaMac-v${VERSION}-arm64.zip"
codesign --verify --deep --strict "$APP"
ditto -c -k --norsrc --noextattr --keepParent "$APP" "dist/$MAC"
cp install.sh dist/install.sh
assets=("$MAC" install.sh)
if [[ -n "$WINDOWS" ]]; then
    WIN="TokenQuotaWindows-v${VERSION}.zip"
    [[ "${WINDOWS:t}" == "$WIN" ]] || { echo "Windows 版本不匹配"; exit 1; }
    unzip -tq "$WINDOWS" TokenQuota/TokenQuota.exe TokenQuota/TokenQuota.exe.config
    if [[ "$WINDOWS" != "$PWD/dist/$WIN" ]]; then cp "$WINDOWS" "dist/$WIN"; fi
    assets+=("$WIN")
fi
(cd dist && shasum -a 256 "${assets[@]}" > SHA256SUMS.txt && shasum -a 256 -c SHA256SUMS.txt)
