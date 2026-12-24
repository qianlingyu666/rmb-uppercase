///|
/// 人民币金额中文大写转换。
///
/// 输入是十进制字符串（不用浮点数，避免 0.1 这类二进制误差），
/// 输出按票据填写习惯的中文大写金额，例如：
///   "1234.56" -> "壹仟贰佰叁拾肆元伍角陆分"
///   "1001"    -> "壹仟零壹元整"
///   "1.05"    -> "壹元零伍分"
///
/// 本库固定采用以下约定（大写金额存在可选写法，库必须只输出一种）：
/// - 角、分都为零时以「整」结尾；只有角没有分时写「X角整」；
///   角为零、分不为零时写「零X分」；有分时不写「整」。
/// - 连续的零只读一个「零」；万、亿节整节为零时不读节单位，
///   但节与节之间需要时补一个「零」（如 100000001 -> 壹亿零壹元整）。
/// - 10 读「壹拾」，不省略「壹」。
/// - 负数以「负」开头；负零按零处理。
/// - 整数部分最多 12 位（到千亿位）；小数最多 2 位（角、分），
///   超出直接报错，不做隐式四舍五入。
/// - 拒绝千分位逗号、科学计数法、空格、加号和多余的前导零。

///|
fn digit_name(d : Int32) -> String {
  match d {
    0 => "零"
    1 => "壹"
    2 => "贰"
    3 => "叁"
    4 => "肆"
    5 => "伍"
    6 => "陆"
    7 => "柒"
    8 => "捌"
    _ => "玖"
  }
}

///|
fn small_unit(pos : Int32) -> String {
  match pos {
    1 => "拾"
    2 => "佰"
    3 => "仟"
    _ => ""
  }
}

///|
fn section_unit(s : Int32) -> String {
  match s {
    1 => "万"
    2 => "亿"
    _ => ""
  }
}

///|
fn is_digit(c : Char) -> Bool {
  c >= '0' && c <= '9'
}

///|
fn digit_value(c : Char) -> Int32 {
  c.to_int() - '0'.to_int()
}

///|
/// 把一个四位节（0..9999）转成大写，不含节单位。
/// 节内连续零合并，节尾的零不读；整节为零返回空字符串。
fn section_to_uppercase(section : Int32) -> String {
  let buf = StringBuilder()
  let mut pending_zero = false
  let mut started = false
  // 从千位到个位
  for pos = 3; pos >= 0; pos = pos - 1 {
    let mut divisor = 1
    for _ in 0..<pos {
      divisor = divisor * 10
    }
    let d = section / divisor % 10
    if d == 0 {
      if started {
        pending_zero = true
      }
    } else {
      if pending_zero {
        buf.write_string(digit_name(0))
        pending_zero = false
      }
      buf.write_string(digit_name(d))
      buf.write_string(small_unit(pos))
      started = true
    }
  }
  buf.to_string()
}

///|
/// 把整数部分（已校验的数字数组，最高位在前）转成大写，不含「元」。
fn integer_to_uppercase(digits : Array[Int32]) -> String {
  // 去掉前导零
  let mut start = 0
  while start < digits.length() - 1 && digits[start] == 0 {
    start = start + 1
  }
  let trimmed = digits[start:]
  if trimmed.length() == 1 && trimmed[0] == 0 {
    return digit_name(0)
  }
  // 按四位一节切分，sections[0] 是个位节
  let section_count = (trimmed.length() + 3) / 4
  let sections : Array[Int32] = Array::make(section_count, 0)
  for i, d in trimmed {
    let from_right = trimmed.length() - 1 - i
    let section_index = from_right / 4
    let pos_in_section = from_right % 4
    let mut place = 1
    for _ in 0..<pos_in_section {
      place = place * 10
    }
    sections[section_index] = sections[section_index] + d * place
  }
  let buf = StringBuilder()
  let mut need_zero_between = false
  for s = section_count - 1; s >= 0; s = s - 1 {
    let section = sections[s]
    if section == 0 {
      // 整节为零：不读节单位；若低位还有非零节，之后补一个零
      if s > 0 {
        need_zero_between = true
      }
    } else {
      if need_zero_between {
        buf.write_string(digit_name(0))
        need_zero_between = false
      } else if s < section_count - 1 && section < 1000 {
        // 高节之后本节千位为零，需要补零，如 10001 -> 壹万零壹
        buf.write_string(digit_name(0))
      }
      buf.write_string(section_to_uppercase(section))
      buf.write_string(section_unit(s))
    }
  }
  buf.to_string()
}

///|
/// 把人民币金额字符串转成中文大写。
///
/// 成功返回 Ok(大写金额)，输入不合法返回 Err(中文错误说明)。

///|
/// 转换选项。默认与 `to_uppercase` 相同。
#derive(Debug, Eq)
pub struct Options {
  /// 角、分都为零（或只有角）时是否以「整」结尾，默认 true。
  /// 有些内部系统不写「整」，可设为 false 省略。
  write_zheng : Bool
}

///|
pub fn Options::default() -> Options {
  { write_zheng: true, }
}

///|
pub fn Options::new(write_zheng~ : Bool = true) -> Options {
  { write_zheng, }
}

///|
pub fn to_uppercase(amount : String) -> Result[String, String] {
  to_uppercase_with_options(amount, Options::default())
}

///|
/// 带选项的转换，规则与 `to_uppercase` 相同，仅「整」的写法可调。
pub fn to_uppercase_with_options(
  amount : String,
  options : Options,
) -> Result[String, String] {
  let parsed = match parse_amount(amount) {
    Ok(value) => value
    Err(message) => return Err(message)
  }
  let buf = StringBuilder()
  if parsed.is_negative() {
    buf.write_string("负")
  }
  buf.write_string(integer_to_uppercase(parsed.integer_digits))
  buf.write_string("元")
  if parsed.jiao == 0 && parsed.fen == 0 {
    if options.write_zheng {
      buf.write_string("整")
    }
  } else if parsed.fen == 0 {
    buf.write_string(digit_name(parsed.jiao))
    buf.write_string("角")
    if options.write_zheng {
      buf.write_string("整")
    }
  } else if parsed.jiao == 0 {
    buf.write_string("零")
    buf.write_string(digit_name(parsed.fen))
    buf.write_string("分")
  } else {
    buf.write_string(digit_name(parsed.jiao))
    buf.write_string("角")
    buf.write_string(digit_name(parsed.fen))
    buf.write_string("分")
  }
  Ok(buf.to_string())
}
