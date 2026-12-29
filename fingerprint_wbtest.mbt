///|
/// 指纹固定测试向量（白盒：可测内部编码函数）。
/// 全部期望摘要由独立实现（Python hashlib）按 RULES.md
/// 「校验指纹」规范编码预先算出并固定在此，不由被测函数
/// 生成；改编码或期望值必须先改规范并在 CHANGELOG 说明。

///|
test "指纹 v2 固定向量：模式/中文/空 CSV/BOM/CRLF/末尾换行" {
  // (CSV 原文, 模式, 期望 SHA-256)。工具版本 0.3.0、
  // 规则集 PBOC_PAYMENT_1997、算法版本 2。
  let base = "amount,uppercase\n1001,人民币壹仟零壹元整\n"
  assert_eq(
    audit_fingerprint(base),
    "787b9f16dce1f03ea625a54d4e19e0b039a6120c79e69ebd6272bed77a6b73ca",
  )
  assert_eq(
    audit_fingerprint(base, mode=Compat),
    "230b480f6350e0066a9e2cc27589c4fc4f4a61cb75daf7c871dfde22bf27ed0c",
  )
  // 空 CSV：原文为空字段（长度前缀 0:），仍有确定指纹
  assert_eq(
    audit_fingerprint(""),
    "0791811551d76c23fdfb0af2a872c019bebb8869cb91c9190beb1752bf499038",
  )
  // BOM 参与指纹、不规范化：与无 BOM 同文指纹不同
  assert_eq(
    audit_fingerprint("\u{feff}amount,uppercase\n100,人民币壹佰元整\n"),
    "7f0c8988210fff5e3d4f6d3dfb912bdb0fe9b0c612a243c951e635feb37b52b0",
  )
  // CRLF 与 LF 是不同原文，指纹不同，不做换行规范化
  assert_eq(
    audit_fingerprint(
      "amount,uppercase\r\n1001,人民币壹仟零壹元整\r\n",
    ),
    "2ca5f319e8bfbfddc7bfaa38ac79ac6cb1c153b8c253651d8cfab660a6434de3",
  )
  // 末尾换行有无是不同原文，指纹不同
  assert_eq(
    audit_fingerprint("amount,uppercase\n1001,人民币壹仟零壹元整"),
    "23f7c25e9217695c96d48eaf91aeeb673e9bc9b96d226a0abb144d7749077bf7",
  )
  assert_eq(
    audit_fingerprint("amount,uppercase", mode=Compat),
    "19ba1921473fd9b531d6285ba14332005e408080fc71e5ff520d54435f343366",
  )
  assert_eq(fingerprint_version, 2)
}

///|
test "指纹编码：原像规范与字段拼接歧义对" {
  // 原像逐字固定：域分隔头 + 长度前缀字段
  // （算法版本/工具版本/规则集/模式/原文，长度为 UTF-8 字节数）
  assert_eq(
    encode_fingerprint_fields([
      "2", "0.3.0", "PBOC_PAYMENT_1997", "strict", "amount,uppercase\n1001,人民币壹仟零壹元整\n",
    ]),
    "rmb-uppercase/audit-fingerprint\n" +
    "1:25:0.3.017:PBOC_PAYMENT_19976:strict" +
    "50:amount,uppercase\n1001,人民币壹仟零壹元整\n",
  )
  // 拼接歧义对：朴素拼接下 ("strict","ab") 与 ("stricta","b")
  // 相邻字段拼出的字节串相同；长度前缀编码下原像与摘要都不同
  let left = encode_fingerprint_fields([
    "2", "0.3.0", "PBOC_PAYMENT_1997", "strict", "ab",
  ])
  let right = encode_fingerprint_fields([
    "2", "0.3.0", "PBOC_PAYMENT_1997", "stricta", "b",
  ])
  assert_true(left != right)
  assert_eq(
    sha256_hex(left),
    "b42ad5140bc464c896936f2c3f5043b50532a0947014507cd66935ec30745cb8",
  )
  assert_eq(
    sha256_hex(right),
    "335bb8447ea775363e04beb95afd4132615369ae957e2763e0057f57dcc0ad01",
  )
}

///|
test "指纹 v1 旧向量保留：迁移验证期望不改" {
  // v1 为 0.3.0 前未发布版本的编码；此期望值在升版前固定，
  // 升版后仍可验证旧报告，且与 v2 指纹不同
  let base = "amount,uppercase\n1001,人民币壹仟零壹元整\n"
  assert_eq(
    audit_fingerprint_v1(base),
    "39542c1c9c6dd5bb4a9b4ef34af3bac4272f99c7c802c4a233e8abe7da4669fc",
  )
  assert_true(audit_fingerprint_v1(base) != audit_fingerprint(base))
}
