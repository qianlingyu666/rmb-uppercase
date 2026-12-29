# 竞品对照实测：dongxuan2012/cnnum vs rmb-uppercase

实测日期：2026-12-23；2026-12-27 复查 mooncakes 注册表，`dongxuan2012/cnnum` 最新版本仍为 0.4.0，下表数据仍对应当前发布版。对象：mooncakes 发布的 `dongxuan2012/cnnum@0.4.0`
（MIT 许可证）与本项目 rmb-uppercase（审计版，含字符定位诊断）。

目的：初审驳回指出本项目金额互转与 cnnum 重合。本文用同一批样本
实际运行两边，记录真实结果，划清「已有能力」与「本项目新增的审计层」。
cnnum 更强的地方如实写；没有的能力用实测输出证明，不凭印象下结论。

## 复现方法

cnnum 不进入本项目依赖。对照在仓库外的独立临时项目中运行：

```bash
mkdir cnnum-compare && cd cnnum-compare
# moon.mod: name = "compare/cnnum_compare"，preferred_target = "wasm-gc"
moon add dongxuan2012/cnnum@0.4.0
# cmd/main/moon.pkg 导入 "dongxuan2012/cnnum"，main.mbt 见
# 本仓库 docs/cnnum-compare-main.mbt.txt（43 个样本，逐个 try/catch 打印）
moon run cmd/main
```

运行前已通读 cnnum 库源码做安全审计：库本体（conversion / decimal /
money / numbers / transform / usability）是纯数字处理，`moon.pkg` 无导入，
公开接口只依赖 `moonbitlang/core/debug`，无文件、网络、进程或 FFI 调用。
包内另有 `cmd/web`（含 JS 计时 extern）与 `tools/`（Node 脚本），
本次对照未导入、未运行。

本项目一侧用仓库 CLI 实测：单条转换 `moon run cmd/main -- <金额>`，
批量审计 `moon run cmd/main -- --audit "$(cat 样本.csv)" --compat`。

## 一、金额转换：cnnum 更强或等同（如实记录）

| 样本 | cnnum `format_currency` | 本项目 `to_uppercase` |
| --- | --- | --- |
| 1234.56 | 壹仟贰佰叁拾肆元伍角陆分 | 壹仟贰佰叁拾肆元伍角陆分 |
| 1001 | 壹仟零壹元整 | 壹仟零壹元整 |
| 1.05 | 壹元零伍分 | 壹元零伍分 |
| 0 | 零元整 | 零元整 |
| 100000001 | 壹亿零壹元整 | 壹亿零壹元整 |
| 999999999999.99（12 位整数） | 玖仟…玖元玖角玖分 | 同左 |
| 9999999999999.99（13 位整数） | 玖万玖仟…元玖角玖分 | 报错：整数最多 12 位 |
| 9999999999999999.99（16 位整数） | 玖仟玖佰玖拾玖万…元玖角玖分 | 报错（同上） |
| -9.995（rounding="half-up"） | 负壹拾元整 | 报错：小数最多 2 位，不做四舍五入 |
| 100（prefix/yuan/whole_suffix 配置） | 人民币壹佰圆正 | 无此配置（固定规范形式） |
| 0.05 | 伍分（zero_yuan=true 时为零元伍分） | 零元零伍分 |

结论：基础转换 cnnum 范围更大（16 位整数 vs 本项目 12 位）、
可配置项更多（前缀、元/圆、整/正、舍入策略、括号负数）。
本项目不以转换能力为创新点，这与 README 的定位一致。

## 二、反向解析与合法变体：cnnum 有 variants，但按票据规则看有缺口

cnnum `parse_money` 返回整数分。实测：

| 样本 | cnnum 结果 | 说明 |
| --- | --- | --- |
| 壹仟贰佰叁拾肆元伍角陆分 | 123456 | 正常 |
| 人民币壹佰元整 | ERROR: unknown numeral | **票据规范形式带「人民币」前缀，cnnum 解析不了** |
| 壹佰圆整（variants=false） | ERROR: expected yuan separator | |
| 壹佰圆整（variants=true） | 10000 | variants 开关确实存在 |
| 壹佰元正（variants=true） | 10000 | |
| 壹萬元整（variants=true） | 1000000 | 繁体可接受 |
| 壹万壹元整（省略必填零，=10001） | ERROR: noncanonical or ambiguous numeral | cnnum 拒绝是对的：10001 万位为 1，不满足附一第四项第（三）目可省零条件，本项目已修正为判不合规 |
| 壹仟陆佰捌拾元叁角贰分（1680.32 省零式） | 168032 | 接受 |
| 壹仟陆佰捌拾元零叁角贰分（1680.32 带零式） | ERROR: noncanonical financial amount（variants=true 亦然） | 附一第四项第（三）目允许的合法写法，cnnum 拒绝 |
| 壹拾万零柒仟元伍角叁分（107000.53 万后零） | ERROR: noncanonical or ambiguous numeral | 附一第四项第（三）目合法写法，cnnum 拒绝 |
| 壹拾万柒仟元零伍角叁分（107000.53 元后零） | ERROR: noncanonical financial amount | 同上 |
| 壹元伍角（角后省整） | 150 | 接受 |
| 壹元伍分（角零漏零） | ERROR: noncanonical financial amount | 只报错，不区分「数值对、写法不合规」 |
| 壹仟玖元整（中间零省略） | ERROR: noncanonical or ambiguous numeral | 同上 |
| 一百元整（禁用简化字） | ERROR: noncanonical financial amount | 报错信息不指出哪个字、依据哪条 |
| 壹佰 元整（留空白） | ERROR: unknown numeral | |
| 壹元整整 | ERROR: fraction digit | |
| 壹佰零伍元整 | 10500 | 解析成功——但与小写 100.50 不一致这件事，单条解析无从判断 |

本项目对同一批写法（兼容模式）给出分级诊断而非一律报错，例如
壹万壹元整记 warning（省略必填零、数值正确但写法不合规）、
1680.32 带零式记 info（附一第四项第（三）目合法变体）、
壹元伍分记 warning（数值正确、
写法不合规，定位第 6 字并给建议写法与法规依据）、
一百元整记 error 并定位禁用字「一」在第 4 字。

## 三、审计层能力：cnnum 公开 API 中没有（实测证据）

cnnum 0.4.0 公开 API 全清单（`pkg.generated.mbti`）：
`an2cn`、`cn2an`、`format_currency`、`format_decimal`、
`format_decimal_cents`、`format_digits`、`format_integer`、
`format_money`、`parse_decimal`、`parse_decimal_cents`、
`parse_digits`、`parse_integer`、`parse_money`、`transform`、
`transform_spans`，错误类型 `NumberError::Invalid(String)`，
类型 `NumberSpan`。清单中没有金额一致性审计、出票日期、
批量/CSV、诊断报告相关 API。实测佐证：

- 大小写不一致：`parse_money("壹佰零伍元整")` 返回 10500，
  没有与小写金额交叉核对的入口；本项目报 `AMOUNT_MISMATCH`，
  写明小写 100.50、大写解析 105.00 与建议写法。
- 出票日期：`parse_money("零壹拾月零贰拾日")` 报
  `ERROR: expected yuan separator`；`transform` 对该文本
  原样返回（本次样本）。本项目生成/校验防变造前缀日期大写，
  区分「写法不规范」（warning）与「日期不存在」（error）。
- 批量 CSV：`parse_money("100.50,人民币壹佰零伍元整")` 报
  `ERROR: unknown numeral`。本项目 `audit_csv` 逐行审计、
  失败隔离、原始行号、汇总统计、JSON 报告与退出码。
- 诊断信息：cnnum 错误是英文短消息（如 `fraction digit`），
  无稳定错误代码、无严重程度、无出错字符位置、无建议写法、
  无法规依据。本项目诊断含 code / severity / field / position
  （字符位置）/ suggestion / rule。

批量样本实测（本项目，兼容模式，7 行含通过/缺前缀/日期不规范/
合法变体/日期不存在/角零漏零/禁用简化字/大小写不一致）输出逐行
诊断与汇总「共 7 行，通过 2 行，警告 2 行，错误 3 行」，退出码 1。
样本与完整输出可由 `examples/tickets.csv` 及上文 CSV 复现。

## 四、cnnum 的其他强项（承认）

- 句子级转换 `transform` / `transform_spans`（含原文区间）、
  混合单位与口语数字解析（`cn2an("一亿零一万")` = 100010000），
  本项目没有。
- 包内带 Node 文件/JSONL/本地 HTTP 入口与参考向量测试体系
  （其 TESTING.md 记载 118 个固定案例、1476 项参考比较
  ——1466 一致、10 有意差异，JS/Wasm-GC 各 15 组检查）。
  本项目 50 组测试（含 500 组往返性质测试，2026-12-29 发布批更新），体量不及。

## 五、外部说法核实

- 「cnnum 有 variants 变体开关」：**属实**。`parse_money` 等
  解析 API 有 `variants?` 参数，实测可接受圆/正/繁体；
  但不接受附一第四项第（三）目允许的带零合法写法
  （1680.32「元零叁角」variants=true 亦拒绝），
  也不接受「人民币」前缀；壹万壹的拒绝则与法规一致。
- 「cnnum 有 4000 个金额往返测试用例」：**未核实，且与包内
  文档不符**。0.4.0 包内 TESTING.md 记载的是 118 个固定案例、
  1476 项参考比较、307 条旧入口异常输入，未见 4000 这一数字；
  源码与文档全文搜索亦无此说法。本文不采信该数字。

## 结论

cnnum 是成熟的中文数字/金额**转换**库，转换范围与配置强于本项目；
但它解决的是「文本怎么转」，不解决票据复核的「大小写是否一致、
写法是否合规、日期是否规范、整批哪里出错」。
本项目的原创工作在审计层：跨字段一致性核对、银发〔1997〕393号
附一规则矩阵与三层判断、出票日期防变造规则、逐行结构化诊断
（代码/严重程度/字符位置/建议/依据）与批量审计报告。
