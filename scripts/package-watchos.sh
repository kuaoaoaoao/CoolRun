#!/usr/bin/env bash
# CoolRun watchOS 独立安装（备用；免费个人团队）
#
# CoolRun-watchOS 已通过 Embed Watch Content 嵌入 CoolRun-iOS，平时直接跑
# ./scripts/package-ios.sh 即可。需要单独往手表推包时再用本脚本。
#
#   ./scripts/package-watchos.sh                构建 → 安装到可见的 Apple Watch 并启动
#   ./scripts/package-watchos.sh --no-install   只构建，不安装
#   ./scripts/package-watchos.sh --device <UDID> 指定手表
#
# 前提：Apple Watch 已与 iPhone 配对，iPhone 连着这台 Mac（USB 或同一 Wi-Fi），
# 手表与 iPhone 都已开启「开发者模式」，手表解锁并靠近 iPhone（首次安装最好放充电器上）。
# 手表出现在 Xcode 里需要一点时间，连不上时先看 README 的「装到 Apple Watch」一节。
#
# 免费团队不支持 App Groups：归档时临时用空 entitlements 覆盖（不改工程文件）。
# 代价是表盘小组件拿不到共享数据；手表 App 本体、WatchConnectivity 同步不受影响。
# 描述文件 7 天过期，过期后重跑本脚本。
#
# 环境变量：TEAM_ID（默认 A4854YNPW9）、BUILD_NUMBER（默认 1）
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

TEAM_ID="${TEAM_ID:-A4854YNPW9}"
BUILD_NUMBER="${BUILD_NUMBER:-1}"
OUT="$ROOT/.build/ios"
BUNDLE_ID="kuao.CoolRun.iOS.watchkitapp"

INSTALL=1
DEVICE_ID=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-install) INSTALL=0; shift ;;
    --device) DEVICE_ID="$2"; shift 2 ;;
    -h|--help) sed -n '2,19p' "$0"; exit 0 ;;
    *) echo "未知参数: $1" >&2; exit 2 ;;
  esac
done

export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
mkdir -p "$OUT"

ENT="$OUT/personal.entitlements"
cat > "$ENT" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict/>
</plist>
PLIST

echo "==> 构建 CoolRun-watchOS (team $TEAM_ID)"
COMMON_ARGS=(
  -project CoolRun.xcodeproj -scheme CoolRun-watchOS
  -configuration Release -destination 'generic/platform=watchOS'
  -allowProvisioningUpdates
  DEVELOPMENT_TEAM="$TEAM_ID" CURRENT_PROJECT_VERSION="$BUILD_NUMBER"
  CODE_SIGN_ENTITLEMENTS="$ENT"
)
xcodebuild "${COMMON_ARGS[@]}" build

# CoolRun-watchOS 已嵌入 CoolRun-iOS（SKIP_INSTALL=YES），不走 archive，直接取 build 产物
BUILT_DIR="$(xcodebuild "${COMMON_ARGS[@]}" -showBuildSettings 2>/dev/null \
  | awk -F ' = ' '/^ *BUILT_PRODUCTS_DIR = / {print $2; exit}')"
APP="$BUILT_DIR/CoolRun-watchOS.app"
[[ -d "$APP" ]] || { echo "未找到 $APP" >&2; exit 1; }
rm -rf "$OUT/CoolRun-watchOS.app"
cp -R "$APP" "$OUT/CoolRun-watchOS.app"
APP="$OUT/CoolRun-watchOS.app"
echo "==> watchOS 产物: $APP"

if [[ "$INSTALL" != 1 ]]; then
  exit 0
fi

if [[ -z "$DEVICE_ID" ]]; then
  DEVICE_ID="$(xcrun xcdevice list 2>/dev/null | python3 -c '
import json, sys
try:
    devices = json.load(sys.stdin)
except Exception:
    sys.exit(0)
for d in devices:
    if d.get("simulator"):
        continue
    if "watchos" in (d.get("platform") or "") or "Watch" in (d.get("modelName") or ""):
        print(d.get("identifier", ""))
        break
')"
fi

if [[ -z "$DEVICE_ID" ]]; then
  cat >&2 <<'MSG'
没有找到可见的 Apple Watch。先完成这些再重跑本脚本：
  1. Apple Watch：设置 → 隐私与安全性 → 开发者模式 → 打开 → 重启手表（需密码，手表放充电器上）。
  2. iPhone 解锁，用数据线连到这台 Mac（或与 Mac 同一 Wi-Fi）；手表解锁、靠近 iPhone，首次安装放充电器上。
  3. 打开 Xcode → Window → Devices and Simulators，确认 Apple Watch 出现在已连接设备里（首次会准备调试环境，需等几分钟）。
  4. 重跑 ./scripts/package-watchos.sh
MSG
  exit 1
fi

echo "==> 安装到手表 $DEVICE_ID"
xcrun devicectl device install app --device "$DEVICE_ID" "$APP"
xcrun devicectl device process launch --device "$DEVICE_ID" "$BUNDLE_ID" || true
