#!/usr/bin/env python3
"""版本一致性与规则 ID 唯一性检查。

- moon.mod 的 version、audit.mbt 的 tool_version、README 示例输出
  中的工具版本三处必须一致；
- RULES.md 规则矩阵中每行首列的规则 ID 不得重复（一项检查一个编号）；
- 代码中不得再把已拆分的旧编号 AMT-04A / 月日互换 PAT-03 当作
  当前 rule_id 使用（legacy 映射与文档说明除外）。

用法：python3 scripts/check_consistency.py（仓库根目录，退出码 0 通过）
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
errors = []


def read(name):
    return (ROOT / name).read_text(encoding="utf-8")


# 1. 版本三处一致
mod_version = re.search(r'^version = "([^"]+)"', read("moon.mod"), re.M)
tool_version = re.search(r'tool_version : String = "([^"]+)"', read("audit.mbt"))
readme_version = re.search(r"工具版本 (\d+\.\d+\.\d+)", read("README.md"))
versions = {
    "moon.mod": mod_version.group(1) if mod_version else None,
    "audit.mbt tool_version": tool_version.group(1) if tool_version else None,
    "README 示例输出": readme_version.group(1) if readme_version else None,
}
if len(set(versions.values())) != 1 or None in versions.values():
    errors.append(f"版本不一致: {versions}")

# 2. RULES.md 规则 ID 唯一（表格首列形如 AMT-04A1 / PAT-03 的行）
seen = {}
for line in read("RULES.md").splitlines():
    m = re.match(r"\| ((?:AMT|DATE|CSV|INPUT|PAT)-[0-9]+[A-Z]?[0-9]?) \|", line)
    if m:
        rule_id = m.group(1)
        if rule_id in seen:
            errors.append(f"RULES.md 规则 ID 重复: {rule_id}")
        seen[rule_id] = True

# 3. 代码中当前 rule_id 不得是已拆分的旧编号
for path in ROOT.glob("*.mbt"):
    if path.name.endswith("_test.mbt"):
        continue
    for i, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        if '"AMT-04A"' in line and "legacy" not in line and "=>" not in line:
            errors.append(f"{path.name}:{i} 仍使用已拆分旧编号 AMT-04A 作为当前 rule_id")
# 月日互换必须用 PAT-04：date.mbt 中 SUSPECTED_MONTH_DAY_SWAP 附近不得是 PAT-03
date_src = read("date.mbt")
idx = date_src.find("SUSPECTED_MONTH_DAY_SWAP")
if idx >= 0 and '"PAT-04"' not in date_src[idx:idx + 200]:
    errors.append("date.mbt 月日互换诊断未使用 PAT-04")

if errors:
    print("一致性检查失败:")
    for e in errors:
        print(" -", e)
    sys.exit(1)
print(f"一致性检查通过: 版本 {versions['moon.mod']} 三处一致, "
      f"RULES.md 规则 ID {len(seen)} 个无重复")
