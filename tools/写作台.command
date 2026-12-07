#!/bin/bash
# xiray 写作台 · macOS 启动器
# 双击运行，等价于 Windows 上的 写作台.bat

set -u

# 双击 .command 时工作目录是用户主目录，先切到脚本所在目录
cd "$(dirname "$0")" || exit 1

# 从 GitHub 下载 zip 解压常常会丢掉可执行位，这里自己补一下
if [ ! -x "$0" ]; then chmod +x "$0" 2>/dev/null; fi

if [ ! -f publish.py ]; then
  echo ""
  echo "  找不到 tools/publish.py —— 仓库没下完整，先把整个 blog 目录拿过来。"
  echo ""
  read -n 1 -s -r -p "按任意键关闭…"
  exit 1
fi

# 找一个「真的能跑」的 python3。系统自带的 /usr/bin/python3 在没装
# Xcode 命令行工具时只是个占位程序：一执行就弹安装框，然后失败。
PY=""
if [ -n "${XI_PYTHON:-}" ]; then
  PY="$XI_PYTHON"
else
  for c in python3 /opt/homebrew/bin/python3 /usr/local/bin/python3 /usr/bin/python3; do
    if command -v "$c" >/dev/null 2>&1 &&
       "$c" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 8) else 1)' >/dev/null 2>&1; then
      PY="$c"
      break
    fi
  done
fi

if [ -z "$PY" ]; then
  echo ""
  echo "  没找到可用的 Python 3（要 3.8 或更高）。"
  echo ""
  echo "  装一个就行，二选一："
  echo "    · Xcode 命令行工具：  xcode-select --install"
  echo "    · 或者 Homebrew：      brew install python"
  echo ""
  echo "  装完再双击这个文件。"
  echo ""
  read -n 1 -s -r -p "按任意键关闭…"
  exit 1
fi

echo "Starting... (python: $PY)"
"$PY" publish.py "$@"
code=$?

# Ctrl-C 正常退出不算失败，别弹「按任意键」
if [ "$code" -ne 0 ] && [ "$code" -ne 130 ]; then
  echo ""
  echo "写作台退出了（代码 $code）。"
  read -n 1 -s -r -p "按任意键关闭窗口…"
fi
exit "$code"
