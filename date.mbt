///|
/// 票据出票日期大写：生成与合规校验。
///
/// 依据《支付结算办法》（银发〔1997〕393号）附一第四条第（六）项：
/// 票据的出票日期必须使用中文大写。为防止变造出票日期，
/// 月为壹、贰和壹拾的，日为壹至玖和壹拾、贰拾和叁拾的，
/// 应在其前加「零」；日为拾壹至拾玖的，应在其前加「壹」。
/// 如 1月15日 -> 零壹月壹拾伍日，10月20日 -> 零壹拾月零贰拾日。
/// 第（七）项：大写日期未按要求规范填写的，银行可予受理，
/// 但由此造成损失的由出票人自行承担——所以格式偏差是 warning，
/// 而不存在的日期（如 2月30日）是 error。

///|
/// 某月天数。year 为 0 表示未提供年份：
/// 此时 2月按 29 天处理（2月29日接受，2月30日拒绝），
/// 因为无年份时无法判定闰年，按「可能存在的日期」放行。
/// 提供年份时按真实日历校验闰年。
fn days_in_month(year : Int32, month : Int32) -> Int32 {
  match month {
    1 | 3 | 5 | 7 | 8 | 10 | 12 => 31
    4 | 6 | 9 | 11 => 30
    2 =>
      if year == 0 {
        29
      } else if year % 4 == 0 && (year % 100 != 0 || year % 400 == 0) {
        29
      } else {
        28
      }
    _ => 0
  }
}

///|
/// 校验月日是否为真实存在的日期。year 为 0 表示未提供年份。
fn valid_date(year : Int32, month : Int32, day : Int32) -> Bool {
  month >= 1 && month <= 12 && day >= 1 && day <= days_in_month(year, month)
}

///|
/// 月份大写（含防变造前缀）：壹、贰、壹拾前加「零」。
fn month_to_uppercase(month : Int32) -> String {
  match month {
    1 => "零壹"
    2 => "零贰"
    10 => "零壹拾"
    11 => "壹拾壹"
    12 => "壹拾贰"
    _ => digit_name(month)
  }
}

///|
/// 日期大写（含防变造前缀）：
/// 壹至玖、壹拾、贰拾、叁拾前加「零」；拾壹至拾玖前加「壹」。
fn day_to_uppercase(day : Int32) -> String {
  if day >= 1 && day <= 9 {
    "零" + digit_name(day)
  } else if day == 10 {
    "零壹拾"
  } else if day >= 11 && day <= 19 {
    "壹拾" + digit_name(day - 10)
  } else if day == 20 {
    "零贰拾"
  } else if day >= 21 && day <= 29 {
    "贰拾" + digit_name(day - 20)
  } else if day == 30 {
    "零叁拾"
  } else {
    "叁拾壹"
  }
}

///|
/// 生成出票日期大写，如 (10, 20) -> "零壹拾月零贰拾日"。
/// 未提供年份：2月29日接受，2月30日拒绝。
/// 月日不合法返回 Err(中文说明)。
pub fn date_to_uppercase(month : Int32, day : Int32) -> Result[String, String] {
  date_to_uppercase_in_year(0, month, day)
}

///|
/// 按年份生成出票日期大写，2月29日按该年是否闰年校验。
pub fn date_to_uppercase_in_year(
  year : Int32,
  month : Int32,
  day : Int32,
) -> Result[String, String] {
  if month < 1 || month > 12 {
    return Err("月份必须在 1 到 12 之间")
  }
  if !valid_date(year, month, day) {
    return Err("日期不存在：\{month}月\{day}日")
  }
  Ok(month_to_uppercase(month) + "月" + day_to_uppercase(day) + "日")
}

///|
/// 宽松解析月/日的大写数字（1..31），容忍缺少防变造前缀的写法，
/// 用于区分「日期不存在」与「日期存在但写法不规范」。
fn parse_cn_small_number(text : String) -> Int32 {
  let chars = text.to_array()
  if chars.length() == 0 {
    return -1
  }
  let mut value = 0
  let mut pending = -1
  let mut seen_ten = false
  for c in chars {
    if c == '零' {
      // 防变造前缀或占位，跳过
      continue
    }
    let d = uppercase_digit(c)
    if d >= 1L && d <= 9L {
      if pending >= 0 {
        return -1
      }
      pending = d.to_int()
    } else if c == '拾' {
      if seen_ten {
        return -1
      }
      seen_ten = true
      value = value + (if pending < 0 { 1 } else { pending }) * 10
      pending = -1
    } else {
      return -1
    }
  }
  if pending >= 0 {
    value = value + pending
  }
  if value == 0 {
    -1
  } else {
    value
  }
}

///|
/// 解析出票日期大写为（月，日）。只接受规范形式
/// （含防变造前缀）；写法不规范或日期不存在返回 Err。
/// 未提供年份：2月29日接受，2月30日拒绝。
pub fn parse_date_uppercase(text : String) -> Result[(Int32, Int32), String] {
  parse_date_uppercase_in_year(0, text)
}

///|
/// 按年份解析出票日期大写，2月29日按该年是否闰年校验。
pub fn parse_date_uppercase_in_year(
  year : Int32,
  text : String,
) -> Result[(Int32, Int32), String] {
  let trimmed = text.trim().to_owned()
  for month in 1..<=12 {
    for day in 1..<=days_in_month(year, month) {
      match date_to_uppercase_in_year(year, month, day) {
        Ok(canonical) if canonical == trimmed => return Ok((month, day))
        _ => ()
      }
    }
  }
  Err("出票日期大写不规范或日期不存在：\{text}")
}

///|
/// 审计票据上的出票日期大写文本。
/// 规范形式无诊断；日期存在但缺少防变造前缀等写法偏差
/// 给 warning（Strict 模式给 error），建议规范写法；
/// 日期不存在或无法解析给 error。
/// 未提供年份：2月29日接受，2月30日拒绝。
pub fn audit_date(
  text : String,
  mode~ : AuditMode = Strict,
) -> Array[Diagnostic] {
  audit_date_in_year(0, text, mode~)
}

///|
/// 按年份审计出票日期大写，2月29日按该年是否闰年校验。
pub fn audit_date_in_year(
  year : Int32,
  text : String,
  mode~ : AuditMode = Strict,
) -> Array[Diagnostic] {
  let diagnostics : Array[Diagnostic] = []
  let trimmed = text.trim().to_owned()
  match parse_date_uppercase_in_year(year, trimmed) {
    Ok(_) => return diagnostics
    Err(_) => ()
  }
  // 宽松解析，区分「不规范」与「不存在/无法解析」
  let chars = trimmed.to_array()
  let mut month_end = -1
  for i, c in chars {
    if c == '月' {
      month_end = i
      break
    }
  }
  let rule = "附一第四条第（六）项：出票日期必须大写，月为壹、贰、壹拾及日为壹至玖、壹拾、贰拾、叁拾前加「零」，日为拾壹至拾玖前加「壹」"
  if month_end < 0 || !trimmed.has_suffix("日") {
    let bad = first_disallowed_position(
      trimmed, "零壹贰叁肆伍陆柒捌玖拾月日",
    )
    diagnostics.push(
      diagnostic(
        "INVALID_DATE",
        "DATE-01",
        Error,
        "date_uppercase",
        text,
        "出票日期大写无法解析，须为「X月X日」大写形式",
        "",
        rule,
        position=if bad < 0 { -1 } else { leading_blank_count(text) + bad },
      ),
    )
    return diagnostics
  }
  let month = parse_cn_small_number(trimmed[:month_end].to_owned())
  let day = parse_cn_small_number(
    trimmed[month_end + 1:trimmed.length() - 1].to_owned(),
  )
  if month < 1 || month > 12 || day < 1 {
    let bad = first_disallowed_position(
      trimmed, "零壹贰叁肆伍陆柒捌玖拾月日",
    )
    diagnostics.push(
      diagnostic(
        "INVALID_DATE",
        "DATE-01",
        Error,
        "date_uppercase",
        text,
        "出票日期大写无法解析",
        "",
        rule,
        position=if bad < 0 { -1 } else { leading_blank_count(text) + bad },
      ),
    )
    // 反模式提示：月>12 而月日互换后合法，疑似月日互换（info，不判错）
    if month >= 13 &&
      month <= 31 &&
      day >= 1 &&
      day <= 12 &&
      valid_date(year, day, month) {
      let swapped = match date_to_uppercase_in_year(year, day, month) {
        Ok(value) => value
        Err(_) => ""
      }
      diagnostics.push(
        diagnostic(
          "SUSPECTED_MONTH_DAY_SWAP",
          "PAT-03",
          Info,
          "date_uppercase",
          text,
          "出票日期月为 \{month}、日为 \{day}，疑似月日互换；如互换应为 \{day}月\{month}日，请人工核对",
          swapped,
          "工具规则 PAT-03（非法规条文）：反模式初筛提示，不判错，需人工判断",
        ),
      )
    }
  } else if !valid_date(year, month, day) {
    diagnostics.push(
      diagnostic(
        "INVALID_DATE",
        "DATE-02",
        Error,
        "date_uppercase",
        text,
        "出票日期不存在：\{month}月\{day}日",
        "",
        "日历规则 DATE-02（非法规条文）：日期须为真实存在的日历日期",
      ),
    )
  } else {
    let suggestion = match date_to_uppercase_in_year(year, month, day) {
      Ok(value) => value
      Err(_) => ""
    }
    diagnostics.push(
      diagnostic(
        "DATE_FORMAT_NONCOMPLIANT",
        "DATE-01",
        if mode == Strict {
          Error
        } else {
          Warning
        },
        "date_uppercase",
        text,
        "出票日期大写未按防变造规则规范填写",
        suggestion,
        rule,
        position=leading_blank_count(text) +
          first_diff_position(trimmed, suggestion),
      ),
    )
  }
  diagnostics
}

///|
/// 审计一张票据：大小写金额 + 可选出票日期大写。
/// date_uppercase 为空字符串时不检查日期。
pub fn audit_ticket(
  amount : String,
  uppercase : String,
  date_uppercase~ : String = "",
  mode~ : AuditMode = Strict,
) -> Array[Diagnostic] {
  let diagnostics = audit_amount(amount, uppercase, mode~)
  if date_uppercase.trim().length() > 0 {
    for d in audit_date(date_uppercase, mode~) {
      diagnostics.push(d)
    }
  }
  diagnostics
}
