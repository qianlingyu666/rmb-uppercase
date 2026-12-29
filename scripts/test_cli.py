#!/usr/bin/env python3
"""CLI 契约测试：退出码 exact code、参数错误、JSON 完整性。

用法：python3 scripts/test_cli.py（仓库根目录，退出码 0 全过）
逐个以 `moon run cmd/main -- ...` 实跑，断言退出码与输出要点。
契约：审计通过 0 / 审计失败（error，或 --fail-on-warning 时
warning）1 / 参数与文件错误 2；info 永不影响退出码；
退出码 1 时 JSON 仍完整合法；未知/重复参数、--help 同现
参数错误一律 2，不静默忽略。
"""
import json
import os
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
ENV = dict(
    os.environ,
    PATH=str(pathlib.Path.home() / ".moon" / "bin") + os.pathsep + os.environ["PATH"],
    PYTHONUTF8="1",
)
HEADER = "amount,uppercase\n"
WARNING_CSV = HEADER + "1.05,人民币壹元伍分\n"
INFO_CSV = HEADER + "100,人民币壹佰圆整\n"
ERROR_CSV = HEADER + "100.50,人民币壹佰零伍元整\n"

failures = []
total = 0


def run(args):
    proc = subprocess.run(
        ["moon", "run", "cmd/main", "--"] + args,
        cwd=ROOT, env=ENV, capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=120,
    )
    return proc.returncode, proc.stdout + proc.stderr


def check(name, args, expected_code, contains=None, json_summary=None):
    global total
    total += 1
    code, out = run(args)
    problems = []
    if code != expected_code:
        problems.append(f"退出码 {code} != {expected_code}")
    for needle in contains or []:
        if needle not in out:
            problems.append(f"输出缺 {needle!r}")
    if json_summary is not None:
        try:
            report = json.loads(out.strip().splitlines()[-1])
        except (ValueError, IndexError):
            problems.append("JSON 输出不完整或不合法")
        else:
            if report.get("summary") != json_summary:
                problems.append(f"summary {report.get('summary')} != {json_summary}")
            if report.get("fingerprint_version") != 2:
                problems.append("fingerprint_version 不是整数 2")
    if problems:
        failures.append(f"{name}: {'; '.join(problems)}\n  args={args}\n  out={out[:300]!r}")
        print(f"FAIL {name}")
    else:
        print(f"ok   {name} (exit {code})")


def main():
    version = None
    for line in (ROOT / "moon.mod").read_text(encoding="utf-8").splitlines():
        if line.startswith("version ="):
            version = line.split('"')[1]
    check("--version", ["--version"], 0, [f"rmb-uppercase {version}"])
    check("--help", ["--help"], 0, [f"版本 {version}", "--fail-on-warning"])
    check("--help 不绕过未知参数", ["--help", "--bogus"], 2, ["未知参数"])
    check("--help 不绕过缺值", ["--audit", "--help"], 2)
    check("未知参数", ["--bogus"], 2, ["未知参数"])
    check("重复开关", ["--audit", WARNING_CSV, "--json", "--json"], 2, ["重复"])
    check("重复 --fail-on-warning",
          ["--audit", WARNING_CSV, "--fail-on-warning", "--fail-on-warning"], 2, ["重复"])
    check("--json 无审计操作", ["--json"], 2)
    check("--version 非单独使用", ["--version", "100"], 2)
    check("多余位置参数", ["--audit-file", "examples/tickets.csv", "extra"], 2)
    check("文件不存在", ["--audit-file", "examples/no-such.csv"], 2, ["错误"])
    check("--audit-file 缺值", ["--audit-file"], 2)
    check("只有 warning 默认通过", ["--audit", WARNING_CSV, "--compat"], 0, ["警告 1 行"])
    check("只有 warning 严格门禁失败",
          ["--audit", WARNING_CSV, "--compat", "--fail-on-warning"], 1, ["警告 1 行"])
    check("warning 严格门禁 JSON 完整",
          ["--audit", WARNING_CSV, "--compat", "--fail-on-warning", "--json"], 1,
          json_summary={"total": 1, "passed": 0, "warning_rows": 1,
                        "error_rows": 0, "info_count": 0})
    check("只有 info 严格门禁仍通过",
          ["--audit", INFO_CSV, "--compat", "--fail-on-warning"], 0)
    check("error JSON 完整",
          ["--audit", ERROR_CSV, "--json"], 1,
          json_summary={"total": 1, "passed": 0, "warning_rows": 0,
                        "error_rows": 1, "info_count": 0})
    check("空 CSV JSON 完整", ["--audit", "", "--json"], 1,
          json_summary={"total": 0, "passed": 0, "warning_rows": 0,
                        "error_rows": 1, "info_count": 0})
    check("开关在值前", ["--json", "--compat", "--fail-on-warning",
                         "--audit-file", "examples/tickets_ok.csv"], 0)
    check("演示文件指纹 golden",
          ["--audit-file", "examples/tickets.csv", "--compat"], 1,
          ["bbbba6bc72020053cdd73feb386bd22c8bc218fd4bfb6c0b5a1f3d44b4cd14e0"])
    check("金额转换非法退出码 1", ["abc"], 1, ["错误"])
    check("--csv 非法金额退出码 1", ["--csv", "abc"], 1, ["错误"])
    check("--csv 混合非法退出码 1", ["--csv", "1.05,abc"], 1, ["壹元零伍分", "错误"])
    check("--csv 正常退出码 0", ["--csv", "1.05,1001"], 0, ["壹元零伍分"])
    check("金额转换正常", ["1001"], 0, ["壹仟零壹元整"])
    check("--date 不存在日期参数错误", ["--date", "2", "30"], 2)
    check("--date 正常", ["--date", "10", "20"], 0, ["零壹拾月零贰拾日"])

    print(f"\nCLI 契约测试：{total - len(failures)}/{total} 通过")
    if failures:
        print("\n".join(failures))
        sys.exit(1)


if __name__ == "__main__":
    main()
