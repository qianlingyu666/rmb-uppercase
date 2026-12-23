///|
/// 票据金额合规审计层。
///
/// 本文件不做金额转换，而是判断票据上已经写好的大小写金额
/// 是否一致、是否符合填写规则，并给出可追踪的结构化诊断。
/// 规则依据：《支付结算办法》（银发〔1997〕393号）第十三条
/// 「中文大写金额与阿拉伯数字必须一致」及附一
/// 《正确填写票据和结算凭证的基本规定》。
///
/// 三层判断相互独立：
/// - 可解析：大写文本能否被解析成一个金额；
/// - 数值一致：解析结果与小写金额是否精确相等（按分比较，不用浮点）；
/// - 填写合规：写法是否符合附一的规范形式。
/// 数值正确但写法不合规只给 warning（兼容模式）；
/// 数值不一致或无法解析给 error。
/// 诊断只给出推荐规范写法，绝不修改原始票据数据
/// （金额与出票日期依法不得更改）。

///|
/// 诊断严重程度。error 表示金额不一致或无法解析，
/// warning 表示数值正确但填写不合规，
/// info 表示接受了法规允许的合法变体写法。
#derive(Debug, Eq)
pub(all) enum Severity {
  Error
  Warning
  Info
}

///|
pub fn Severity::to_string(self : Severity) -> String {
  match self {
    Error => "error"
    Warning => "warning"
    Info => "info"
  }
}

///|
/// 审计模式。Strict 按附一规范形式逐字核对；
/// Compat 接受附一允许的合法变体（圆/正、繁体字、
/// 节间零的合法省略、角后省略「整」），
/// 其余写法偏差在数值正确时只给 warning。
#derive(Debug, Eq)
pub(all) enum AuditMode {
  Strict
  Compat
}

///|
/// 一条结构化诊断。code 为稳定错误代码，可供程序判断；
/// suggestion 为推荐规范写法（不自动改原始数据）；
/// rule 为判断依据的法规条款。
#derive(Debug)
pub struct Diagnostic {
  code : String
  severity : Severity
  field : String
  original : String
  message : String
  suggestion : String
  rule : String
}

///|
fn diagnostic(
  code : String,
  severity : Severity,
  field : String,
  original : String,
  message : String,
  suggestion : String,
  rule : String,
) -> Diagnostic {
  { code, severity, field, original, message, suggestion, rule, }
}

///|
/// 规则集标识，写入审计报告以便复现：
/// 《支付结算办法》（银发〔1997〕393号）及附一。
pub let rule_profile : String = "PBOC_PAYMENT_1997"

///|
/// 把合法金额字符串换算成分（整数），用于精确比较，禁用浮点。
fn amount_to_cents(amount : String) -> Result[Int64, String] {
  match normalize(amount) {
    Err(message) => Err(message)
    Ok(normalized) => {
      let chars = normalized.to_array()
      let mut start = 0
      let mut negative = false
      if chars[0] == '-' {
        negative = true
        start = 1
      }
      let dot = chars.length() - 3
      let mut cents : Int64 = 0L
      for i = start; i < dot; i = i + 1 {
        cents = cents * 10L + digit_value(chars[i]).to_int64()
      }
      cents = cents * 100L +
        digit_value(chars[dot + 1]).to_int64() * 10L +
        digit_value(chars[dot + 2]).to_int64()
      Ok(if negative { -cents } else { cents })
    }
  }
}

///|
/// 把分格式化为固定两位小数的金额字符串，用于诊断信息。
fn cents_to_string(cents : Int64) -> String {
  let negative = cents < 0L
  let abs_cents = if negative { -cents } else { cents }
  let yuan = abs_cents / 100L
  let jiao = abs_cents % 100L / 10L
  let fen = abs_cents % 10L
  let sign = if negative { "-" } else { "" }
  "\{sign}\{yuan}.\{jiao}\{fen}"
}

///|
/// 附一第一条禁止的简化字与俗字：
/// 不得用一、二（两）、三、四、五、六、七、八、九、十、念、毛、另填写。
fn illegal_simplified_char(c : Char) -> Bool {
  match c {
    '一'
    | '二'
    | '两'
    | '三'
    | '四'
    | '五'
    | '六'
    | '七'
    | '八'
    | '九'
    | '十'
    | '念'
    | '毛'
    | '另' => true
    _ => c >= '0' && c <= '9'
  }
}

///|
/// 把法规允许受理的变体字形归一化为规范形式：
/// 圆/圓 -> 元（繁体字应受理），萬/億/陸/貳 -> 万/亿/陆/贰，
/// 结尾的「正」->「整」（附一第二条：整（或正））。
/// 返回（归一化文本，是否用到了变体字形）。
fn normalize_variants(body : String) -> (String, Bool) {
  let chars = body.to_array()
  let buf = StringBuilder()
  let mut used_variant = false
  for i, c in chars {
    let mapped = match c {
      '圆' | '圓' => "元"
      '萬' => "万"
      '億' => "亿"
      '陸' => "陆"
      '貳' => "贰"
      '正' if i == chars.length() - 1 => "整"
      _ => c.to_string()
    }
    if mapped != c.to_string() {
      used_variant = true
    }
    buf.write_string(mapped)
  }
  (buf.to_string(), used_variant)
}

///|
/// 生成规范写法的全部合法变体（附一允许的省略）：
/// - 角后省略「整」（附一第二条：在「角」之后可以不写「整」）；
/// - 节单位「万」「亿」之后紧跟的「零」省略
///   （附一第四条第（三）项：万位或元位为零等情形，
///   可以只写一个零，也可以不写零）。
/// 角位为零、分位非零时元后的「零」不在此列，必须保留
/// （附一第四条第（四）项）。
fn legal_variants(canonical : String) -> Array[String] {
  let variants : Array[String] = [canonical]
  let mut index = 0
  while index < variants.length() {
    let current = variants[index]
    index = index + 1
    // 角后省略「整」
    if current.has_suffix("角整") {
      let dropped = current[:current.length() - 1].to_owned()
      if !variants.contains(dropped) {
        variants.push(dropped)
      }
    }
    // 节单位之后的「零」省略
    let chars = current.to_array()
    for i = 1; i < chars.length(); i = i + 1 {
      if chars[i] == '零' && (chars[i - 1] == '万' || chars[i - 1] == '亿') {
        let buf = StringBuilder()
        for j, c in chars {
          if j != i {
            buf.write_string(c.to_string())
          }
        }
        let dropped = buf.to_string()
        if !variants.contains(dropped) {
          variants.push(dropped)
        }
      }
    }
  }
  variants
}

///|
/// 解析大写金额主体（已去掉「人民币」前缀、已归一化变体字形）。
/// 额外容忍「元X分」这种省略角位零的写法以便给出数值判断，
/// 该写法本身会在合规检查中被标为不合规。
fn parse_uppercase_body(body : String) -> Result[Int64, String] {
  let chars = body.to_array()
  let mut text = body
  // 壹元伍分 -> 壹元零伍分 后再解析
  if chars.length() >= 3 &&
    chars[chars.length() - 1] == '分' &&
    chars[chars.length() - 3] == '元' {
    let buf = StringBuilder()
    for i, c in chars {
      buf.write_string(c.to_string())
      if i == chars.length() - 3 {
        buf.write_string("零")
      }
    }
    text = buf.to_string()
  }
  match parse_uppercase(text) {
    Err(message) => Err(message)
    Ok(parsed) => amount_to_cents(parsed)
  }
}

///|
/// 审计一对大小写金额：小写金额字符串与票据上的大写金额文本。
/// 返回诊断数组；为空表示完全合规。
/// 模式默认 Strict；Compat 接受附一允许的合法变体。
pub fn audit_amount(
  amount : String,
  uppercase : String,
  mode~ : AuditMode = Strict,
) -> Array[Diagnostic] {
  let diagnostics : Array[Diagnostic] = []
  let canonical = match to_uppercase(amount) {
    Ok(value) => value
    Err(message) => {
      diagnostics.push(
        diagnostic(
          "INVALID_AMOUNT",
          Error,
          "amount",
          amount,
          "小写金额不合法：\{message}",
          "",
          "金额须为十进制字符串，小数最多 2 位",
        ),
      )
      return diagnostics
    }
  }
  let suggestion = "人民币" + canonical
  let amount_cents = match amount_to_cents(amount) {
    Ok(value) => value
    Err(_) => 0L
  }
  let trimmed = uppercase.trim().to_owned()
  if trimmed.length() == 0 {
    diagnostics.push(
      diagnostic(
        "INVALID_AMOUNT",
        Error,
        "uppercase_amount",
        uppercase,
        "大写金额为空",
        suggestion,
        "《支付结算办法》第十三条：大小写金额必须一致",
      ),
    )
    return diagnostics
  }
  // 非法简化字：附一第一条明文禁止，直接判无法受理
  for c in trimmed.to_array() {
    if illegal_simplified_char(c) {
      diagnostics.push(
        diagnostic(
          "INVALID_AMOUNT",
          Error,
          "uppercase_amount",
          uppercase,
          "大写金额含有禁用简化字「\{c}」",
          suggestion,
          "附一第一条：不得用一、二（两）、三、四、五、六、七、八、九、十、念、毛、另填写",
        ),
      )
      return diagnostics
    }
  }
  // 空白：大写金额应紧接「人民币」填写，不得留有空白
  let mut text = trimmed
  if text.contains(" ") || text.contains("　") {
    diagnostics.push(
      diagnostic(
        "AMOUNT_FORMAT_NONCOMPLIANT",
        if mode == Strict {
          Error
        } else {
          Warning
        },
        "uppercase_amount",
        uppercase,
        "大写金额中留有空白",
        suggestion,
        "附一第三条：大写金额应紧接「人民币」字样填写，不得留有空白",
      ),
    )
    text = text.replace_all(old=" ", new="").replace_all(old="　", new="")
  }
  // 「人民币」字样
  let mut body = text
  if text.has_prefix("人民币") {
    body = text[3:].to_owned()
  } else {
    diagnostics.push(
      diagnostic(
        "MISSING_RMB_PREFIX",
        if mode == Strict {
          Error
        } else {
          Warning
        },
        "uppercase_amount",
        uppercase,
        "大写金额前未标明「人民币」字样",
        suggestion,
        "附一第三条：中文大写金额数字前应标明「人民币」字样",
      ),
    )
  }
  // 变体字形（圆/正/繁体）
  let (normalized_body, used_variant) = normalize_variants(body)
  if used_variant {
    match mode {
      Strict =>
        diagnostics.push(
          diagnostic(
            "AMOUNT_FORMAT_NONCOMPLIANT",
            Error,
            "uppercase_amount",
            uppercase,
            "大写金额使用了圆/正/繁体等变体字形，非规范形式",
            suggestion,
            "附一第一条、第二条：规范形式用「元」「整」；繁体字应受理但非规范形式",
          ),
        )
      Compat =>
        diagnostics.push(
          diagnostic(
            "LEGAL_VARIANT_ACCEPTED",
            Info,
            "uppercase_amount",
            uppercase,
            "接受圆/正/繁体等法规允许受理的变体字形",
            suggestion,
            "附一第一条：繁体字如贰、亿、陆、万、圆应受理；附一第二条：整（或正）",
          ),
        )
    }
  }
  if normalized_body == canonical {
    return diagnostics
  }
  // 合法省略变体
  if legal_variants(canonical).contains(normalized_body) {
    match mode {
      Strict =>
        diagnostics.push(
          diagnostic(
            "AMOUNT_FORMAT_NONCOMPLIANT",
            Error,
            "uppercase_amount",
            uppercase,
            "大写金额省略了规范形式中的「零」或「整」",
            suggestion,
            "附一第二条、第四条第（三）项：省略写法可受理，但非规范形式",
          ),
        )
      Compat =>
        diagnostics.push(
          diagnostic(
            "LEGAL_VARIANT_ACCEPTED",
            Info,
            "uppercase_amount",
            uppercase,
            "接受法规允许的零/整省略写法",
            suggestion,
            "附一第二条、第四条第（三）项",
          ),
        )
    }
    return diagnostics
  }
  // 数值层判断
  match parse_uppercase_body(normalized_body) {
    Err(message) =>
      diagnostics.push(
        diagnostic(
          "INVALID_AMOUNT",
          Error,
          "uppercase_amount",
          uppercase,
          "大写金额无法解析：\{message}",
          suggestion,
          "附一第一条、第四条：大写金额须按规范字样与零的规则填写",
        ),
      )
    Ok(uppercase_cents) =>
      if uppercase_cents != amount_cents {
        diagnostics.push(
          diagnostic(
            "AMOUNT_MISMATCH",
            Error,
            "uppercase_amount",
            uppercase,
            "大小写金额不一致：小写 \{cents_to_string(amount_cents)}，大写解析为 \{cents_to_string(uppercase_cents)}",
            suggestion,
            "《支付结算办法》第十三条：中文大写金额与阿拉伯数字必须一致",
          ),
        )
      } else {
        diagnostics.push(
          diagnostic(
            "AMOUNT_FORMAT_NONCOMPLIANT",
            if mode == Strict {
              Error
            } else {
              Warning
            },
            "uppercase_amount",
            uppercase,
            "金额数值正确，但大写写法不符合规范形式",
            suggestion,
            "附一第二条、第四条：整与零的写法须符合规定",
          ),
        )
      }
  }
  diagnostics
}

///|
/// 大小写金额是否一致（兼容模式下无 error 即视为一致，
/// 合法变体与格式 warning 不影响数值一致性结论）。
pub fn amounts_consistent(amount : String, uppercase : String) -> Bool {
  audit_amount(amount, uppercase, mode=Compat).all(fn(d) { d.severity != Error })
}
