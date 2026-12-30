# rmb-uppercase

**票据金额与出票日期批量合规审计工具**（MoonBit）。

它解决的不是「把数字转成大写」——那是底层基础能力，本项目不以此为创新点。它解决的是财务票据复核中的审计问题：一批票据的大小写金额是否一致、大写写法是否符合填写规范、出票日期大写是否合规，并逐行给出可追踪的诊断（行号、字段、出错字符位置、稳定错误代码、规则 ID、严重程度、建议规范写法、法规依据）与汇总统计。

规则依据：《支付结算办法》（银发〔1997〕393号）第十三条「中文大写金额与阿拉伯数字必须一致」及附一《正确填写票据和结算凭证的基本规定》。

范围说明：本工具聚焦票据**金额与出票日期的文本规范性**校验，不涉及票据真实性、签章有效性、银行受理结果与 OCR 识别。诊断只给出推荐规范写法，绝不修改原始票据数据（金额与出票日期依法不得更改）。

> **使用声明**：本工具是票据复核辅助工具，不是审计鉴证，也不是法律意见；
> 诊断结论不能替代银行受理判断，最终以银行受理为准。全部处理在本机
> 完成，代码不含网络与文件上传逻辑；库本身无文件 I/O，命令行
> `--audit-file` 只读取用户指定的本地 CSV 文件、不写文件；
> 仍请勿把未脱敏的真实票据数据提交到任何在线服务或公开仓库。

处理流程：

```text
CSV 票据批次（amount,uppercase[,date]）
  -> 逐行解析（坏行隔离，不拖垮整批）
  -> 三层判断：可解析 / 大小写数值一致 / 填写合规（附一规则矩阵）
  -> 出票日期防变造规则 + 日历有效性校验
  -> 反模式初筛提示（info，不判错）
  -> 文本 / JSON 报告：行号、规则 ID、字符位置、建议写法、法规依据、SHA-256 指纹
```

与现有转换库的差异（简表，逐项实测见 [docs/COMPETITOR.md](docs/COMPETITOR.md)）：

| | cnnum（转换库） | 本项目 |
| --- | --- | --- |
| 定位 | 中文数字/金额互转，范围与配置更强 | 票据金额与出票日期合规审计 |
| 「人民币」前缀规范形式 | 解析不了（实测报错） | 核心输入形态，逐字核对 |
| 附一合法零变体 | 部分拒绝（实测） | 按数位条件判定，info 记录 |
| 诊断 | 英文短错误消息 | 代码/规则 ID/位置/建议/法规依据 |
| 批量 | 单条 API | CSV 批量、失败隔离、报告与退出码 |

最小消费者示例（作为库引入后；消费者包的 `moon.pkg` 须声明
导入 `import { "qianlingyu666/rmb_uppercase" @rmb_uppercase }`，
`moon add` 只添加模块依赖、不自动写包导入）：

```moonbit
let report = @rmb_uppercase.audit_csv(
  "amount,uppercase\n1001,人民币壹仟零壹元整",
  mode=@rmb_uppercase.AuditMode::Compat,
)
println(@rmb_uppercase.report_to_text(report))
```

工具链：MoonBit 为主要实现语言；已验证 moon 0.1.20261218 /
moonc v1.0.0-rc3（云端与项目所有者 Windows 电脑真机均实测
`moon check --deny-warn` 与 `moon test` 全过；PowerShell 演示
2026-12-27 真机跑通：演示批次 9 行汇总退出码 1、全通过批次
退出码 0、中文无乱码）。CI（GitHub Actions，ubuntu + windows
必过，macOS 独立手动/每周检查、已手动验证通过一次）使用
`moonbit-community/setup-moonbit` 安装最新工具链并打印
`moon version --all`。

## 安装

作为库引入（**0.3.0 已于 2026-12-29 发布到 mooncakes**）：

```bash
moon add qianlingyu666/rmb_uppercase
```

本地运行命令行工具（需 `moon` 在 PATH 中，官方安装后位于
`~/.moon/bin`）：

```bash
git clone https://github.com/qianlingyu666/rmb-uppercase
cd rmb-uppercase
moon run cmd/main -- --audit-file examples/tickets.csv --compat
```

`--audit-file <path>` 读取 UTF-8 CSV 文件审计（文件不存在或
编码不是 UTF-8 时明确报错、退出码 2）；也可以用
`--audit "<CSV文本>"` 直接传文本。两者都支持 `--json` 与
`--compat`。注：指纹对输入原文计算，文件入口含文件末尾换行、
`$(cat ...)` 文本入口不含，同一文件两种入口指纹不同，属预期行为。

## 完整演示

输入一批票据 CSV（`examples/tickets.csv`，含通过行、大小写不一致行、格式不合规行、合法变体行、日期不存在行、非法金额行）：

```csv
amount,uppercase,date
1001,人民币壹仟零壹元整,零壹月壹拾伍日
1234.56,人民币壹仟贰佰叁拾肆元伍角陆分,零壹拾月零贰拾日
100.50,人民币壹佰零伍元整,叁月零伍日
1.05,人民币壹元伍分,壹月壹拾伍日
100,人民币壹佰圆整,壹拾贰月叁拾壹日
10000,人民币壹万元整,零贰月零叁拾日
abc,人民币壹佰元整,肆月零叁拾日
```


运行批量审计（兼容模式）：

```bash
moon run cmd/main -- --audit-file examples/tickets.csv --compat
```

输出：

```text
票据金额与出票日期批量审计报告（规则集 PBOC_PAYMENT_1997，模式 compat，工具版本 0.3.0）
校验指纹（SHA-256，算法版本 2）：bbbba6bc72020053cdd73feb386bd22c8bc218fd4bfb6c0b5a1f3d44b4cd14e0
第 2 行：通过
第 3 行：通过
第 4 行 [error] AMOUNT_MISMATCH（规则 AMT-01，uppercase_amount）：大小写金额不一致：小写 100.50，大写解析为 105.00；建议规范写法：人民币壹佰元伍角整；依据：《支付结算办法》第十三条：中文大写金额与阿拉伯数字必须一致
第 5 行 [warning] AMOUNT_FORMAT_NONCOMPLIANT（规则 AMT-04B，uppercase_amount，第6字）：金额数值正确，但大写写法不符合规范形式；建议规范写法：人民币壹元零伍分；依据：附一第二项、第四项：整与零的写法须符合规定
第 5 行 [warning] DATE_FORMAT_NONCOMPLIANT（规则 DATE-01，date_uppercase，第1字）：出票日期大写未按防变造规则规范填写；建议规范写法：零壹月壹拾伍日；依据：附一第六项：……
第 6 行 [info] LEGAL_VARIANT_ACCEPTED（规则 AMT-03，uppercase_amount，第6字）：接受圆/正/繁体等法规允许受理的变体字形；……
第 7 行 [error] INVALID_DATE（规则 DATE-02，date_uppercase）：出票日期不存在：2月30日；依据：日历规则 DATE-02（非法规条文）：……
第 8 行 [error] INVALID_AMOUNT（规则 INPUT-01，amount，第1字）：小写金额不合法：整数部分缺少数字；……
汇总：共 7 行，通过 3 行，警告 1 行，错误 3 行，info 提示 1 条
```

退出码：有 error 行时为 1，全部通过（warning 不算失败）为 0，参数/文件错误为 2，可直接接入脚本与流水线；加 `--fail-on-warning` 时有 warning 行退出码也为 1（info 提示不影响，开关只改退出码、不改汇总计数与 severity，退出码 1 时 JSON 仍完整输出）。未知参数、重复开关、缺少参数值一律报错退出码 2，不静默忽略。`--json` 输出机器可读报告（含 `tool`、`version`、`rule_profile`、`mode`、`fingerprint_algorithm`、`fingerprint_version`、校验指纹、汇总与逐行诊断，字段顺序固定、确定性输出，同样的输入产生逐字节一致的报告）。

每条诊断带**规则 ID**（如 `AMT-01` 大小写一致、`AMT-02A` 缺人民币字样、`AMT-04B` 必填零省略、`DATE-01` 出票日期防变造前缀），可按编号在 [RULES.md](RULES.md) 规则矩阵中回溯判定依据与法规出处；CSV 结构等工具规则单独编号并注明非法规条文，不伪造出处。

报告带**跨字段校验指纹**（算法版本 `fingerprint_version=2`，与工具版本分开演进）：对算法版本 + 工具版本 + 规则集标识 + 审计模式 + 输入 CSV 原文计算 SHA-256（自实现，标准向量验证；字段长度前缀编码，规范见 [RULES.md](RULES.md)「校验指纹」），文本与 JSON 报告均输出。CSV 原文逐字参与：BOM、CRLF/LF、末尾换行有无都会改变指纹，不做隐式规范化。同输入同模式同版本指纹一致，任一变化指纹即变，用于对账留痕、二次抽检时证明报告与输入对应；完整留痕键为「指纹 + 工具版本 + rule_profile」并另记 `fingerprint_version`。它只是内容校验指纹，不是数字签名，不证明来源身份。

CSV 格式：首行表头 `amount,uppercase[,date]`（也接受中文表头 `金额,大写金额,出票日期`）；解析按 RFC 4180 常用子集，接受 UTF-8 BOM、CRLF 换行，双引号字段可含逗号/换行且 `` 转义双引号，引号未闭合、闭引号后尾随字符等结构错误逐行诊断不静默错解析；空行跳过但行号按原始行号计（多行字段按起始行）；坏行只产生本行诊断，不拖垮整批（失败隔离）。

### 可直接运行的完整演示

`examples/audit-demo.csv` 是脱敏人工构造样本，一行一种情形：正常、合法变体、
大小写不一致、金额与日期格式违规、日期不存在、非法金额、字段数不一致与
必填为空两类混合坏行，坏行之后再放一行正常票据证明失败隔离。一条命令跑完
文本报告、JSON 报告与全通过批次对照：

```bash
bash examples/run-demo.sh
```

Windows PowerShell（在仓库根目录；先确保 `moon` 在 PATH 中，
官方安装后位于 `$HOME\.moon\bin`，并把输出编码设为 UTF-8；
CSV 文件须为 UTF-8 编码）：

```powershell
$env:Path = "$HOME\.moon\bin;$env:Path"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
moon run cmd/main -- --audit-file examples\audit-demo.csv --compat
moon run cmd/main -- --audit-file examples\audit-demo.csv --compat --json
moon run cmd/main -- --audit-file examples\tickets_ok.csv --compat
```

注：PowerShell 文本入口（`--audit $csv`）已于 2026-12-27 在
Windows 真机验证（9 行汇总退出码 1、全通过退出码 0、中文无
乱码）；`--audit-file` 文件入口已于 2026-12-28 在 Windows
真机 PowerShell 复核（演示退出码 1、全通过退出码 0、文件
不存在退出码 2 并有中文报错）。如输出乱码，先检查终端代码页是否为 UTF-8
（`chcp 65001`）与 CSV 文件编码。

预期要点：演示批次汇总「共 9 行，通过 3 行，警告 1 行，错误 5 行，info 提示 1 条」、
退出码 1；JSON 报告指纹与文本报告一致；`examples/tickets_ok.csv` 全通过、退出码 0。
逐行样本说明见 [examples/README.md](examples/README.md)。

演示终端图（2026-12-30 克隆复验实际输出，完整文本存档
[docs/demo-output.txt](docs/demo-output.txt)，验收逐项证据见
[docs/ACCEPTANCE.md](docs/ACCEPTANCE.md)）：

![演示终端输出](docs/demo-terminal.svg)

## 三层判断

审计把三个问题分开回答，而不是只给一个 true/false：

| 层 | 问题 | 不通过时 |
| --- | --- | --- |
| 可解析 | 大写文本能否解析成金额 | `INVALID_AMOUNT`（error） |
| 数值一致 | 解析结果与小写金额是否精确相等（按分比较，不用浮点） | `AMOUNT_MISMATCH`（error） |
| 填写合规 | 写法是否符合附一规范形式 | `AMOUNT_FORMAT_NONCOMPLIANT` 等（兼容模式 warning，严格模式 error；法规允许的合法变体严格模式仅 warning） |

例如 `1.05` 写成「人民币壹元伍分」：数值正确，但角位为零、分位非零时元后必须写「零」（附一第四项第（四）目），所以是 warning 而不是 error——财务复核时这两类问题的处理方式完全不同。

两种模式：

- **严格模式**（默认）：按附一规范形式逐字核对；法规允许的合法变体报非规范 warning（不称违法），其余写法偏差为 error。
- **兼容模式**（`--compat`）：接受附一允许受理的合法变体——圆/正、繁体字（萬、億、陸、貳）、角后省略「整」、附一第四项第（三）目允许的零保留/省略（万位或元位为 0 且千位/角位非 0，如 1680.32「元零叁角」与「元叁角」都合法；10001「壹万壹」省略必填零则不合规）——并以 info 记录；其余偏差数值正确时只给 warning。非法简化字（一、二、十、毛、另等，附一第一项明文禁止）在两种模式下都是 error。

反模式初筛提示（`PAT-01..04`，工具规则、非法规条文）：抓「看似合法实则可疑」的写法，只报 **info**、绝不判错、不影响通过/警告/错误汇总与退出码，需人工判断——批量中金额+大写（+日期）完全相同的重复行（疑似重复录入）；整百元金额异常集中（可解析非零行 ≥10、整百 ≥8 行且占比 ≥80%，疑似批量凑整/截断，定额收费批次可忽略）；大小写恰好相差 10/100/1000 倍（疑似拾/佰/仟单位错位）；出票日期月 >12 而互换后合法（疑似月日互换）。单行整元/整百、月日都在 1..12 等无法区分的情形刻意不报，避免误报刷屏。info 诊断在汇总中单独计数（`info_count`），整批层面的提示在 JSON 报告的 `batch_diagnostics` 中。

出票日期按附一第六项的防变造规则生成与校验：月为壹、贰、壹拾及日为壹至玖、壹拾、贰拾、叁拾前加「零」，日为拾壹至拾玖前加「壹」（如 10月20日 → 零壹拾月零贰拾日）。同时校验真实日历有效性：2月30日、4月31日直接拒绝；未提供年份时 2月29日接受（按可能存在的日期放行），提供年份时按闰年校验。

## 与现有方案的差异

MoonBit 生态已有中文数字处理工具，例如 mooncakes 上发布的 `dongxuan2012/cnnum`，具备中文数字互转、人民币金额解析与可配置转换、结构化错误等能力。本项目不将金额双向转换、交叉核对、兼容模式或结构化错误本身作为创新点，也不重复声称首创。差异在问题层次：

| 比较维度 | 基础转换库（如 cnnum） | 本项目 |
| --- | --- | --- |
| 核心定位 | 中文数字/金额文本转换 | 票据金额与出票日期合规审计 |
| 金额一致性 | 提供互转能力，核对需使用者自行组装 | 跨字段一致性审计为核心功能，区分可解析/数值一致/填写合规三层 |
| 票据填写规则 | 通用转换配置 | 按银发〔1997〕393号附一建立规则矩阵：人民币字样、整/正、圆/元、零的省略边界、禁用简化字 |
| 出票日期 | 通用数字转换 | 票据专用防变造前缀规则 + 日历有效性校验 |
| 批量处理 | 单条转换 API | CSV 批量审计：逐行诊断、失败隔离、行号留痕、汇总统计、退出码 |
| 报告 | 转换结果/错误 | 文本与 JSON 审计报告，含稳定错误代码、规则 ID、严重程度、出错字符位置、建议写法、法规依据、规则集版本与 SHA-256 校验指纹，可复现、可留痕 |

底层转换能力（字符串解析、不用浮点、严格校验）作为审计的基础保留在本仓库中，原创工作集中在票据规则引擎、跨字段一致性检查、日期专用规则与批量诊断报告。

与 cnnum 的逐项对照已经实际运行验证（同一批样本跑两边，含 cnnum 更强的转换范围与配置项），见 [docs/COMPETITOR.md](docs/COMPETITOR.md)，复现脚本为 `docs/cnnum-compare-main.mbt.txt`。
项目转型与关键修正的复盘见 [DEVLOG.md](DEVLOG.md)。

## API

```moonbit
// 审计一对大小写金额，返回结构化诊断数组（空 = 完全合规）
pub fn audit_amount(amount : String, uppercase : String, mode? : AuditMode) -> Array[Diagnostic]

// 审计一张票据（金额 + 可选出票日期大写）
pub fn audit_ticket(amount : String, uppercase : String, date_uppercase? : String, mode? : AuditMode) -> Array[Diagnostic]

// 大小写金额是否一致（兼容模式无 error）
pub fn amounts_consistent(amount : String, uppercase : String) -> Bool

// 出票日期大写生成与解析（无年份时 2月29日接受、2月30日拒绝）
pub fn date_to_uppercase(month : Int32, day : Int32) -> Result[String, String]
pub fn date_to_uppercase_in_year(year : Int32, month : Int32, day : Int32) -> Result[String, String]
pub fn parse_date_uppercase(text : String) -> Result[(Int32, Int32), String]
pub fn audit_date(text : String, mode? : AuditMode) -> Array[Diagnostic]

// CSV 批量审计与报告
pub fn audit_csv(content : String, mode? : AuditMode) -> AuditReport
pub fn report_to_text(report : AuditReport) -> String
pub fn report_to_json(report : AuditReport) -> String

// 退出码契约：error 恒 1；warning 默认 0、fail_on_warning=true 时 1；info 不影响
pub fn AuditReport::exit_code(self : AuditReport, fail_on_warning? : Bool) -> Int32
```

完整公开导出（含 `audit_date_in_year`、`audit_fingerprint`、
`audit_fingerprint_v1`、`fingerprint_version`、`rule_profile`、
`sha256_hex`、`tool_version`、`AuditReport::ok` 等）见
`pkg.generated.mbti`。

诊断类型 `Diagnostic` 字段：`code`（稳定错误代码，如 `AMOUNT_MISMATCH`、`INVALID_AMOUNT`、`MISSING_RMB_PREFIX`、`AMOUNT_FORMAT_NONCOMPLIANT`、`INVALID_DATE`、`DATE_FORMAT_NONCOMPLIANT`、`LEGAL_VARIANT_ACCEPTED`、`CSV_FORMAT`、`CSV_ROW_FORMAT`、`EMPTY_FIELD`、`DUPLICATE_ROW`、`ROUND_AMOUNT_CONCENTRATION`、`SUSPECTED_UNIT_SHIFT`、`SUSPECTED_MONTH_DAY_SWAP`）、`rule_id`（命中的审计规则编号，如 `AMT-01`、`DATE-01`、`CSV-01`，一项检查一个编号，矩阵见 RULES.md）、`legacy_rule_id`（规则拆分前的旧编号：`AMT-04A1`/`AMT-04A2` 的旧编号为 `AMT-04A`、`PAT-04` 的旧编号为 `PAT-03`，未拆分规则为空字符串，JSON 报告中为 `null`）、`severity`（`Error`/`Warning`/`Info`）、`field`、`original`、`position`（出错字符在 `original` 中的位置，从 1 开始、中文按字计；缺字类问题指向应插入处；无法定位到单字时为 -1，JSON 中为 `null`）、`message`、`suggestion`、`rule`。模式 `AuditMode` 为 `Strict`（默认）或 `Compat`。

### 底层转换 API（基础能力）

```moonbit
/// 金额字符串 -> 中文大写
pub fn to_uppercase(amount : String) -> Result[String, String]

/// 带选项转换；Options::new(write_zheng=false) 可省略结尾的「整」（默认 write_zheng=true）
pub fn to_uppercase_with_options(amount : String, options : Options) -> Result[String, String]

/// 中文大写 -> 十进制字符串
pub fn parse_uppercase(upper : String) -> Result[String, String]

/// 规范化为固定两位小数 / 千分位格式化
pub fn normalize(amount : String) -> Result[String, String]
pub fn format_grouped(amount : String) -> Result[String, String]

/// 合法性校验（不抛错，返回 Bool）
pub fn is_valid(amount : String) -> Bool
pub fn is_valid_uppercase(upper : String) -> Bool

/// 批量转换：逐项返回结果，单项失败不影响其他项
pub fn to_uppercase_batch(amounts : Array[String]) -> Array[Result[String, String]]

/// 批量校验汇总：返回（合法个数，第一个非法金额及其错误说明）
pub fn validate_batch(amounts : Array[String]) -> (Int32, (String, String)?)
```

命令行其他用法：

```bash
moon run cmd/main -- 1.05 1001 1234.56        # 金额转大写
moon run cmd/main -- --csv 1.05,1001          # CSV 批量转换
moon run cmd/main -- --date 10 20             # 出票日期大写
moon run cmd/main -- --help                   # 用法（任意位置可用，不绕过参数错误）
moon run cmd/main -- --version                # 工具版本
moon test                                     # 50 组测试
```

## 转换约定（底层）

大写金额存在可选写法，底层转换固定只输出一种规范形式：角分都零以「整」结尾、只有角写「X角整」、角零分非零写「零X分」、有分不写「整」；连续零只读一个，万/亿空节跳过并按需补零；10 读「壹拾」；负数加「负」，负零按零处理；整数最多 12 位（千亿位），小数最多 2 位不做隐式四舍五入；拒绝千分位逗号、科学计数法、空格、加号与多余前导零。完整规则矩阵见 [RULES.md](RULES.md)。

## 项目结构

- `compliance.mbt`：金额合规审计层（三层判断、双模式、结构化诊断）
- `date.mbt`：出票日期大写生成与校验（防变造规则、闰年）
- `audit.mbt`：CSV 批量审计、失败隔离、文本/JSON 报告
- `fingerprint.mbt`：SHA-256 自实现与跨字段校验指纹（算法版本 + 工具版本 + 规则集 + 模式 + 输入原文，长度前缀编码）
- `rmb_uppercase.mbt` / `parse.mbt` / `format.mbt` / `validate.mbt` / `batch.mbt`：底层转换与校验
- `cmd/main/main.mbt`：命令行工具
- `examples/`：可复现的审计示例数据（`tickets.csv` / `tickets_ok.csv`）与端到端演示（`audit-demo.csv` + `run-demo.sh`，说明见 `examples/README.md`）
- `rmb_uppercase_test.mbt` / `audit_test.mbt` / `quality_test.mbt` /
  `legal_cases_test.mbt` / `fingerprint_wbtest.mbt`：50 组测试（转换边界、
  500 组往返性质、审计业务样本、零省略边界、日期闰年与 CSV 极端边界、
  诊断定位、规则 ID、指纹固定向量、反模式提示、JSON 语义断言、
  退出码契约矩阵、演示快照、法规样本集）
- `scripts/check_consistency.py`：发布前版本/指纹 golden/测试组数/
  规则 ID/法规样本一致性自动检查（自测 `scripts/test_check_consistency.py`）；
  `scripts/test_cli.py`：CLI 退出码与参数契约实跑测试
- `docs/LEGAL-CASES.md`：39 条独立法规样本集（A 官方原文例子 /
  B 条文派生 / C 工具规则 / D 待裁定），执行结果见
  `docs/LEGAL-CASES-RESULTS.md`，期望变更记录见
  `docs/GOLDEN-CHANGELOG.md`；验收对照表见 `docs/ACCEPTANCE.md`

## 验证边界（如实标注）

- **未经真实财务工作流验证**：本工具尚未在真实票据批次与真实财务
  复核流程中使用验证；演示与测试样本均为脱敏人工构造。定位为
  赛事验收/发布包与复核辅助，不声称已在真实财务场景落地。
- 法规样本集共 39 条，分母公开：A 官方原文例子 6 / B 条文派生 18 /
  C 工具规则 11 / D 待裁定 4（见 [docs/LEGAL-CASES.md](docs/LEGAL-CASES.md)）。
  证明力分三档：A 档期望直接来自附一原文例子，证明力最强；B 档由
  条文文字推导，取决于对条文的理解；C 档只证明工具规则自洽，
  非法规条文。D 档 4 条期望留空、不作判定断言，不计入证明力。
  有断言的 35 条（A6+B18+C11）与手写期望一致，不声称法规解释
  正确率 100%。
- 已知限制：AMT-04C 与 AMT-04B 的区分用子串启发式，合法必填零
  （如 10001.05 的「壹万零壹元零伍分」）在因其他写法问题被判
  不合规时可能被误标 AMT-04C；只影响 rule_id 标签，severity 与
  退出码不变（详见 [RULES.md](RULES.md) 金额合规检查节）。
- 法规版本：2024 年中国人民银行令〔2024〕第1号修改《支付结算办法》
  仅删除第一百二十五条、第一百九十二条第二款、第一百九十七条，
  未涉及第十三条与附一（证据与官方来源见 [RULES.md](RULES.md)
  「法规版本说明」）。

## 许可证

MIT
