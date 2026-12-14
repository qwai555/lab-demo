#!/usr/bin/env bash
# 在服务器的 runs/<ID>/code/ 下执行，产物放在旁边的 results/。
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$HOME/.local/bin:$PATH"
out=../results
mkdir -p "$out"
if [[ -e $out/run.log || -e $out/exit_code.txt ]]; then
    echo '这个目录已经启动过实验，请换一个 ID。' >&2
    exit 1
fi
trap 'rc=$?; echo "$rc" > "$out/exit_code.txt"' EXIT
(
    echo "UTC $(date -u +%FT%TZ)"
    echo "Host $(hostname)"
    echo "Git $(cat "$out/commit.txt")"
    uv --version
    uv sync --locked
    uv run --locked python -u scripts/check_env.py
    echo "uv run --locked python -u scripts/smoke_test.py --config configs/base.json --out $out"
    uv run --locked python -u scripts/smoke_test.py --config configs/base.json --out "$out"
) 2>&1 | tee "$out/run.log"
