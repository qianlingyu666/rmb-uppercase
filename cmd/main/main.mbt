///|
fn main {
  let examples = ["1234.56", "1001", "100000001", "1.05", "0", "-12.34"]
  for amount in examples {
    match @rmb.to_uppercase(amount) {
      Ok(upper) => println("\{amount} -> \{upper}")
      Err(message) => println("\{amount} -> 错误：\{message}")
    }
  }
}
