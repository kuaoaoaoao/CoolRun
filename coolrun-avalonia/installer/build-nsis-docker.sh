#!/usr/bin/env bash
# CoolRun for Windows —— 在 macOS 上用 Docker 出 NSIS 安装包
#
#   ./installer/build-nsis-docker.sh 0.1.0
#
# 为什么要有这个脚本：NSIS 的 makensis 只在 Windows 上有官方二进制，
# Homebrew 又装不进这台机器的 /opt/homebrew，所以借 Linux 容器跑。
# Debian/Ubuntu 的 nsis 包自带预编译 stub，产出的 .exe 和在 Windows 上编译的一模一样。
#
# 两个坑，都在这里绕过了：
#   1. makensis 在 POSIX 上碰到反斜杠路径会段错误 —— CoolRun.nsi 里编译期路径
#      一律用正斜杠（Windows 版 makensis 也认）。
#   2. 打包目录里只要出现非 ASCII 文件名（比如绿色版带的「使用说明.txt」），
#      Linux 版 makensis 3.09 就直接段错误 —— 所以下面逐个列举要拷的文件，
#      不用 cp /src/* 整目录拖进来，并且容器里固定 LANG=C.UTF-8。

set -euo pipefail

VERSION="${1:-0.1.0}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PUBLISH="$ROOT/dist/win-x64"
SETUP="$ROOT/dist/CoolRun-Setup-${VERSION}.exe"

if [[ ! -f "$PUBLISH/CoolRun.exe" ]]; then
  echo "先出绿色版：./installer/build-unix.sh $VERSION" >&2
  exit 1
fi

if ! docker info >/dev/null 2>&1; then
  echo "Docker 没在跑，起一下 Docker Desktop 再来。" >&2
  exit 1
fi

# 装到盘上的体积，写进控制面板「应用和功能」的大小列
SIZE_KB=$(du -sk "$PUBLISH" | cut -f1)

echo "==> makensis $VERSION (docker, ubuntu 24.04 + nsis)"

docker run --rm \
  -v "$PUBLISH:/src:ro" \
  -v "$ROOT/Assets:/assets:ro" \
  -v "$ROOT/installer:/nsi:ro" \
  -v "$ROOT/dist:/out" \
  -e VERSION="$VERSION" \
  -e SIZE_KB="$SIZE_KB" \
  -e LANG=C.UTF-8 \
  ubuntu:24.04 sh -c '
    set -e
    apt-get update -qq >/dev/null 2>&1
    apt-get install -y -qq nsis >/dev/null 2>&1

    # 按 CoolRun.nsi 期望的相对布局铺开：installer/ dist/win-x64/ Assets/
    B=/tmp/build
    mkdir -p "$B/installer" "$B/dist/win-x64" "$B/Assets"
    cp /nsi/CoolRun.nsi "$B/installer/"
    cp /assets/icon.ico "$B/Assets/"
    # 逐个列举，别用通配符：见文件头第 2 条
    for f in CoolRun.exe av_libglesv2.dll libHarfBuzzSharp.dll libSkiaSharp.dll; do
      cp "/src/$f" "$B/dist/win-x64/"
    done

    cd "$B/installer"
    makensis -DVERSION="$VERSION" -DDIST_SIZE_KB="$SIZE_KB" CoolRun.nsi 2>&1 | tail -12

    cp "$B/dist/CoolRun-Setup-$VERSION.exe" /out/
  '

if [[ ! -f "$SETUP" ]]; then
  echo "没产出 $SETUP" >&2
  exit 1
fi

echo "==> 完成：$SETUP ($(du -h "$SETUP" | cut -f1))"
file "$SETUP" | sed 's/^/    /'
