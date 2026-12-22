///|
/// 中文大写金额反向解析：把本库输出的大写金额转回十进制字符串，
/// 用于票据大写与小写金额的核对。
/// 例如 "壹仟贰佰叁拾肆元伍角陆分" -> "1234.56"，
/// "壹元整" -> "1"，"壹元伍角整" -> "1.50"。

///|
fn uppercase_digit(c : Char) -> Int64 {
  match c {
    '零' => 0L
    '壹' => 1L
    '贰' => 2L
    '叁' => 3L
    '肆' => 4L
    '伍' => 5L
    '陆' => 6L
    '柒' => 7L
    '捌' => 8L
    '玖' => 9L
    _ => -1L
  }
}

///|
fn small_unit_value(c : Char) -> Int64 {
  match c {
    '拾' => 10L
    '佰' => 100L
    '仟' => 1000L
    _ => 0L
  }
}

///|
fn section_unit_value(c : Char) -> Int64 {
  match c {
    '万' => 10000L
    '亿' => 100000000L
    _ => 0L
  }
}

///|
/// 解析「元」之前的整数部分大写。
/// 严格校验：节单位（亿、万）只能按从大到小各出现一次，
/// 节内小单位（仟、佰、拾）必须从大到小且前面有非零数字，
/// 连续零、裸单位、超上限（12 位）都报错。
fn parse_integer_part(chars : Array[Char]) -> Result[Int64, String] {
  if chars.length() == 0 {
    return Err("大写金额缺少整数部分")
  }
  if chars.length() == 1 && chars[0] == '零' {
    return Ok(0L)
  }
  let mut total : Int64 = 0L
  let mut section : Int64 = 0L
  let mut pending : Int64 = -1L
  let mut last_section_unit : Int64 = 10000000000L
  let mut last_small_unit : Int64 = 10000L
  let mut prev_was_zero = false
  let mut seen_content = false
  for c in chars {
    let d = uppercase_digit(c)
    if d >= 0L {
      if d == 0L {
        if !seen_content || prev_was_zero || pending >= 0L {
          return Err("大写金额零的写法不合法")
        }
        pending = 0L
        prev_was_zero = true
      } else {
        if pending > 0L {
          return Err("大写金额数字顺序不合法")
        }
        pending = d
        prev_was_zero = false
        seen_content = true
      }
    } else if small_unit_value(c) > 0L {
      let unit = small_unit_value(c)
      if pending <= 0L {
        return Err("大写金额小单位前缺少非零数字")
      }
      if unit >= last_small_unit {
        return Err("大写金额小单位顺序不合法")
      }
      section = section + pending * unit
      pending = -1L
      last_small_unit = unit
      prev_was_zero = false
      seen_content = true
    } else if section_unit_value(c) > 0L {
      let unit = section_unit_value(c)
      if unit >= last_section_unit {
        return Err("大写金额节单位重复或顺序不合法")
      }
      if prev_was_zero {
        return Err("大写金额零的写法不合法")
      }
      if pending > 0L {
        section = section + pending
        pending = -1L
      }
      if section == 0L {
        return Err("大写金额节单位前缺少数字")
      }
      total = total + section * unit
      section = 0L
      last_section_unit = unit
      last_small_unit = 10000L
      prev_was_zero = false
      seen_content = true
    } else {
      return Err("大写金额包含无法识别的字符")
    }
  }
  if prev_was_zero {
    return Err("大写金额零的写法不合法")
  }
  if pending > 0L {
    section = section + pending
  }
  let value = total + section
  if value > 999999999999L {
    return Err("大写金额过大，整数部分最多 12 位（千亿位）")
  }
  Ok(value)
}

///|
/// 把中文大写金额解析回十进制字符串。
/// 角、分都为零时只返回整数部分；否则返回两位小数。
pub fn parse_uppercase(upper : String) -> Result[String, String] {
  let chars = upper.to_array()
  if chars.length() == 0 {
    return Err("大写金额不能为空")
  }
  let mut start = 0
  let mut negative = false
  if chars[0] == '负' {
    negative = true
    start = 1
  }
  let mut yuan_index = -1
  for i = start; i < chars.length(); i = i + 1 {
    if chars[i] == '元' {
      yuan_index = i
      break
    }
  }
  if yuan_index < 0 {
    return Err("大写金额缺少「元」")
  }
  let integer_part : Array[Char] = []
  for i = start; i < yuan_index; i = i + 1 {
    integer_part.push(chars[i])
  }
  let integer = match parse_integer_part(integer_part) {
    Ok(value) => value
    Err(message) => return Err(message)
  }
  let rest : Array[Char] = []
  for i = yuan_index + 1; i < chars.length(); i = i + 1 {
    rest.push(chars[i])
  }
  let mut jiao : Int64 = 0L
  let mut fen : Int64 = 0L
  if rest.length() == 1 && rest[0] == '整' {
    // 壹元整
  } else if rest.length() == 0 {
    // 壹元（省略整的写法）
  } else if rest.length() == 3 && rest[1] == '角' && rest[2] == '整' {
    jiao = uppercase_digit(rest[0])
    if jiao <= 0L {
      return Err("角位数字不合法")
    }
  } else if rest.length() == 2 && rest[1] == '角' {
    jiao = uppercase_digit(rest[0])
    if jiao <= 0L {
      return Err("角位数字不合法")
    }
  } else if rest.length() == 3 && rest[0] == '零' && rest[2] == '分' {
    fen = uppercase_digit(rest[1])
    if fen <= 0L {
      return Err("分位数字不合法")
    }
  } else if rest.length() == 4 && rest[1] == '角' && rest[3] == '分' {
    jiao = uppercase_digit(rest[0])
    fen = uppercase_digit(rest[2])
    if jiao <= 0L || fen <= 0L {
      return Err("角分数字不合法")
    }
  } else {
    return Err("大写金额角分部分不合法")
  }
  let is_zero = integer == 0L && jiao == 0L && fen == 0L
  let sign = if negative && !is_zero { "-" } else { "" }
  if jiao == 0L && fen == 0L {
    Ok("\{sign}\{integer}")
  } else {
    Ok("\{sign}\{integer}.\{jiao}\{fen}")
  }
}
