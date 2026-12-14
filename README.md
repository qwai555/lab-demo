# 第一个可复现实验

用 5 个样本拟合直线 `y = 2x + 1`。只用 Python 3.10 及以上版本的标准库，数据写在脚本里，无需模型或 GPU。重点是能从一份结果找回对应的代码、参数和运行命令。所有本地命令都在 **WSL 项目根目录**执行。

## 先看一次成功的输出

```bash
python3 scripts/smoke_test.py --fast --out results/local-01
cat results/local-01/metrics.json
```

第 0 步的均方误差（MSE）为 9，默认 30 步后约为 `1.53e-6`，斜率约为 2，截距约为 0.99876。`--fast` 只跳过每步 1 秒的教学等待。重跑时换个新目录，脚本会拒绝覆盖已有结果。

## 远程运行

前提是 WSL 的 `ssh lab-gpu` 可用，两端有 rsync，服务器有 Bash、tar、uv、tmux 和可用的 Python 3.10+。仅在实验室允许直接运行 CPU 作业的主机上使用。需要调度系统时，按实验室流程分配节点和提交作业。

首次使用，从 WSL 的项目副本执行。`lab.sh lock` 在服务器临时工作目录解析依赖，再把生成的 `uv.lock` 拉回 WSL。它只需要在首次创建和依赖变化时运行。

```bash
git init
bash lab.sh lock
git add .gitattributes .gitignore README.md pyproject.toml uv.lock configs scripts lab.sh notes
git diff --cached --stat
git commit -m "添加线性回归基线及实验脚本"
bash lab.sh run base01
```

如果 Git 提示缺少提交身份，先在当前仓库用 `git config user.name` 和 `git config user.email` 设置自己的名字和邮箱。提交前查看暂存内容。正式运行前脚本会检查工作区是否干净。

| 在 WSL 输入 | 发生的事 |
|---|---|
| `bash lab.sh run base01` | 上传提交快照，在远端 tmux 中启动，等结束后下载结果 |
| `bash lab.sh start base02` | 只上传并启动，马上返回，适合长任务 |
| `bash lab.sh status base02` | 看最后 15 行日志和状态 |
| `bash lab.sh fetch base02` | 下载已有结果，未结束时可稍后再执行 |

`run` 等待时如果断网，重新连接后对**同一个 ID** 用 `status` 和 `fetch`。每次新启动都用一个新 ID，可用字母、数字、下划线和短横线，以字母或数字开头，最多 40 个字符。

## 找到并解释结果

- WSL 的 `configs/base.json` 定义唯一一组训练参数，`scripts/smoke_test.py` 负责计算，`scripts/check_env.py` 检查环境，`scripts/run.sh` 记录日志和退出码。
- 服务端的 `~/lab/foundations/runs/<ID>/` 下有 `source.tar`、`code/` 和 `results/`。快照只包含提交中的 `pyproject.toml`、`uv.lock`、`configs/`、`scripts/`。添加 `src/` 等入口时要同步更新 `lab.sh` 的 `git archive` 清单。
- WSL 的 `results/remote/<ID>/` 只收回 `commit.txt`、`config.json`、`run.log`、`loss.csv`、`metrics.json` 和 `exit_code.txt`。日志中可能含路径或主机名，分享前先脱敏。
- 保留 `base01`，只把学习率改成 `0.01`，提交配置，再运行 `bash lab.sh run lr001`。固定 30 步时预期 MSE 约为 `0.98837`。用 `notes/template.md` 写下观察和局限，提交笔记。
- 这里每次运行都会建立独立的项目环境，适合小练习。大型环境、数据和模型应按实验室的磁盘配额安排。每次 `lock` 在远程 `~/lab/foundations/locks/` 下保留一份小型依赖描述。
