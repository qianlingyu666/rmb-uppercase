///|
fn has_code(
  diagnostics : Array[@rmb_uppercase.Diagnostic],
  code : String,
) -> Bool {
  diagnostics.any(fn(d) { d.code == code })
}

///|
fn severity_of(
  diagnostics : Array[@rmb_uppercase.Diagnostic],
  code : String,
) -> String {
  for d in diagnostics {
    if d.code == code {
      return d.severity.to_string()
    }
  }
  ""
}

///|
test "审计：完全合规的票据无诊断" {
  let diagnostics = @rmb_uppercase.audit_ticket(
    "1001",
    "人民币壹仟零壹元整",
    date_uppercase="零壹月壹拾伍日",
  )
  assert_eq(diagnostics.length(), 0)
  assert_true(
    @rmb_uppercase.amounts_consistent(
      "1234.56", "人民币壹仟贰佰叁拾肆元伍角陆分",
    ),
  )
  assert_true(@rmb_uppercase.amounts_consistent("0", "人民币零元整"))
}

///|
test "审计：大小写不一致为 error 并给建议写法" {
  let diagnostics = @rmb_uppercase.audit_amount(
    "100.50", "人民币壹佰零伍元整",
  )
  assert_true(has_code(diagnostics, "AMOUNT_MISMATCH"))
  assert_eq(severity_of(diagnostics, "AMOUNT_MISMATCH"), "error")
  assert_eq(diagnostics[0].suggestion, "人民币壹佰元伍角整")
  assert_true(
    !@rmb_uppercase.amounts_consistent("100.50", "人民币壹佰零伍元整"),
  )
  // 小写金额本身不合法
  let bad = @rmb_uppercase.audit_amount("1.234", "人民币壹元整")
  assert_true(has_code(bad, "INVALID_AMOUNT"))
  // 大写无法解析
  let unparsable = @rmb_uppercase.audit_amount("1", "人民币壹元整整")
  assert_true(has_code(unparsable, "INVALID_AMOUNT"))
}

///|
test "审计：缺人民币字样,严格 error、兼容 warning" {
  let strict = @rmb_uppercase.audit_amount("1001", "壹仟零壹元整")
  assert_true(has_code(strict, "MISSING_RMB_PREFIX"))
  assert_eq(severity_of(strict, "MISSING_RMB_PREFIX"), "error")
  let compat = @rmb_uppercase.audit_amount(
    "1001",
    "壹仟零壹元整",
    mode=@rmb_uppercase.AuditMode::Compat,
  )
  assert_eq(severity_of(compat, "MISSING_RMB_PREFIX"), "warning")
  // 数值一致性不受缺前缀影响
  assert_true(@rmb_uppercase.amounts_consistent("1001", "壹仟零壹元整"))
}

///|
test "审计：合法变体兼容模式接受、严格模式报非规范 warning" {
  // 圆、正、繁体、角后省整、附一第四项第（三）目允许的零保留/省略
  let variants = [
    ("100", "人民币壹佰圆整"),
    ("100", "人民币壹佰元正"),
    ("10000", "人民币壹萬元整"),
    ("1.5", "人民币壹元伍角"),
    ("1680.32", "人民币壹仟陆佰捌拾元零叁角贰分"),
    ("107000.53", "人民币壹拾万零柒仟元伍角叁分"),
    ("107000.53", "人民币壹拾万柒仟元零伍角叁分"),
    ("100000.50", "人民币壹拾万元零伍角整"),
  ]
  for pair in variants {
    let (amount, uppercase) = pair
    let compat = @rmb_uppercase.audit_amount(
      amount,
      uppercase,
      mode=@rmb_uppercase.AuditMode::Compat,
    )
    assert_true(
      compat.all(fn(d) { d.severity.to_string() != "error" }),
      msg="兼容模式应接受合法变体：\{uppercase}",
    )
    assert_true(@rmb_uppercase.amounts_consistent(amount, uppercase))
  }
  // 严格模式：合法变体只报非规范 warning，不称违法、不报 error
  let strict = @rmb_uppercase.audit_amount("100", "人民币壹佰圆整")
  assert_true(has_code(strict, "AMOUNT_FORMAT_NONCOMPLIANT"))
  assert_eq(severity_of(strict, "AMOUNT_FORMAT_NONCOMPLIANT"), "warning")
  let strict_zero = @rmb_uppercase.audit_amount(
    "1680.32", "人民币壹仟陆佰捌拾元零叁角贰分",
  )
  assert_eq(severity_of(strict_zero, "AMOUNT_FORMAT_NONCOMPLIANT"), "warning")
}

///|
test "审计：零省略边界按附一第四项数位条件判定" {
  // 合法：规范形式或附一第四项第（三）目允许的零保留/省略，
  // 兼容模式不得报 error/warning（规范形式无诊断，变体记 info）
  let legal = [
    ("10001", "人民币壹万零壹元整"),
    ("100000001", "人民币壹亿零壹元整"),
    ("100100001", "人民币壹亿零壹拾万零壹元整"),
    ("1680.32", "人民币壹仟陆佰捌拾元零叁角贰分"),
    ("1680.32", "人民币壹仟陆佰捌拾元叁角贰分"),
    ("100000.50", "人民币壹拾万元零伍角整"),
    ("100000.50", "人民币壹拾万元伍角整"),
    ("325.04", "人民币叁佰贰拾伍元零肆分"),
    ("16409.02", "人民币壹万陆仟肆佰零玖元零贰分"),
    ("100000.01", "人民币壹拾万元零壹分"),
    ("6007.14", "人民币陆仟零柒元壹角肆分"),
    ("1000001", "人民币壹佰万零壹元整"),
    ("107000.53", "人民币壹拾万零柒仟元伍角叁分"),
    ("107000.53", "人民币壹拾万柒仟元零伍角叁分"),
    ("107000.53", "人民币壹拾万柒仟元伍角叁分"),
  ]
  for pair in legal {
    let (amount, uppercase) = pair
    let diagnostics = @rmb_uppercase.audit_amount(
      amount,
      uppercase,
      mode=@rmb_uppercase.AuditMode::Compat,
    )
    assert_true(
      diagnostics.all(fn(d) { d.severity.to_string() == "info" }),
      msg="合法写法不应报 warning/error：\{amount} \{uppercase}",
    )
  }
  // 不合规：数值可解析且一致，但零的写法违反附一第四项，
  // 兼容模式 warning、严格模式 error
  let noncompliant = [
    ("10001", "人民币壹万壹元整"),
    ("100000001", "人民币壹亿壹元整"),
    ("100100001", "人民币壹亿壹拾万壹元整"),
    ("325.04", "人民币叁佰贰拾伍元肆分"),
    ("16409.02", "人民币壹万陆仟肆佰零玖元贰分"),
    ("100000.01", "人民币壹拾万元壹分"),
    ("6007.14", "人民币陆仟零零柒元壹角肆分"),
    ("1000001", "人民币壹佰万壹元整"),
    ("107000.53", "人民币壹拾万零柒仟元零伍角叁分"),
    ("101000000", "人民币壹亿壹佰万元整"),
  ]
  for pair in noncompliant {
    let (amount, uppercase) = pair
    let compat = @rmb_uppercase.audit_amount(
      amount,
      uppercase,
      mode=@rmb_uppercase.AuditMode::Compat,
    )
    assert_true(
      has_code(compat, "AMOUNT_FORMAT_NONCOMPLIANT"),
      msg="不合规写法应报格式诊断：\{amount} \{uppercase}",
    )
    assert_eq(
      severity_of(compat, "AMOUNT_FORMAT_NONCOMPLIANT"),
      "warning",
      msg="兼容模式不合规写法为 warning：\{uppercase}",
    )
    let strict = @rmb_uppercase.audit_amount(amount, uppercase)
    assert_eq(
      severity_of(strict, "AMOUNT_FORMAT_NONCOMPLIANT"),
      "error",
      msg="严格模式不合规写法为 error：\{uppercase}",
    )
  }
}

///|
test "审计：对抗边界案例（独立设计样本逐条核对）" {
  // 合法：规范形式或合法变体，兼容模式无 warning/error
  let legal = [
    ("100000000", "人民币壹亿元整"),
    ("100000001", "人民币壹亿零壹元整"),
    ("100010000", "人民币壹亿零壹万元整"),
    ("100000000.01", "人民币壹亿元零壹分"),
    ("100100", "人民币壹拾万零壹佰元整"),
    ("60007.80", "人民币陆万零柒元捌角"),
    ("2030.45", "人民币贰仟零叁拾元零肆角伍分"),
    ("2030.45", "人民币贰仟零叁拾元肆角伍分"),
    ("305000.78", "人民币叁拾万伍仟元零柒角捌分"),
    ("305000.78", "人民币叁拾万零伍仟元柒角捌分"),
    ("246.09", "人民币贰佰肆拾陆元零玖分"),
    ("900", "人民币玖佰元正"),
    ("2000", "人民币貳仟圓整"),
  ]
  for pair in legal {
    let (amount, uppercase) = pair
    let diagnostics = @rmb_uppercase.audit_amount(
      amount,
      uppercase,
      mode=@rmb_uppercase.AuditMode::Compat,
    )
    assert_true(
      diagnostics.all(fn(d) { d.severity.to_string() == "info" }),
      msg="合法写法不应报 warning/error：\{amount} \{uppercase}",
    )
  }
  // 不合规但数值可解析：兼容 warning、严格 error
  let noncompliant = [
    ("100000000.01", "人民币壹亿元壹分"),
    ("100100", "人民币壹拾万壹佰元整"),
    ("246.09", "人民币贰佰肆拾陆元玖分"),
    ("900", "人民币玖佰元"),
    ("900.05", "人民币玖佰元零伍分整"),
  ]
  for pair in noncompliant {
    let (amount, uppercase) = pair
    let compat = @rmb_uppercase.audit_amount(
      amount,
      uppercase,
      mode=@rmb_uppercase.AuditMode::Compat,
    )
    assert_eq(
      severity_of(compat, "AMOUNT_FORMAT_NONCOMPLIANT"),
      "warning",
      msg="不合规写法兼容模式为 warning：\{amount} \{uppercase}",
    )
    let strict = @rmb_uppercase.audit_amount(amount, uppercase)
    assert_eq(
      severity_of(strict, "AMOUNT_FORMAT_NONCOMPLIANT"),
      "error",
      msg="不合规写法严格模式为 error：\{amount} \{uppercase}",
    )
  }
  // 禁用简化字：两种模式都 error
  for
    pair in [
      ("10.50", "人民币壹拾元伍毛"),
      ("120", "人民币一百二十元整"),
    ] {
    let (amount, uppercase) = pair
    let diagnostics = @rmb_uppercase.audit_amount(
      amount,
      uppercase,
      mode=@rmb_uppercase.AuditMode::Compat,
    )
    assert_eq(
      severity_of(diagnostics, "INVALID_AMOUNT"),
      "error",
      msg="禁用简化字应 error：\{uppercase}",
    )
  }
}

///|
test "审计：数值正确但写法不合规为 warning" {
  // 角位为零、分位非零时元后必须写零（附一第四项第（四）目）
  let missing_zero = @rmb_uppercase.audit_amount(
    "1.05",
    "人民币壹元伍分",
    mode=@rmb_uppercase.AuditMode::Compat,
  )
  assert_true(has_code(missing_zero, "AMOUNT_FORMAT_NONCOMPLIANT"))
  assert_eq(severity_of(missing_zero, "AMOUNT_FORMAT_NONCOMPLIANT"), "warning")
  assert_true(
    @rmb_uppercase.amounts_consistent("1.05", "人民币壹元伍分"),
  )
  // 中间有零必须写零,不能省略（附一第四项第（一）目）
  let dropped_zero = @rmb_uppercase.audit_amount(
    "1009",
    "人民币壹仟玖元整",
    mode=@rmb_uppercase.AuditMode::Compat,
  )
  assert_true(has_code(dropped_zero, "AMOUNT_FORMAT_NONCOMPLIANT"))
  // 留有空白
  let spaced = @rmb_uppercase.audit_amount(
    "100",
    "人民币 壹佰元整",
    mode=@rmb_uppercase.AuditMode::Compat,
  )
  assert_true(has_code(spaced, "AMOUNT_FORMAT_NONCOMPLIANT"))
}

///|
test "审计：非法简化字直接判 error" {
  for
    uppercase in [
      "人民币一百元整", "人民币壹佰毛", "人民币拾元整", "人民币100元整",
    ] {
    let diagnostics = @rmb_uppercase.audit_amount(
      "100",
      uppercase,
      mode=@rmb_uppercase.AuditMode::Compat,
    )
    assert_true(
      has_code(diagnostics, "INVALID_AMOUNT"),
      msg="应拒绝非法写法：\{uppercase}",
    )
  }
}

///|
test "出票日期大写生成：防变造前缀规则" {
  let cases = [
    (1, 15, "零壹月壹拾伍日"),
    (10, 20, "零壹拾月零贰拾日"),
    (3, 5, "叁月零伍日"),
    (12, 31, "壹拾贰月叁拾壹日"),
    (1, 1, "零壹月零壹日"),
    (2, 9, "零贰月零玖日"),
    (10, 10, "零壹拾月零壹拾日"),
    (11, 11, "壹拾壹月壹拾壹日"),
    (1, 19, "零壹月壹拾玖日"),
    (1, 20, "零壹月零贰拾日"),
    (1, 30, "零壹月零叁拾日"),
    (4, 30, "肆月零叁拾日"),
  ]
  for entry in cases {
    let (month, day, expected) = entry
    assert_eq(@rmb_uppercase.date_to_uppercase(month, day), Ok(expected))
    assert_eq(@rmb_uppercase.parse_date_uppercase(expected), Ok((month, day)))
  }
}

///|
test "出票日期：真实日历有效性与闰年" {
  // 无年份：2月29日接受,2月30日、4月31日拒绝
  assert_true(@rmb_uppercase.date_to_uppercase(2, 29) is Ok(_))
  assert_true(@rmb_uppercase.date_to_uppercase(2, 30) is Err(_))
  assert_true(@rmb_uppercase.date_to_uppercase(4, 31) is Err(_))
  assert_true(@rmb_uppercase.date_to_uppercase(13, 1) is Err(_))
  assert_true(@rmb_uppercase.date_to_uppercase(1, 0) is Err(_))
  // 有年份按闰年校验
  assert_true(@rmb_uppercase.date_to_uppercase_in_year(2024, 2, 29) is Ok(_))
  assert_true(@rmb_uppercase.date_to_uppercase_in_year(2023, 2, 29) is Err(_))
  assert_true(@rmb_uppercase.date_to_uppercase_in_year(1900, 2, 29) is Err(_))
  assert_true(@rmb_uppercase.date_to_uppercase_in_year(2000, 2, 29) is Ok(_))
}

///|
test "出票日期审计：不规范 warning、不存在 error" {
  assert_eq(@rmb_uppercase.audit_date("零壹拾月零贰拾日").length(), 0)
  // 缺防变造前缀：日期存在但不规范
  let noncompliant = @rmb_uppercase.audit_date(
    "壹月壹拾伍日",
    mode=@rmb_uppercase.AuditMode::Compat,
  )
  assert_true(has_code(noncompliant, "DATE_FORMAT_NONCOMPLIANT"))
  assert_eq(severity_of(noncompliant, "DATE_FORMAT_NONCOMPLIANT"), "warning")
  assert_eq(noncompliant[0].suggestion, "零壹月壹拾伍日")
  let strict = @rmb_uppercase.audit_date("壹月壹拾伍日")
  assert_eq(severity_of(strict, "DATE_FORMAT_NONCOMPLIANT"), "error")
  // 不存在的日期
  let invalid = @rmb_uppercase.audit_date(
    "零贰月零叁拾日",
    mode=@rmb_uppercase.AuditMode::Compat,
  )
  assert_true(has_code(invalid, "INVALID_DATE"))
  assert_eq(severity_of(invalid, "INVALID_DATE"), "error")
  // 无法解析
  assert_true(
    has_code(@rmb_uppercase.audit_date("十月二十日"), "INVALID_DATE"),
  )
  assert_true(has_code(@rmb_uppercase.audit_date("2026-12-23"), "INVALID_DATE"))
}

///|
test "批量审计：逐行诊断、汇总与失败隔离" {
  let csv =
    #|amount,uppercase,date
    #|1001,人民币壹仟零壹元整,零壹月壹拾伍日
    #|100.50,人民币壹佰零伍元整,零壹拾月零贰拾日
    #|
    #|坏行没有逗号
    #|1.05,人民币壹元伍分,壹月壹拾伍日
    #|100,人民币壹佰圆整,壹拾贰月叁拾壹日
  let report = @rmb_uppercase.audit_csv(
    csv,
    mode=@rmb_uppercase.AuditMode::Compat,
  )
  assert_eq(report.total, 5)
  assert_eq(report.passed, 2)
  assert_eq(report.warning_rows, 1)
  assert_eq(report.error_rows, 2)
  assert_true(!report.ok())
  // 行号为原始行号（表头第 1 行,空行占行号）
  assert_eq(report.rows[0].row, 2)
  assert_eq(report.rows[0].status, "pass")
  assert_eq(report.rows[1].status, "error")
  assert_true(has_code(report.rows[1].diagnostics, "AMOUNT_MISMATCH"))
  assert_eq(report.rows[2].row, 5)
  assert_true(has_code(report.rows[2].diagnostics, "CSV_ROW_FORMAT"))
  // 坏行之后的行仍被审计（失败隔离）
  assert_eq(report.rows[3].status, "warning")
  assert_eq(report.rows[4].status, "pass")
}

///|
test "批量审计：文件级错误与空字段" {
  let empty = @rmb_uppercase.audit_csv("")
  assert_eq(empty.error_rows, 1)
  assert_true(has_code(empty.rows[0].diagnostics, "CSV_FORMAT"))
  let no_column = @rmb_uppercase.audit_csv("foo,bar\n1,2")
  assert_true(has_code(no_column.rows[0].diagnostics, "CSV_FORMAT"))
  let empty_field = @rmb_uppercase.audit_csv(
    "amount,uppercase\n,人民币壹元整\n1,人民币壹元整",
  )
  assert_eq(empty_field.total, 2)
  assert_true(has_code(empty_field.rows[0].diagnostics, "EMPTY_FIELD"))
  assert_eq(empty_field.rows[1].status, "pass")
  // 中文表头
  let chinese_header = @rmb_uppercase.audit_csv(
    "金额,大写金额,出票日期\n1,人民币壹元整,叁月零伍日",
  )
  assert_eq(chinese_header.passed, 1)
  assert_true(chinese_header.ok())
}

///|
test "审计报告：JSON 确定性与文本汇总" {
  let csv = "amount,uppercase\n100.50,人民币壹佰零伍元整\n1001,人民币壹仟零壹元整"
  let report = @rmb_uppercase.audit_csv(
    csv,
    mode=@rmb_uppercase.AuditMode::Compat,
  )
  let json = @rmb_uppercase.report_to_json(report)
  assert_true(json.contains("\"rule_profile\":\"PBOC_PAYMENT_1997\""))
  assert_true(json.contains("\"total\":2"))
  assert_true(json.contains("\"error_rows\":1"))
  assert_true(json.contains("\"code\":\"AMOUNT_MISMATCH\""))
  // 同样输入产生逐字节一致的报告
  let again = @rmb_uppercase.report_to_json(
    @rmb_uppercase.audit_csv(csv, mode=@rmb_uppercase.AuditMode::Compat),
  )
  assert_eq(json, again)
  let text = @rmb_uppercase.report_to_text(report)
  assert_true(text.contains("第 2 行"))
  assert_true(
    text.contains(
      "汇总：共 2 行，通过 1 行，警告 0 行，错误 1 行",
    ),
  )
}

///|
fn position_of(
  diagnostics : Array[@rmb_uppercase.Diagnostic],
  code : String,
) -> Int32 {
  for d in diagnostics {
    if d.code == code {
      return d.position
    }
  }
  -999
}

///|
test "诊断定位：字符位置（从 1 开始，中文按字计）" {
  // 禁用简化字「一」是「人民币一百元整」第 4 个字（按字节会是第 10 字节）
  assert_eq(
    position_of(
      @rmb_uppercase.audit_amount("100", "人民币一百元整"),
      "INVALID_AMOUNT",
    ),
    4,
  )
  // 空白位置
  assert_eq(
    position_of(
      @rmb_uppercase.audit_amount(
        "100",
        "人民币 壹佰元整",
        mode=@rmb_uppercase.AuditMode::Compat,
      ),
      "AMOUNT_FORMAT_NONCOMPLIANT",
    ),
    4,
  )
  // 缺「人民币」指向应插入处（第 1 字之前记为 1）
  assert_eq(
    position_of(
      @rmb_uppercase.audit_amount("1001", "壹仟零壹元整"),
      "MISSING_RMB_PREFIX",
    ),
    1,
  )
  // 变体字「圆」位置
  assert_eq(
    position_of(
      @rmb_uppercase.audit_amount("100", "人民币壹佰圆整"),
      "AMOUNT_FORMAT_NONCOMPLIANT",
    ),
    6,
  )
  // 角后省「整」：缺字插入位置在末尾之后
  assert_eq(
    position_of(
      @rmb_uppercase.audit_amount(
        "1.5",
        "人民币壹元伍角",
        mode=@rmb_uppercase.AuditMode::Compat,
      ),
      "LEGAL_VARIANT_ACCEPTED",
    ),
    8,
  )
  // 角零分非零漏写「零」：差异在「伍」
  assert_eq(
    position_of(
      @rmb_uppercase.audit_amount(
        "1.05",
        "人民币壹元伍分",
        mode=@rmb_uppercase.AuditMode::Compat,
      ),
      "AMOUNT_FORMAT_NONCOMPLIANT",
    ),
    6,
  )
  // 无法解析：多出的「整」
  assert_eq(
    position_of(
      @rmb_uppercase.audit_amount("1", "人民币壹元整整"),
      "INVALID_AMOUNT",
    ),
    7,
  )
  // 小写金额：小数超 2 位定位到第 3 位小数，非法字符定位到该字符
  assert_eq(
    position_of(
      @rmb_uppercase.audit_amount("1.234", "人民币壹元整"),
      "INVALID_AMOUNT",
    ),
    5,
  )
  assert_eq(
    position_of(
      @rmb_uppercase.audit_amount("12a3", "人民币壹元整"),
      "INVALID_AMOUNT",
    ),
    3,
  )
  // 整行金额不一致无法定位到单字，position 为 -1，不编造
  assert_eq(
    position_of(
      @rmb_uppercase.audit_amount("100.50", "人民币壹佰零伍元整"),
      "AMOUNT_MISMATCH",
    ),
    -1,
  )
}

///|
test "诊断定位：出票日期与报告输出" {
  // 缺防变造前缀：差异在第 1 字（应插入「零」）
  assert_eq(
    position_of(
      @rmb_uppercase.audit_date(
        "壹月壹拾伍日",
        mode=@rmb_uppercase.AuditMode::Compat,
      ),
      "DATE_FORMAT_NONCOMPLIANT",
    ),
    1,
  )
  // 简化字日期：第一个非法字符「十」
  assert_eq(
    position_of(@rmb_uppercase.audit_date("十月二十日"), "INVALID_DATE"),
    1,
  )
  // 日期不存在是整行问题，不定位
  assert_eq(
    position_of(
      @rmb_uppercase.audit_date(
        "零贰月零叁拾日",
        mode=@rmb_uppercase.AuditMode::Compat,
      ),
      "INVALID_DATE",
    ),
    -1,
  )
  // 文本报告带「第X字」，JSON 带 position 数字或 null
  let report = @rmb_uppercase.audit_csv(
    "amount,uppercase\n100,人民币 壹佰元整\n100.50,人民币壹佰零伍元整",
    mode=@rmb_uppercase.AuditMode::Compat,
  )
  let text = @rmb_uppercase.report_to_text(report)
  assert_true(text.contains("第4字"))
  let json = @rmb_uppercase.report_to_json(report)
  assert_true(json.contains("\"position\":4"))
  assert_true(json.contains("\"position\":null"))
}

///|
fn rule_id_of(
  diagnostics : Array[@rmb_uppercase.Diagnostic],
  code : String,
) -> String {
  for d in diagnostics {
    if d.code == code {
      return d.rule_id
    }
  }
  ""
}

///|
test "诊断规则 ID：每条诊断可按编号回溯依据" {
  // AMT-01 大小写一致（第十三条）
  assert_eq(
    rule_id_of(
      @rmb_uppercase.audit_amount("100.50", "人民币壹佰零伍元整"),
      "AMOUNT_MISMATCH",
    ),
    "AMT-01",
  )
  // AMT-02A 缺人民币字样、AMT-02B 大写留空白（附一第三项）
  assert_eq(
    rule_id_of(
      @rmb_uppercase.audit_amount("1001", "壹仟零壹元整"),
      "MISSING_RMB_PREFIX",
    ),
    "AMT-02A",
  )
  assert_eq(
    rule_id_of(
      @rmb_uppercase.audit_amount("1001", "人民币 壹仟零壹元整"),
      "AMOUNT_FORMAT_NONCOMPLIANT",
    ),
    "AMT-02B",
  )
  // AMT-03 字形变体（圆/正/繁体，附一第一、二项）
  assert_eq(
    rule_id_of(
      @rmb_uppercase.audit_amount(
        "100",
        "人民币壹佰圆整",
        mode=@rmb_uppercase.AuditMode::Compat,
      ),
      "LEGAL_VARIANT_ACCEPTED",
    ),
    "AMT-03",
  )
  // AMT-04B 必填零省略（附一第四项第（四）目：角零分非零元后写零）
  assert_eq(
    rule_id_of(
      @rmb_uppercase.audit_amount(
        "1.05",
        "人民币壹元伍分",
        mode=@rmb_uppercase.AuditMode::Compat,
      ),
      "AMOUNT_FORMAT_NONCOMPLIANT",
    ),
    "AMT-04B",
  )
  // AMT-04A1 角后省略「整」（附一第二项），legacy 映射回 AMT-04A
  let zheng_variant = @rmb_uppercase.audit_amount(
    "1.50",
    "人民币壹元伍角",
    mode=@rmb_uppercase.AuditMode::Compat,
  )
  assert_eq(rule_id_of(zheng_variant, "LEGAL_VARIANT_ACCEPTED"), "AMT-04A1")
  for d in zheng_variant {
    if d.code == "LEGAL_VARIANT_ACCEPTED" {
      assert_eq(d.legacy_rule_id, "AMT-04A")
    }
  }
  // AMT-04A2 合法零保留/省略变体（附一第四项第（三）目）
  assert_eq(
    rule_id_of(
      @rmb_uppercase.audit_amount(
        "1680.32",
        "人民币壹仟陆佰捌拾元零叁角贰分",
        mode=@rmb_uppercase.AuditMode::Compat,
      ),
      "LEGAL_VARIANT_ACCEPTED",
    ),
    "AMT-04A2",
  )
  // AMT-04A1 与 AMT-04A2 同时出现时各报一条，编号互不重复
  let both = @rmb_uppercase.audit_amount(
    "1680.30",
    "人民币壹仟陆佰捌拾元零叁角",
    mode=@rmb_uppercase.AuditMode::Compat,
  )
  let mut seen_a1 = false
  let mut seen_a2 = false
  for d in both {
    if d.rule_id == "AMT-04A1" {
      seen_a1 = true
    }
    if d.rule_id == "AMT-04A2" {
      seen_a2 = true
    }
    assert_true(d.rule_id != "AMT-04A")
  }
  assert_true(seen_a1 && seen_a2)
  // JSON 报告带 legacy_rule_id 兼容映射，未拆分规则为 null
  let legacy_json = @rmb_uppercase.report_to_json(
    @rmb_uppercase.audit_csv(
      "amount,uppercase\n1680.32,人民币壹仟陆佰捌拾元零叁角贰分",
      mode=@rmb_uppercase.AuditMode::Compat,
    ),
  )
  assert_true(legacy_json.contains("\"rule_id\":\"AMT-04A2\""))
  assert_true(legacy_json.contains("\"legacy_rule_id\":\"AMT-04A\""))
  // AMT-04C 两可选零同现（107000.53 万后元后两零）与连续零
  assert_eq(
    rule_id_of(
      @rmb_uppercase.audit_amount(
        "107000.53",
        "人民币壹拾万零柒仟元零伍角叁分",
        mode=@rmb_uppercase.AuditMode::Compat,
      ),
      "AMOUNT_FORMAT_NONCOMPLIANT",
    ),
    "AMT-04C",
  )
  assert_eq(
    rule_id_of(
      @rmb_uppercase.audit_amount(
        "6007.14",
        "人民币陆仟零零柒元壹角肆分",
        mode=@rmb_uppercase.AuditMode::Compat,
      ),
      "AMOUNT_FORMAT_NONCOMPLIANT",
    ),
    "AMT-04C",
  )
  // AMT-05 禁用简化字（附一第一项）
  assert_eq(
    rule_id_of(
      @rmb_uppercase.audit_amount("100", "人民币一百元整"),
      "INVALID_AMOUNT",
    ),
    "AMT-05",
  )
  // AMT-06 大写可解析性；INPUT-01 小写输入格式（工具规则）
  assert_eq(
    rule_id_of(
      @rmb_uppercase.audit_amount("1", "人民币壹元整整"),
      "INVALID_AMOUNT",
    ),
    "AMT-06",
  )
  assert_eq(
    rule_id_of(
      @rmb_uppercase.audit_amount("1.234", "人民币壹元整"),
      "INVALID_AMOUNT",
    ),
    "INPUT-01",
  )
  // DATE-01 防变造前缀（附一第六项）；DATE-02 日期有效性
  assert_eq(
    rule_id_of(
      @rmb_uppercase.audit_date(
        "壹月壹拾伍日",
        mode=@rmb_uppercase.AuditMode::Compat,
      ),
      "DATE_FORMAT_NONCOMPLIANT",
    ),
    "DATE-01",
  )
  assert_eq(
    rule_id_of(
      @rmb_uppercase.audit_date("零贰月零叁拾日"),
      "INVALID_DATE",
    ),
    "DATE-02",
  )
  // CSV-01/02/03 批量结构（工具规则，非法规条文）
  let report = @rmb_uppercase.audit_csv(
    "amount,uppercase\n坏行\n,人民币壹元整",
  )
  assert_eq(rule_id_of(report.rows[0].diagnostics, "CSV_ROW_FORMAT"), "CSV-02")
  assert_eq(rule_id_of(report.rows[1].diagnostics, "EMPTY_FIELD"), "CSV-03")
  assert_eq(
    rule_id_of(@rmb_uppercase.audit_csv("").rows[0].diagnostics, "CSV_FORMAT"),
    "CSV-01",
  )
  // 文本与 JSON 报告都输出规则 ID
  let text = @rmb_uppercase.report_to_text(report)
  assert_true(text.contains("规则 CSV-02"))
  let json = @rmb_uppercase.report_to_json(report)
  assert_true(json.contains("\"rule_id\":\"CSV-02\""))
}

///|
test "校验指纹：SHA-256 标准向量" {
  assert_eq(
    @rmb_uppercase.sha256_hex(""),
    "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
  )
  assert_eq(
    @rmb_uppercase.sha256_hex("abc"),
    "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
  )
  // 中文按 UTF-8 编码（与标准实现对照）
  assert_eq(
    @rmb_uppercase.sha256_hex("人民币壹佰元整"),
    "8fc968ec150a9eb4a65288e5b5de2e7a7d9aa848e26fc2b0d2ced4dcc9c1dd15",
  )
  // 跨块长输入
  let mut long = ""
  for _ in 0..<100 {
    long = long + "a"
  }
  assert_eq(
    @rmb_uppercase.sha256_hex(long),
    "2816597888e4a0d3a36b82b83316ab32680eb8f00f8cd3b904d681246d285a0e",
  )
}

///|
test "校验指纹：同输入一致、改一字或换模式即变化" {
  let csv = "amount,uppercase\n1001,人民币壹仟零壹元整"
  let report = @rmb_uppercase.audit_csv(
    csv,
    mode=@rmb_uppercase.AuditMode::Compat,
  )
  let again = @rmb_uppercase.audit_csv(
    csv,
    mode=@rmb_uppercase.AuditMode::Compat,
  )
  assert_eq(report.fingerprint, again.fingerprint)
  assert_eq(report.fingerprint.length(), 64)
  assert_eq(report.mode, "compat")
  // 输入改一字（金额 1001 -> 1002）指纹变化
  let changed = @rmb_uppercase.audit_csv(
    "amount,uppercase\n1002,人民币壹仟零壹元整",
    mode=@rmb_uppercase.AuditMode::Compat,
  )
  assert_true(changed.fingerprint != report.fingerprint)
  // 同输入换审计模式指纹也变化
  let strict = @rmb_uppercase.audit_csv(csv)
  assert_true(strict.fingerprint != report.fingerprint)
  assert_eq(strict.mode, "strict")
  // 文本与 JSON 报告都带指纹
  assert_true(
    @rmb_uppercase.report_to_text(report).contains(report.fingerprint),
  )
  let json = @rmb_uppercase.report_to_json(report)
  assert_true(json.contains("\"fingerprint_algorithm\":\"SHA-256\""))
  assert_true(json.contains("\"fingerprint\":\"\{report.fingerprint}\""))
  assert_true(json.contains("\"mode\":\"compat\""))
}

///|
test "反模式 PAT-01：重复行 info 提示，不判错" {
  let csv =
    #|amount,uppercase,date
    #|1001,人民币壹仟零壹元整,零壹月壹拾伍日
    #|100,人民币壹佰元整,叁月零伍日
    #|1001,人民币壹仟零壹元整,零壹月壹拾伍日
    #|1001,人民币壹仟零壹元整,零壹拾月零贰拾日
  let report = @rmb_uppercase.audit_csv(csv)
  // 第 4 行与第 2 行完全相同 -> info；第 5 行日期不同不算重复
  assert_true(has_code(report.rows[2].diagnostics, "DUPLICATE_ROW"))
  assert_eq(severity_of(report.rows[2].diagnostics, "DUPLICATE_ROW"), "info")
  assert_true(report.rows[2].diagnostics[0].message.contains("第 2 行"))
  assert_true(!has_code(report.rows[3].diagnostics, "DUPLICATE_ROW"))
  assert_true(!has_code(report.rows[0].diagnostics, "DUPLICATE_ROW"))
  // info 不影响行状态、汇总与 ok（退出码）
  assert_eq(report.rows[2].status, "pass")
  assert_eq(report.passed, 4)
  assert_eq(report.error_rows, 0)
  assert_true(report.ok())
  assert_eq(report.info_count, 1)
  assert_true(
    @rmb_uppercase.report_to_json(report).contains("\"info_count\":1"),
  )
  // 单行相同金额不报
  let single = @rmb_uppercase.audit_csv(
    "amount,uppercase\n1001,人民币壹仟零壹元整",
  )
  assert_eq(single.info_count, 0)
}

///|
test "反模式 PAT-02：整百金额异常集中（保守阈值）" {
  let csv =
    #|amount,uppercase
    #|100,人民币壹佰元整
    #|200,人民币贰佰元整
    #|300,人民币叁佰元整
    #|400,人民币肆佰元整
    #|500,人民币伍佰元整
    #|600,人民币陆佰元整
    #|700,人民币柒佰元整
    #|800,人民币捌佰元整
    #|1.05,人民币壹元零伍分
    #|2.50,人民币贰元伍角整
  let report = @rmb_uppercase.audit_csv(csv)
  // 10 行中 8 行整百（80%）-> 整批一条 info，不判错
  assert_eq(report.batch_diagnostics.length(), 1)
  assert_eq(report.batch_diagnostics[0].code, "ROUND_AMOUNT_CONCENTRATION")
  assert_eq(report.batch_diagnostics[0].rule_id, "PAT-02")
  assert_eq(report.batch_diagnostics[0].severity.to_string(), "info")
  assert_true(report.ok())
  assert_eq(report.passed, 10)
  assert_true(@rmb_uppercase.report_to_text(report).contains("整批 [info]"))
  assert_true(
    @rmb_uppercase.report_to_json(report).contains(
      "\"batch_diagnostics\":[{\"code\":\"ROUND_AMOUNT_CONCENTRATION\"",
    ),
  )
  // 反例：9 行全整百，样本太少不报
  let small =
    #|amount,uppercase
    #|100,人民币壹佰元整
    #|200,人民币贰佰元整
    #|300,人民币叁佰元整
    #|400,人民币肆佰元整
    #|500,人民币伍佰元整
    #|600,人民币陆佰元整
    #|700,人民币柒佰元整
    #|800,人民币捌佰元整
    #|900,人民币玖佰元整
  assert_eq(@rmb_uppercase.audit_csv(small).batch_diagnostics.length(), 0)
  // 反例：10 行中 7 行整百（70% < 80%）不报
  let mixed =
    #|amount,uppercase
    #|100,人民币壹佰元整
    #|200,人民币贰佰元整
    #|300,人民币叁佰元整
    #|400,人民币肆佰元整
    #|500,人民币伍佰元整
    #|600,人民币陆佰元整
    #|700,人民币柒佰元整
    #|1.05,人民币壹元零伍分
    #|2.50,人民币贰元伍角整
    #|3.33,人民币叁元叁角叁分
  assert_eq(@rmb_uppercase.audit_csv(mixed).batch_diagnostics.length(), 0)
}

///|
test "反模式 PAT-03/PAT-04：单位错位与月日互换嫌疑" {
  // 大写为小写 10 倍
  let shift = @rmb_uppercase.audit_amount("100", "人民币壹仟元整")
  assert_true(has_code(shift, "AMOUNT_MISMATCH"))
  assert_true(has_code(shift, "SUSPECTED_UNIT_SHIFT"))
  assert_eq(severity_of(shift, "SUSPECTED_UNIT_SHIFT"), "info")
  // 小写为大写 100 倍
  let shift2 = @rmb_uppercase.audit_amount("10000", "人民币壹佰元整")
  assert_true(has_code(shift2, "SUSPECTED_UNIT_SHIFT"))
  // 反例：非整倍数不一致不报错位
  let plain = @rmb_uppercase.audit_amount(
    "100.50", "人民币壹佰零伍元整",
  )
  assert_true(has_code(plain, "AMOUNT_MISMATCH"))
  assert_true(!has_code(plain, "SUSPECTED_UNIT_SHIFT"))
  // 反例：一方为零不判断倍数
  let zero = @rmb_uppercase.audit_amount("0", "人民币壹佰元整")
  assert_true(!has_code(zero, "SUSPECTED_UNIT_SHIFT"))
  // 月日互换：23月5日 -> 疑似 5月23日
  let swap = @rmb_uppercase.audit_date("零贰拾叁月零伍日")
  assert_true(has_code(swap, "INVALID_DATE"))
  assert_true(has_code(swap, "SUSPECTED_MONTH_DAY_SWAP"))
  assert_eq(severity_of(swap, "SUSPECTED_MONTH_DAY_SWAP"), "info")
  assert_eq(rule_id_of(swap, "SUSPECTED_MONTH_DAY_SWAP"), "PAT-04")
  assert_eq(rule_id_of(shift, "SUSPECTED_UNIT_SHIFT"), "PAT-03")
  for d in swap {
    if d.code == "SUSPECTED_MONTH_DAY_SWAP" {
      assert_eq(d.legacy_rule_id, "PAT-03")
    }
  }
  for d in swap {
    if d.code == "SUSPECTED_MONTH_DAY_SWAP" {
      assert_eq(d.suggestion, "伍月贰拾叁日")
    }
  }
  // 反例：正常日期、月日都 >12 时不报互换
  assert_true(
    !has_code(
      @rmb_uppercase.audit_date("零壹拾月零贰拾日"),
      "SUSPECTED_MONTH_DAY_SWAP",
    ),
  )
  assert_true(
    !has_code(
      @rmb_uppercase.audit_date("壹拾叁月壹拾叁日"),
      "SUSPECTED_MONTH_DAY_SWAP",
    ),
  )
}

///|
test "CSV 边界：BOM、CRLF、引号逗号与双引号转义" {
  // UTF-8 BOM + CRLF（Excel 导出常见形态）
  let bom_crlf = @rmb_uppercase.audit_csv(
    "\u{feff}amount,uppercase\r\n1001,人民币壹仟零壹元整\r\n",
  )
  assert_eq(bom_crlf.total, 1)
  assert_eq(bom_crlf.passed, 1)
  assert_eq(bom_crlf.rows[0].row, 2)
  // 引号字段可含逗号：千分位金额被完整读入一个字段，
  // 再由金额校验判不合法，而不是错位成字段数不一致
  let quoted_comma = @rmb_uppercase.audit_csv(
    "amount,uppercase\n\"1,001\",人民币壹仟零壹元整",
  )
  assert_eq(quoted_comma.rows[0].amount, "1,001")
  assert_true(has_code(quoted_comma.rows[0].diagnostics, "INVALID_AMOUNT"))
  assert_true(!has_code(quoted_comma.rows[0].diagnostics, "CSV_ROW_FORMAT"))
  // 字段内双引号转义（"" -> "）
  let escaped = @rmb_uppercase.audit_csv(
    "amount,uppercase\n100,\"人民币\"\"壹佰元整\"",
  )
  assert_eq(escaped.rows[0].uppercase, "人民币\"壹佰元整")
  // 引号包裹的正常字段
  let quoted_ok = @rmb_uppercase.audit_csv(
    "amount,uppercase\n\"1001\",\"人民币壹仟零壹元整\"",
  )
  assert_eq(quoted_ok.passed, 1)
}

///|
test "CSV 边界：多行引号字段、空行行号与结构错误隔离" {
  // 多行引号字段：记录按起始行号计，后续行行号不偏移
  let multiline = @rmb_uppercase.audit_csv(
    "amount,uppercase,date\n1001,\"人民币壹仟零壹元整\n\",零壹月壹拾伍日\n100,人民币壹佰元整,零壹月壹拾伍日",
  )
  assert_eq(multiline.total, 2)
  assert_eq(multiline.rows[0].row, 2)
  assert_eq(multiline.rows[1].row, 4)
  assert_eq(multiline.passed, 2)
  // 空行跳过，原始行号保持
  let blank = @rmb_uppercase.audit_csv(
    "amount,uppercase\n\n1001,人民币壹仟零壹元整\n\n100,人民币壹佰元整",
  )
  assert_eq(blank.total, 2)
  assert_eq(blank.rows[0].row, 3)
  assert_eq(blank.rows[1].row, 5)
  // 引号未闭合：逐行诊断 CSV-02，不静默错解析、不崩溃
  let unclosed = @rmb_uppercase.audit_csv(
    "amount,uppercase\n100,\"人民币壹佰元整",
  )
  assert_eq(unclosed.error_rows, 1)
  assert_true(has_code(unclosed.rows[0].diagnostics, "CSV_ROW_FORMAT"))
  // 字段数不一致与空字段仍逐行诊断（失败隔离）
  let mixed = @rmb_uppercase.audit_csv(
    "amount,uppercase,date\n100,人民币壹佰元整\n,人民币壹佰元整,零壹月壹拾伍日\n1001,人民币壹仟零壹元整,零壹月壹拾伍日",
  )
  assert_eq(mixed.total, 3)
  assert_eq(mixed.error_rows, 2)
  assert_eq(mixed.passed, 1)
  assert_true(has_code(mixed.rows[0].diagnostics, "CSV_ROW_FORMAT"))
  assert_true(has_code(mixed.rows[1].diagnostics, "EMPTY_FIELD"))
  // 闭引号后尾随字符：行级结构错误 CSV-02，不得静默并入字段，
  // 更不得拼出合法值变成完全通过（如 "10"0 拼成 100）
  for
    bad in [
      "amount,uppercase\n\"100\"x,人民币壹佰元整", "amount,uppercase\n\"100\" x,人民币壹佰元整",
      "amount,uppercase\n\"10\"0,人民币壹佰元整", "amount,uppercase\n100,\"人民币壹佰元整\"x",
    ] {
    let report = @rmb_uppercase.audit_csv(bad)
    assert_eq(report.passed, 0)
    assert_eq(report.error_rows, 1)
    assert_true(has_code(report.rows[0].diagnostics, "CSV_ROW_FORMAT"))
    assert_eq(
      rule_id_of(report.rows[0].diagnostics, "CSV_ROW_FORMAT"),
      "CSV-02",
    )
  }
  // 合法引号字段后逗号跟多余字段：字段数不一致，同样 CSV-02
  let extra = @rmb_uppercase.audit_csv(
    "amount,uppercase\n\"100\",\"人民币壹佰元整\",多余",
  )
  assert_eq(extra.passed, 0)
  assert_true(has_code(extra.rows[0].diagnostics, "CSV_ROW_FORMAT"))
  // 闭引号后空格/Tab 再跟逗号或行尾：合法，不报错
  let spaced = @rmb_uppercase.audit_csv(
    "amount,uppercase\n\"100\" , \"人民币壹佰元整\"\t",
  )
  assert_eq(spaced.passed, 1)
}
