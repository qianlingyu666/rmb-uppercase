///|
fn expect_ok(amount : String, expected : String) -> Unit raise {
  match @rmb_uppercase.to_uppercase(amount) {
    Ok(actual) => assert_eq(actual, expected)
    Err(message) =>
      fail("to_uppercase(\{amount}) 应成功，却报错：\{message}")
  }
}

///|
fn expect_err(amount : String) -> Unit raise {
  match @rmb_uppercase.to_uppercase(amount) {
    Ok(actual) =>
      fail("to_uppercase(\{amount}) 应报错，却得到：\{actual}")
    Err(_) => ()
  }
}

///|
test "基本金额" {
  expect_ok("0", "零元整")
  expect_ok("0.00", "零元整")
  expect_ok("1", "壹元整")
  expect_ok("10", "壹拾元整")
  expect_ok("11", "壹拾壹元整")
  expect_ok("1234.56", "壹仟贰佰叁拾肆元伍角陆分")
  expect_ok("1680.32", "壹仟陆佰捌拾元叁角贰分")
}

///|
test "零的处理" {
  expect_ok("1001", "壹仟零壹元整")
  expect_ok("1010", "壹仟零壹拾元整")
  expect_ok("1100", "壹仟壹佰元整")
  expect_ok("10001", "壹万零壹元整")
  expect_ok("10010", "壹万零壹拾元整")
  expect_ok("100000001", "壹亿零壹元整")
  expect_ok("100000000", "壹亿元整")
  expect_ok("100010001", "壹亿零壹万零壹元整")
  expect_ok("101000000", "壹亿零壹佰万元整")
}

///|
test "角分与整" {
  expect_ok("1.5", "壹元伍角整")
  expect_ok("1.50", "壹元伍角整")
  expect_ok("1.05", "壹元零伍分")
  expect_ok("0.05", "零元零伍分")
  expect_ok("0.5", "零元伍角整")
  expect_ok("2.03", "贰元零叁分")
}

///|
test "大金额与负数" {
  expect_ok(
    "999999999999.99", "玖仟玖佰玖拾玖亿玖仟玖佰玖拾玖万玖仟玖佰玖拾玖元玖角玖分",
  )
  expect_ok("-12.34", "负壹拾贰元叁角肆分")
  expect_ok("-0.00", "零元整")
}

///|
test "非法输入报错" {
  expect_err("")
  expect_err("-")
  expect_err("abc")
  expect_err("1,000")
  expect_err("1e3")
  expect_err(" 1")
  expect_err("1 ")
  expect_err("+1")
  expect_err("01")
  expect_err("1.")
  expect_err(".5")
  expect_err("1.234")
  expect_err("1234567890123")
  expect_err("1.2.3")
}

///|
test "ChatGPT 审查建议的边界用例" {
  expect_ok("1000000001", "壹拾亿零壹元整")
  expect_ok("1000001000", "壹拾亿零壹仟元整")
  expect_ok("1000010000", "壹拾亿零壹万元整")
  expect_ok("1001000001", "壹拾亿零壹佰万零壹元整")
  expect_ok("100000000001", "壹仟亿零壹元整")
  expect_ok("100000000000", "壹仟亿元整")
  expect_ok("0.01", "零元零壹分")
  expect_ok("0.10", "零元壹角整")
  expect_ok("0.99", "零元玖角玖分")
  expect_ok("-0.01", "负零元零壹分")
  expect_ok(
    "-999999999999.99", "负玖仟玖佰玖拾玖亿玖仟玖佰玖拾玖万玖仟玖佰玖拾玖元玖角玖分",
  )
  expect_err("--1")
  expect_err("1.a")
  expect_err("12abc")
}

///|
test "write_zheng 选项" {
  let options = @rmb_uppercase.Options::new(write_zheng=false)
  assert_eq(
    @rmb_uppercase.to_uppercase_with_options("1", options),
    Ok("壹元"),
  )
  assert_eq(
    @rmb_uppercase.to_uppercase_with_options("1.5", options),
    Ok("壹元伍角"),
  )
  assert_eq(
    @rmb_uppercase.to_uppercase_with_options("1.05", options),
    Ok("壹元零伍分"),
  )
  assert_eq(
    @rmb_uppercase.to_uppercase_with_options(
      "1",
      @rmb_uppercase.Options::default(),
    ),
    Ok("壹元整"),
  )
  // write_zheng 默认 true，显式传 true 与默认一致
  assert_eq(
    @rmb_uppercase.to_uppercase_with_options(
      "1.5",
      @rmb_uppercase.Options::new(write_zheng=true),
    ),
    Ok("壹元伍角整"),
  )
  assert_eq(
    @rmb_uppercase.to_uppercase_with_options("1", @rmb_uppercase.Options::new()),
    Ok("壹元整"),
  )
}

///|
test "大写转回金额" {
  assert_eq(
    @rmb_uppercase.parse_uppercase("壹仟贰佰叁拾肆元伍角陆分"),
    Ok("1234.56"),
  )
  assert_eq(@rmb_uppercase.parse_uppercase("壹元整"), Ok("1"))
  assert_eq(@rmb_uppercase.parse_uppercase("壹元伍角整"), Ok("1.50"))
  assert_eq(@rmb_uppercase.parse_uppercase("壹元零伍分"), Ok("1.05"))
  assert_eq(
    @rmb_uppercase.parse_uppercase("壹亿零壹元整"),
    Ok("100000001"),
  )
  assert_eq(@rmb_uppercase.parse_uppercase("壹万零壹元整"), Ok("10001"))
  assert_eq(@rmb_uppercase.parse_uppercase("零元零壹分"), Ok("0.01"))
  assert_eq(
    @rmb_uppercase.parse_uppercase("负壹拾贰元叁角肆分"),
    Ok("-12.34"),
  )
  assert_eq(
    @rmb_uppercase.parse_uppercase(
      "玖仟玖佰玖拾玖亿玖仟玖佰玖拾玖万玖仟玖佰玖拾玖元玖角玖分",
    ),
    Ok("999999999999.99"),
  )
  assert_true(@rmb_uppercase.parse_uppercase("壹佰") is Err(_))
  assert_true(@rmb_uppercase.parse_uppercase("abc元整") is Err(_))
  assert_true(@rmb_uppercase.parse_uppercase("") is Err(_))
}

///|
test "@rmb_uppercase.normalize 与 @rmb_uppercase.format_grouped" {
  assert_eq(@rmb_uppercase.normalize("1"), Ok("1.00"))
  assert_eq(@rmb_uppercase.normalize("1.5"), Ok("1.50"))
  assert_eq(@rmb_uppercase.normalize("-0"), Ok("0.00"))
  assert_eq(@rmb_uppercase.normalize("-12.3"), Ok("-12.30"))
  assert_eq(@rmb_uppercase.normalize("0.01"), Ok("0.01"))
  assert_true(@rmb_uppercase.normalize("1.234") is Err(_))
  assert_eq(@rmb_uppercase.format_grouped("1234567.8"), Ok("1,234,567.80"))
  assert_eq(@rmb_uppercase.format_grouped("1001"), Ok("1,001.00"))
  assert_eq(@rmb_uppercase.format_grouped("12.34"), Ok("12.34"))
  assert_eq(
    @rmb_uppercase.format_grouped("-123456789.01"),
    Ok("-123,456,789.01"),
  )
  assert_eq(@rmb_uppercase.format_grouped("0"), Ok("0.00"))
  assert_true(@rmb_uppercase.format_grouped("1,000") is Err(_))
}

///|
test "@rmb_uppercase.is_valid 校验" {
  assert_true(@rmb_uppercase.is_valid("1234.56"))
  assert_true(@rmb_uppercase.is_valid("0"))
  assert_true(@rmb_uppercase.is_valid("-0.01"))
  assert_true(!@rmb_uppercase.is_valid(""))
  assert_true(!@rmb_uppercase.is_valid("01"))
  assert_true(!@rmb_uppercase.is_valid("1.234"))
  assert_true(!@rmb_uppercase.is_valid("1,000"))
  assert_true(@rmb_uppercase.is_valid_uppercase("壹仟零壹元整"))
  assert_true(@rmb_uppercase.is_valid_uppercase("壹元伍角整"))
  assert_true(!@rmb_uppercase.is_valid_uppercase("壹佰"))
  assert_true(!@rmb_uppercase.is_valid_uppercase("1234.56"))
}

///|
test "往返一致性：金额 -> 大写 -> 金额" {
  // @rmb_uppercase.parse_uppercase 的规范形式：整数不带小数，有角分时固定两位
  let cases : Array[(String, String)] = [
    ("0", "0"),
    ("0.01", "0.01"),
    ("0.10", "0.10"),
    ("1", "1"),
    ("1.50", "1.50"),
    ("10", "10"),
    ("1001", "1001"),
    ("1234.56", "1234.56"),
    ("10001", "10001"),
    ("100000001", "100000001"),
    ("100010001.99", "100010001.99"),
    ("999999999999.99", "999999999999.99"),
    ("-12.34", "-12.34"),
    ("-0.01", "-0.01"),
    ("100000000000", "100000000000"),
    ("101000000.05", "101000000.05"),
  ]
  for case in cases {
    let (amount, expected) = case
    match @rmb_uppercase.to_uppercase(amount) {
      Ok(upper) =>
        assert_eq(@rmb_uppercase.parse_uppercase(upper), Ok(expected))
      Err(message) => fail("to_uppercase(\{amount}) 报错：\{message}")
    }
  }
}

///|
test "往返一致性：大写 -> 金额 -> 大写" {
  let uppers = [
    "零元整", "壹元整", "壹拾元整", "壹仟零壹元整", "壹万零壹元整",
    "壹亿零壹元整", "壹仟贰佰叁拾肆元伍角陆分", "壹元零伍分",
    "负壹拾贰元叁角肆分",
  ]
  for upper in uppers {
    match @rmb_uppercase.parse_uppercase(upper) {
      Ok(amount) => assert_eq(@rmb_uppercase.to_uppercase(amount), Ok(upper))
      Err(message) =>
        fail("@rmb_uppercase.parse_uppercase(\{upper}) 报错：\{message}")
    }
  }
}

///|
test "批量转换与批量校验" {
  let results = @rmb_uppercase.to_uppercase_batch(["1.05", "abc", "1001"])
  assert_eq(results.length(), 3)
  assert_eq(results[0], Ok("壹元零伍分"))
  assert_true(results[1] is Err(_))
  assert_eq(results[2], Ok("壹仟零壹元整"))
  let (valid_count, first_error) = @rmb_uppercase.validate_batch([
    "1", "01", "2.5",
  ])
  assert_eq(valid_count, 2)
  assert_true(first_error is Some(_))
  let (all_valid, no_error) = @rmb_uppercase.validate_batch(["1", "2.5"])
  assert_eq(all_valid, 2)
  assert_true(no_error is None)
}

///|
test "反向解析严格校验" {
  // 合法写法仍可解析
  assert_eq(@rmb_uppercase.parse_uppercase("壹仟零壹拾元整"), Ok("1010"))
  assert_eq(
    @rmb_uppercase.parse_uppercase("壹亿零壹佰万元整"),
    Ok("101000000"),
  )
  assert_eq(@rmb_uppercase.parse_uppercase("零元整"), Ok("0"))
  // 重复或逆序的节单位
  assert_true(@rmb_uppercase.parse_uppercase("壹亿亿壹元整") is Err(_))
  assert_true(@rmb_uppercase.parse_uppercase("壹万万壹元整") is Err(_))
  assert_true(@rmb_uppercase.parse_uppercase("壹万元亿壹元整") is Err(_))
  assert_true(@rmb_uppercase.parse_uppercase("壹万亿元整") is Err(_))
  // 小单位重复、逆序或裸单位
  assert_true(@rmb_uppercase.parse_uppercase("壹拾拾元整") is Err(_))
  assert_true(@rmb_uppercase.parse_uppercase("壹拾佰元整") is Err(_))
  assert_true(@rmb_uppercase.parse_uppercase("拾元整") is Err(_))
  assert_true(@rmb_uppercase.parse_uppercase("壹佰拾元整") is Err(_))
  // 零的非法写法
  assert_true(@rmb_uppercase.parse_uppercase("壹零零壹元整") is Err(_))
  assert_true(@rmb_uppercase.parse_uppercase("壹零元整") is Err(_))
  assert_true(@rmb_uppercase.parse_uppercase("零壹元整") is Err(_))
  // 超过 12 位上限
  assert_true(@rmb_uppercase.parse_uppercase("壹万亿元整") is Err(_))
  assert_true(
    @rmb_uppercase.parse_uppercase(
      "玖仟玖佰玖拾玖亿玖仟玖佰玖拾玖万玖仟玖佰玖拾玖元整",
    )
    is Ok(_),
  )
}

///|
test "往返性质测试（确定性伪随机 500 组）" {
  // 用固定种子的线性同余生成金额，验证
  // 金额 -> 大写 -> 解析回来 == 规范化金额，且大写写法唯一确定。
  let mut seed : Int64 = 20261222L
  for _ in 0..<500 {
    seed = (seed * 6364136223846793005L + 1442695040888963407L) %
      100000000000000L
    let cents = if seed < 0L { -seed } else { seed }
    let yuan = cents / 100L
    let frac = cents % 100L
    let amount = if frac < 10L { "\{yuan}.0\{frac}" } else { "\{yuan}.\{frac}" }
    let upper = @rmb_uppercase.to_uppercase(amount).unwrap()
    let back = @rmb_uppercase.parse_uppercase(upper).unwrap()
    let expected = @rmb_uppercase.normalize(amount).unwrap()
    let expected_trimmed = if frac == 0L { "\{yuan}" } else { expected }
    assert_eq(back, expected_trimmed)
    // 同一金额重复转换结果一致
    assert_eq(@rmb_uppercase.to_uppercase(amount).unwrap(), upper)
  }
}

///|
test "进位与上限两侧边界" {
  assert_eq(
    @rmb_uppercase.to_uppercase("9999.99"),
    Ok("玖仟玖佰玖拾玖元玖角玖分"),
  )
  assert_eq(@rmb_uppercase.to_uppercase("10000"), Ok("壹万元整"))
  assert_eq(
    @rmb_uppercase.to_uppercase("99999999"),
    Ok("玖仟玖佰玖拾玖万玖仟玖佰玖拾玖元整"),
  )
  assert_eq(@rmb_uppercase.to_uppercase("100000000"), Ok("壹亿元整"))
  assert_true(@rmb_uppercase.to_uppercase("999999999999.99") is Ok(_))
  assert_true(@rmb_uppercase.to_uppercase("1000000000000") is Err(_))
  assert_true(@rmb_uppercase.parse_uppercase("壹兆元整") is Err(_))
}
