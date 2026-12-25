#!/usr/bin/env bash
# 端到端审计演示：脱敏人工构造票据 CSV -> CLI 审计 -> 文本与 JSON 报告。
# 用法（仓库根目录）：bash examples/run-demo.sh
# 前置：moon 在 PATH 中（官方安装后位于 ~/.moon/bin）。
set -u
cd "$(dirname "$0")/.." || exit 2
export PATH="$HOME/.moon/bin:$PATH"

echo "===== 1. 文本报告：examples/audit-demo.csv（兼容模式）====="
moon run cmd/main -- --audit "$(cat examples/audit-demo.csv)" --compat
echo "[退出码] $?（预期 1：批次含 error 行）"
echo
echo "===== 2. JSON 报告：同一输入加 --json ====="
moon run cmd/main -- --audit "$(cat examples/audit-demo.csv)" --compat --json
echo "[退出码] $?（预期 1；指纹与文本报告一致）"
echo
echo "===== 3. 全通过批次：examples/tickets_ok.csv ====="
moon run cmd/main -- --audit "$(cat examples/tickets_ok.csv)" --compat
echo "[退出码] $?（预期 0：无 error 行）"
