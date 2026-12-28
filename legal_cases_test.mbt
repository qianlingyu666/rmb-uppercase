///|
/// 独立法规样本集（可重复执行部分）：39 条人工案例，
/// 分四层标证据等级——A 官方原文例子 / B 条文派生 /
/// C 工具规则（非法规）/ D 待裁定（期望留空，不作断言）。
/// 每条期望诊断（规则 ID:错误代码:严重程度）均为手写，
/// 不由被测函数计算；案例的来源定位、法规依据与人工判定
/// 理由见 docs/LEGAL-CASES.md，执行结果见
/// docs/LEGAL-CASES-RESULTS.md。改期望须同步
/// docs/GOLDEN-CHANGELOG.md 记录原因与依据。

///|
fn legal_sig(diagnostics : Array[@rmb_uppercase.Diagnostic]) -> String {
  let parts : Array[String] = []
  for d in diagnostics {
    parts.push("\{d.rule_id}:\{d.code}:\{d.severity.to_string()}")
  }
  if parts.length() == 0 {
    "PASS"
  } else {
    parts.join(",")
  }
}

///|
test "法规样本集：票据案例（A/B/C/D 四层）" {
  // (编号, 层级, 模式, 小写金额, 大写金额, 出票日期大写, 期望诊断)
  // 期望为空字符串 = D 层待裁定，只记录不判定。
  let cases = [
    (
      "A01", "A", "compat", "1680.32", "人民币壹仟陆佰捌拾元零叁角贰分",
      "", "AMT-04A2:LEGAL_VARIANT_ACCEPTED:info",
    ),
    (
      "A02", "A", "compat", "1680.32", "人民币壹仟陆佰捌拾元叁角贰分",
      "", "PASS",
    ),
    (
      "A03", "A", "compat", "107000.53", "人民币壹拾万零柒仟元伍角叁分",
      "", "AMT-04A2:LEGAL_VARIANT_ACCEPTED:info",
    ),
    (
      "A04", "A", "compat", "107000.53", "人民币壹拾万柒仟元零伍角叁分",
      "", "AMT-04A2:LEGAL_VARIANT_ACCEPTED:info",
    ),
    (
      "A05", "A", "strict", "1001", "人民币壹仟零壹元整", "零壹月壹拾伍日",
      "PASS",
    ),
    (
      "A06", "A", "strict", "1001", "人民币壹仟零壹元整", "零壹拾月零贰拾日",
      "PASS",
    ),
    (
      "B01", "B", "strict", "100.50", "人民币壹佰零伍元整", "", "AMT-01:AMOUNT_MISMATCH:error",
    ),
    (
      "B02", "B", "strict", "1001", "壹仟零壹元整", "", "AMT-02A:MISSING_RMB_PREFIX:error",
    ),
    (
      "B03", "B", "compat", "1001", "壹仟零壹元整", "", "AMT-02A:MISSING_RMB_PREFIX:warning",
    ),
    (
      "B04", "B", "strict", "100", "人民币 壹佰元整", "", "AMT-02B:AMOUNT_FORMAT_NONCOMPLIANT:error",
    ),
    (
      "B05", "B", "compat", "100", "人民币壹佰圆整", "", "AMT-03:LEGAL_VARIANT_ACCEPTED:info",
    ),
    (
      "B06", "B", "strict", "10000", "人民币壹萬元整", "", "AMT-03:AMOUNT_FORMAT_NONCOMPLIANT:warning",
    ),
    (
      "B07", "B", "compat", "1.5", "人民币壹元伍角", "", "AMT-04A1:LEGAL_VARIANT_ACCEPTED:info",
    ),
    (
      "B08", "B", "strict", "1.5", "人民币壹元伍角", "", "AMT-04A1:AMOUNT_FORMAT_NONCOMPLIANT:warning",
    ),
    (
      "B09", "B", "compat", "10001", "人民币壹万壹元整", "", "AMT-04B:AMOUNT_FORMAT_NONCOMPLIANT:warning",
    ),
    (
      "B10", "B", "compat", "1.05", "人民币壹元伍分", "", "AMT-04B:AMOUNT_FORMAT_NONCOMPLIANT:warning",
    ),
    (
      "B11", "B", "compat", "6007", "人民币陆仟零零柒元整", "", "AMT-04C:AMOUNT_FORMAT_NONCOMPLIANT:warning",
    ),
    (
      "B12", "B", "compat", "107000.53", "人民币壹拾万零柒仟元零伍角叁分",
      "", "AMT-04C:AMOUNT_FORMAT_NONCOMPLIANT:warning",
    ),
    (
      "B13", "B", "compat", "100", "人民币一百元整", "", "AMT-05:INVALID_AMOUNT:error",
    ),
    (
      "B14", "B", "compat", "1.5", "人民币壹元伍毛", "", "AMT-05:INVALID_AMOUNT:error",
    ),
    (
      "B15", "B", "compat", "1", "人民币壹元整整", "", "AMT-06:INVALID_AMOUNT:error",
    ),
    (
      "B16", "B", "compat", "1001", "人民币壹仟零壹元整", "壹月壹拾伍日",
      "DATE-01:DATE_FORMAT_NONCOMPLIANT:warning",
    ),
    (
      "B17", "B", "strict", "1001", "人民币壹仟零壹元整", "壹月壹拾伍日",
      "DATE-01:DATE_FORMAT_NONCOMPLIANT:error",
    ),
    ("B18", "B", "strict", "100", "", "", "AMT-01:INVALID_AMOUNT:error"),
    (
      "C01", "C", "strict", "1.234", "人民币壹元整", "", "INPUT-01:INVALID_AMOUNT:error",
    ),
    (
      "C02", "C", "strict", "abc", "人民币壹佰元整", "", "INPUT-01:INVALID_AMOUNT:error",
    ),
    (
      "C03", "C", "compat", "10000", "人民币壹万元整", "零贰月零叁拾日",
      "DATE-02:INVALID_DATE:error",
    ),
    (
      "C10", "C", "strict", "1000", "人民币壹佰元整", "", "AMT-01:AMOUNT_MISMATCH:error,PAT-03:SUSPECTED_UNIT_SHIFT:info",
    ),
    (
      "C11", "C", "compat", "1001", "人民币壹仟零壹元整", "壹拾伍月零壹日",
      "DATE-01:INVALID_DATE:error,PAT-04:SUSPECTED_MONTH_DAY_SWAP:info",
    ),
    ("D01", "D", "compat", "-100", "人民币负壹佰元整", "", ""),
    ("D02", "D", "compat", "0", "人民币零元整", "", ""),
    (
      "D03", "D", "compat", "1001", "人民币壹仟零壹元整", "零贰月贰拾玖日",
      "",
    ),
    ("D04", "D", "compat", "100", "人民币人民币壹佰元整", "", ""),
  ]
  let mut asserted = 0
  let mut undecided = 0
  for entry in cases {
    let (id, _layer, mode_name, amount, uppercase, date, expected) = entry
    if expected.length() == 0 {
      undecided = undecided + 1
      continue
    }
    let mode = if mode_name == "compat" {
      @rmb_uppercase.AuditMode::Compat
    } else {
      @rmb_uppercase.AuditMode::Strict
    }
    let diagnostics = @rmb_uppercase.audit_ticket(
      amount,
      uppercase,
      date_uppercase=date,
      mode~,
    )
    assert_eq(legal_sig(diagnostics), expected, msg="法规样本 \{id}")
    asserted = asserted + 1
  }
  assert_eq(cases.length(), 33)
  assert_eq(asserted, 29)
  assert_eq(undecided, 4)
}

///|
test "法规样本集：CSV 与年份案例（C 层工具规则）" {
  // C04：1900 年 2月29日不存在（日历规则，非法规条文）
  assert_eq(
    legal_sig(@rmb_uppercase.audit_date_in_year(1900, "零贰月贰拾玖日")),
    "DATE-02:INVALID_DATE:error",
    msg="法规样本 C04",
  )
  // (编号, 模式, CSV 内容, 期望包含的诊断, total, passed, warning, error)
  let csv_cases = [
    ("C05", "strict", "foo,bar\n1,2", "CSV-01:CSV_FORMAT:error", 0, 0, 0, 1),
    (
      "C06", "strict", "amount,uppercase,date\n500,人民币伍佰元整", "CSV-02:CSV_ROW_FORMAT:error",
      1, 0, 0, 1,
    ),
    (
      "C07", "strict", "amount,uppercase\n,人民币伍佰元整", "CSV-03:EMPTY_FIELD:error",
      1, 0, 0, 1,
    ),
    (
      "C08", "compat", "amount,uppercase\n100,人民币壹佰元整\n100,人民币壹佰元整",
      "PAT-01:DUPLICATE_ROW:info", 2, 2, 0, 0,
    ),
    (
      "C09", "compat", "amount,uppercase\n100,人民币壹佰元整\n200,人民币贰佰元整\n300,人民币叁佰元整\n400,人民币肆佰元整\n500,人民币伍佰元整\n600,人民币陆佰元整\n700,人民币柒佰元整\n800,人民币捌佰元整\n900,人民币玖佰元整\n1000,人民币壹仟元整",
      "PAT-02:ROUND_AMOUNT_CONCENTRATION:info", 10, 10, 0, 0,
    ),
  ]
  for entry in csv_cases {
    let (id, mode_name, content, expected, total, passed, warning, error) = entry
    let mode = if mode_name == "compat" {
      @rmb_uppercase.AuditMode::Compat
    } else {
      @rmb_uppercase.AuditMode::Strict
    }
    let report = @rmb_uppercase.audit_csv(content, mode~)
    let sigs : Array[String] = []
    for row in report.rows {
      sigs.push(legal_sig(row.diagnostics))
    }
    sigs.push(legal_sig(report.batch_diagnostics))
    assert_true(
      sigs.join("|").contains(expected),
      msg="法规样本 \{id} 应包含 \{expected}，实际 \{sigs.join("|")}",
    )
    assert_eq(report.total, total, msg="法规样本 \{id} total")
    assert_eq(report.passed, passed, msg="法规样本 \{id} passed")
    assert_eq(report.warning_rows, warning, msg="法规样本 \{id} warning")
    assert_eq(report.error_rows, error, msg="法规样本 \{id} error")
  }
}
