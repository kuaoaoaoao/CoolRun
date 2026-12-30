#!/usr/bin/env bash
# CoolRun iPhone 打包
#
# 个人团队（免费 Apple ID，默认）：
#   ./scripts/package-ios.sh
#     → 归档 → 导出 development IPA → 自动安装到已连接的 iPhone 并启动
#   免费团队不支持 App Groups，脚本会在归档时临时用空 entitlements 覆盖
#   （不改工程文件），因此 Widget / 分享扩展的跨进程数据共享在该模式下不可用。
#   描述文件 7 天过期，过期后重跑本脚本即可。
#
# 付费开发者团队（App Store / TestFlight / Ad Hoc）：
#   TEAM_ID=XXXXXXXXXX ./scripts/package-ios.sh --appstore
#     → 保留 App Groups 的正式归档，导出 App Store Connect IPA
#
# 选项：
#   --appstore        使用付费团队流程（保留 App Groups，导出 app-store-connect IPA）
#   --no-install      只导出 IPA，不安装到设备
#   --device <UDID>   指定设备（默认取第一台 connected 的物理设备）
#   --upload          与 --appstore 合用：直接上传 App Store Connect（需已配置 Xcode 账号 / API Key）
#
# 环境变量：TEAM_ID（默认 A4854YNPW9）、BUILD_NUMBER（默认 1）
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

TEAM_ID="${TEAM_ID:-A4854YNPW9}"
BUILD_NUMBER="${BUILD_NUMBER:-1}"
OUT="$ROOT/.build/ios"
ARCHIVE="$OUT/CoolRun-iOS.xcarchive"
EXPORT="$OUT/export"
SCHEME="CoolRun-iOS"
IPA_NAME="CoolRun-iOS.ipa"

MODE="personal"
INSTALL=1
DEVICE_ID=""
UPLOAD=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --appstore) MODE="appstore"; shift ;;
    --no-install) INSTALL=0; shift ;;
    --device) DEVICE_ID="$2"; shift 2 ;;
    --upload) UPLOAD=1; shift ;;
    -h|--help) sed -n '2,22p' "$0"; exit 0 ;;
    *) echo "未知参数: $1" >&2; exit 2 ;;
  esac
done

export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
mkdir -p "$OUT"

echo "==> 归档 $SCHEME (team $TEAM_ID, 模式 $MODE)"
rm -rf "$ARCHIVE" "$EXPORT"

ARCHIVE_ARGS=(
  -project CoolRun.xcodeproj
  -scheme "$SCHEME"
  -configuration Release
  -destination 'generic/platform=iOS'
  -archivePath "$ARCHIVE"
  -allowProvisioningUpdates
  DEVELOPMENT_TEAM="$TEAM_ID"
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER"
)

if [[ "$MODE" == "personal" ]]; then
  # 免费个人团队不支持 App Groups：临时用空 entitlements 覆盖所有 target 的签名权限
  ENT="$OUT/personal.entitlements"
  cat > "$ENT" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict/>
</plist>
PLIST
  ARCHIVE_ARGS+=(CODE_SIGN_ENTITLEMENTS="$ENT")
fi

xcodebuild "${ARCHIVE_ARGS[@]}" archive

if [[ "$MODE" == "personal" && "$INSTALL" == 1 ]]; then
  APP="$ARCHIVE/Products/Applications/CoolRun-iOS.app"
  [[ -d "$APP" ]] || { echo "未找到 $APP" >&2; exit 1; }
  WATCH_APP="$APP/Watch/CoolRun-watchOS.app"

  if [[ -z "$DEVICE_ID" ]]; then
    DEVICE_ID="$(xcrun devicectl list devices 2>/dev/null | awk '/connected/ && /physical/ && /(iPhone|iPad)/ { for (i=1; i<=NF; i++) if ($i ~ /^[0-9A-Fa-f-]+$/ && length($i) >= 24) { print $i; exit } }')"
  fi
  if [[ -z "$DEVICE_ID" ]]; then
    echo "未找到已连接的 iPhone，产物在 $APP" >&2
    exit 0
  fi
  echo "==> 安装 iOS App 到设备 $DEVICE_ID"
  xcrun devicectl device install app --device "$DEVICE_ID" "$APP"
  xcrun devicectl device process launch --device "$DEVICE_ID" kuao.CoolRun.iOS || true

  if [[ -d "$WATCH_APP" ]]; then
    WATCH_ID="$(xcrun devicectl list devices 2>/dev/null | awk '/connected/ && /physical/ && /Watch/ { for (i=1; i<=NF; i++) if ($i ~ /^[0-9A-Fa-f-]+$/ && length($i) >= 24) { print $i; exit } }')"
    if [[ -n "$WATCH_ID" ]]; then
      echo "==> 安装 watchOS App 到手表 $WATCH_ID"
      xcrun devicectl device install app --device "$WATCH_ID" "$WATCH_APP"
      xcrun devicectl device process launch --device "$WATCH_ID" kuao.CoolRun.iOS.watchkitapp || true
    fi
  fi
  exit 0
fi

echo "==> 导出 IPA"
if [[ "$MODE" == "personal" ]]; then
  METHOD="debugging"
else
  METHOD="app-store-connect"
fi

DEST="export"
[[ "$UPLOAD" == 1 ]] && DEST="upload"

cat > "$OUT/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>$METHOD</string>
  <key>destination</key><string>$DEST</string>
  <key>signingStyle</key><string>automatic</string>
  <key>teamID</key><string>$TEAM_ID</string>
  <key>compileBitcode</key><false/>
  <key>stripSwiftSymbols</key><true/>
</dict>
</plist>
PLIST

xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportPath "$EXPORT" \
  -exportOptionsPlist "$OUT/ExportOptions.plist" -allowProvisioningUpdates

if [[ "$UPLOAD" == 1 ]]; then
  echo "==> 已上传 App Store Connect"
  exit 0
fi

IPA="$EXPORT/$IPA_NAME"
[[ -f "$IPA" ]] || { echo "未找到 $IPA" >&2; exit 1; }
cp "$IPA" "$ROOT/$IPA_NAME"
echo "==> IPA: $ROOT/$IPA_NAME"
