# 端到端审计演示

`audit-demo.csv` 是**脱敏、人工构造**的票据样本（不含任何真实票据数据），
一行覆盖一种典型情形；`run-demo.sh` 把它喂给 CLI，依次输出文本报告、
JSON 报告，再跑一遍全通过批次 `tickets_ok.csv` 对照退出码。

## 运行

在仓库根目录（需 `moon` 在 PATH 中，官方安装后位于 `~/.moon/bin`）：

```bash
bash examples/run-demo.sh
```

也可以单步运行：

```bash
moon run cmd/main -- --audit-file examples/audit-demo.csv --compat
moon run cmd/main -- --audit-file examples/audit-demo.csv --compat --json
moon run cmd/main -- --audit-file examples/tickets_ok.csv --compat
```

## 每行样本在演示什么

| 行 | 情形 | 预期诊断 |
| --- | --- | --- |
| 2 | 正常票据 | 通过 |
| 3 | 法规允许的零保留写法（「元零叁角」） | 通过 + info `LEGAL_VARIANT_ACCEPTED`（AMT-04A2） |
| 4 | 大小写不一致（100.50 写成壹佰零伍元） | error `AMOUNT_MISMATCH`（AMT-01），建议写法「人民币壹佰元伍角整」 |
| 5 | 数值对但写法违规（1.05 缺必填零）+ 日期未加防变造零 | warning `AMOUNT_FORMAT_NONCOMPLIANT`（AMT-04B）+ warning `DATE_FORMAT_NONCOMPLIANT`（DATE-01） |
| 6 | 日期错误（2 月 30 日不存在） | error `INVALID_DATE`（DATE-02） |
| 7 | 小写金额非法（`abc`） | error `INVALID_AMOUNT`（INPUT-01） |
| 8 | 混合坏行：字段数少于表头（缺日期列） | error `CSV_ROW_FORMAT`（CSV-02） |
| 9 | 混合坏行：必填字段为空（金额为空） | error `EMPTY_FIELD`（CSV-03） |
| 10 | 坏行之后的正常行 | 通过（证明失败隔离：坏行不拖垮整批） |

## 预期输出要点

工具版本 0.3.0、指纹算法版本 2。`audit-demo.csv`（兼容模式、
文件入口含末尾换行）校验指纹：
`cbaa38e5f6ce4fea50976ef6c33086011a8dfb9bd759f15adc514afe8eaf6fc4`。

- 文本报告汇总行：`汇总：共 9 行，通过 3 行，警告 1 行，错误 5 行，info 提示 1 条`，
  退出码 **1**（有 error 行）。
- JSON 报告与文本报告指纹一致（同一输入 + 同一模式的 SHA-256 校验指纹），
  `summary` 为 `{"total":9,"passed":3,"warning_rows":1,"error_rows":5,"info_count":1}`，
  退出码同样为 1。
- `tickets_ok.csv` 全通过：汇总 `共 2 行，通过 2 行`，退出码 **0**
  （info 提示不算失败）。
- 每条诊断都带行号、字段、出错字符位置（适用时）、稳定错误代码、规则 ID、
  严重程度、建议规范写法与法规依据；规则 ID 可在 [../RULES.md](../RULES.md) 回溯。
