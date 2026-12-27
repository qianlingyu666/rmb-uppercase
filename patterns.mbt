///|
/// 反模式检测：抓「看似合法实则可疑」的写法，
/// 只报 info 级别初筛提示，绝不判错、不影响
/// 通过/警告/错误汇总口径与退出码，需人工判断。
/// PAT-01..04 均为工具规则，非法规条文：
/// - PAT-01 重复行：批量中金额+大写（+日期）完全相同
/// - PAT-02 整百金额异常集中：疑似批量凑整/截断
/// - PAT-03 单位错位嫌疑：大小写恰好相差 10/100/1000 倍
/// - PAT-04 月日互换嫌疑：出票日期疑似月日互换（在 date.mbt）
/// 刻意不报的情形：单行金额为整元/整百（正常业务常见）、
/// 大写截断到整元与小写不一致（已被 AMOUNT_MISMATCH 覆盖，
/// 不重复报）、月日都在 1..12 的日期（无法区分是否互换）。

///|
/// 大小写恰好相差 10/100/1000 倍时返回倍数，否则返回 0。
/// 按分整数精确计算；任一为零或符号不同不判断。
fn unit_shift_factor(amount_cents : Int64, uppercase_cents : Int64) -> Int64 {
  if amount_cents == 0L || uppercase_cents == 0L {
    return 0L
  }
  if (amount_cents < 0L) != (uppercase_cents < 0L) {
    return 0L
  }
  let a = if amount_cents < 0L { -amount_cents } else { amount_cents }
  let b = if uppercase_cents < 0L { -uppercase_cents } else { uppercase_cents }
  for factor in [10L, 100L, 1000L] {
    if a * factor == b || b * factor == a {
      return factor
    }
  }
  0L
}

///|
/// 单位错位嫌疑提示（PAT-03，info）。
/// 只在大小写已不一致时作为附加提示调用。
fn suspected_unit_shift(
  amount_cents : Int64,
  uppercase_cents : Int64,
  uppercase : String,
) -> Diagnostic? {
  let factor = unit_shift_factor(amount_cents, uppercase_cents)
  if factor == 0L {
    return None
  }
  let a = if amount_cents < 0L { -amount_cents } else { amount_cents }
  let b = if uppercase_cents < 0L { -uppercase_cents } else { uppercase_cents }
  let direction = if b > a {
    "大写金额约为小写的 \{factor} 倍"
  } else {
    "小写金额约为大写的 \{factor} 倍"
  }
  Some(
    diagnostic(
      "SUSPECTED_UNIT_SHIFT",
      "PAT-03",
      Info,
      "uppercase_amount",
      uppercase,
      "疑似单位错位：\{direction}，拾/佰/仟错位时常见此特征，请人工核对",
      "",
      "工具规则 PAT-03（非法规条文）：反模式初筛提示，不判错，需人工判断",
    ),
  )
}

///|
/// 批量反模式检测（PAT-01 重复行、PAT-02 整百集中）。
/// 重复行提示直接追加到对应行的 diagnostics（info，
/// 不改变行状态）；整百集中为整批一条诊断，
/// 通过返回值交给报告的 batch_diagnostics。
/// PAT-02 阈值（保守）：可解析的非零金额行不少于 10 行，
/// 其中整百元（分位为整百）不少于 8 行且占比不低于 80%。
/// 定额收费等正常批次也可能触发，故只作 info 提示。
fn apply_batch_patterns(rows : Array[RowAudit]) -> Array[Diagnostic] {
  let batch_diagnostics : Array[Diagnostic] = []
  // PAT-01 重复行
  let seen_keys : Array[String] = []
  let seen_rows : Array[Int32] = []
  for row in rows {
    if row.amount.length() == 0 || row.uppercase.length() == 0 {
      continue
    }
    let key = row.amount +
      "\u{1}" +
      row.uppercase +
      "\u{1}" +
      row.date_uppercase
    let mut first_row = -1
    for i, seen in seen_keys {
      if seen == key {
        first_row = seen_rows[i]
        break
      }
    }
    if first_row >= 0 {
      let suffix = if row.date_uppercase.length() > 0 {
        "," + row.date_uppercase
      } else {
        ""
      }
      let original = row.amount + "," + row.uppercase + suffix
      row.diagnostics.push(
        diagnostic(
          "DUPLICATE_ROW",
          "PAT-01",
          Info,
          "csv",
          original,
          "与第 \{first_row} 行内容相同，如为重复录入请核对",
          "",
          "工具规则 PAT-01（非法规条文）：反模式初筛提示，不判错，需人工判断",
        ),
      )
    } else {
      seen_keys.push(key)
      seen_rows.push(row.row)
    }
  }
  // PAT-02 整百金额异常集中
  let mut valid = 0
  let mut round_hundred = 0
  for row in rows {
    match amount_to_cents(row.amount) {
      Ok(cents) if cents != 0L => {
        valid = valid + 1
        if cents % 10000L == 0L {
          round_hundred = round_hundred + 1
        }
      }
      _ => ()
    }
  }
  if valid >= 10 && round_hundred >= 8 && round_hundred * 5 >= valid * 4 {
    batch_diagnostics.push(
      diagnostic(
        "ROUND_AMOUNT_CONCENTRATION",
        "PAT-02",
        Info,
        "csv",
        "",
        "本批 \{valid} 行可解析金额中 \{round_hundred} 行为整百元（占比 \{round_hundred * 100 / valid}%），如为批量凑整或截断请抽查；定额收费等正常批次可忽略",
        "",
        "工具规则 PAT-02（非法规条文）：反模式初筛提示，不判错，需人工判断",
      ),
    )
  }
  batch_diagnostics
}

///|
/// 统计全部 info 诊断条数（逐行 + 整批），
/// 单独计数，不并入通过/警告/错误行汇总。
fn count_info(
  rows : Array[RowAudit],
  batch_diagnostics : Array[Diagnostic],
) -> Int32 {
  let mut count = 0
  for row in rows {
    for d in row.diagnostics {
      if d.severity == Info {
        count = count + 1
      }
    }
  }
  for d in batch_diagnostics {
    if d.severity == Info {
      count = count + 1
    }
  }
  count
}
