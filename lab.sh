#!/usr/bin/env bash
# 在 WSL 里调用。仅适用于允许直接运行小型 CPU 作业的 Linux 服务器。
set -euo pipefail
cd "$(dirname "$0")"
host=lab-A100
base=lab/foundations
action=${1:-help}
id=${2:-}

usage() {
    echo '用法：bash lab.sh lock  或  bash lab.sh {run|start|status|fetch} 实验ID'
    exit 2
}

if [[ $action == lock ]]; then
    # 单项目示例。已有锁文件也传过去，让 uv 尽量沿用已有版本。
    tmp=$(ssh "$host" "mkdir -p $base/locks && mktemp -d $base/locks/lock.XXXXXXXX")
    [[ $tmp =~ ^lab/foundations/locks/lock\.[a-zA-Z0-9]+$ ]] || exit 1
    files=(pyproject.toml)
    if [[ -f uv.lock ]]; then files+=(uv.lock); fi
    rsync -av "${files[@]}" "$host:$tmp/"
    ssh "$host" "cd $tmp && PATH=\"\$HOME/.local/bin:\$PATH\" uv lock"
    rsync -avc "$host:$tmp/uv.lock" ./
    echo '请检查 pyproject.toml 和 uv.lock，再在 WSL 提交。'
    exit 0
fi

case "$action" in run|start|status|fetch) ;; *) usage ;; esac
[[ $id =~ ^[a-zA-Z0-9][a-zA-Z0-9_-]{0,39}$ ]] || usage
remote=$base/runs/$id
session=fd-$id
local_out=results/remote/$id

if [[ $action == status ]]; then
    ssh "$host" "cd $remote/results || exit 1
        if test -f run.log; then tail -n 15 run.log; fi
        if test -s exit_code.txt; then echo exit_code=\$(cat exit_code.txt)
        elif tmux has-session -t =$session 2>/dev/null; then echo running
        else echo 'No session or exit code. Check the log.'; exit 1; fi"
    exit 0
fi

if [[ $action == start || $action == run ]]; then
    [[ -f uv.lock ]] || { echo '请先执行 bash lab.sh lock 并提交。' >&2; exit 1; }
    commit=$(git rev-parse --verify HEAD)
    changes=$(git status --porcelain)
    [[ -z $changes ]] || { echo '工作区有未提交内容，请先检查 git status。' >&2; exit 1; }
    bundle=$(mktemp)
    trap 'rm -f -- "$bundle"' EXIT
    git archive --format=tar "$commit" pyproject.toml uv.lock configs scripts > "$bundle"
    # mkdir 不覆盖同名实验。运行中的代码也不会随下一次上传而变化。
    ssh "$host" "mkdir -p $base/runs && mkdir $remote && mkdir $remote/code $remote/results"
    rsync -avP "$bundle" "$host:$remote/source.tar"
    ssh "$host" "set -e
        cd $remote
        tar -xf source.tar -C code
        echo $commit > results/commit.txt
        tmux new-session -d -s $session -c \"\$PWD/code\" 'bash scripts/run.sh'"
    echo "已提交给 tmux。用 bash lab.sh status $id 查看日志。"
    if [[ $action == start ]]; then exit 0; fi
    # 等待期间关闭这个 SSH 连接，远端 tmux 仍可继续工作。
    ssh "$host" "while tmux has-session -t =$session 2>/dev/null && ! test -s $remote/results/exit_code.txt; do sleep 2; done"
fi

mkdir -p "$local_out"
# 按文件名选取结果，包括失败任务留下的日志。不会下载模型、数据集或虚拟环境。
rsync -avc --include='run.log' --include='commit.txt' --include='config.json' \
    --include='metrics.json' --include='loss.csv' --include='exit_code.txt' \
    --exclude='*' "$host:$remote/results/" "$local_out/"
echo "已下载到 $local_out/"
if [[ ! -s $local_out/exit_code.txt ]]; then
    echo '尚无退出码，可能仍在运行或已异常中断。请查看 status 和日志。' >&2
    exit 1
fi
rc=$(cat "$local_out/exit_code.txt")
if [[ $rc != 0 || ! -s $local_out/metrics.json ]]; then
    echo "退出码 $rc，未通过验收，请查看 $local_out/run.log" >&2
    exit 1
fi
cat "$local_out/metrics.json"
