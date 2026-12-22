///|
/// 命令行工具：
///   moon run cmd/main -- 1.05 1001   批量把金额转成中文大写
///   moon run cmd/main -- --help      查看用法
/// 不带参数时运行内置示例。
fn print_usage() -> Unit {
  println("用法：moon run cmd/main -- <金额> [金额...]")
  println(
    "      moon run cmd/main -- --csv <金额,金额,...>  CSV 批量输出",
  )
  println("示例：moon run cmd/main -- 1.05 1001 1234.56")
  println(
    "金额为十进制字符串，小数最多 2 位；不带参数时运行内置示例。",
  )
}

///|
fn convert(amount : String) -> Unit {
  match @rmb.to_uppercase(amount) {
    Ok(upper) =>
      match @rmb.format_grouped(amount) {
        Ok(grouped) => println("\{grouped} -> \{upper}")
        Err(_) => println("\{amount} -> \{upper}")
      }
    Err(message) => println("\{amount} -> 错误：\{message}")
  }
}

///|
fn main {
  let args = @env.args()
  // args[0] 是程序名，其余为用户参数
  let user_args : Array[String] = []
  for i = 1; i < args.length(); i = i + 1 {
    user_args.push(args[i])
  }
  if user_args.length() == 0 {
    for amount in ["1234.56", "1001", "100000001", "1.05", "0", "-12.34"] {
      convert(amount)
    }
  } else if user_args.length() == 1 &&
    (user_args[0] == "--help" || user_args[0] == "-h") {
    print_usage()
  } else if user_args.length() >= 2 && user_args[0] == "--csv" {
    // CSV 批量模式：输入逗号分隔的金额，输出「金额,千分位,大写」，
    // 非法金额输出「金额,,错误信息」，方便导入表格核对。
    println("amount,grouped,uppercase")
    for part in user_args[1].split(",") {
      let amount = part.trim().to_owned()
      match @rmb.to_uppercase(amount) {
        Ok(upper) =>
          match @rmb.format_grouped(amount) {
            Ok(grouped) => println("\{amount},\"\{grouped}\",\{upper}")
            Err(_) => println("\{amount},,\{upper}")
          }
        Err(message) => println("\{amount},,错误：\{message}")
      }
    }
  } else {
    for amount in user_args {
      convert(amount)
    }
  }
}
