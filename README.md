# rmb-uppercase

人民币金额中文大写转换库（MoonBit）。输入十进制字符串，输出票据风格的中文大写金额；也支持把大写金额转回十进制字符串，用于大小写核对。

用字符串解析而不是浮点数，避免 `0.1` 这类二进制浮点误差；小数超过 2 位直接报错，不做隐式四舍五入。

## 使用场景

- 发票、收据、合同、支票等票据的大写金额填写
- 财务系统中小写金额与大写金额的一致性核对（`parse_uppercase` 反向解析）
- 报表中金额的千分位展示（`format_grouped`）与规范化存储（`normalize`）
- 表单输入的金额合法性校验（`is_valid`）

## 快速开始

```moonbit
match @rmb_uppercase.to_uppercase("1234.56") {
  Ok(upper) => println(upper) // 壹仟贰佰叁拾肆元伍角陆分
  Err(message) => println(message)
}
```

命令行批量转换：

```bash
moon run cmd/main -- 1.05 1001 1234.56
# 1.05 -> 壹元零伍分
# 1,001.00 -> 壹仟零壹元整
# 1,234.56 -> 壹仟贰佰叁拾肆元伍角陆分

moon run cmd/main -- --help
```

运行测试：

```bash
moon test
```

## 示例

| 输入 | 大写输出 |
| --- | --- |
| `0` | 零元整 |
| `1.5` | 壹元伍角整 |
| `1.05` | 壹元零伍分 |
| `1001` | 壹仟零壹元整 |
| `10001` | 壹万零壹元整 |
| `100000001` | 壹亿零壹元整 |
| `1234.56` | 壹仟贰佰叁拾肆元伍角陆分 |
| `-12.34` | 负壹拾贰元叁角肆分 |
| `999999999999.99` | 玖仟玖佰玖拾玖亿玖仟玖佰玖拾玖万玖仟玖佰玖拾玖元玖角玖分 |

## 转换约定

大写金额存在可选写法，本库固定只输出一种：

- 角、分都为零时以「整」结尾：`1` -> `壹元整`
- 只有角没有分时写「X角整」：`1.5` -> `壹元伍角整`
- 角为零、分不为零时写「零X分」：`1.05` -> `壹元零伍分`
- 有分时不写「整」
- 连续的零只读一个「零」；万、亿节整节为零时不读节单位，节间需要时补一个「零」：`100000001` -> `壹亿零壹元整`
- 10 读「壹拾」，不省略「壹」
- 负数以「负」开头，负零按零处理
- 整数部分最多 12 位（到千亿位），小数最多 2 位
- 拒绝千分位逗号、科学计数法、空格、加号和多余的前导零，非法输入返回 `Err(中文说明)`

## API

```moonbit
/// 金额字符串 -> 中文大写
pub fn to_uppercase(amount : String) -> Result[String, String]

/// 带选项转换；Options::new(omit_zheng=true) 可省略结尾的「整」
pub fn to_uppercase_with_options(
  amount : String,
  options : Options,
) -> Result[String, String]

/// 中文大写 -> 十进制字符串（整数不带小数，有角分时固定两位）
pub fn parse_uppercase(upper : String) -> Result[String, String]

/// 规范化为固定两位小数："1.5" -> "1.50"
pub fn normalize(amount : String) -> Result[String, String]

/// 千分位格式化："1234567.8" -> "1,234,567.80"
pub fn format_grouped(amount : String) -> Result[String, String]

/// 合法性校验（不抛错，返回 Bool）
pub fn is_valid(amount : String) -> Bool
pub fn is_valid_uppercase(upper : String) -> Bool
```

## 项目结构

- `rmb_uppercase.mbt`：大写转换核心逻辑（四位分节、零与「整」规则）
- `parse.mbt`：大写金额反向解析
- `format.mbt`：规范化与千分位格式化
- `validate.mbt`：合法性校验
- `cmd/main/main.mbt`：命令行工具
- `rmb_uppercase_test.mbt`：测试（边界、非法输入、往返一致性）

## 许可证

MIT
