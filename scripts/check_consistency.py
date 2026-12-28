#!/usr/bin/env python3
"""版本一致性与规则 ID 唯一性检查。

- moon.mod 的 version、audit.mbt 的 tool_version、README 示例输出
  中的工具版本三处必须一致；
- RULES.md 规则矩阵中每行首列的规则 ID 不得重复（一项检查一个编号）；
- 代码中不得再把已拆分的旧编号 AMT-04A / 月日互换 PAT-03 当作
  当前 rule_id 使用（legacy 映射与文档说明除外）；
- 法规样本集 docs/LEGAL-CASES.md 与 legal_cases_test.mbt 的
  案例编号一致、总数 36-40、期望诊断互相对应（D 层待裁定除外），
  且 RULES.md 每个规则 ID 至少被一条样本覆盖。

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

# 4. 法规样本集防漂移：文档与可执行测试编号/期望一致，规则全覆盖
legal_doc = read("docs/LEGAL-CASES.md")
legal_test = read("legal_cases_test.mbt")
doc_rows = {}
for line in legal_doc.splitlines():
    m = re.match(r"\| ([A-D]\d\d) \|", line)
    if m:
        doc_rows[m.group(1)] = line
test_ids = set(re.findall(r'\(\s*"([A-D]\d\d)"', legal_test))
# C04/C05..C09 在测试中以 msg 或元组首元出现，上面正则已覆盖元组；
# C04 以 msg="法规样本 C04" 出现，单独补入
test_ids |= set(re.findall(r'法规样本 ([A-D]\d\d)"', legal_test))
if set(doc_rows) != test_ids:
    errors.append(
        f"法规样本编号不一致: 文档 {sorted(doc_rows)} vs 测试 {sorted(test_ids)}")
if not 36 <= len(doc_rows) <= 40:
    errors.append(f"法规样本总数 {len(doc_rows)} 不在 36-40")
for case_id, row in doc_rows.items():
    if case_id.startswith("D"):
        if "待裁定" not in row:
            errors.append(f"法规样本 {case_id} 为 D 层但文档未标待裁定")
        continue
    # 测试文件中该案例的期望诊断串须出现在文档行中
    m = re.search(
        r'\(\s*"' + case_id + r'".*?"((?:PASS|[A-Z]+-[0-9A-Z]+:[A-Z_]+:(?:error|warning|info))(?:,[A-Z]+-[0-9A-Z]+:[A-Z_]+:(?:error|warning|info))*)"',
        legal_test, re.S)
    if m and m.group(1) not in row:
        errors.append(f"法规样本 {case_id} 期望诊断文档与测试不一致")
covered = set(re.findall(r"\b((?:AMT|DATE|CSV|INPUT|PAT)-[0-9]+[A-Z]?[0-9]?):", legal_doc))
# DATE-01/02 与 CSV-01..03 在 RULES.md 正文中定义、不在矩阵表格首列
all_rule_ids = set(seen) | {"DATE-01", "DATE-02", "CSV-01", "CSV-02", "CSV-03"}
missing = all_rule_ids - covered
if missing:
    errors.append(f"法规样本未覆盖规则 ID: {sorted(missing)}")


if errors:
    print("一致性检查失败:")
    for e in errors:
        print(" -", e)
    sys.exit(1)
print(f"一致性检查通过: 版本 {versions['moon.mod']} 三处一致, "
      f"RULES.md 规则 ID {len(seen)} 个无重复, "
      f"法规样本 {len(doc_rows)} 条编号/期望一致且规则全覆盖")
