#!/usr/bin/env python3
"""check_consistency.py 自身的测试：干净副本通过、篡改副本被抓。

用法：python3 scripts/test_check_consistency.py（退出码 0 全过）
把仓库（不含 _build/.git）复制到临时目录，逐项篡改一处
版本/指纹/测试组数，断言检查报错；未篡改副本断言无错。
"""
import importlib.util
import pathlib
import shutil
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location(
    "check_consistency", ROOT / "scripts/check_consistency.py"
)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


def copy_repo(dst):
    shutil.copytree(
        ROOT, dst, ignore=shutil.ignore_patterns("_build", ".git", "__pycache__")
    )


def mutate(root, name, old, new):
    path = root / name
    text = path.read_text(encoding="utf-8")
    assert old in text, f"{name} 中找不到待篡改文本 {old!r}"
    path.write_text(text.replace(old, new, 1), encoding="utf-8")


def main():
    failures = []

    def expect(name, errors, should_fail):
        if should_fail and not errors:
            failures.append(f"{name}: 篡改未被抓到")
            print(f"FAIL {name}")
        elif not should_fail and errors:
            failures.append(f"{name}: 干净副本报错 {errors}")
            print(f"FAIL {name}: {errors}")
        else:
            print(f"ok   {name}")

    with tempfile.TemporaryDirectory() as tmp:
        clean = pathlib.Path(tmp) / "clean"
        copy_repo(clean)
        expect("干净副本通过", module.check(clean)[0], should_fail=False)

        # CRLF 行尾的示例 CSV 必须被抓到（指纹按原文计算，
        # read_text 的换行转换不得掩盖差异）
        crlf = pathlib.Path(tmp) / "crlf"
        copy_repo(crlf)
        csv_path = crlf / "examples/tickets.csv"
        csv_path.write_bytes(csv_path.read_bytes().replace(b"\n", b"\r\n"))
        expect("示例 CSV 改 CRLF 被抓", module.check(crlf)[0], should_fail=True)

        cases = [
            ("moon.mod 版本篡改", "moon.mod", 'version = "', 'version = "9'),
            ("README 演示指纹篡改", "README.md",
             "bbbba6bc72020053cdd73feb386bd22c8bc218fd4bfb6c0b5a1f3d44b4cd14e0",
             "0" * 64),
            ("README 测试组数篡改", "README.md", "50 组测试", "49 组测试"),
            ("CHANGELOG 版本标题篡改", "CHANGELOG.md", "## 0.3.0", "## 0.3.1"),
            ("RULES 诊断映射锚点删除", "RULES.md", "样本 B18", "样本 B99"),
        ]
        for i, (name, filename, old, new) in enumerate(cases):
            dst = pathlib.Path(tmp) / f"case{i}"
            copy_repo(dst)
            mutate(dst, filename, old, new)
            expect(name, module.check(dst)[0], should_fail=True)

    if failures:
        print("\n".join(failures))
        sys.exit(1)
    print("一致性脚本自测全部通过")


if __name__ == "__main__":
    main()
