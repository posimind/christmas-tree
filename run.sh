#!/bin/sh
# 크리스마스트리 실행기 — 내려받아서 바로 실행해요 (끝낼 때 Ctrl+C)
#   curl -fsSL https://raw.githubusercontent.com/posimind/christmas-tree/main/run.sh | sh
set -eu

URL="${TREE_URL:-https://raw.githubusercontent.com/posimind/christmas-tree/main/christmas-tree.py}"
UV_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/christmas-tree"

main() {
    if command -v uv >/dev/null 2>&1; then
        UV=uv
    else
        UV="$UV_DIR/uv"
        if [ ! -x "$UV" ]; then
            # uv가 없으면 전용 폴더에만 받아요 (PATH나 셸 설정은 안 건드려요)
            echo "uv를 $UV_DIR 에 내려받는 중..." >&2
            installer=$(curl -fsSL https://github.com/astral-sh/uv/releases/latest/download/uv-installer.sh)
            printf '%s\n' "$installer" | UV_UNMANAGED_INSTALL="$UV_DIR" sh >&2
        fi
    fi
    exec "$UV" run --quiet "$URL"
}

main
