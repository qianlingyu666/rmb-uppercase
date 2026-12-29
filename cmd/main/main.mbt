///|
/// 命令行工具：
///   moon run cmd/main -- --audit-file examples/tickets.csv
///     批量审计票据 CSV 文件（UTF-8），输出逐行诊断与汇总；
///     有 error 行时退出码为 1，全部通过（warning 不算失败）为 0；
///     加 --fail-on-warning 时有 warning 行退出码也为 1；
///     文件不存在/编码错误/参数错误退出码为 2。
///   moon run cmd/main -- --audit "<CSV文本>" [--json] [--compat]
///     直接审计 CSV 文本（--audit-file 同样支持 --json/--compat/
///     --fail-on-warning，开关可出现在值的前后任意位置）
///   moon run cmd/main -- 1.05 1001   批量把金额转成中文大写
///   moon run cmd/main -- --help      查看用法（任意位置可用，
///     但不绕过参数错误：同现未知/重复参数时仍报错退出码 2）
///   moon run cmd/main -- --version   显示工具版本（须单独使用）
/// 不带参数时运行内置示例。
/// 参数契约：未知参数、重复开关、缺少参数值、多余位置参数
/// 一律报错退出码 2，不静默忽略；--json/--compat/
/// --fail-on-warning 只能与 --audit/--audit-file 一起用。
fn print_usage() -> Unit {
  println(
    "票据金额与出票日期批量合规审计工具（版本 \{@rmb.tool_version}）",
  )
  println("用法：")
  println(
    "  moon run cmd/main -- --audit-file examples/tickets.csv [--json] [--compat] [--fail-on-warning]",
  )
  println(
    "      批量审计 CSV 文件（UTF-8，表头 amount,uppercase[,date]），逐行诊断带原始行号；",
  )
  println(
    "      文件不存在或编码不是 UTF-8 时报错，退出码 2。",
  )
  println(
    "  moon run cmd/main -- --audit \"<CSV文本>\" [--json] [--compat] [--fail-on-warning]",
  )
  println("      直接审计 CSV 文本。")
  println(
    "      退出码：有 error 行 1；全部通过 0（warning 不算失败）；",
  )
  println(
    "      --fail-on-warning 时有 warning 行也为 1（info 提示不影响）；参数错误 2。",
  )
  println(
    "      --json 输出机器可读 JSON 报告；--compat 接受法规允许的合法变体。",
  )
  println("  moon run cmd/main -- <金额> [金额...]   金额转中文大写")
  println(
    "  moon run cmd/main -- --csv <金额,金额,...>  CSV 批量转换输出",
  )
  println("  moon run cmd/main -- --date <月> <日>   出票日期大写")
  println("  moon run cmd/main -- --version   显示工具版本")
  println("示例：moon run cmd/main -- 1.05 1001 1234.56")
  println(
    "金额为十进制字符串，小数最多 2 位；不带参数时运行内置示例。",
  )
}

///|
/// 转换单个金额并打印，返回是否成功。
fn convert(amount : String) -> Bool {
  match @rmb.to_uppercase(amount) {
    Ok(upper) => {
      match @rmb.format_grouped(amount) {
        Ok(grouped) => println("\{grouped} -> \{upper}")
        Err(_) => println("\{amount} -> \{upper}")
      }
      true
    }
    Err(message) => {
      println("\{amount} -> 错误：\{message}")
      false
    }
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
/// 解析后的命令行。action 取值：
/// audit / audit-file / date / csv / amounts / help / version / none。
priv struct CliOptions {
  action : String
  value : String
  amounts : Array[String]
  json : Bool
  compat : Bool
  fail_on_warning : Bool
}

///|
/// 参数解析：严格校验，未知参数、重复开关、缺少值、
/// 开关与操作不匹配都返回 Err（调用方退出码 2）。
/// --help 任意位置可用，但校验先行：同现参数错误仍报错。
fn parse_args(user_args : Array[String]) -> Result[CliOptions, String] {
  let mut action = ""
  let mut value = ""
  let amounts : Array[String] = []
  let mut json = false
  let mut compat = false
  let mut fail_on_warning = false
  let mut help = false
  let mut version = false
  let mut i = 0
  while i < user_args.length() {
    let arg = user_args[i]
    match arg {
      "--help" | "-h" => {
        if help {
          return Err("参数 --help 重复")
        }
        help = true
        i = i + 1
      }
      "--version" => {
        if version {
          return Err("参数 --version 重复")
        }
        version = true
        i = i + 1
      }
      "--json" | "--compat" | "--fail-on-warning" => {
        let seen = match arg {
          "--json" => json
          "--compat" => compat
          _ => fail_on_warning
        }
        if seen {
          return Err("参数 \{arg} 重复")
        }
        match arg {
          "--json" => json = true
          "--compat" => compat = true
          _ => fail_on_warning = true
        }
        i = i + 1
      }
      "--audit" | "--audit-file" | "--csv" => {
        if action.length() > 0 || amounts.length() > 0 {
          return Err(
            "只能指定一种操作（--audit/--audit-file/--csv/--date/金额）",
          )
        }
        if i + 1 >= user_args.length() || user_args[i + 1].has_prefix("--") {
          return Err(
            "参数 \{arg} 后面需要值，例如 \{arg} " +
            (match arg {
              "--audit" => "\"<CSV文本>\""
              "--audit-file" => "examples/tickets.csv"
              _ => "1.05,1001"
            }),
          )
        }
        action = arg[2:].to_owned()
        value = user_args[i + 1]
        i = i + 2
      }
      "--date" => {
        if action.length() > 0 || amounts.length() > 0 {
          return Err(
            "只能指定一种操作（--audit/--audit-file/--csv/--date/金额）",
          )
        }
        if i + 2 >= user_args.length() ||
          user_args[i + 1].has_prefix("--") ||
          user_args[i + 2].has_prefix("--") {
          return Err("参数 --date 需要月和日，例如 --date 10 20")
        }
        action = "date"
        amounts.push(user_args[i + 1])
        amounts.push(user_args[i + 2])
        i = i + 3
      }
      _ =>
        if arg.has_prefix("--") {
          return Err("未知参数 \{arg}（用 --help 查看用法）")
        } else if action.length() > 0 {
          return Err("多余参数 \{arg}（用 --help 查看用法）")
        } else {
          amounts.push(arg)
          i = i + 1
        }
    }
  }
  if version {
    if user_args.length() != 1 {
      return Err("参数 --version 须单独使用")
    }
    return Ok({
      action: "version",
      value: "",
      amounts: [],
      json: false,
      compat: false,
      fail_on_warning: false,
    })
  }
  if (json || compat || fail_on_warning) &&
    action != "audit" &&
    action != "audit-file" {
    return Err(
      "--json/--compat/--fail-on-warning 只能与 --audit 或 --audit-file 一起用",
    )
  }
  if help {
    return Ok({
      action: "help",
      value: "",
      amounts: [],
      json: false,
      compat: false,
      fail_on_warning: false,
    })
  }
  let final_action = if action.length() > 0 {
    action
  } else if amounts.length() > 0 {
    "amounts"
  } else {
    "none"
  }
  Ok({ action: final_action, value, amounts, json, compat, fail_on_warning, })
}

///|
/// 审计并输出报告，返回退出码（0/1，见 AuditReport::exit_code）。
fn run_audit(content : String, options : CliOptions) -> Int32 {
  let mode = if options.compat {
    @rmb.AuditMode::Compat
  } else {
    @rmb.AuditMode::Strict
  }
  let report = @rmb.audit_csv(content, mode~)
  if options.json {
    println(@rmb.report_to_json(report))
  } else {
    println(@rmb.report_to_text(report).trim_end().to_owned())
  }
  report.exit_code(fail_on_warning=options.fail_on_warning)
}

///|
async fn main {
  let args = @env.args()
  // args[0] 是程序名，其余为用户参数
  let user_args : Array[String] = []
  for i = 1; i < args.length(); i = i + 1 {
    user_args.push(args[i])
  }
  let options = match parse_args(user_args) {
    Err(message) => {
      println("错误：\{message}")
      @env.exit(2)
      return
    }
    Ok(options) => options
  }
  match options.action {
    "help" => print_usage()
    "version" => println("rmb-uppercase \{@rmb.tool_version}")
    "none" => {
      let mut all_ok = true
      for amount in ["1234.56", "1001", "100000001", "1.05", "0", "-12.34"] {
        if !convert(amount) {
          all_ok = false
        }
      }
      if !all_ok {
        @env.exit(1)
      }
    }
    "amounts" => {
      let mut all_ok = true
      for amount in options.amounts {
        if !convert(amount) {
          all_ok = false
        }
      }
      if !all_ok {
        @env.exit(1)
      }
    }
    "audit" => @env.exit(run_audit(options.value, options))
    "audit-file" =>
      match read_audit_file(options.value) {
        Err(message) => {
          println("错误：\{message}")
          @env.exit(2)
        }
        Ok(content) => @env.exit(run_audit(content, options))
      }
    "date" => {
      let month = parse_int(options.amounts[0])
      let day = parse_int(options.amounts[1])
      match @rmb.date_to_uppercase(month, day) {
        Ok(upper) => println("\{month}月\{day}日 -> \{upper}")
        Err(message) => {
          println("错误：\{message}")
          @env.exit(2)
        }
      }
    }
    "csv" => {
      // CSV 批量模式：输入逗号分隔的金额，输出「金额,千分位,大写」，
      // 非法金额输出「金额,,错误信息」，方便导入表格核对。
      println("amount,grouped,uppercase")
      let mut all_ok = true
      for part in options.value.split(",") {
        let amount = part.trim().to_owned()
        match @rmb.to_uppercase(amount) {
          Ok(upper) =>
            match @rmb.format_grouped(amount) {
              Ok(grouped) => println("\{amount},\"\{grouped}\",\{upper}")
              Err(_) => println("\{amount},,\{upper}")
            }
          Err(message) => {
            all_ok = false
            println("\{amount},,错误：\{message}")
          }
        }
      }
      if !all_ok {
        @env.exit(1)
      }
    }
    _ => {
      println("错误：未知操作（用 --help 查看用法）")
      @env.exit(2)
    }
  }
}
