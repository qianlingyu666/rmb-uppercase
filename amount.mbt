///|
/// 十进制金额字符串的单一解析入口。
///
/// 转换（`to_uppercase_with_options`）、规范化（`normalize`）、
/// 合法性校验（`is_valid` / `validate_batch`）与审计换算
/// （`amount_to_cents`）都经 `parse_amount` 解析一次，
/// 不再各自重扫字符串、重复判定负零。校验规则与错误说明
/// 只在这里维护一份，行为与重构前逐字一致。
priv struct ParsedAmount {
  /// 是否带负号（负零也为 true，是否按负数处理看 `is_negative`）。
  negative : Bool
  /// 整数部分数字，最高位在前；无多余前导零，最多 12 位。
  integer_digits : Array[Int32]
  /// 角位数字 0..9。
  jiao : Int32
  /// 分位数字 0..9。
  fen : Int32
}

///|
/// 金额是否为零（整数、角、分全为零）。
fn ParsedAmount::is_zero(self : ParsedAmount) -> Bool {
  self.integer_digits.all(fn(d) { d == 0 }) && self.jiao == 0 && self.fen == 0
}

///|
/// 是否按负数处理：带负号且非零。负零按零处理，不带「负」/负号。
fn ParsedAmount::is_negative(self : ParsedAmount) -> Bool {
  self.negative && !self.is_zero()
}

///|
/// 解析并校验十进制金额字符串。
/// 拒绝千分位逗号、科学计数法、空格、加号、多余前导零与
/// 超过 2 位小数（不做隐式四舍五入）；整数最多 12 位。
fn parse_amount(amount : String) -> Result[ParsedAmount, String] {
  let chars = amount.to_array()
  if chars.length() == 0 {
    return Err("金额不能为空")
  }
  let mut index = 0
  let mut negative = false
  if chars[0] == '-' {
    negative = true
    index = 1
    if chars.length() == 1 {
      return Err("负号后面没有数字")
    }
  }
  // 整数部分
  let integer_digits : Array[Int32] = []
  while index < chars.length() && is_digit(chars[index]) {
    integer_digits.push(digit_value(chars[index]))
    index = index + 1
  }
  if integer_digits.length() == 0 {
    return Err("整数部分缺少数字")
  }
  if integer_digits.length() > 1 && integer_digits[0] == 0 {
    return Err("整数部分不能有多余的前导零")
  }
  if integer_digits.length() > 12 {
    return Err("金额过大，整数部分最多 12 位（千亿位）")
  }
  // 小数部分
  let mut jiao = 0
  let mut fen = 0
  if index < chars.length() {
    if chars[index] != '.' {
      return Err("金额中包含非法字符")
    }
    index = index + 1
    let fraction_start = index
    while index < chars.length() && is_digit(chars[index]) {
      index = index + 1
    }
    let fraction_length = index - fraction_start
    if fraction_length == 0 {
      return Err("小数点后面缺少数字")
    }
    if fraction_length > 2 {
      return Err("小数最多 2 位（角、分），不做四舍五入")
    }
    jiao = digit_value(chars[fraction_start])
    if fraction_length == 2 {
      fen = digit_value(chars[fraction_start + 1])
    }
  }
  if index != chars.length() {
    return Err("金额中包含非法字符")
  }
  Ok({ negative, integer_digits, jiao, fen, })
}
