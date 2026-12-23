# 更新日志

本项目遵循语义化版本。金额转换约定（零与「整」的写法等）如有变化，
会在此处明确标注，因为它会影响票据输出的一致性。

## 未发布

- 反模式初筛提示（`patterns.mbt`，规则 PAT-01..03，工具规则非法规
  条文）：重复行 `DUPLICATE_ROW`、整百金额异常集中
  `ROUND_AMOUNT_CONCENTRATION`（≥10 行、整百 ≥8 且占比 ≥80%）、
  单位错位嫌疑 `SUSPECTED_UNIT_SHIFT`（恰好相差 10/100/1000 倍）、
  月日互换嫌疑 `SUSPECTED_MONTH_DAY_SWAP`。全部只报 info、绝不判错，
  不影响通过/警告/错误汇总与退出码；`AuditReport` 新增
  `batch_diagnostics` 与 `info_count`（info 单独计数），文本与 JSON
  报告均输出。新增 3 组测试（共 36 组）

- 诊断规则 ID：每条诊断新增 `rule_id` 字段（AMT-01..06 / DATE-01..02 /
  CSV-01..03 / INPUT-01），文本与 JSON 报告均输出；RULES.md 规则矩阵
  每行标注规则 ID 与法规出处，工具规则注明非法规条文
- 跨字段校验指纹：批量审计报告（文本与 JSON）带 SHA-256 指纹
  （`fingerprint.mbt` 自实现，标准向量验证），对输入 CSV 原文 +
  审计模式 + 规则集计算，同输入一致、改一字即变；报告新增
  `mode` 与 `fingerprint` 字段。指纹为留痕校验用，不是数字签名
- 新增 3 组测试（规则 ID、SHA-256 向量、指纹一致性，共 33 组）

- 竞品对照实测文档 `docs/COMPETITOR.md`：同一批样本实际运行
  dongxuan2012/cnnum@0.4.0 与本项目逐项对照（复现脚本
  `docs/cnnum-compare-main.mbt.txt`，cnnum 不进入本项目依赖）
- 诊断定位到字符：`Diagnostic` 新增 `position` 字段（从 1 开始、
  中文按字计，无法定位为 -1 / JSON `null`），文本与 JSON 报告
  均输出位置；新增 2 组定位测试（共 30 组）

## 0.2.0

项目定位升级：从人民币金额大写转换库升级为
**票据金额与出票日期批量合规审计工具**。
转换能力保留为底层基础，不再作为项目创新点。

### 新增

- 金额合规审计（`audit_amount` / `audit_ticket` / `amounts_consistent`）：
  大小写交叉核对（按分精确比较，不用浮点），区分可解析/数值一致/
  填写合规三层判断；严格与兼容双模式，兼容模式接受银发〔1997〕393号
  附一允许的合法变体（圆/正/繁体/角后省整/节间零省略）
- 结构化诊断 `Diagnostic`：稳定错误代码、severity、字段、原始值、
  建议规范写法、法规依据；只给建议，不修改原始票据数据
- 出票日期大写（`date_to_uppercase` / `parse_date_uppercase` /
  `audit_date`）：防变造前缀规则、真实日历与闰年校验
- CSV 批量审计（`audit_csv`）：逐行诊断、失败隔离、原始行号留痕、
  汇总统计；文本与 JSON 报告（规则集 PBOC_PAYMENT_1997，确定性输出）
- CLI `--audit [--json] [--compat]`（退出码 0/1/2）、`--date`；
  `--help` 任意位置可用；示例数据 `examples/tickets.csv`
- README 换定位并写明与现有转换库的差异；RULES.md 新增审计规则矩阵

### 测试

- 新增 12 组审计业务样本测试（正确/不一致/格式不合规/合法变体/
  非法变体/日期边界/CSV 文件级错误），共 28 组全过

## 未发布

### 新增

- `parse_uppercase`：中文大写金额反向解析为十进制字符串，用于大小写核对
- `normalize`：金额规范化为固定两位小数
- `format_grouped`：千分位格式化，便于报表展示
- `is_valid` / `is_valid_uppercase`：合法性校验
- `Options` 配置：可省略结尾的「整」
- 命令行工具支持多金额批量转换与 `--help`

### 测试

- 新增金额与大写双向往返一致性用例
- 覆盖连续零、节间补零、角分与「整」、负数、12 位上限与非法输入

## 0.1.0

- 首个版本：`to_uppercase` 把十进制金额字符串转成中文大写
- 字符串解析，不用浮点数；小数超过 2 位报错，不做隐式四舍五入
- 固定转换约定并写入 README
