///|
/// 金额字符串的规范化与千分位格式化，与大写转换共用同一套校验规则：
/// 输入不合法时返回与 `to_uppercase` 相同的中文错误说明。

///|
/// 把金额规范化为固定两位小数的字符串。
/// 例如 "1" -> "1.00"，"1.5" -> "1.50"，"-0" -> "0.00"。
pub fn normalize(amount : String) -> Result[String, String] {
  match to_uppercase(amount) {
    Err(message) => Err(message)
    Ok(_) => {
      let chars = amount.to_array()
      let mut start = 0
      let mut negative = false
      if chars[0] == '-' {
        negative = true
        start = 1
      }
      let mut dot = -1
      for i = start; i < chars.length(); i = i + 1 {
        if chars[i] == '.' {
          dot = i
          break
        }
      }
      let int_end = if dot < 0 { chars.length() } else { dot }
      let buf = StringBuilder()
      let mut all_zero = true
      for i = start; i < int_end; i = i + 1 {
        if chars[i] != '0' {
          all_zero = false
        }
      }
      let fraction : Array[Char] = ['0', '0']
      if dot >= 0 {
        fraction[0] = chars[dot + 1]
        if dot + 2 < chars.length() {
          fraction[1] = chars[dot + 2]
        }
      }
      if fraction[0] != '0' || fraction[1] != '0' {
        all_zero = false
      }
      if negative && !all_zero {
        buf.write_string("-")
      }
      for i = start; i < int_end; i = i + 1 {
        buf.write_string(chars[i].to_string())
      }
      buf.write_string(".")
      buf.write_string(fraction[0].to_string())
      buf.write_string(fraction[1].to_string())
      Ok(buf.to_string())
    }
  }
}

///|
/// 把金额格式化为带千分位分隔符、固定两位小数的字符串，
/// 便于在票据和报表中与大写金额对照。
/// 例如 "1234567.8" -> "1,234,567.80"。
pub fn format_grouped(amount : String) -> Result[String, String] {
  match normalize(amount) {
    Err(message) => Err(message)
    Ok(normalized) => {
      let chars = normalized.to_array()
      let mut start = 0
      if chars[0] == '-' {
        start = 1
      }
      let dot = chars.length() - 3
      let int_length = dot - start
      let buf = StringBuilder()
      if start == 1 {
        buf.write_string("-")
      }
      for i = 0; i < int_length; i = i + 1 {
        if i > 0 && (int_length - i) % 3 == 0 {
          buf.write_string(",")
        }
        buf.write_string(chars[start + i].to_string())
      }
      buf.write_string(".")
      buf.write_string(chars[dot + 1].to_string())
      buf.write_string(chars[dot + 2].to_string())
      Ok(buf.to_string())
    }
  }
}
