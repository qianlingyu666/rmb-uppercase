# 法规样本集金标准变更日志

样本集（[LEGAL-CASES.md](LEGAL-CASES.md) +
`legal_cases_test.mbt`）的期望是金标准：任何期望变更
（新增、修改、D 层裁定后补期望）必须在此记录改了什么、
为什么、依据是什么。只改程序不改期望的修复记在
[../CHANGELOG.md](../CHANGELOG.md)，不在此重复。

## 2026-12-28 建立样本集

- 新增 39 条案例（A6 / B18 / C11 / D4），覆盖全部 20 个
  规则 ID；期望全部手写，未由被测函数生成。
- 首次执行 35 条断言全一致、0 不一致，无期望被改动凑绿。
- D01–D04 期望留空待裁定，当前行为记录在
  [LEGAL-CASES-RESULTS.md](LEGAL-CASES-RESULTS.md)。
