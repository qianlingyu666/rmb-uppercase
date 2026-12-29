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
/// 解析按 RFC 4180 常用子集：接受 UTF-8 BOM 头、CRLF/LF 换行；
/// 双引号包裹的字段可含逗号与换行（多行字段按起始行号计），
/// 字段内双引号用两个双引号转义（""）；未加引号字段两端空白裁剪，
/// 引号内内容原样保留。引号未闭合、字段内出现未转义引号等
/// 结构错误逐行诊断（CSV-02），不静默错解析。
/// 空行跳过但行号按原始行号计；坏行只产生本行诊断，
/// 不影响其他行（失败隔离）。

///|
/// 工具版本，写入 JSON 报告。
pub let tool_version : String = "0.3.0"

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
/// 整批审计报告。passed/warning_rows/error_rows 按行互斥计数；
/// total 为数据行数，正常情况下三者之和等于 total。
/// 例外：文件级错误（空文件/表头缺列）时无数据行，total=0，
/// rows 含一条合成 error 行（row=0 或表头行号），error_rows=1，
/// 此时 passed+warning_rows+error_rows = total+1。消费者遍历
/// rows 时不要假设 rows.length() == total，先看 row 是否为 0。
/// batch_diagnostics 为整批层面的诊断（如 PAT-02 整百集中，
/// info 初筛提示）；info_count 为全部 info 诊断条数
/// （逐行 + 整批，含合法变体与反模式提示），单独计数，
/// 不并入通过/警告/错误行汇总，也不影响退出码；
/// mode 为审计模式标识（strict/compat）；
/// fingerprint 为跨字段校验指纹（SHA-256，见 fingerprint.mbt），
/// 对算法版本 + 工具版本 + 规则集 + 审计模式 + 输入 CSV 原文
/// 计算，用于对账留痕与二次抽检时核对报告与输入是否对应；
/// fingerprint_version 为指纹算法版本（与工具版本分开演进）；
/// 完整留痕键为「指纹 + 工具版本 + rule_profile」并另记
/// fingerprint_version。它不是数字签名，不证明来源身份。
#derive(Debug)
pub struct AuditReport {
  mode : String
  fingerprint : String
  fingerprint_version : Int32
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
/// 一条 CSV 记录：line 为记录起始的原始行号（多行引号字段
/// 按起始行计），error 非空表示结构错误（如引号未闭合）。
priv struct CsvRecord {
  line : Int32
  fields : Array[String]
  raw : String
  error : String
}

///|
/// CSV 解析（RFC 4180 常用子集）：BOM、CRLF/LF、引号字段
/// （可含逗号/换行、"" 转义）。空行也返回记录，由调用方跳过，
/// 以便原始行号不丢失。
fn parse_csv(content : String) -> Array[CsvRecord] {
  let mut text = content
  if text.has_prefix("\u{feff}") {
    text = text[1:].to_owned()
  }
  let chars = text.to_array()
  let records : Array[CsvRecord] = []
  let mut fields : Array[String] = []
  let mut field = StringBuilder()
  let mut raw = StringBuilder()
  let mut field_quoted = false
  let mut after_quote = false
  let mut in_quotes = false
  let mut record_error = ""
  let mut line_no = 1
  let mut record_line = 1
  let mut i = 0
  while i < chars.length() {
    let c = chars[i]
    if in_quotes {
      raw.write_string(c.to_string())
      if c == '"' {
        if i + 1 < chars.length() && chars[i + 1] == '"' {
          raw.write_string("\"")
          field.write_string("\"")
          i = i + 2
          continue
        }
        in_quotes = false
        after_quote = true
      } else {
        if c == '\n' {
          line_no = line_no + 1
        }
        field.write_string(c.to_string())
      }
      i = i + 1
      continue
    }
    match c {
      '"' =>
        if field.to_string().trim().length() == 0 && !field_quoted {
          // 字段起始引号：丢弃引号前的空白，进入引号字段
          field = StringBuilder()
          field_quoted = true
          in_quotes = true
          raw.write_string("\"")
        } else {
          if record_error.length() == 0 {
            record_error = "字段内出现未转义的双引号"
          }
          raw.write_string("\"")
          field.write_string("\"")
        }
      ',' => {
        raw.write_string(",")
        fields.push(
          if field_quoted {
            field.to_string()
          } else {
            field.to_string().trim().to_owned()
          },
        )
        field = StringBuilder()
        field_quoted = false
        after_quote = false
      }
      '\n' | '\r' => {
        if c == '\r' && i + 1 < chars.length() && chars[i + 1] == '\n' {
          i = i + 1
        }
        fields.push(
          if field_quoted {
            field.to_string()
          } else {
            field.to_string().trim().to_owned()
          },
        )
        records.push({
          line: record_line,
          fields,
          raw: raw.to_string(),
          error: record_error,
        })
        fields = []
        field = StringBuilder()
        raw = StringBuilder()
        field_quoted = false
        after_quote = false
        record_error = ""
        line_no = line_no + 1
        record_line = line_no
      }
      _ => {
        raw.write_string(c.to_string())
        if after_quote && c != ' ' && c != '\t' {
          // 闭引号后只允许空格/Tab 后跟逗号或换行；其他尾随字符
          // 是结构错误，不得静默并入字段（否则 "10"0 会拼成 100
          // 静默通过）。逗号/换行走上面分支，不会到这里。
          if record_error.length() == 0 {
            record_error = "引号闭合后出现尾随字符"
          }
        } else if !after_quote {
          field.write_string(c.to_string())
        }
      }
    }
    i = i + 1
  }
  if in_quotes && record_error.length() == 0 {
    record_error = "引号未闭合"
  }
  // 文件末尾无换行的最后一条记录
  if raw.to_string().length() > 0 || fields.length() > 0 {
    fields.push(
      if field_quoted {
        field.to_string()
      } else {
        field.to_string().trim().to_owned()
      },
    )
    records.push({
      line: record_line,
      fields,
      raw: raw.to_string(),
      error: record_error,
    })
  }
  records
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
  let records = parse_csv(content)
  // 找表头（第一条非空记录）
  let mut header_index = -1
  for i, record in records {
    if record.raw.trim().length() > 0 {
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
      fingerprint_version,
      rows,
      batch_diagnostics: [],
      info_count: 0,
      total: 0,
      passed: 0,
      warning_rows: 0,
      error_rows: 1,
    }
  }
  let header = records[header_index].fields
  let amount_col = column_index(header, ["amount", "金额", "小写金额"])
  let uppercase_col = column_index(header, ["uppercase", "大写金额"])
  let date_col = column_index(header, ["date", "出票日期", "日期大写"])
  if amount_col < 0 || uppercase_col < 0 {
    rows.push({
      row: records[header_index].line,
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
          records[header_index].raw,
          "CSV 表头缺少 amount 或 uppercase 列",
          "amount,uppercase,date",
          "工具规则 CSV-01（非法规条文）：CSV 首行须为表头 amount,uppercase[,date]",
        ),
      ],
    })
    return {
      mode: mode.to_string(),
      fingerprint: audit_fingerprint(content, mode~),
      fingerprint_version,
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
  for i = header_index + 1; i < records.length(); i = i + 1 {
    let record = records[i]
    let line = record.raw
    if line.trim().length() == 0 {
      continue
    }
    total = total + 1
    let fields = record.fields
    let diagnostics : Array[Diagnostic] = []
    let mut amount = ""
    let mut uppercase = ""
    let mut date_uppercase = ""
    if record.error.length() > 0 {
      diagnostics.push(
        diagnostic(
          "CSV_ROW_FORMAT",
          "CSV-02",
          Error,
          "csv",
          line,
          "CSV 结构错误：\{record.error}",
          "",
          "工具规则 CSV-02（非法规条文）：引号字段须闭合，字段内双引号用 \"\" 转义，闭引号后不得有尾随字符",
        ),
      )
    } else if fields.length() != header.length() {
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
      row: record.line,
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
    fingerprint_version,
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
/// CLI 退出码契约：有 error 行返回 1；无 error 时返回 0，
/// 除非 `fail_on_warning=true` 且有 warning 行，此时也返回 1
/// （供流水线把 warning 当失败门禁）。info 提示永远不影响
/// 退出码。本函数只决定退出码，不改变报告的汇总计数与
/// 诊断 severity；参数/文件错误由 CLI 返回 2，不经此函数。
pub fn AuditReport::exit_code(
  self : AuditReport,
  fail_on_warning~ : Bool = false,
) -> Int32 {
  if self.error_rows > 0 {
    1
  } else if fail_on_warning && self.warning_rows > 0 {
    1
  } else {
    0
  }
}

///|
/// 人类可读的审计报告：逐行诊断 + 汇总。
pub fn report_to_text(report : AuditReport) -> String {
  let buf = StringBuilder()
  buf.write_string(
    "票据金额与出票日期批量审计报告（规则集 \{rule_profile}，模式 \{report.mode}，工具版本 \{tool_version}）\n",
  )
  buf.write_string(
    "校验指纹（SHA-256，算法版本 \{report.fingerprint_version}）：\{report.fingerprint}\n",
  )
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
  let legacy_json = if d.legacy_rule_id.length() > 0 {
    "\"" + d.legacy_rule_id + "\""
  } else {
    "null"
  }
  "{\"code\":\"\{d.code}\",\"rule_id\":\"\{d.rule_id}\",\"legacy_rule_id\":\{legacy_json},\"severity\":\"\{d.severity.to_string()}\",\"field\":\"\{d.field}\",\"original\":\"\{json_escape(d.original)}\",\"position\":\{position_json},\"message\":\"\{json_escape(d.message)}\",\"suggestion\":\"\{json_escape(d.suggestion)}\",\"rule\":\"\{json_escape(d.rule)}\"}"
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
    "\",\"fingerprint_algorithm\":\"SHA-256\",\"fingerprint_version\":\{report.fingerprint_version},\"fingerprint\":\"",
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
