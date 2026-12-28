# 独立法规样本集

39 条人工案例，覆盖 [RULES.md](../RULES.md) 全部 20 个规则 ID，
按证据等级分四层：

- **A 官方原文例子**（6 条）：附一原文自带例子或其直接实例；
- **B 条文派生**（18 条）：由条文文字直接推导的判定；
- **C 工具规则**（11 条）：CSV 结构、输入格式、日历有效性、反模式
  初筛等工具规则，**非法规条文**，不伪造出处；
- **D 待裁定**（4 条）：条文未明示、需人工/银行口径裁定的情形，
  期望留空，只记录当前行为（见
  [LEGAL-CASES-RESULTS.md](LEGAL-CASES-RESULTS.md)），不作判定断言。

期望诊断（`规则 ID:错误代码:严重程度`，`PASS` 表示无诊断）均为
手写，不由被测函数计算。可重复执行部分在
`legal_cases_test.mbt`（`moon test` 运行）；本文件与测试文件的
案例编号、期望诊断由 `scripts/check_consistency.py` 对照防漂移。
改期望必须在 [GOLDEN-CHANGELOG.md](GOLDEN-CHANGELOG.md) 记录
改了什么、为什么、依据是什么。

依据法规：《支付结算办法》（银发〔1997〕393号）第十三条及附一
《正确填写票据和结算凭证的基本规定》。附一通行编号：一（大写
字样与禁用简化字）、二（整/正与角后可省整）、三（人民币字样
紧接填写、不得留空白）、四（零的写法）、六（出票日期防变造
前缀）、七（未规范填写的受理与责任）。法规版本说明见
[RULES.md](../RULES.md) 末节（含后续修改未逐条核对的如实标注）。

| 编号 | 层 | 来源定位 | 输入（小写 / 大写 / 日期） | 模式 | 预期诊断 | 法规依据 | 人工判定理由 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| A01 | A | 附一第四项第（三）目原文例 1680.32 | 1680.32 / 人民币壹仟陆佰捌拾元零叁角贰分 | compat | AMT-04A2:LEGAL_VARIANT_ACCEPTED:info | 附一第四项第（三）目 | 元位为 0、角位非 0，元后零可写可不写，带零式合法 |
| A02 | A | 附一第四项第（三）目原文例 1680.32 | 1680.32 / 人民币壹仟陆佰捌拾元叁角贰分 | compat | PASS | 附一第四项第（三）目 | 同例不带零式为本库规范形式，无诊断 |
| A03 | A | 附一第四项第（三）目原文例 107000.53 | 107000.53 / 人民币壹拾万零柒仟元伍角叁分 | compat | AMT-04A2:LEGAL_VARIANT_ACCEPTED:info | 附一第四项第（三）目 | 只保留万后一个零，合法 |
| A04 | A | 附一第四项第（三）目原文例 107000.53 | 107000.53 / 人民币壹拾万柒仟元零伍角叁分 | compat | AMT-04A2:LEGAL_VARIANT_ACCEPTED:info | 附一第四项第（三）目 | 只保留元后一个零，合法 |
| A05 | A | 附一第六项原文例 1月15日 | 1001 / 人民币壹仟零壹元整 / 零壹月壹拾伍日 | strict | PASS | 附一第六项 | 月壹前加零、日拾伍前加壹，规范形式 |
| A06 | A | 附一第六项原文例 10月20日 | 1001 / 人民币壹仟零壹元整 / 零壹拾月零贰拾日 | strict | PASS | 附一第六项 | 月壹拾、日贰拾前加零，规范形式 |
| B01 | B | 第十三条派生 | 100.50 / 人民币壹佰零伍元整 | strict | AMT-01:AMOUNT_MISMATCH:error | 《支付结算办法》第十三条 | 大写解析 105.00 与小写 100.50 不一致 |
| B02 | B | 附一第三项派生 | 1001 / 壹仟零壹元整 | strict | AMT-02A:MISSING_RMB_PREFIX:error | 附一第三项 | 缺「人民币」字样，严格模式 error |
| B03 | B | 附一第三项派生 | 1001 / 壹仟零壹元整 | compat | AMT-02A:MISSING_RMB_PREFIX:warning | 附一第三项 | 数值一致，兼容模式降为 warning |
| B04 | B | 附一第三项派生 | 100 / 人民币 壹佰元整 | strict | AMT-02B:AMOUNT_FORMAT_NONCOMPLIANT:error | 附一第三项 | 大写中留有空白，不得留空白 |
| B05 | B | 附一第一、二项派生 | 100 / 人民币壹佰圆整 | compat | AMT-03:LEGAL_VARIANT_ACCEPTED:info | 附一第一项、第二项 | 「圆」为应受理变体，兼容模式 info 记录 |
| B06 | B | 附一第一项派生 | 10000 / 人民币壹萬元整 | strict | AMT-03:AMOUNT_FORMAT_NONCOMPLIANT:warning | 附一第一项 | 繁体「萬」应受理但非规范形式，严格模式只报非规范 warning、不称违法 |
| B07 | B | 附一第二项派生 | 1.5 / 人民币壹元伍角 | compat | AMT-04A1:LEGAL_VARIANT_ACCEPTED:info | 附一第二项 | 角后可以不写「整」，合法变体 |
| B08 | B | 附一第二项派生 | 1.5 / 人民币壹元伍角 | strict | AMT-04A1:AMOUNT_FORMAT_NONCOMPLIANT:warning | 附一第二项 | 同 B07，严格模式报非规范 warning |
| B09 | B | 附一第四项第（一）目派生 | 10001 / 人民币壹万壹元整 | compat | AMT-04B:AMOUNT_FORMAT_NONCOMPLIANT:warning | 附一第四项第（一）目 | 万位非 0，中间零必填，省略不合规；数值正确故兼容模式 warning |
| B10 | B | 附一第四项第（四）目派生 | 1.05 / 人民币壹元伍分 | compat | AMT-04B:AMOUNT_FORMAT_NONCOMPLIANT:warning | 附一第四项第（四）目 | 角位为 0、分位非 0，元后零必填 |
| B11 | B | 附一第四项第（二）目派生 | 6007 / 人民币陆仟零零柒元整 | compat | AMT-04C:AMOUNT_FORMAT_NONCOMPLIANT:warning | 附一第四项第（二）目 | 连续零只写一个零，两零连写不合规 |
| B12 | B | 附一第四项第（三）目派生 | 107000.53 / 人民币壹拾万零柒仟元零伍角叁分 | compat | AMT-04C:AMOUNT_FORMAT_NONCOMPLIANT:warning | 附一第四项第（三）目 | 万后、元后两可选零同现，原文只许保留一个 |
| B13 | B | 附一第一项派生 | 100 / 人民币一百元整 | compat | AMT-05:INVALID_AMOUNT:error | 附一第一项 | 「一」为明文禁用简化字，两模式均 error |
| B14 | B | 附一第一项派生 | 1.5 / 人民币壹元伍毛 | compat | AMT-05:INVALID_AMOUNT:error | 附一第一项 | 「毛」为明文禁用俗字 |
| B15 | B | 附一第一、四项派生 | 1 / 人民币壹元整整 | compat | AMT-06:INVALID_AMOUNT:error | 附一第一项、第四项 | 大写无法解析为合法金额 |
| B16 | B | 附一第六、七项派生 | 1001 / 人民币壹仟零壹元整 / 壹月壹拾伍日 | compat | DATE-01:DATE_FORMAT_NONCOMPLIANT:warning | 附一第六项、第七项 | 日期存在但缺防变造零；未规范填写银行可受理、损失出票人承担，故 warning |
| B17 | B | 附一第六项派生 | 1001 / 人民币壹仟零壹元整 / 壹月壹拾伍日 | strict | DATE-01:DATE_FORMAT_NONCOMPLIANT:error | 附一第六项 | 同 B16，严格模式 error |
| B18 | B | 第十三条派生 | 100 / （空） | strict | AMT-01:INVALID_AMOUNT:error | 《支付结算办法》第十三条 | 大写为空，大小写无从一致 |
| C01 | C | 工具规则 INPUT-01（非法规） | 1.234 / 人民币壹元整 | strict | INPUT-01:INVALID_AMOUNT:error | 工具规则，非法规条文 | 小写小数超过 2 位，不做隐式四舍五入 |
| C02 | C | 工具规则 INPUT-01（非法规） | abc / 人民币壹佰元整 | strict | INPUT-01:INVALID_AMOUNT:error | 工具规则，非法规条文 | 小写金额非十进制数字 |
| C03 | C | 日历规则 DATE-02（非法规） | 10000 / 人民币壹万元整 / 零贰月零叁拾日 | compat | DATE-02:INVALID_DATE:error | 日历规则，非法规条文 | 2月30日不存在 |
| C04 | C | 日历规则 DATE-02（非法规） | 1900 年审计 零贰月贰拾玖日 | strict | DATE-02:INVALID_DATE:error | 日历规则，非法规条文 | 1900 年不是闰年，2月29日不存在 |
| C05 | C | 工具规则 CSV-01（非法规） | CSV 表头 foo,bar | strict | CSV-01:CSV_FORMAT:error | 工具规则，非法规条文 | 表头缺 amount/uppercase 列，文件级 error |
| C06 | C | 工具规则 CSV-02（非法规） | CSV 行字段数 2 与表头 3 列不一致 | strict | CSV-02:CSV_ROW_FORMAT:error | 工具规则，非法规条文 | 行级结构错误，失败隔离 |
| C07 | C | 工具规则 CSV-03（非法规） | CSV 行 amount 为空 | strict | CSV-03:EMPTY_FIELD:error | 工具规则，非法规条文 | 必填字段为空 |
| C08 | C | 工具规则 PAT-01（非法规） | CSV 两行金额+大写完全相同 | compat | PAT-01:DUPLICATE_ROW:info | 工具规则，非法规条文 | 疑似重复录入初筛提示，只报 info 不判错 |
| C09 | C | 工具规则 PAT-02（非法规） | CSV 10 行均为整百元 | compat | PAT-02:ROUND_AMOUNT_CONCENTRATION:info | 工具规则，非法规条文 | 整百异常集中初筛提示，定额收费批次可忽略 |
| C10 | C | 工具规则 PAT-03（非法规）+ 第十三条 | 1000 / 人民币壹佰元整 | strict | AMT-01:AMOUNT_MISMATCH:error,PAT-03:SUSPECTED_UNIT_SHIFT:info | 第十三条（不一致）+ 工具规则（错位提示） | 大小写差 10 倍，不一致为 error，另附单位错位 info |
| C11 | C | 工具规则 PAT-04（非法规）+ 附一第六项 | 1001 / 人民币壹仟零壹元整 / 壹拾伍月零壹日 | compat | DATE-01:INVALID_DATE:error,PAT-04:SUSPECTED_MONTH_DAY_SWAP:info | 附一第六项（无法解析）+ 工具规则（互换提示） | 月为 15 不存在，互换后 1月15日合法，附互换嫌疑 info |
| D01 | D | 待裁定 | -100 / 人民币负壹佰元整 | compat | （待裁定） | 附一未明示负数票据写法 | 票据金额通常非负，负数大写形式条文未规定，期望留空 |
| D02 | D | 待裁定 | 0 / 人民币零元整 | compat | （待裁定） | 附一未明示零元票据写法 | 零元是否可出票、写法是否规范，条文未明示，期望留空 |
| D03 | D | 待裁定 | 1001 / 人民币壹仟零壹元整 / 零贰月贰拾玖日（无年份） | compat | （待裁定） | 附一第六项未涉及闰年判定 | 无年份时 2月29日放行是工具决定，非条文规定，期望留空 |
| D04 | D | 待裁定 | 100 / 人民币人民币壹佰元整 | compat | （待裁定） | 附一第三项未明示重复前缀 | 「人民币」重复出现如何定性，条文未明示，期望留空 |
