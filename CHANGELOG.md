# 更新日志

本项目遵循语义化版本。金额转换约定（零与「整」的写法等）如有变化，
会在此处明确标注，因为它会影响票据输出的一致性。

## 0.3.0（2026-12-29）

- 发布前审查修复续（2026-12-29）：CSV 闭引号后尾随非空白
  字符（如 `"100"x`）此前被静默并入字段、甚至可拼出合法值
  静默通过（`"10"0` 拼成 100），现报行级 `CSV_ROW_FORMAT`
  （CSV-02）并补回归测试；AMT-04C 子串启发式误分类作为
  已知限制在 README/RULES/ACCEPTANCE 披露（只影响 rule_id）；
  RULES 补全 B18（空大写 `INVALID_AMOUNT`/AMT-01）与 C11
  （月 15 无法解析 `INVALID_DATE`/DATE-01）诊断映射，一致性
  脚本新增映射锚点自动检查，ACCEPTANCE 补 A/B/C 对账表。

- 发布前审查修复（2026-12-29）：新增 `.gitattributes`
  （`text=auto eol=lf`），保证 Windows 检出示例 CSV 仍为 LF、
  README 指纹示例可复现；一致性脚本指纹重算改按原文节
  读取，不再被换行转换掩盖；`--csv` 批量转换有非法金额时
  退出码改为 1（与金额转换契约一致，此前为 0）；文件级
  CSV 错误的汇总契约（total 只数数据行、合成 error 行）在
  代码注释、RULES 与测试中明示锁定。

- CLI 新增 `--fail-on-warning`（可选开关、默认行为不变）：
  有 warning 行时退出码也为 1，info 不影响；开关只改退出码，
  不改汇总计数与 severity，退出码 1 时 JSON 仍完整输出。
  库层新增 `AuditReport::exit_code(fail_on_warning=...)`。
  退出码契约 exact code：通过 0 / 审计失败 1 / 参数与文件
  错误 2；severity 组合与 strict/compat 交叉矩阵测试覆盖，
  CLI 实跑契约测试见 `scripts/test_cli.py`。
- **BREAKING（指纹算法版本 2）**：校验指纹编码升级——原像
  改为域分隔头 + 长度前缀字段（算法版本、工具版本、规则集、
  审计模式、CSV 原文），指纹自此纳入工具版本；同输入在
  0.3.0 与此前版本的指纹不同，演示快照与指纹同步重生成。
  新增 `fingerprint_version`（整数 2，文本与 JSON 报告均
  输出，与工具版本分开演进）与 `AuditReport.fingerprint_version`
  字段；完整留痕键为「指纹 + 工具版本 + rule_profile」并另记
  `fingerprint_version`。CSV 原文逐字参与，BOM/CRLF/末尾
  换行不做隐式规范化。旧编码保留 `audit_fingerprint_v1`
  仅供迁移验证旧报告，旧固定向量期望未改动。
- CLI 参数契约收紧：未知参数、重复开关、缺少参数值、多余
  位置参数一律报错退出码 2（此前部分被静默忽略）；
  `--help` 任意位置可用但不绕过参数错误；新增 `--version`
  （须单独使用）；金额转换有非法金额时退出码 1（此前为 0）；
  `--date` 参数错误退出码 2（此前为 1）。
- 验证边界如实标注：README 新增「验证边界」——未经真实
  财务工作流验证；法规样本 39 条分母 A6/B18/C11/D4 公开、
  证明力三档与 D 类 4 条未决样本公开清单（输入形态/当前
  行为/分类/无断言原因/当前处理/后续验证条件）写入
  `docs/LEGAL-CASES.md`；法规版本证据写回 RULES.md
  （央行令〔2024〕第1号仅删三条、未动第十三条与附一，
  附官方来源）。
- 版本一致性检查升级为发布前 A 层自动检查
  （`scripts/check_consistency.py`）：moon.mod、tool_version、
  README 示例、CHANGELOG 标题、examples 说明五处版本一致；
  README/演示指纹 golden 由脚本独立重算对照；README 测试
  组数与实际 test 声明数对照。脚本自测见
  `scripts/test_check_consistency.py`。


- 质量批（2026-12-28）：独立法规样本集 39 条（A 官方原文例子
  6 / B 条文派生 18 / C 工具规则 11 / D 待裁定 4，覆盖全部
  20 个规则 ID，期望手写，35 条断言全一致）见
  `docs/LEGAL-CASES.md`、`docs/LEGAL-CASES-RESULTS.md`、
  `docs/GOLDEN-CHANGELOG.md`；手工 5 个定向变异测试全部被
  抓获，证据表在 `docs/ACCEPTANCE.md`（验收报告主体）。
- CLI 新增 `--audit-file <path>` 文件入口（UTF-8 严格校验，
  文件不存在/编码错误明确报错、退出码 2）；README 主演示与
  `examples/run-demo.sh` 改文件入口，新增安装节
  （`moon add qianlingyu666/rmb_uppercase`，0.3.0 发布后可用）。
  仓库默认目标由 wasm-gc 改为 wasm（文件读取需 wasm/native
  目标；库本身四目标均可构建，`moon test --target all` 覆盖；
  js/wasm-gc 下 `--audit-file` 明确报错不静默失败）。
- 修复：大写金额两端全角空格此前被误报 AMT-02B 且位置多算
  一位（trim 不处理全角空格）；两端填充空白与 CSV 裁剪口径
  一致不误报，内部全角空格仍诊断且位置正确。
- 新增边界与语义测试（当时共 46 组，发布批增至 50 组）：闰年世纪规则（1900/2100
  非闰、2000/2400 闰）、2月29/30 审计、CSV 空文件/只有表头/
  超长行/全角字符、JSON 语义断言（解析后逐字段核对）、
  演示快照防漂移。一致性脚本新增法规样本编号/期望/规则覆盖
  检查。

- **BREAKING（规则 ID 拆分）**：一项检查一个稳定编号——原 AMT-04A
  拆为 AMT-04A1（角后省略「整」，附一第二项）与 AMT-04A2（零的
  保留或省略，附一第四项第（三）目），两者同时出现时各报一条；
  原 PAT-03 拆为 PAT-03（单位错位嫌疑）与 PAT-04（月日互换嫌疑）。
  迁移方式：按 `rule_id` 判断的消费者需把 AMT-04A 改为同时接受
  AMT-04A1/AMT-04A2、把月日互换的 PAT-03 改为 PAT-04；诊断新增
  `legacy_rule_id` 字段（JSON 报告同步输出，未拆分规则为 `null`）
  给出拆分前旧编号，可作过渡映射。判定语义与严重程度不变。
- 版本一致性与规则 ID 唯一性自动检查 `scripts/check_consistency.py`：
  `moon.mod` 版本、`audit.mbt` 的 `tool_version`、README 示例输出
  版本三处必须一致；RULES.md 规则矩阵 ID 不得重复；代码中不得再
  出现已拆分的旧编号作为当前 `rule_id`。
- 文档对齐：README 第一屏补 cnnum 差异简表、处理流程、最小消费者
  示例与隐私/非法律意见声明、PowerShell 演示命令（当时未真机
  验证、已如实标注；2026-12-27 已真机跑通，见 README）、工具链版本（moon 0.1.20261218 / moonc
  v1.0.0-rc3）；RULES.md 补法规版本说明；COMPETITOR.md 数据
  2026-12-27 复查（cnnum 仍为 0.4.0）；`moon.mod` 关键词
  invoice 改为 compliance（票据不等于发票）。
- CI 拆分：主检查只留 ubuntu + windows 必过门禁；macos
  因 runner 排队拆为手动/每周定时的独立检查
  （`.github/workflows/macos_check.yml`），不掩盖未跑状态
- 端到端审计演示：`examples/audit-demo.csv`（脱敏人工构造，覆盖正常、
  大小写不一致、格式违规、日期错误、混合坏行与失败隔离）+
  `examples/run-demo.sh`（文本/JSON 报告与退出码对照）+
  `examples/README.md` 逐行说明；README 完整演示节给出运行命令与预期要点
- mooncakes 发布准备清单 `docs/PUBLISHING.md`：元数据/许可证/README
  第一屏核查、注册表查重、独立消费者项目本地引入验证；
  当时只准备未发布，版本号与 CHANGELOG 结构待发布前拍板
  （2026-12-29 已升 0.3.0 并定稿，见本节顶部）
- 开发复盘 `DEVLOG.md`：初审驳回与定位转型、法规依据核对、
  零省略 bug 修复、竞品 43 样本对照、CSV 边界与规则 ID 细分
- 破坏性改名：`Options.omit_zheng` 改为 `write_zheng`
  （默认 true）；原 `omit_zheng=true` 等价于新
  `write_zheng=false`，旧调用需改名并取反
- 重构：十进制金额统一经 `ParsedAmount` 单一解析入口
  （`amount.mbt`）解析，转换 / 规范化 / 校验 / 审计换算
  不再重复解析与重复判定负零，行为不变
- CSV 解析补齐边界（RFC 4180 常用子集）：UTF-8 BOM、CRLF、引号字段
  （含逗号/多行、`""` 转义），引号未闭合等结构错误逐行诊断
  （CSV-02）不静默错解析；新增 2 组 CSV 边界测试（共 40 组）
- 规则 ID 细分（一项检查一个稳定编号）：AMT-02 拆为 AMT-02A
  （缺人民币字样）/ AMT-02B（留空白），AMT-04 拆为 AMT-04A
  （合法零/整变体）/ AMT-04B（必填零省略等写法不合规）/ AMT-04C
  （连续零或两可选零同现）；判定语义不变

- 修复零省略判定（附一第四项）：合法变体按数位条件生成——仅万位或
  元位为 0 且千位/角位非 0 的位置零可写可不写，两可选零不得同现；
  10001「壹万壹元整」改判不合规，1680.32「元零叁角」带零式改判
  合法变体。严格模式对合法变体只报非规范 warning。条款出处编号
  全仓对齐附一通行编号（一字样/二整/三人民币/四零/六日期/七受理）。
  新增零省略边界与对抗边界测试（共 38 组，含 500 组往返性质测试）

- 反模式初筛提示（`patterns.mbt`，规则当时 PAT-01..03、后拆分增至 PAT-01..04，
  工具规则非法规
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
  附一允许的合法变体（圆/正/繁体/角后省整/第四项第（三）目零保留或省略）
- 结构化诊断 `Diagnostic`：稳定错误代码、severity、字段、原始值、
  建议规范写法、法规依据；只给建议，不修改原始票据数据
- 出票日期大写（`date_to_uppercase` / `parse_date_uppercase` /
  `audit_date`）：防变造前缀规则、真实日历与闰年校验
- CSV 批量审计（`audit_csv`）：逐行诊断、失败隔离、原始行号留痕、
  汇总统计；文本与 JSON 报告（规则集 PBOC_PAYMENT_1997，确定性输出）
- CLI `--audit [--json] [--compat]`（退出码 0/1/2）、`--date`；
  `--help` 任意位置可用；示例数据 `examples/tickets.csv`
- README 换定位并写明与现有转换库的差异；RULES.md 新增审计规则矩阵

### 底层新增（0.2.0 之前累积）

- `parse_uppercase`：中文大写金额反向解析为十进制字符串，用于大小写核对
- `normalize`：金额规范化为固定两位小数
- `format_grouped`：千分位格式化，便于报表展示
- `is_valid` / `is_valid_uppercase`：合法性校验
- `Options` 配置：可省略结尾的「整」
- 命令行工具支持多金额批量转换与 `--help`

### 测试

- 新增金额与大写双向往返一致性用例
- 覆盖连续零、节间补零、角分与「整」、负数、12 位上限与非法输入

### 测试

- 新增 12 组审计业务样本测试（正确/不一致/格式不合规/合法变体/
  非法变体/日期边界/CSV 文件级错误），共 28 组全过


## 0.1.0

- 首个版本：`to_uppercase` 把十进制金额字符串转成中文大写
- 字符串解析，不用浮点数；小数超过 2 位报错，不做隐式四舍五入
- 固定转换约定并写入 README
