#!/usr/bin/env python3
"""版本一致性、指纹 golden 与规则 ID 唯一性检查（发布前 A 层自动检查）。

单一可信来源：moon.mod 的 version 与 fingerprint.mbt 的
fingerprint_version。逐处断言以下字段与之相等，不做通用解析：
- audit.mbt 的 tool_version、README 示例输出工具版本、
  CHANGELOG 最新发布标题版本、examples/README 工具版本；
- README 演示指纹与 examples/audit-demo.csv 指纹：按 RULES.md
  指纹规范编码在此独立重算（Python hashlib），与 README /
  quality_test.mbt 中的 golden 值对照；
- README 宣称的测试组数与 *_test.mbt/*_wbtest.mbt 中
  test 声明数一致；
- RULES.md 规则矩阵 ID 不得重复；代码中不得再把已拆分旧编号
  当作当前 rule_id；
- 法规样本集 docs/LEGAL-CASES.md 与 legal_cases_test.mbt 的
  案例编号一致、总数 36-40、期望诊断互相对应（D 层除外），
  且每个规则 ID 至少被一条样本覆盖；
- RULES.md 诊断 code 映射锚点齐全：空大写 B18
  （AMT-01/INVALID_AMOUNT）、月 15 无法解析 C11
  （DATE-01/INVALID_DATE）、闭引号尾随字符 CSV-02、
  AMT-04C 已知限制披露。映射表述其余部分属 B 层人工核对
  （见 docs/ACCEPTANCE.md A/B/C 对账表）。

用法：python3 scripts/check_consistency.py（仓库根目录，退出码 0 通过）
本脚本自身的测试：python3 scripts/test_check_consistency.py
"""
import hashlib
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent


def fingerprint_v2(content, mode, tool_version, fingerprint_version):
    """按 RULES.md 规范编码独立重算指纹（与生产实现互为对照）。"""
    def lp(field):
        raw = field.encode("utf-8")
        return str(len(raw)).encode("ascii") + b":" + raw

    preimage = b"rmb-uppercase/audit-fingerprint\n" + b"".join(
        lp(field)
        for field in [
            str(fingerprint_version),
            tool_version,
            "PBOC_PAYMENT_1997",
            mode,
            content,
        ]
    )
    return hashlib.sha256(preimage).hexdigest()


def check(root):
    errors = []

    def read(name):
        return (root / name).read_text(encoding="utf-8")

    # 1. 版本逐处一致（单一可信来源 moon.mod）
    mod_version = re.search(r'^version = "([^"]+)"', read("moon.mod"), re.M)
    tool_version = re.search(r'tool_version : String = "([^"]+)"', read("audit.mbt"))
    readme_version = re.search(r"工具版本 (\d+\.\d+\.\d+)", read("README.md"))
    changelog_version = re.search(
        r"^## (\d+\.\d+\.\d+)（\d{4}-\d{2}-\d{2}）", read("CHANGELOG.md"), re.M
    )
    examples_version = re.search(
        r"工具版本 (\d+\.\d+\.\d+)", read("examples/README.md")
    )
    versions = {
        "moon.mod": mod_version.group(1) if mod_version else None,
        "audit.mbt tool_version": tool_version.group(1) if tool_version else None,
        "README 示例输出": readme_version.group(1) if readme_version else None,
        "CHANGELOG 最新发布标题": (
            changelog_version.group(1) if changelog_version else None
        ),
        "examples/README": examples_version.group(1) if examples_version else None,
    }
    if len(set(versions.values())) != 1 or None in versions.values():
        errors.append(f"版本不一致: {versions}")
    version = versions["moon.mod"]

    # 2. 指纹算法版本与 golden 指纹独立重算
    fp_version_match = re.search(
        r"fingerprint_version : Int32 = (\d+)", read("fingerprint.mbt")
    )
    fp_version = int(fp_version_match.group(1)) if fp_version_match else None
    if fp_version is None:
        errors.append("fingerprint.mbt 未找到 fingerprint_version 常量")
    else:
        for doc in ("README.md", "RULES.md"):
            if "fingerprint_version" not in read(doc):
                errors.append(f"{doc} 未说明 fingerprint_version")
        if version:
            # 指纹按原文逐字计算：用 read_bytes 解码，禁止 read_text
            # 在 Windows 上把 CRLF 转成 LF 掩盖行尾差异。
            tickets = (root / "examples/tickets.csv").read_bytes().decode("utf-8")
            expected = fingerprint_v2(tickets, "compat", version, fp_version)
            if expected not in read("README.md"):
                errors.append(
                    f"README 演示指纹与独立重算不一致（期望 {expected}）"
                )
            demo = (root / "examples/audit-demo.csv").read_bytes().decode("utf-8")
            expected_demo = fingerprint_v2(demo, "compat", version, fp_version)
            if expected_demo not in read("quality_test.mbt"):
                errors.append(
                    "quality_test.mbt 演示快照指纹与独立重算不一致"
                    f"（期望 {expected_demo}）"
                )
            if expected_demo not in read("examples/README.md"):
                errors.append(
                    "examples/README 演示指纹与独立重算不一致"
                    f"（期望 {expected_demo}）"
                )

    # 3. README 测试组数与实际 test 声明数一致
    declared = 0
    for path in list(root.glob("*_test.mbt")) + list(root.glob("*_wbtest.mbt")):
        declared += len(
            re.findall(r"^test ", path.read_text(encoding="utf-8"), re.M)
        )
    for claim in re.findall(r"(\d+) 组测试", read("README.md")):
        if int(claim) != declared:
            errors.append(
                f"README 宣称 {claim} 组测试，实际 test 声明 {declared} 组"
            )

    # 4. RULES.md 规则 ID 唯一（表格首列形如 AMT-04A1 / PAT-03 的行）
    seen = {}
    for line in read("RULES.md").splitlines():
        m = re.match(r"\| ((?:AMT|DATE|CSV|INPUT|PAT)-[0-9]+[A-Z]?[0-9]?) \|", line)
        if m:
            rule_id = m.group(1)
            if rule_id in seen:
                errors.append(f"RULES.md 规则 ID 重复: {rule_id}")
            seen[rule_id] = True

    # 5. 代码中当前 rule_id 不得是已拆分的旧编号
    for path in root.glob("*.mbt"):
        if path.name.endswith("_test.mbt") or path.name.endswith("_wbtest.mbt"):
            continue
        for i, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            if '"AMT-04A"' in line and "legacy" not in line and "=>" not in line:
                errors.append(
                    f"{path.name}:{i} 仍使用已拆分旧编号 AMT-04A 作为当前 rule_id"
                )
    date_src = read("date.mbt")
    idx = date_src.find("SUSPECTED_MONTH_DAY_SWAP")
    if idx >= 0 and '"PAT-04"' not in date_src[idx:idx + 200]:
        errors.append("date.mbt 月日互换诊断未使用 PAT-04")

    # 6. 法规样本集防漂移：文档与可执行测试编号/期望一致，规则全覆盖
    legal_doc = read("docs/LEGAL-CASES.md")
    legal_test = read("legal_cases_test.mbt")
    doc_rows = {}
    for line in legal_doc.splitlines():
        m = re.match(r"\| ([A-D]\d\d) \|", line)
        if m:
            doc_rows[m.group(1)] = line
    test_ids = set(re.findall(r'\(\s*"([A-D]\d\d)"', legal_test))
    test_ids |= set(re.findall(r'法规样本 ([A-D]\d\d)"', legal_test))
    if set(doc_rows) != test_ids:
        errors.append(
            f"法规样本编号不一致: 文档 {sorted(doc_rows)} vs 测试 {sorted(test_ids)}"
        )
    if not 36 <= len(doc_rows) <= 40:
        errors.append(f"法规样本总数 {len(doc_rows)} 不在 36-40")
    for case_id, row in doc_rows.items():
        if case_id.startswith("D"):
            if "待裁定" not in row:
                errors.append(f"法规样本 {case_id} 为 D 层但文档未标待裁定")
            continue
        m = re.search(
            r'\(\s*"' + case_id + r'".*?"((?:PASS|[A-Z]+-[0-9A-Z]+:[A-Z_]+:(?:error|warning|info))(?:,[A-Z]+-[0-9A-Z]+:[A-Z_]+:(?:error|warning|info))*)"',
            legal_test, re.S)
        if m and m.group(1) not in row:
            errors.append(f"法规样本 {case_id} 期望诊断文档与测试不一致")
    covered = set(re.findall(
        r"\b((?:AMT|DATE|CSV|INPUT|PAT)-[0-9]+[A-Z]?[0-9]?):", legal_doc))
    all_rule_ids = set(seen) | {"DATE-01", "DATE-02", "CSV-01", "CSV-02", "CSV-03"}
    missing = all_rule_ids - covered
    if missing:
        errors.append(f"法规样本未覆盖规则 ID: {sorted(missing)}")

    # 7. RULES.md 诊断 code 映射锚点（B18/C11 等矩阵易漏映射）
    rules = read("RULES.md")
    for anchor in (
        "样本 B18",
        "样本 C11",
        "闭引号后尾随非空白字符",
        "已知限制（AMT-04C 分类启发式）",
    ):
        if anchor not in rules:
            errors.append(f"RULES.md 缺少诊断映射/披露锚点: {anchor}")

    return errors, version, len(seen), len(doc_rows), declared


def main():
    errors, version, rule_count, legal_count, declared = check(ROOT)
    if errors:
        print("一致性检查失败:")
        for e in errors:
            print(" -", e)
        sys.exit(1)
    print(
        f"一致性检查通过: 版本 {version} 五处一致, 指纹 golden 独立重算一致, "
        f"测试 {declared} 组与 README 一致, RULES.md 规则 ID {rule_count} 个无重复, "
        f"法规样本 {legal_count} 条编号/期望一致且规则全覆盖"
    )


if __name__ == "__main__":
    main()
