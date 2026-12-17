#!/bin/sh
# 크리스마스트리 실행기 — 내려받아서 바로 실행해요 (끝낼 때 Ctrl+C)
#   curl -fsSL https://raw.githubusercontent.com/posimind/christmas-tree/main/run.sh | sh
set -eu
tree=$(curl -fsSL https://raw.githubusercontent.com/posimind/christmas-tree/main/christmas-tree.sh)
exec bash -c "$tree"
