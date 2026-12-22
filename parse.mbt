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
fn parse_integer_part(chars : Array[Char]) -> Result[Int64, String] {
  if chars.length() == 0 {
    return Err("大写金额缺少整数部分")
  }
  let mut total : Int64 = 0L
  let mut section : Int64 = 0L
  let mut pending : Int64 = -1L
  for c in chars {
    let d = uppercase_digit(c)
    if d >= 0L {
      if pending > 0L {
        return Err("大写金额数字顺序不合法")
      }
      pending = d
    } else if small_unit_value(c) > 0L {
      let unit = small_unit_value(c)
      let digit = if pending < 0L { 1L } else { pending }
      section = section + digit * unit
      pending = -1L
    } else if section_unit_value(c) > 0L {
      let unit = section_unit_value(c)
      if pending > 0L {
        section = section + pending
        pending = -1L
      }
      if section == 0L {
        return Err("大写金额节单位前缺少数字")
      }
      total = total + section * unit
      section = 0L
    } else {
      return Err("大写金额包含无法识别的字符")
    }
  }
  if pending > 0L {
    section = section + pending
  }
  Ok(total + section)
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
