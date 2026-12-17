#!/usr/bin/env bash
# 在 Linux / macOS 上交叉产出 Linux 可分发产物：
#   dist/linux-x64/                          绿色版目录
#   dist/CoolRun-<版本>-linux-x64.tar.gz     压缩包
#   dist/CoolRun-<版本>-linux-x64/           含 .desktop 启动器
set -euo pipefail

VERSION="${1:-0.1.0}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST="$ROOT/dist"
PUBLISH="$DIST/linux-x64"
BUNDLE="$DIST/CoolRun-${VERSION}-linux-x64"
TAR="$DIST/CoolRun-${VERSION}-linux-x64.tar.gz"

cd "$ROOT"

echo "==> CoolRun $VERSION (linux-x64)"
rm -rf "$PUBLISH" "$BUNDLE" "$TAR"
mkdir -p "$DIST"

dotnet publish CoolRun.Avalonia.csproj \
  -c Release \
  -r linux-x64 \
  --self-contained true \
  -p:PublishSingleFile=true \
  -p:DebugType=none \
  -p:Version="$VERSION" \
  -o "$PUBLISH"

rm -f "$PUBLISH"/*.pdb
cp -R "$PUBLISH" "$BUNDLE"

cat > "$BUNDLE/coolrun.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=CoolRun
Comment=CoolRun desktop utility
Exec=coolrun
Icon=coolrun
Terminal=false
Categories=Utility;
DESKTOP

cat > "$BUNDLE/README.txt" <<'TXT'
CoolRun for Linux

运行：./CoolRun
数据目录：~/.config/CoolRun
开机自启：在设置中开启（写入 ~/.config/autostart/coolrun.desktop）
TXT

tar -czf "$TAR" -C "$DIST" "CoolRun-${VERSION}-linux-x64"
echo "==> 完成：$TAR"
