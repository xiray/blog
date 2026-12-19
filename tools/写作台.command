#!/bin/bash
# xiray 写作台 · macOS 启动器
# 双击运行，等价于 Windows 上的 写作台.bat
#
# 这个文件放在哪里都能跑：放在 blog/tools/ 里按原样用；
# 复制到桌面、下载目录、或做成软链接，它会自动去找 blog 仓库
# （里面有 tools/publish.py 的那个目录），找不到时会让你把文件夹拖进来。

set -u

# 从 GitHub 下载 zip 解压常常会丢掉可执行位，这里自己补一下
if [ ! -x "$0" ]; then chmod +x "$0" 2>/dev/null; fi

# ---------- 定位脚本自身的真实路径（兼容软链接） ----------
SELF="$0"
while [ -L "$SELF" ]; do
  LINK="$(readlink "$SELF" 2>/dev/null)" || break
  case "$LINK" in
    /*) SELF="$LINK" ;;
    *)  SELF="$(dirname "$SELF")/$LINK" ;;
  esac
done
SELF_DIR="$(cd "$(dirname "$SELF")" 2>/dev/null && pwd)"

# 上次找到的 blog 路径记在这里，下次直接复用
SAVE_FILE="$HOME/.xiray-blog-root"

is_blog_root() {
  [ -n "${1:-}" ] && [ -f "$1/tools/publish.py" ]
}

# 打印绝对路径（去掉末尾斜杠）
abs_dir() {
  (cd "$1" 2>/dev/null && pwd)
}

find_root() {
  # 1) 脚本自己就躺在 blog/tools 里 —— 原仓库里的用法
  if [ -n "$SELF_DIR" ] && [ -f "$SELF_DIR/publish.py" ]; then
    abs_dir "$SELF_DIR/.."
    return 0
  fi

  # 2) 环境变量指定
  if [ -n "${XI_BLOG_ROOT:-}" ] && is_blog_root "$XI_BLOG_ROOT"; then
    abs_dir "$XI_BLOG_ROOT"
    return 0
  fi

  # 3) 上次找到并记住的路径
  if [ -f "$SAVE_FILE" ]; then
    local saved
    saved="$(head -n 1 "$SAVE_FILE" 2>/dev/null)"
    if is_blog_root "$saved"; then
      abs_dir "$saved"
      return 0
    fi
  fi

  # 4) 常见位置直接试（快）
  local c
  for c in \
    "$HOME/project/blog" \
    "$HOME/Projects/blog" \
    "$HOME/Documents/blog" \
    "$HOME/blog" \
    "$HOME/Desktop/blog" \
    "$HOME/Downloads/blog" \
    "/Users/Shared/blog";
  do
    if is_blog_root "$c"; then
      abs_dir "$c"
      return 0
    fi
  done

  # 5) 在几个常用根目录下浅搜一遍
  local base hit
  for base in "$HOME/project" "$HOME/Projects" "$HOME/Documents" "$HOME/Desktop" "$HOME/Downloads" "$HOME"; do
    [ -d "$base" ] || continue
    hit="$(find "$base" -maxdepth 5 \
            \( -name Library -o -name node_modules -o -name .git -o -name .Trash \) -prune -o \
            -type f -path "*/blog/tools/publish.py" -print 2>/dev/null | head -n 1)"
    if [ -n "$hit" ]; then
      abs_dir "$(dirname "$hit")/../.."
      return 0
    fi
  done

  return 1
}

# 把拖进终端的路径（可能带引号、反斜杠转义空格）整理干净
clean_path() {
  local p="$1"
  p="${p%$'\r'}"
  p="${p#\'}"; p="${p%\'}"
  p="${p#\"}"; p="${p%\"}"
  p="${p//\\ / }"
  p="${p%/}"
  # 拖的是 blog/tools/publish.py 或 blog/tools 也认
  case "$p" in
    */tools/publish.py) p="$(dirname "$p")/.." ;;
    */tools)            p="$(dirname "$p")" ;;
  esac
  printf '%s' "$p"
}

# 注意：提问的文字一律写到 stderr，stdout 只留给算出来的路径，
# 否则提示语会被 "$(ask_root)" 一起捕获进 ROOT，路径就脏了。
ask_root() {
  local input p
  echo "" >&2
  echo "  没找到 blog 目录（就是里面有 tools/publish.py 的那个文件夹）。" >&2
  echo "  把 blog 文件夹直接拖到这个窗口里，然后按回车：" >&2
  echo "" >&2
  printf "  blog 路径: " >&2
  read -r input || return 1
  p="$(clean_path "$input")"
  if [ -z "$p" ]; then return 1; fi
  if is_blog_root "$p"; then
    abs_dir "$p"
    return 0
  fi
  # 也允许直接给 blog 的父目录
  if is_blog_root "$p/blog"; then
    abs_dir "$p/blog"
    return 0
  fi
  echo "" >&2
  echo "  这个路径下没有 tools/publish.py：$p" >&2
  return 1
}

ROOT="$(find_root)" || ROOT=""
if [ -z "$ROOT" ]; then
  ROOT="$(ask_root)" || ROOT=""
fi
if [ -z "$ROOT" ]; then
  echo ""
  echo "  还是没找到。先把整个 blog 目录准备好，再双击这个文件。"
  echo ""
  read -n 1 -s -r -p "按任意键关闭…"
  exit 1
fi

TOOLS="$ROOT/tools"
cd "$TOOLS" || exit 1

# 记住这次的位置，下次秒开（写不了就算了，不影响启动）
( printf '%s\n' "$ROOT" > "$SAVE_FILE" ) 2>/dev/null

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
echo "目录: $ROOT"
"$PY" "$TOOLS/publish.py" "$@"
code=$?

# Ctrl-C 正常退出不算失败，别弹「按任意键」
if [ "$code" -ne 0 ] && [ "$code" -ne 130 ]; then
  echo ""
  echo "写作台退出了（代码 ${code}）。"
  read -n 1 -s -r -p "按任意键关闭窗口…"
fi
exit "$code"
