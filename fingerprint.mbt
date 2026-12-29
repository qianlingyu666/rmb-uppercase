///|
/// 批量审计报告的跨字段校验指纹：对输入 CSV 原文、
/// 审计模式与规则集标识计算 SHA-256（本文件自实现，
/// MoonBit core 无现成实现），写入文本与 JSON 报告。
///
/// 用途：对账留痕与二次抽检时，证明手里的报告与当初的
/// 输入文件、审计模式、规则集对应——同输入同模式指纹一致，
/// 输入改动一字指纹即变化。
/// 它只是内容校验指纹，不是数字签名，不证明来源身份，
/// 也不能防止有人同时伪造输入与报告。

///|
/// 把字符串编码为 UTF-8 字节序列（每项 0..255）。
fn utf8_bytes(text : String) -> Array[Int32] {
  let bytes : Array[Int32] = []
  for c in text.to_array() {
    let cp = c.to_int()
    if cp < 0x80 {
      bytes.push(cp)
    } else if cp < 0x800 {
      bytes.push(0xC0 + cp / 0x40)
      bytes.push(0x80 + cp % 0x40)
    } else if cp < 0x10000 {
      bytes.push(0xE0 + cp / 0x1000)
      bytes.push(0x80 + cp / 0x40 % 0x40)
      bytes.push(0x80 + cp % 0x40)
    } else {
      bytes.push(0xF0 + cp / 0x40000)
      bytes.push(0x80 + cp / 0x1000 % 0x40)
      bytes.push(0x80 + cp / 0x40 % 0x40)
      bytes.push(0x80 + cp % 0x40)
    }
  }
  bytes
}

///|
fn rotr32(x : UInt32, n : Int32) -> UInt32 {
  (x >> n) | (x << (32 - n))
}

///|
/// SHA-256（FIPS 180-4），输入按 UTF-8 编码，
/// 输出 64 位小写十六进制摘要。
/// 已用标准测试向量验证（空串、"abc"、中文文本）。
pub fn sha256_hex(text : String) -> String {
  let k : Array[UInt32] = [
    0x428a2f98U, 0x71374491U, 0xb5c0fbcfU, 0xe9b5dba5U, 0x3956c25bU, 0x59f111f1U,
    0x923f82a4U, 0xab1c5ed5U, 0xd807aa98U, 0x12835b01U, 0x243185beU, 0x550c7dc3U,
    0x72be5d74U, 0x80deb1feU, 0x9bdc06a7U, 0xc19bf174U, 0xe49b69c1U, 0xefbe4786U,
    0x0fc19dc6U, 0x240ca1ccU, 0x2de92c6fU, 0x4a7484aaU, 0x5cb0a9dcU, 0x76f988daU,
    0x983e5152U, 0xa831c66dU, 0xb00327c8U, 0xbf597fc7U, 0xc6e00bf3U, 0xd5a79147U,
    0x06ca6351U, 0x14292967U, 0x27b70a85U, 0x2e1b2138U, 0x4d2c6dfcU, 0x53380d13U,
    0x650a7354U, 0x766a0abbU, 0x81c2c92eU, 0x92722c85U, 0xa2bfe8a1U, 0xa81a664bU,
    0xc24b8b70U, 0xc76c51a3U, 0xd192e819U, 0xd6990624U, 0xf40e3585U, 0x106aa070U,
    0x19a4c116U, 0x1e376c08U, 0x2748774cU, 0x34b0bcb5U, 0x391c0cb3U, 0x4ed8aa4aU,
    0x5b9cca4fU, 0x682e6ff3U, 0x748f82eeU, 0x78a5636fU, 0x84c87814U, 0x8cc70208U,
    0x90befffaU, 0xa4506cebU, 0xbef9a3f7U, 0xc67178f2U,
  ]
  let mut h : Array[UInt32] = [
    0x6a09e667U, 0xbb67ae85U, 0x3c6ef372U, 0xa54ff53aU, 0x510e527fU, 0x9b05688cU,
    0x1f83d9abU, 0x5be0cd19U,
  ]
  // 填充：0x80、补零、64 位大端位长度
  let bytes = utf8_bytes(text)
  let bit_length = bytes.length().to_int64() * 8L
  bytes.push(0x80)
  while bytes.length() % 64 != 56 {
    bytes.push(0)
  }
  for i = 7; i >= 0; i = i - 1 {
    bytes.push(((bit_length >> (i * 8)) % 256L).to_int())
  }
  let w : Array[UInt32] = Array::make(64, 0U)
  for block = 0; block < bytes.length() / 64; block = block + 1 {
    for t = 0; t < 16; t = t + 1 {
      let i = block * 64 + t * 4
      w[t] = (bytes[i].reinterpret_as_uint() << 24) |
        (bytes[i + 1].reinterpret_as_uint() << 16) |
        (bytes[i + 2].reinterpret_as_uint() << 8) |
        bytes[i + 3].reinterpret_as_uint()
    }
    for t = 16; t < 64; t = t + 1 {
      let s0 = rotr32(w[t - 15], 7) ^ rotr32(w[t - 15], 18) ^ (w[t - 15] >> 3)
      let s1 = rotr32(w[t - 2], 17) ^ rotr32(w[t - 2], 19) ^ (w[t - 2] >> 10)
      w[t] = w[t - 16] + s0 + w[t - 7] + s1
    }
    let mut a = h[0]
    let mut b = h[1]
    let mut c = h[2]
    let mut d = h[3]
    let mut e = h[4]
    let mut f = h[5]
    let mut g = h[6]
    let mut hh = h[7]
    for t = 0; t < 64; t = t + 1 {
      let s1 = rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25)
      let ch = (e & f) ^ (e.lnot() & g)
      let temp1 = hh + s1 + ch + k[t] + w[t]
      let s0 = rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22)
      let maj = (a & b) ^ (a & c) ^ (b & c)
      let temp2 = s0 + maj
      hh = g
      g = f
      f = e
      e = d + temp1
      d = c
      c = b
      b = a
      a = temp1 + temp2
    }
    h = [
      h[0] + a,
      h[1] + b,
      h[2] + c,
      h[3] + d,
      h[4] + e,
      h[5] + f,
      h[6] + g,
      h[7] + hh,
    ]
  }
  let hex = "0123456789abcdef".to_array()
  let buf = StringBuilder()
  for word in h {
    for shift = 28; shift >= 0; shift = shift - 4 {
      buf.write_string(
        hex[((word >> shift) & 0xFU).reinterpret_as_int()].to_string(),
      )
    }
  }
  buf.to_string()
}

///|
/// 审计模式标识，写入报告与指纹输入。
pub fn AuditMode::to_string(self : AuditMode) -> String {
  match self {
    Strict => "strict"
    Compat => "compat"
  }
}

///|
/// 指纹算法版本，写入文本与 JSON 报告（`fingerprint_version`），
/// 与工具版本 `tool_version` 分开演进：编码规则变化时递增本版本，
/// 工具升版不必然改变算法版本。当前为 2（0.3.0 起）；
/// 版本 1 为 0.3.0 之前未发布版本的编码，见 `audit_fingerprint_v1`。
pub let fingerprint_version : Int32 = 2

///|
/// 长度前缀编码：十进制 UTF-8 字节数 + ":" + 原文。
/// 字段按此编码后拼接不存在边界歧义（解析时先读长度、
/// 再按字节数取字段），字段内容含 ":"、换行或形似头部的
/// 文本也不会与相邻字段混淆。
fn length_prefixed(field : String) -> String {
  "\{utf8_bytes(field).length()}:" + field
}

///|
/// 指纹原像（preimage）规范编码，字段顺序固定：
/// 域分隔头 "rmb-uppercase/audit-fingerprint\n" 之后依次为
/// 算法版本、工具版本、规则集、审计模式、CSV 原文，
/// 每字段长度前缀编码（见 `length_prefixed`），全部按
/// UTF-8 编码后计算 SHA-256。CSV 原文逐字参与：
/// BOM、CRLF/LF、末尾换行有无都会改变指纹，不做任何
/// 隐式规范化（与 CSV 解析接受 BOM/CRLF 是两回事：
/// 解析宽容，指纹对原文敏感）。
fn encode_fingerprint_fields(fields : Array[String]) -> String {
  let buf = StringBuilder()
  buf.write_string("rmb-uppercase/audit-fingerprint\n")
  for field in fields {
    buf.write_string(length_prefixed(field))
  }
  buf.to_string()
}

///|
/// 批量审计校验指纹（算法版本 2）：SHA-256（域分隔头 +
/// 算法版本 + 工具版本 + 规则集 + 审计模式 + CSV 原文，
/// 字段长度前缀编码，规范见 `encode_fingerprint_fields`）。
/// 同输入、同模式、同工具版本指纹一致；任一变化指纹即变。
/// 完整留痕键为「指纹 + 工具版本 + rule_profile」，
/// 并另记 `fingerprint_version`；单看指纹不能反推版本。
pub fn audit_fingerprint(
  content : String,
  mode~ : AuditMode = Strict,
) -> String {
  sha256_hex(
    encode_fingerprint_fields([
      fingerprint_version.to_string(),
      tool_version,
      rule_profile,
      mode.to_string(),
      content,
    ]),
  )
}

///|
/// 指纹算法版本 1（0.3.0 之前未发布版本的编码：域分隔头 +
/// rule_profile + mode + CSV 原文，换行分隔、无工具版本）。
/// 仅保留用于验证旧报告的指纹（迁移核对），新报告一律用
/// `audit_fingerprint`（版本 2）；旧期望值不随升版改动。
pub fn audit_fingerprint_v1(
  content : String,
  mode~ : AuditMode = Strict,
) -> String {
  sha256_hex(
    "rmb-uppercase/audit-fingerprint/v1\nrule_profile=\{rule_profile}\nmode=\{mode.to_string()}\n---\n" +
    content,
  )
}
