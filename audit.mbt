///|
/// 批量票据审计：CSV 输入，逐行审计，失败隔离，
/// 输出带原始行号的诊断报告与汇总统计。
///
/// CSV 格式（首行表头）：
///   amount,uppercase,date
///   1001,人民币壹仟零壹元整，零壹月壹拾伍日
/// amount 为小写金额，uppercase 为大写金额，
/// date 为出票日期大写（可选列，可留空）。
/// 表头也接受中文：金额，大写金额，出票日期。
/// 字段不含逗号（小写金额不写千分位），可用双引号包裹。
/// 空行跳过但行号按原始行号计；坏行只产生本行诊断，
/// 不影响其他行（失败隔离）。

///|
/// 工具版本，写入 JSON 报告。
pub let tool_version : String = "0.2.0"

///|
/// 一行票据的审计结果。row 为原始行号（表头为第 1 行）。
/// status：pass（无诊断或仅 info）/ warning / error，
/// 按本行最严重诊断归类。
#derive(Debug)
pub struct RowAudit {
  row : Int32
  amount : String
  uppercase : String
  date_uppercase : String
  status : String
  diagnostics : Array[Diagnostic]
}

///|
/// 整批审计报告。passed/warning_rows/error_rows 按行互斥计数，
/// 三者之和等于 total。
/// batch_diagnostics 为整批层面的诊断（如 PAT-02 整百集中，
/// info 初筛提示）；info_count 为全部 info 诊断条数
/// （逐行 + 整批，含合法变体与反模式提示），单独计数，
/// 不并入通过/警告/错误行汇总，也不影响退出码；
/// mode 为审计模式标识（strict/compat）；
/// fingerprint 为跨字段校验指纹（SHA-256，见 fingerprint.mbt），
/// 对输入 CSV 原文 + 审计模式 + 规则集计算，
/// 用于对账留痕与二次抽检时核对报告与输入是否对应；
/// 它不是数字签名，不证明来源身份。
#derive(Debug)
pub struct AuditReport {
  mode : String
  fingerprint : String
  rows : Array[RowAudit]
  batch_diagnostics : Array[Diagnostic]
  info_count : Int32
  total : Int32
  passed : Int32
  warning_rows : Int32
  error_rows : Int32
}

///|
fn row_status(diagnostics : Array[Diagnostic]) -> String {
  let mut status = "pass"
  for d in diagnostics {
    match d.severity {
      Error => return "error"
      Warning => status = "warning"
      Info => ()
    }
  }
  status
}

///|
fn split_csv_line(line : String) -> Array[String] {
  let fields : Array[String] = []
  for part in line.split(",") {
    let mut field = part.trim().to_owned()
    if field.length() >= 2 && field.has_prefix("\"") && field.has_suffix("\"") {
      field = field[1:field.length() - 1].to_owned()
    }
    fields.push(field)
  }
  fields
}

///|
fn column_index(header : Array[String], names : Array[String]) -> Int32 {
  for i, name in header {
    if names.contains(name) {
      return i
    }
  }
  -1
}

///|
/// 审计整份 CSV 文本。表头缺少 amount/uppercase 列时，
/// 返回一份只有一条文件级 error 诊断（row=0）的报告。
pub fn audit_csv(content : String, mode~ : AuditMode = Strict) -> AuditReport {
  let rows : Array[RowAudit] = []
  let lines : Array[String] = []
  for line in content.split("\n") {
    lines.push(line.trim_end(chars="\r").to_owned())
  }
  // 找表头（第一个非空行）
  let mut header_index = -1
  for i, line in lines {
    if line.trim().length() > 0 {
      header_index = i
      break
    }
  }
  if header_index < 0 {
    rows.push({
      row: 0,
      amount: "",
      uppercase: "",
      date_uppercase: "",
      status: "error",
      diagnostics: [
        diagnostic(
          "CSV_FORMAT",
          "CSV-01",
          Error,
          "csv",
          "",
          "CSV 内容为空，缺少表头",
          "amount,uppercase,date",
          "工具规则 CSV-01（非法规条文）：CSV 首行须为表头 amount,uppercase[,date]",
        ),
      ],
    })
    return {
      mode: mode.to_string(),
      fingerprint: audit_fingerprint(content, mode~),
      rows,
      batch_diagnostics: [],
      info_count: 0,
      total: 0,
      passed: 0,
      warning_rows: 0,
      error_rows: 1,
    }
  }
  let header = split_csv_line(lines[header_index])
  let amount_col = column_index(header, ["amount", "金额", "小写金额"])
  let uppercase_col = column_index(header, ["uppercase", "大写金额"])
  let date_col = column_index(header, ["date", "出票日期", "日期大写"])
  if amount_col < 0 || uppercase_col < 0 {
    rows.push({
      row: header_index + 1,
      amount: "",
      uppercase: "",
      date_uppercase: "",
      status: "error",
      diagnostics: [
        diagnostic(
          "CSV_FORMAT",
          "CSV-01",
          Error,
          "csv",
          lines[header_index],
          "CSV 表头缺少 amount 或 uppercase 列",
          "amount,uppercase,date",
          "工具规则 CSV-01（非法规条文）：CSV 首行须为表头 amount,uppercase[,date]",
        ),
      ],
    })
    return {
      mode: mode.to_string(),
      fingerprint: audit_fingerprint(content, mode~),
      rows,
      batch_diagnostics: [],
      info_count: 0,
      total: 0,
      passed: 0,
      warning_rows: 0,
      error_rows: 1,
    }
  }
  let mut total = 0
  let mut passed = 0
  let mut warning_rows = 0
  let mut error_rows = 0
  for i = header_index + 1; i < lines.length(); i = i + 1 {
    let line = lines[i]
    if line.trim().length() == 0 {
      continue
    }
    total = total + 1
    let fields = split_csv_line(line)
    let diagnostics : Array[Diagnostic] = []
    let mut amount = ""
    let mut uppercase = ""
    let mut date_uppercase = ""
    if fields.length() != header.length() {
      diagnostics.push(
        diagnostic(
          "CSV_ROW_FORMAT",
          "CSV-02",
          Error,
          "csv",
          line,
          "本行字段数 \{fields.length()} 与表头列数 \{header.length()} 不一致",
          "",
          "工具规则 CSV-02（非法规条文）：每行字段数须与表头一致；金额不写千分位逗号",
        ),
      )
    } else {
      amount = fields[amount_col]
      uppercase = fields[uppercase_col]
      if date_col >= 0 {
        date_uppercase = fields[date_col]
      }
      if amount.length() == 0 || uppercase.length() == 0 {
        diagnostics.push(
          diagnostic(
            "EMPTY_FIELD",
            "CSV-03",
            Error,
            if amount.length() == 0 {
              "amount"
            } else {
              "uppercase_amount"
            },
            line,
            "必填字段为空",
            "",
            "工具规则 CSV-03（非法规条文）：amount 与 uppercase 为必填字段",
          ),
        )
      } else {
        for d in audit_ticket(amount, uppercase, date_uppercase~, mode~) {
          diagnostics.push(d)
        }
      }
    }
    let status = row_status(diagnostics)
    match status {
      "error" => error_rows = error_rows + 1
      "warning" => warning_rows = warning_rows + 1
      _ => passed = passed + 1
    }
    rows.push({
      row: i + 1,
      amount,
      uppercase,
      date_uppercase,
      status,
      diagnostics,
    })
  }
  let batch_diagnostics = apply_batch_patterns(rows)
  {
    mode: mode.to_string(),
    fingerprint: audit_fingerprint(content, mode~),
    rows,
    batch_diagnostics,
    info_count: count_info(rows, batch_diagnostics),
    total,
    passed,
    warning_rows,
    error_rows,
  }
}

///|
/// 报告是否全部通过（无 error 行；warning 不算失败）。
pub fn AuditReport::ok(self : AuditReport) -> Bool {
  self.error_rows == 0
}

///|
/// 人类可读的审计报告：逐行诊断 + 汇总。
pub fn report_to_text(report : AuditReport) -> String {
  let buf = StringBuilder()
  buf.write_string(
    "票据金额与出票日期批量审计报告（规则集 \{rule_profile}，模式 \{report.mode}，工具版本 \{tool_version}）\n",
  )
  buf.write_string("校验指纹（SHA-256）：\{report.fingerprint}\n")
  for row in report.rows {
    if row.diagnostics.length() == 0 {
      buf.write_string("第 \{row.row} 行：通过\n")
    }
    for d in row.diagnostics {
      let position_text = if d.position > 0 {
        "，第\{d.position}字"
      } else {
        ""
      }
      buf.write_string(
        "第 \{row.row} 行 [\{d.severity.to_string()}] \{d.code}（规则 \{d.rule_id}，\{d.field}\{position_text}）：\{d.message}",
      )
      if d.suggestion.length() > 0 {
        buf.write_string("；建议规范写法：\{d.suggestion}")
      }
      buf.write_string("；依据：\{d.rule}\n")
    }
  }
  for d in report.batch_diagnostics {
    buf.write_string(
      "整批 [\{d.severity.to_string()}] \{d.code}（规则 \{d.rule_id}，\{d.field}）：\{d.message}；依据：\{d.rule}\n",
    )
  }
  buf.write_string(
    "汇总：共 \{report.total} 行，通过 \{report.passed} 行，警告 \{report.warning_rows} 行，错误 \{report.error_rows} 行，info 提示 \{report.info_count} 条\n",
  )
  buf.to_string()
}

///|
fn json_escape(text : String) -> String {
  let buf = StringBuilder()
  for c in text.to_array() {
    match c {
      '"' => buf.write_string("\\\"")
      '\\' => buf.write_string("\\\\")
      '\n' => buf.write_string("\\n")
      '\r' => buf.write_string("\\r")
      '\t' => buf.write_string("\\t")
      _ =>
        if c.to_int() < 0x20 {
          buf.write_string("\\u00")
          let hex = "0123456789abcdef".to_array()
          buf.write_string(hex[c.to_int() / 16].to_string())
          buf.write_string(hex[c.to_int() % 16].to_string())
        } else {
          buf.write_string(c.to_string())
        }
    }
  }
  buf.to_string()
}

///|
fn diagnostic_to_json(d : Diagnostic) -> String {
  let position_json = if d.position > 0 { "\{d.position}" } else { "null" }
  "{\"code\":\"\{d.code}\",\"rule_id\":\"\{d.rule_id}\",\"severity\":\"\{d.severity.to_string()}\",\"field\":\"\{d.field}\",\"original\":\"\{json_escape(d.original)}\",\"position\":\{position_json},\"message\":\"\{json_escape(d.message)}\",\"suggestion\":\"\{json_escape(d.suggestion)}\",\"rule\":\"\{json_escape(d.rule)}\"}"
}

///|
/// 机器可读 JSON 报告。字段顺序固定、输出确定性：
/// 同样的输入与规则集产生逐字节一致的报告，便于复核与 diff。
pub fn report_to_json(report : AuditReport) -> String {
  let buf = StringBuilder()
  buf.write_string("{\"tool\":\"rmb-uppercase\",\"version\":\"")
  buf.write_string(tool_version)
  buf.write_string("\",\"rule_profile\":\"")
  buf.write_string(rule_profile)
  buf.write_string("\",\"mode\":\"")
  buf.write_string(report.mode)
  buf.write_string(
    "\",\"fingerprint_algorithm\":\"SHA-256\",\"fingerprint\":\"",
  )
  buf.write_string(report.fingerprint)
  buf.write_string(
    "\",\"summary\":{\"total\":\{report.total},\"passed\":\{report.passed},\"warning_rows\":\{report.warning_rows},\"error_rows\":\{report.error_rows},\"info_count\":\{report.info_count}},\"rows\":[",
  )
  for i, row in report.rows {
    if i > 0 {
      buf.write_string(",")
    }
    buf.write_string(
      "{\"row\":\{row.row},\"status\":\"\{row.status}\",\"amount\":\"\{json_escape(row.amount)}\",\"uppercase\":\"\{json_escape(row.uppercase)}\",\"date_uppercase\":\"\{json_escape(row.date_uppercase)}\",\"diagnostics\":[",
    )
    for j, d in row.diagnostics {
      if j > 0 {
        buf.write_string(",")
      }
      buf.write_string(diagnostic_to_json(d))
    }
    buf.write_string("]}")
  }
  buf.write_string("],\"batch_diagnostics\":[")
  for j, d in report.batch_diagnostics {
    if j > 0 {
      buf.write_string(",")
    }
    buf.write_string(diagnostic_to_json(d))
  }
  buf.write_string("]}")
  buf.to_string()
}
