///|
/// 命令行工具：
///   moon run cmd/main -- --audit-file examples/tickets.csv
///     批量审计票据 CSV 文件（UTF-8），输出逐行诊断与汇总；
///     有 error 行时退出码为 1，全部通过（warning 不算失败）为 0；
///     文件不存在/编码错误退出码为 2。
///   moon run cmd/main -- --audit "<CSV文本>" [--json] [--compat]
///     直接审计 CSV 文本（--audit-file 同样支持 --json/--compat）
///   moon run cmd/main -- 1.05 1001   批量把金额转成中文大写
///   moon run cmd/main -- --help      查看用法（任意位置可用）
/// 不带参数时运行内置示例。
fn print_usage() -> Unit {
  println("票据金额与出票日期批量合规审计工具")
  println("用法：")
  println(
    "  moon run cmd/main -- --audit-file examples/tickets.csv [--json] [--compat]",
  )
  println(
    "      批量审计 CSV 文件（UTF-8，表头 amount,uppercase[,date]），逐行诊断带原始行号；",
  )
  println(
    "      文件不存在或编码不是 UTF-8 时报错，退出码 2。",
  )
  println(
    "  moon run cmd/main -- --audit \"<CSV文本>\" [--json] [--compat]  直接审计 CSV 文本",
  )
  println(
    "      有 error 行退出码 1，全部通过退出码 0（warning 不算失败）。",
  )
  println(
    "      --json 输出机器可读 JSON 报告；--compat 接受法规允许的合法变体。",
  )
  println("  moon run cmd/main -- <金额> [金额...]   金额转中文大写")
  println(
    "  moon run cmd/main -- --csv <金额,金额,...>  CSV 批量转换输出",
  )
  println("  moon run cmd/main -- --date <月> <日>   出票日期大写")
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
fn parse_int(text : String) -> Int32 {
  let mut value = 0
  for c in text.to_array() {
    if c < '0' || c > '9' {
      return -1
    }
    value = value * 10 + (c.to_int() - '0'.to_int())
  }
  if text.length() == 0 {
    -1
  } else {
    value
  }
}

///|
async fn main {
  let args = @env.args()
  // args[0] 是程序名，其余为用户参数
  let user_args : Array[String] = []
  for i = 1; i < args.length(); i = i + 1 {
    user_args.push(args[i])
  }
  // --help / -h 出现在任意位置都显示用法
  if user_args.contains("--help") || user_args.contains("-h") {
    print_usage()
    return
  }
  if user_args.length() == 0 {
    for amount in ["1234.56", "1001", "100000001", "1.05", "0", "-12.34"] {
      convert(amount)
    }
  } else if user_args[0] == "--audit" {
    if user_args.length() < 2 {
      println(
        "错误：--audit 后面需要 CSV 文本，例如 --audit \"$(cat examples/tickets.csv)\"",
      )
      @env.exit(2)
    }
    let mode = if user_args.contains("--compat") {
      @rmb.AuditMode::Compat
    } else {
      @rmb.AuditMode::Strict
    }
    let report = @rmb.audit_csv(user_args[1], mode~)
    if user_args.contains("--json") {
      println(@rmb.report_to_json(report))
    } else {
      println(@rmb.report_to_text(report).trim_end().to_owned())
    }
    @env.exit(if report.ok() { 0 } else { 1 })
  } else if user_args[0] == "--audit-file" {
    if user_args.length() < 2 {
      println(
        "错误：--audit-file 后面需要 CSV 文件路径，例如 --audit-file examples/tickets.csv",
      )
      @env.exit(2)
    }
    match read_audit_file(user_args[1]) {
      Err(message) => {
        println("错误：\{message}")
        @env.exit(2)
      }
      Ok(content) => {
        let mode = if user_args.contains("--compat") {
          @rmb.AuditMode::Compat
        } else {
          @rmb.AuditMode::Strict
        }
        let report = @rmb.audit_csv(content, mode~)
        if user_args.contains("--json") {
          println(@rmb.report_to_json(report))
        } else {
          println(@rmb.report_to_text(report).trim_end().to_owned())
        }
        @env.exit(if report.ok() { 0 } else { 1 })
      }
    }
  } else if user_args[0] == "--date" {
    if user_args.length() < 3 {
      println("错误：--date 需要月和日，例如 --date 10 20")
      @env.exit(2)
    }
    let month = parse_int(user_args[1])
    let day = parse_int(user_args[2])
    match @rmb.date_to_uppercase(month, day) {
      Ok(upper) => println("\{month}月\{day}日 -> \{upper}")
      Err(message) => {
        println("错误：\{message}")
        @env.exit(1)
      }
    }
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
