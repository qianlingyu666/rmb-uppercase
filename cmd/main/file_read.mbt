///|
/// 读取 --audit-file 指定的 CSV 文件（native/wasm 目标）。
/// 文件不存在/无权限与编码错误分别报错，调用方以退出码 2 结束；
/// 编码按严格 UTF-8 校验，不做有损替换，避免乱码静默入账。
async fn read_audit_file(path : String) -> Result[String, String] {
  let bytes = @fs.read_binary(path) catch {
    e => return Err("无法读取文件「\{path}」：\{e}")
  }
  Ok(@utf8.decode(bytes)) catch {
    _ =>
      Err(
        "文件「\{path}」不是合法的 UTF-8 编码，请另存为 UTF-8 后重试",
      )
  }
}
