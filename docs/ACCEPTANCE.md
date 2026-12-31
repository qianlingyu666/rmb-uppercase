# 验收报告（2026-12-28 质量批主体，2026-12-29 发布批更新，2026-12-30 自检批定稿）

对照 MoonBit 线上黑客松 12 月赛官方验收标准逐项给出证据。
0.3.0 已于 2026-12-29 16:29 CST 正式发布到 mooncakes
（账号 qianlingyu666，Server 200 OK）；tag/Release v0.3.0 已建
（指向 d1fcf62）；2026-12-30 自检批已完成从零克隆复验与
注册表消费者实际编译运行（见下「2026-12-30 自检」）。
代码版本以 tag v0.3.0（d1fcf62）为准；本报告所在的文档
证据提交晚于 tag，只更新验收材料、不改代码与已发布包。
12-31 22:00 前完成最后一次文档证据推送并等 CI 全绿；
22:30 起冻结、不再推送（22:00 是最后推送线，22:30 是
Qian 确认的冻结线，两者之间只等 CI 与核对，不再改仓库），
23:59 快照为准。

版本对应关系（2026-12-30 核对）：v0.3.0 tag = 代码基线
d1fcf62 = mooncakes 0.3.0 发布产物来源；main 在其上仅追加
验收证据文档，无代码改动。截至 2026-12-30 规则覆盖口径
修正提交 80a1409，`git diff --stat d1fcf62..80a1409` 输出
仅 4 个文档文件：README.md、docs/ACCEPTANCE.md、
docs/demo-output.txt、docs/demo-terminal.svg。本锚提交本身
仅改 docs/ACCEPTANCE.md 一个文件，快照 main 与 tag 的差异
仍只含上述四个文档文件，可用 `git diff --stat v0.3.0..main`
复核。验收快照（12-31 23:59 的 main）与
发布代码一致，checkout tag 或 main 运行结果相同。已发布
tag 不移动；若冻结前需改代码，升 0.3.1 重新发布，不 retag。

工具链：moon 0.1.20261218 / moonc v1.0.0-rc3（云端实测；
项目所有者 Windows 电脑同为 moonc v1.0.0-rc3）。
规则集：`PBOC_PAYMENT_1997`（银发〔1997〕393号第十三条及附一）。

## 官方验收标准逐项对照

| 验收项 | 状态 | 证据 |
| --- | --- | --- |
| MoonBit 为主语言、moonc ≥ 1.0.0-rc3 | 已满足 | 全部实现为 MoonBit；moonc v1.0.0-rc3 云端与真机实测 |
| 仓库公开、提交清晰 | 已满足 | github.com/qianlingyu666/rmb-uppercase 公开仓库；提交按主题拆分（文档/规则 ID/演示/质量批） |
| 项目结构 | 已满足 | 库（根目录 *.mbt）+ CLI（cmd/main）+ examples + docs + scripts，README 项目结构节逐项说明 |
| 核心功能 | 已满足 | CSV 批量审计：大小写一致性、填写合规、出票日期防变造、逐行诊断（行号/字段/字符位置/错误代码/规则 ID/严重程度/建议写法/法规依据）、文本与 JSON 报告、SHA-256 指纹、退出码 0/1/2；CLI `--audit-file` 文件入口与 `--audit` 文本入口 |
| README 可复现 | 已满足（发布后复核） | 安装节、完整演示（输入/命令/预期输出/退出码）、PowerShell 命令；干净环境克隆实跑见下「克隆验证」 |
| CI 覆盖检查/构建/测试 | 已满足 | 主 CI ubuntu+windows 必过（moon check --deny-warn、moon build、scripts/check_consistency.py、format diff、moon test --target all、release 测试、CLI 示例），已全绿；macOS 独立手动/每周 workflow 已手动验证通过一次 |
| 可运行示例 | 已满足 | examples/audit-demo.csv + run-demo.sh：文本报告、JSON 报告、全通过对照，退出码 1/1/0；PowerShell 文本入口 2026-12-27 真机跑通 |
| 完整测试 | 已满足 | 50 组测试全过（见下证据表，含指纹固定向量与退出码契约矩阵）；`moon check --deny-warn` 警告清零；CLI 契约实跑 `scripts/test_cli.py` |
| 发布 mooncakes.io | 已发布 0.3.0（2026-12-29） | 所有者电脑 moon publish 成功（Server 200 OK）；moon view 核对元数据：0.3.0、MIT、仓库链接一致、发布时间 2026-12-29T08:28:44Z；干净消费者 moon add @0.3.0 并实际编译运行通过（2026-12-30 复验，见下）；tag/Release v0.3.0 已建 |
| OSI 许可证 | 已满足 | MIT，LICENSE 文件在仓库根目录，moon.mod license = "MIT" |

## 证据表

### 规则 ID × 双模式覆盖

20 个规则 ID（AMT-01、AMT-02A、AMT-02B、AMT-03、AMT-04A1、
AMT-04A2、AMT-04B、AMT-04C、AMT-05、AMT-06、INPUT-01、
DATE-01、DATE-02、CSV-01、CSV-02、CSV-03、PAT-01、PAT-02、
PAT-03、PAT-04）全部有法规样本集案例覆盖：一致性脚本对
20 个 ID 做样本覆盖断言（表格首列 15 个 + DATE/CSV 5 个
硬编码补齐）；规则 ID 唯一性自动检查覆盖表格首列 15/20，
DATE-01/02、CSV-01/02/03 五个 ID 由 2026-12-30 人工逐项
核对（见下「规则 ID 自动覆盖缺口与人工核对」），不冒充
自动覆盖。严格/兼容双模式差异由样本 B02/B03、B07/B08、B16/B17
及 audit_test.mbt 规则 ID 测试覆盖。合法变体严格模式只报
非规范 warning、不称违法。

### 法规样本集

39 条（A 官方原文例子 6 / B 条文派生 18 / C 工具规则 11 /
D 待裁定 4），35 条手写期望断言全一致、0 不一致；D 层只记录
现状。详见 [LEGAL-CASES.md](LEGAL-CASES.md) 与
[LEGAL-CASES-RESULTS.md](LEGAL-CASES-RESULTS.md)。
不声称法规解释正确率 100%。

### 变异测试（手工 5 个定向变异，2026-12-28）

方法：临时改一处判定逻辑，跑 `moon test`（当时 46 组），确认样本集
与既有测试能抓到后立即还原；变异代码不提交。

| mutation_id | 改动规则 | 预期失败样本 | 实际结果 | 命令 | commit |
| --- | --- | --- | --- | --- | --- |
| M1 | 删除必填零数位条件（legal_variants 万后零无条件可选） | B09 | 抓到：法规样本 B09 首个失败，另 2 组零省略测试失败（共 3 组失败） | moon test | 质量批基线 a124225 + 本批未提交改动 |
| M2 | 放行禁用简化字（illegal_simplified_char 只拦阿拉伯数字） | B13、B14 | 抓到：法规样本 B13 首个失败（断言在 B13 先停），另规则 ID 测试失败（共 2 组） | moon test | 同上 |
| M3 | 取消大小写一致性判断 | B01、C10 | 抓到：法规样本 B01 失败，另 9 组失败（共 10 组） | moon test | 同上 |
| M4 | 删除日期防变造前缀诊断 | B16、B17 | 抓到：法规样本 B16 首个失败，另 4 组失败（共 5 组） | moon test | 同上 |
| M5 | 取消非法日期判断（valid_date 不查月天数） | C03、C04 | 抓到：法规样本 C03、C04 均失败，另 6 组失败（共 8 组） | moon test | 同上 |

5/5 变异被抓获，还原后当时 46 组全过（发布批增至 50 组）。

### CI 状态

- 主 CI（.github/workflows/stable_check.yml）：ubuntu + windows
  必过，已全绿（12-26 拆分后）。截至 main 644e791，最新
  主 CI run 52926653734（2026-12-31 核对）ubuntu + windows
  completed success：
  github.com/qianlingyu666/rmb-uppercase/actions/runs/52926653734
  （其前一版 main 80a1409 的 run 52694588875 亦全绿。）
  本锚提交自身的 CI 结果以 Actions 页面最新 run 为准，
  不在本表内追赶自引用。
- macOS（.github/workflows/macos_check.yml）：手动 + 每周定时，
  已手动验证通过；不掩盖未跑状态（未用 continue-on-error）。
  2026-12-30 在代码版与 tag 一致的 main 80a1409 上 macOS
  手动 workflow 验证通过，run 52718820262：
  github.com/qianlingyu666/rmb-uppercase/actions/runs/52718820262
  （不是 tag 本身跑过，也不是主 CI 三平台矩阵。）
- `moon build` 与 `scripts/check_consistency.py` 两步已加入
  主 CI（2026-12-28 经所有者电脑推送），本地实跑通过。

### 克隆验证

2026-12-28 质量批推送后（当时远程 main 1e8429f；0.3.0 发布批
远程 main 已更新至 1bd0665，发布前修复另有新提交），从 GitHub
全新克隆到临时目录，按 README 命令实跑：
`moon check --deny-warn` 通过、`moon test` 46/46 全过、
`moon build` 成功、`python3 scripts/check_consistency.py`
通过、`--audit-file examples/tickets.csv --compat` 汇总
「共 7 行，通过 3 行，警告 1 行，错误 3 行」退出码 1（与
README 预期一致）、`bash examples/run-demo.sh` 三段退出码
1/1/0 与汇总均与 examples/README.md 预期一致。
12-30 自检批对正式发布版再做第二次。

### 发布放行门槛（12-29 发布前）

| 门槛 | 状态 |
| --- | --- |
| 法规样本无未解释差异 | 满足：35/35 一致，D 层 4 条已记录待裁定 |
| 关键边界测试通过 | 满足：50 组全过，含闰年世纪规则、CSV 极端行、JSON 语义、演示快照、指纹固定向量（BOM/CRLF/末尾换行/拼接歧义对）、退出码矩阵 |
| 无 P0/P1 未解决问题 | 发布前审查（2026-12-29）发现 P0 一项（Windows CRLF 检出使指纹示例不可复现）与 P1 若干，已逐项修复或记录；CI 新增 CLI 契约测试步骤因推送令牌无 workflow 权限，待所有者电脑推送（见下） |
| 版本号与公开 API 冻结 | 满足：0.3.0 已升版，五处版本一致性自动检查；指纹算法版本 2 纳入工具版本，演示快照同步重生成；API 冻结，发布后质量冻结线见 docs/PUBLISHING.md |
| 消费者项目能构建 | 满足：本地成员消费者已验证；注册表消费者 moon add @0.3.0 实际编译运行通过（2026-12-30） |
| README/CHANGELOG/PUBLISHING 发布前定稿冻结 | 满足：发布批定稿（B 层人工复核）；README 安装节已更新为已发布 0.3.0 |

### 版本一致性 A/B/C 对账表（2026-12-29 发布前）

| 层 | 载体 | 覆盖分子/分母 | 证据 |
| --- | --- | --- | --- |
| A 自动 | 版本五处（moon.mod、audit.mbt tool_version、README 示例、CHANGELOG 标题、examples/README） | 5/5 一致 | scripts/check_consistency.py |
| A 自动 | 指纹 golden 独立重算（README 演示 + examples 演示） | 2/2 一致；固定向量 10 个在 fingerprint_wbtest.mbt 由 moon test 覆盖 | check_consistency.py（Python hashlib）+ moon test |
| A 自动 | README 测试组数 vs test 声明数 | 50/50 | check_consistency.py |
| A 自动 | RULES.md 规则 ID 唯一性 | 表格首列 15 个无重复（DATE/CSV 规则在正文，另行全覆盖检查） | check_consistency.py |
| A 自动 | 法规样本编号/期望/规则覆盖 | 39/39 编号一致、35 条期望对应、20 个规则 ID 样本覆盖断言（唯一性自动检查为 15/20，见下缺口披露） | check_consistency.py |
| A 自动 | RULES 诊断 code 映射锚点（B18 空大写、C11 月 15、闭引号尾随、AMT-04C 披露） | 4/4 锚点齐全 | check_consistency.py 第 7 项 |
| B 人工 | README/RULES/ACCEPTANCE/CHANGELOG/examples 说明措辞与实现对齐（含「不静默错解析」、已知限制披露） | 发布批逐项复核；2026-12-29 尾随字符修复后同步更新 | 本文件与各文档提交记录 |
| B 人工 | RULES 矩阵 code 列其余映射表述（锚点外） | 人工核对，不冒充自动覆盖 | RULES.md 规则矩阵 |
| B 人工 | 演示输出/退出码与 README 预期逐字对照 | 发布批实跑对照 | examples/README.md |
| C 发布后 | mooncakes 元数据 | 已核对：0.3.0、MIT、仓库链接、发布时间 2026-12-29T08:28:44Z | moon view qianlingyu666/rmb_uppercase |
| C 发布后 | 注册表消费者实跑 | moon add @0.3.0 后 moon check 通过、moon run 输出审计报告退出码 0（2026-12-30） | 干净消费者项目实跑记录 |
| C 发布后 | tag/Release | v0.3.0 已建，指向 d1fcf62（匿名 ls-remote 与 GitHub API 核对） | github.com/qianlingyu666/rmb-uppercase/releases/tag/v0.3.0 |
| C 发布后 | README 安装节措辞 | 已更新为已发布 0.3.0（2026-12-29） | README.md 安装节 |

## 已知限制（如实记录）

- D 层 4 条待裁定（公开清单见 docs/LEGAL-CASES.md）；
  2024 年法规修改决定已核官方原文、未动第十三条与附一
  （RULES.md 法规版本说明）。
- 未经真实财务工作流验证（README「验证边界」如实标注）。
- `--audit-file` 在 js/wasm-gc 目标无文件系统访问，明确报错
  退出码 2；仓库默认目标 wasm 可直接运行，native 亦可。
- 指纹是内容校验指纹，不是数字签名，不证明来源身份。
- 本工具是复核辅助，不是审计鉴证或法律意见，最终以银行
  受理为准。
- CI 已补 `scripts/test_cli.py` 与
  `scripts/test_check_consistency.py` 步骤（2026-12-29 经所有者
  电脑推送）；截至 main 80a1409 的 CI 已全绿
  （Actions run 52694588875，ubuntu + windows 均 success）。
- AMT-04C 用子串启发式判定存在规则 ID 误分类可能（如合法
  必填零「壹万零壹元零伍分」因其他写法问题被判不合规时标
  AMT-04C 而非 AMT-04B）：只影响 rule_id 标签，severity 与
  退出码不变，已在 README 验证边界与 RULES.md 披露，排入
  后续版本按数位条件分类。
- CSV 引号闭合后尾随非空白字符静默并入字段（2026-12-29
  发布前审查 P2）：已修复——闭引号后只允许空格/Tab 后跟逗号
  或换行，其他尾随字符报行级 `CSV_ROW_FORMAT`（CSV-02），
  回归测试覆盖 `"100"x`、`"100" x`、`"10"0` 等形态，
  异常输入不再变成完全通过记录。

## 2026-12-30 自检（模拟评委从零克隆）

从 GitHub 全新克隆公开仓库到临时目录（HEAD d1fcf62，
共 52 个提交），照 README 逐项实跑，工具链
moon 0.1.20261218 / moonc v1.0.0-rc3。执行时间：
2026-12-30 11:01 CST 起。原始日志存所有者侧
acceptance-20261230/（不在公开仓库内），以下 SHA-256
哈希供对账，证明日志未事后改动，不冒充公开链接锚：
01-check.log 5b99aa555fe1ff9ac3063be204c0eb41d60f229a0a724cab4e512a08c470b18d；
02-tests.log 08a6bfdff005c39ab4edc1517c8c1df099c715adc6265ee5b1a86db9b7bbd802；
03-demo.log 20d48abb16085de0017648890f855b050980d18d934dcd5ff283fdd269e8ecc8；
04-consumer.log 3193dc70f17ac650f586e06e2d723c48ed5b6bf67a8fc0b4336c9511a8b58bec。

| 命令 | 实际结果 | 退出码 |
| --- | --- | --- |
| `moon check --deny-warn` | 通过，无警告 | 0 |
| `moon test` | Total tests: 50, passed: 50, failed: 0 | 0 |
| `moon build` | 成功（wasm 产物） | 0 |
| `python3 scripts/check_consistency.py` | 版本五处一致、指纹 golden 独立重算一致、测试 50 组一致、规则 ID 15 个无重复、法规样本 39 条一致且规则全覆盖 | 0 |
| `python3 scripts/test_cli.py` | CLI 契约测试 27/27 通过 | 0 |
| `python3 scripts/test_check_consistency.py` | 一致性脚本自测全部通过 | 0 |
| `moon run cmd/main -- --audit-file examples/tickets.csv --compat` | 汇总共 7 行，通过 3、警告 1、错误 3、info 1，指纹 bbbba6bc… 与 README 一致 | 1（预期） |
| `bash examples/run-demo.sh` | 三段退出码 1/1/0，汇总与 examples/README.md 预期一致，JSON 指纹与文本一致 | 0 |

演示终端输出存档：[demo-output.txt](demo-output.txt)，
终端图：[demo-terminal.svg](demo-terminal.svg)。

### 注册表消费者复验（2026-12-30）

全新空项目执行 `moon add qianlingyu666/rmb_uppercase@0.3.0`
后，按 README 最小消费者示例写 `audit_csv` 调用：
`moon check` 通过，`moon run cmd/main` 输出审计报告
（共 1 行，通过 1 行，工具版本 0.3.0）退出码 0。
`moon view qianlingyu666/rmb_uppercase` 核对：0.3.0、MIT、
仓库链接一致、发布时间 2026-12-29T08:28:44Z。
本小节与上节同属 2026-12-30 11:01 CST 起的自检批次，
原始日志为上文哈希表中的 04-consumer.log
（SHA-256 3193dc70f17ac650f586e06e2d723c48ed5b6bf67a8fc0b4336c9511a8b58bec，
存所有者侧 acceptance-20261230/，不在公开仓库内）。

### 规则 ID 自动覆盖缺口与人工核对

一致性脚本自动检查 RULES.md 表格首列 15 个规则 ID 无重复；
DATE-01、DATE-02、CSV-01、CSV-02、CSV-03 五个 ID 在正文
说明、不在表格首列，自动唯一性覆盖为 15/20（如实披露，
自动扩检排入 0.4.0，不在验收前冒险改已发布版）。
2026-12-30 人工逐项核对该 5 个 ID：RULES.md 均有定义与
诊断映射（DATE-01 防变造前缀/无法解析、DATE-02 日历有效性、
CSV-01 文件级格式、CSV-02 行级结构、CSV-03 必填为空），
代码（date.mbt / audit.mbt）与测试（audit_test.mbt /
legal_cases_test.mbt / quality_test.mbt）均有对应引用。

### 与参照项目 abc2midi 对照（2026-12-30 只读核查）

官方称 Milky2018/abc2midi 约 70 分水平。对照结果如实记录：

- abc2midi 更强：有浏览器 wasm-gc 在线演示（GitHub Pages）、
  主 CI 三平台（ubuntu/macos/windows）同矩阵、功能面宽
  （MIDI/WAV/伴奏/装饰音等）。本项目无在线演示页
  （wasm 演示已排入 2027 年 1 月），macOS 为独立
  手动/每周 workflow（已手动验证通过一次），不如其直观。
- 本项目不弱于它：提交 52 个（2026-12-30 克隆时点数，对方 17 个）；测试 50 组
  加 CLI 契约 27 项、一致性自动检查与自测、39 条独立
  法规样本集；CI 步骤含 check/build/format/test/release/
  一致性/CLI 契约；已发布 mooncakes 0.3.0 并完成注册表
  消费者实跑；README 含安装、完整演示、差异表、验证边界，
  文档另有 RULES/DEVLOG/CHANGELOG/验收报告。
- 结论：验收九项逐项均有证据；明显弱项是在线演示与
  macOS 在主 CI 的可见度，均已如实披露，不在质量冻结期
  临时加功能。
