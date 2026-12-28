///|
/// js/wasm-gc 目标无文件系统访问：--audit-file 明确报错，
/// 提示改用 --target wasm/native 运行或 --audit 传入文本，
/// 不静默失败。仓库默认目标为 wasm，正常演示不受影响。
async fn read_audit_file(_path : String) -> Result[String, String] {
  @async.pause()
  Err(
    "当前构建目标不支持读取文件：请用 moon run --target wasm cmd/main 运行，或改用 --audit 传入 CSV 文本",
  )
}
