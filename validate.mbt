///|
/// 金额合法性校验：表单输入时先校验、再转换，
/// 不必为了判断合法性而处理 Result。

///|
/// 判断十进制金额字符串是否合法（规则与 `to_uppercase` 相同）。
pub fn is_valid(amount : String) -> Bool {
  match to_uppercase(amount) {
    Ok(_) => true
    Err(_) => false
  }
}

///|
/// 判断中文大写金额是否能被 `parse_uppercase` 解析，
/// 用于核对票据大写金额填写是否规范。
pub fn is_valid_uppercase(upper : String) -> Bool {
  match parse_uppercase(upper) {
    Ok(_) => true
    Err(_) => false
  }
}
