///|
/// 质量批补充测试：日期/CSV 极端边界、JSON 语义断言、
/// 演示快照防漂移。期望值均为手写，不由被测函数计算。

///|
fn diag_sig(diagnostics : Array[@rmb_uppercase.Diagnostic]) -> String {
  let parts : Array[String] = []
  for d in diagnostics {
    parts.push("\{d.rule_id}:\{d.code}:\{d.severity.to_string()}")
  }
  parts.join(",")
}

///|
test "边界：闰年世纪规则与 2月29/30 审计" {
  // 世纪年：1900/2100 不是闰年，2000/2400 是闰年
  assert_true(@rmb_uppercase.date_to_uppercase_in_year(1900, 2, 29) is Err(_))
  assert_true(@rmb_uppercase.date_to_uppercase_in_year(2100, 2, 29) is Err(_))
  assert_true(@rmb_uppercase.date_to_uppercase_in_year(2000, 2, 29) is Ok(_))
  assert_true(@rmb_uppercase.date_to_uppercase_in_year(2400, 2, 29) is Ok(_))
  assert_true(@rmb_uppercase.date_to_uppercase_in_year(2024, 2, 30) is Err(_))
  // 按年份审计 2月29日：1900 年不存在（DATE-02 error），2000 年规范通过
  let y1900 = @rmb_uppercase.audit_date_in_year(1900, "零贰月贰拾玖日")
  assert_eq(diag_sig(y1900), "DATE-02:INVALID_DATE:error")
  assert_eq(
    @rmb_uppercase.audit_date_in_year(2000, "零贰月贰拾玖日").length(),
    0,
  )
  // 无年份：2月29日接受，2月30日、4月31日、6月31日不存在
  assert_eq(@rmb_uppercase.audit_date("零贰月贰拾玖日").length(), 0)
  assert_eq(
    diag_sig(@rmb_uppercase.audit_date("零贰月零叁拾日")),
    "DATE-02:INVALID_DATE:error",
  )
  assert_eq(
    diag_sig(@rmb_uppercase.audit_date("肆月零叁拾壹日")),
    "DATE-02:INVALID_DATE:error",
  )
  assert_eq(
    diag_sig(@rmb_uppercase.audit_date("陆月零叁拾壹日")),
    "DATE-02:INVALID_DATE:error",
  )
  // 月/日为零或越界
  assert_true(@rmb_uppercase.date_to_uppercase(0, 1) is Err(_))
  assert_true(@rmb_uppercase.date_to_uppercase(1, 32) is Err(_))
  assert_true(@rmb_uppercase.date_to_uppercase(-1, 1) is Err(_))
  assert_true(
    @rmb_uppercase.parse_date_uppercase_in_year(1900, "零贰月贰拾玖日")
    is Err(_),
  )
  assert_eq(
    @rmb_uppercase.parse_date_uppercase_in_year(2000, "零贰月贰拾玖日"),
    Ok((2, 29)),
  )
}

///|
test "边界：CSV 空文件/只有表头/超长行/全角字符" {
  // 空文件与只有空白：文件级 CSV-01 error
  let empty = @rmb_uppercase.audit_csv("")
  assert_eq(empty.total, 0)
  assert_eq(empty.error_rows, 1)
  // 文件级错误契约：total 只数数据行，合成 error 行使
  // passed+warning+error = total+1，rows 含该合成行（见 audit.mbt）
  assert_eq(
    empty.passed + empty.warning_rows + empty.error_rows,
    empty.total + 1,
  )
  assert_eq(empty.rows.length(), 1)
  assert_eq(empty.rows[0].row, 0)
  let no_header = @rmb_uppercase.audit_csv("foo,bar\n1,2")
  assert_eq(no_header.total, 0)
  assert_eq(
    no_header.passed + no_header.warning_rows + no_header.error_rows,
    no_header.total + 1,
  )
  assert_eq(diag_sig(empty.rows[0].diagnostics), "CSV-01:CSV_FORMAT:error")
  let blanks = @rmb_uppercase.audit_csv("\n\n  \n")
  assert_eq(blanks.error_rows, 1)
  assert_eq(diag_sig(blanks.rows[0].diagnostics), "CSV-01:CSV_FORMAT:error")
  // 只有表头（无数据行）：0 行、无错误（工具规则，见 RULES.md）
  let header_only = @rmb_uppercase.audit_csv("amount,uppercase,date")
  assert_eq(header_only.total, 0)
  assert_eq(header_only.error_rows, 0)
  assert_true(header_only.ok())
  let header_blanks = @rmb_uppercase.audit_csv("amount,uppercase\n\n\n")
  assert_eq(header_blanks.total, 0)
  assert_true(header_blanks.ok())
  // 超长行：5000 位小写金额判 INPUT-01，后续行照常审计（失败隔离）
  let long_amount = StringBuilder()
  for _ in 0..<5000 {
    long_amount.write_string("9")
  }
  let long_csv = "amount,uppercase\n" +
    long_amount.to_string() +
    ",人民币壹佰元整\n100,人民币壹佰元整"
  let long_report = @rmb_uppercase.audit_csv(long_csv)
  assert_eq(long_report.total, 2)
  assert_eq(
    diag_sig(long_report.rows[0].diagnostics),
    "INPUT-01:INVALID_AMOUNT:error",
  )
  assert_eq(long_report.rows[1].status, "pass")
  // 超长大写字段：无法解析判 AMT-06，不崩溃、后续行照常
  let long_upper = StringBuilder()
  for _ in 0..<5000 {
    long_upper.write_string("壹")
  }
  let long_upper_csv = "amount,uppercase\n100,人民币" +
    long_upper.to_string() +
    "元整\n100,人民币壹佰元整"
  let long_upper_report = @rmb_uppercase.audit_csv(long_upper_csv)
  assert_eq(
    diag_sig(long_upper_report.rows[0].diagnostics),
    "AMT-06:INVALID_AMOUNT:error",
  )
  assert_eq(long_upper_report.rows[1].status, "pass")
  // 全角数字小写金额：INPUT-01
  let fullwidth = @rmb_uppercase.audit_csv(
    "amount,uppercase\n１００,人民币壹佰元整",
  )
  assert_eq(
    diag_sig(fullwidth.rows[0].diagnostics),
    "INPUT-01:INVALID_AMOUNT:error",
  )
  // 全角逗号不是 CSV 分隔符：表头无法识别，CSV-01
  let fullwidth_comma = @rmb_uppercase.audit_csv(
    "amount，uppercase\n100，人民币壹佰元整",
  )
  assert_eq(
    diag_sig(fullwidth_comma.rows[0].diagnostics),
    "CSV-01:CSV_FORMAT:error",
  )
  // 大写内部全角空格：AMT-02B，位置按字计（人民币之后第 4 字）
  let inner_blank = @rmb_uppercase.audit_amount(
    "100",
    "人民币　壹佰元整",
    mode=@rmb_uppercase.AuditMode::Compat,
  )
  assert_eq(diag_sig(inner_blank), "AMT-02B:AMOUNT_FORMAT_NONCOMPLIANT:warning")
  assert_eq(inner_blank[0].position, 4)
  // 大写两端全角空格是字段填充空白，与 CSV 裁剪口径一致，不误报
  // （回归：此前 trim 不处理全角空格会误报 AMT-02B 且位置多算一位）
  assert_eq(
    @rmb_uppercase.audit_amount("100", "　人民币壹佰元整　").length(),
    0,
  )
  assert_eq(
    @rmb_uppercase.audit_amount("100", " 人民币壹佰元整 ").length(),
    0,
  )
}

///|
fn json_field(json : @json.Json, key : String) -> @json.Json {
  match json {
    Object(map) =>
      match map.get(key) {
        Some(value) => value
        None => @json.null
      }
    _ => @json.null
  }
}

///|
fn json_string(json : @json.Json, key : String) -> String {
  match json_field(json, key) {
    String(value) => value
    _ => ""
  }
}

///|
fn json_int(json : @json.Json, key : String) -> Int32 {
  match json_field(json, key) {
    Number(value, repr=_) => value.to_int()
    _ => -999999
  }
}

///|
test "JSON 语义断言：解析 report_to_json 后逐字段核对" {
  let csv = "amount,uppercase,date\n" +
    "1001,人民币壹仟零壹元整,零壹月壹拾伍日\n" +
    "1680.32,人民币壹仟陆佰捌拾元零叁角贰分,零壹拾月零贰拾日\n" +
    "100.50,人民币壹佰零伍元整,叁月零伍日"
  let report = @rmb_uppercase.audit_csv(
    csv,
    mode=@rmb_uppercase.AuditMode::Compat,
  )
  let parsed = @json.parse(@rmb_uppercase.report_to_json(report)) catch {
    _ => fail("report_to_json 输出不是合法 JSON")
  }
  // 顶层字段
  assert_eq(json_string(parsed, "tool"), "rmb-uppercase")
  assert_eq(json_string(parsed, "version"), "0.3.0")
  assert_eq(json_string(parsed, "version"), @rmb_uppercase.tool_version)
  // fingerprint_version 为整数 2（算法版本，与工具版本分开演进）
  assert_eq(json_int(parsed, "fingerprint_version"), 2)
  assert_eq(
    json_int(parsed, "fingerprint_version"),
    @rmb_uppercase.fingerprint_version,
  )
  assert_eq(json_string(parsed, "rule_profile"), "PBOC_PAYMENT_1997")
  assert_eq(json_string(parsed, "mode"), "compat")
  assert_eq(json_string(parsed, "fingerprint_algorithm"), "SHA-256")
  assert_eq(json_string(parsed, "fingerprint").length(), 64)
  // summary 整数与行数关系
  let summary = json_field(parsed, "summary")
  assert_eq(json_int(summary, "total"), 3)
  assert_eq(json_int(summary, "passed"), 2)
  assert_eq(json_int(summary, "warning_rows"), 0)
  assert_eq(json_int(summary, "error_rows"), 1)
  assert_eq(json_int(summary, "info_count"), 1)
  assert_eq(
    json_int(summary, "passed") +
    json_int(summary, "warning_rows") +
    json_int(summary, "error_rows"),
    json_int(summary, "total"),
  )
  // rows 数组长度与 summary.total 一致，行号为原始行号
  let rows = match json_field(parsed, "rows") {
    Array(items) => items
    _ => fail("rows 不是数组")
  }
  assert_eq(rows.length(), json_int(summary, "total"))
  assert_eq(json_int(rows[0], "row"), 2)
  assert_eq(json_string(rows[0], "status"), "pass")
  // 诊断字段：错误码/规则 ID/严重程度/legacy 映射/位置
  let variant_diags = match json_field(rows[1], "diagnostics") {
    Array(items) => items
    _ => fail("diagnostics 不是数组")
  }
  assert_eq(variant_diags.length(), 1)
  assert_eq(json_string(variant_diags[0], "code"), "LEGAL_VARIANT_ACCEPTED")
  assert_eq(json_string(variant_diags[0], "rule_id"), "AMT-04A2")
  assert_eq(json_string(variant_diags[0], "legacy_rule_id"), "AMT-04A")
  assert_eq(json_string(variant_diags[0], "severity"), "info")
  assert_eq(json_int(variant_diags[0], "position"), 11)
  let mismatch_diags = match json_field(rows[2], "diagnostics") {
    Array(items) => items
    _ => fail("diagnostics 不是数组")
  }
  assert_eq(json_string(mismatch_diags[0], "code"), "AMOUNT_MISMATCH")
  assert_eq(json_string(mismatch_diags[0], "rule_id"), "AMT-01")
  assert_eq(json_string(mismatch_diags[0], "severity"), "error")
  // 未拆分规则 legacy_rule_id 与整行问题 position 均为 null
  assert_true(json_field(mismatch_diags[0], "legacy_rule_id") is Null)
  assert_true(json_field(mismatch_diags[0], "position") is Null)
  // batch_diagnostics 为数组
  assert_true(json_field(parsed, "batch_diagnostics") is Array(_))
  // 相同输入指纹一致；换模式指纹变化
  let again = @rmb_uppercase.audit_csv(
    csv,
    mode=@rmb_uppercase.AuditMode::Compat,
  )
  assert_eq(again.fingerprint, report.fingerprint)
  let strict = @rmb_uppercase.audit_csv(csv)
  assert_true(strict.fingerprint != report.fingerprint)
}

///|
test "演示快照：audit-demo.csv 汇总与诊断序列防漂移" {
  // 与 examples/audit-demo.csv 逐字一致（含文件末尾换行，
  // 与 run-demo.sh 的 --audit-file 口径相同）；改演示数据或
  // 判定语义时本测试会失败，须同步更新 README/examples 说明。
  // 指纹期望值由独立实现（Python hashlib，按 RULES.md 指纹
  // 规范编码）预先算出固定，不由被测函数生成。
  let csv = "amount,uppercase,date\n" +
    "1001,人民币壹仟零壹元整,零壹月壹拾伍日\n" +
    "1680.32,人民币壹仟陆佰捌拾元零叁角贰分,零壹拾月零贰拾日\n" +
    "100.50,人民币壹佰零伍元整,叁月零伍日\n" +
    "1.05,人民币壹元伍分,壹月壹拾伍日\n" +
    "10000,人民币壹万元整,零贰月零叁拾日\n" +
    "abc,人民币壹佰元整,肆月零叁拾日\n" +
    "500,人民币伍佰元整\n" +
    ",人民币伍佰元整,零壹月零壹日\n" +
    "250,人民币贰佰伍拾元整,壹拾贰月零叁拾日\n"
  let report = @rmb_uppercase.audit_csv(
    csv,
    mode=@rmb_uppercase.AuditMode::Compat,
  )
  assert_eq(report.total, 9)
  assert_eq(report.passed, 3)
  assert_eq(report.warning_rows, 1)
  assert_eq(report.error_rows, 5)
  assert_eq(report.info_count, 1)
  assert_true(!report.ok())
  assert_eq(
    report.fingerprint,
    "cbaa38e5f6ce4fea50976ef6c33086011a8dfb9bd759f15adc514afe8eaf6fc4",
  )
  let sigs : Array[String] = []
  for row in report.rows {
    sigs.push("\{row.row}:\{row.status}:\{diag_sig(row.diagnostics)}")
  }
  assert_eq(
    sigs.join("|"),
    "2:pass:|3:pass:AMT-04A2:LEGAL_VARIANT_ACCEPTED:info|" +
    "4:error:AMT-01:AMOUNT_MISMATCH:error|" +
    "5:warning:AMT-04B:AMOUNT_FORMAT_NONCOMPLIANT:warning," +
    "DATE-01:DATE_FORMAT_NONCOMPLIANT:warning|" +
    "6:error:DATE-02:INVALID_DATE:error|" +
    "7:error:INPUT-01:INVALID_AMOUNT:error|" +
    "8:error:CSV-02:CSV_ROW_FORMAT:error|" +
    "9:error:CSV-03:EMPTY_FIELD:error|10:pass:",
  )
  // 全通过演示批次 tickets_ok.csv
  let ok_csv = "amount,uppercase,date\n" +
    "1001,人民币壹仟零壹元整,零壹月壹拾伍日\n" +
    "1680.32,人民币壹仟陆佰捌拾元零叁角贰分,零壹拾月零贰拾日"
  let ok_report = @rmb_uppercase.audit_csv(
    ok_csv,
    mode=@rmb_uppercase.AuditMode::Compat,
  )
  assert_eq(ok_report.total, 2)
  assert_eq(ok_report.passed, 2)
  assert_true(ok_report.ok())
}

///|
test "退出码契约：severity 组合与 strict/compat 交叉矩阵" {
  // 每行：(CSV, 模式, 默认退出码, --fail-on-warning 退出码)。
  // 契约：error 恒 1；只有 warning 默认 0、严格门禁 1；
  // info 永不影响；开关只改退出码，不改汇总与 severity。
  let header = "amount,uppercase\n"
  let pass_row = "1001,人民币壹仟零壹元整\n"
  let info_row = "100,人民币壹佰圆整\n" // compat 合法变体 info；strict warning
  let warning_row = "1.05,人民币壹元伍分\n" // compat warning；strict error
  let error_row = "100.50,人民币壹佰零伍元整\n" // 两模式 error
  let prefix_row = "1001,壹仟零壹元整\n" // 缺人民币：strict error / compat warning
  let cases : Array[(String, @rmb_uppercase.AuditMode, Int32, Int32)] = [
    (header + pass_row, Strict, 0, 0),
    (header + info_row, Compat, 0, 0),
    (header + warning_row, Compat, 0, 1),
    (header + info_row, Strict, 0, 1),
    (header + error_row, Strict, 1, 1),
    (header + error_row, Compat, 1, 1),
    (header + warning_row + error_row, Compat, 1, 1),
    (header + info_row + warning_row, Compat, 0, 1),
    (header + info_row + error_row, Compat, 1, 1),
    (header + prefix_row, Strict, 1, 1),
    (header + prefix_row, Compat, 0, 1),
    // 批量不提前中断：warning 行在前、error 行在后仍逐行审计
    (header + warning_row + pass_row + error_row, Compat, 1, 1),
    // 空 CSV：文件级 error，退出码 1（JSON 完整性见 CLI 测试）
    ("", Strict, 1, 1),
    (header, Strict, 0, 0),
  ]
  for case in cases {
    let (csv, mode, expected, expected_strict) = case
    let report = @rmb_uppercase.audit_csv(csv, mode~)
    assert_eq(report.exit_code(), expected)
    assert_eq(report.exit_code(fail_on_warning=true), expected_strict)
    // ok() 语义不变：只看 error 行
    assert_eq(report.ok(), expected == 0)
  }
  // 开关不改变汇总计数与 severity：同一报告两种退出码下
  // JSON 逐字节一致，warning 不升级为 error
  let warning_report = @rmb_uppercase.audit_csv(
    header + warning_row,
    mode=Compat,
  )
  assert_eq(warning_report.warning_rows, 1)
  assert_eq(warning_report.error_rows, 0)
  assert_eq(
    diag_sig(warning_report.rows[0].diagnostics),
    "AMT-04B:AMOUNT_FORMAT_NONCOMPLIANT:warning",
  )
  let json = @rmb_uppercase.report_to_json(warning_report)
  assert_true(json.contains("\"warning_rows\":1"))
  assert_true(json.contains("\"error_rows\":0"))
}
