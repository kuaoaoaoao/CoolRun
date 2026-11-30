#!/usr/bin/env bash
# CoolRun for Windows —— 在 macOS / Linux 上交叉产出可分发产物
#
#   ./installer/build-unix.sh 0.1.0
#
# 出两样东西：
#   dist/win-x64/                     绿色版目录（拷贝过去双击 CoolRun.exe 就能用）
#   dist/CoolRun-<版本>-win-x64.zip   压缩包，发给别人最省事
#
# 安装包（.exe）需要 NSIS，而 NSIS 在 macOS 上要现装；
# 这一步交给 installer/build-windows.ps1 或 CI（见 .github/workflows）。

set -euo pipefail

VERSION="${1:-0.1.0}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST="$ROOT/dist"
PUBLISH="$DIST/win-x64"
ZIP="$DIST/CoolRun-${VERSION}-win-x64.zip"

cd "$ROOT"

echo "==> CoolRun $VERSION (win-x64)"
rm -rf "$PUBLISH"
mkdir -p "$DIST"

dotnet publish CoolRun.Avalonia.csproj \
  -c Release \
  -r win-x64 \
  --self-contained true \
  -p:PublishSingleFile=true \
  -p:DebugType=none \
  -p:Version="$VERSION" \
  -o "$PUBLISH"

# 只留运行必需的文件；pdb 之类不发给别人
rm -f "$PUBLISH"/*.pdb

if [[ ! -f "$PUBLISH/CoolRun.exe" ]]; then
  echo "发布失败：没有产出 CoolRun.exe" >&2
  exit 1
fi

# 附一份简短说明，收包的人不用来问怎么用
cat > "$PUBLISH/使用说明.txt" <<'TXT'
CoolRun for Windows

运行：双击 CoolRun.exe，程序会常驻系统托盘（右下角），左键点图标打开面板。
退出：右键托盘图标 → 退出 CoolRun。

数据存在 %APPDATA%\CoolRun，只在本机，不上传。

首次运行 Windows 可能提示「已保护你的电脑」——
这是因为安装包没有代码签名，点「更多信息」→「仍要运行」即可。
TXT

rm -f "$ZIP"
(cd "$PUBLISH" && zip -q -r "$ZIP" .)

SIZE=$(du -h "$ZIP" | cut -f1)
echo "==> 完成：$ZIP ($SIZE)"
echo "==> 绿色版目录：$PUBLISH"
