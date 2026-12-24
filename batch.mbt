///|
/// 批量转换：一次处理一组金额，逐项返回结果，
/// 单项失败不影响其他项，便于导入票据清单时定位坏数据。

///|
/// 批量把金额转成中文大写，返回与输入等长的结果数组。
pub fn to_uppercase_batch(
  amounts : Array[String],
) -> Array[Result[String, String]] {
  let results : Array[Result[String, String]] = []
  for amount in amounts {
    results.push(to_uppercase(amount))
  }
  results
}

///|
/// 批量校验并汇总：返回（合法个数，第一个非法金额及其错误说明）。
/// 全部合法时第二项为 None。
pub fn validate_batch(amounts : Array[String]) -> (Int32, (String, String)?) {
  let mut valid_count = 0
  let mut first_error : (String, String)? = None
  for amount in amounts {
    match parse_amount(amount) {
      Ok(_) => valid_count = valid_count + 1
      Err(message) =>
        if first_error is None {
          first_error = Some((amount, message))
        }
    }
  }
  (valid_count, first_error)
}
