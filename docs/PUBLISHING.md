# mooncakes 发布准备清单

状态：**0.3.0 已于 2026-12-29 16:29 CST 在所有者电脑正式
`moon publish` 成功**（账号 qianlingyu666，Server 200 OK）。
注册表元数据已核对：`moon view qianlingyu666/rmb_uppercase`
显示 0.3.0、MIT、仓库链接一致，发布时间
2026-12-29T08:28:44Z。C 层对账结果见下与 docs/ACCEPTANCE.md。

## 已核查（2026-12-25）

- [x] `moon.mod` 名称：`qianlingyu666/rmb_uppercase`（与 GitHub 账号一致；
      发布账号用户名须与名称前缀一致，否则注册表会拒绝）
- [x] `moon.mod` 描述、关键词、`repository`、`readme`、`license = "MIT"` 齐全
- [x] `LICENSE` 文件存在（MIT，Copyright (c) 2026 qianlingyu666）
- [x] README 第一屏：一句话定位、规则依据、范围说明、完整演示（含命令与预期输出）
- [x] 注册表查重：`moon view qianlingyu666/rmb_uppercase` 返回 404、
      `moon search rmb_uppercase` 无结果——该名称尚未被发布占用
- [x] 独立消费者项目引入验证：临时工作区用 `moon.work` 把本仓库作为本地成员，
      消费者模块在 `moon.mod` 中 `import { "qianlingyu666/rmb_uppercase@0.2.0" }`（当时版本）、
      包内 `import { "qianlingyu666/rmb_uppercase" @rmb }`，实跑
      `audit_csv` / `report_to_text` / `to_uppercase` 均正常
      （本地成员解析走本地源码，版本号被忽略；这验证的是对外 API 表面，
      不等于注册表下载验证）
- [x] `moon publish --dry-run`：2026-12-25 云端未登录时试跑被要求
      先 `moon login`（dry-run 也需要登录态）；2026-12-27 所有者电脑
      登录 qianlingyu666 后试跑成功（Server 202 Accepted）。

## 发布前待定（需所有者拍板）

- [x] **版本号**：已升为 `0.3.0`（2026-12-29 发布批），
      `moon.mod`、`tool_version`、README 示例输出、CHANGELOG
      标题、examples 说明五处一致，由 `scripts/check_consistency.py`
      自动检查；破坏性变更（`omit_zheng`→`write_zheng`、规则 ID
      拆分、指纹算法版本 2）在 CHANGELOG 写明迁移方式。
- [x] **CHANGELOG 结构**：原两段「## 未发布」已于 2026-12-27 合并
      （夹在 `0.2.0` 与 `0.1.0` 之间的一段并入 0.2.0），现只剩顶部一段。
- [x] 登录账号确认：发布时所有者电脑 `moon whoami` 为
      `qianlingyu666`，dry-run 通过（Server 202）后正式发布。

## 发布步骤（所有者同意后）

```bash
export PATH="$HOME/.moon/bin:$PATH"
moon login            # 所有者本人操作
moon whoami           # 确认用户名为 qianlingyu666
moon publish --dry-run  # 先校验，不产生发布
moon publish          # 正式发布（不可撤回同版本，慎重）
moon view qianlingyu666/rmb_uppercase  # 发布后核对注册表信息
```

发布后 C 层对账（2026-12-29）：干净消费者项目
`moon add qianlingyu666/rmb_uppercase@0.3.0` 成功（注册表索引
更新、包下载完成，moon.mod 写入依赖）；实际编译运行审计调用
一步因云端执行风险检查拦截下载内容未完成，待所有者确认后
补跑，不声称已验证。Git tag/Release 待所有者电脑用 gh 操作
（云端推送令牌无此权限）。

## 版本一致性三层（2026-12-29 定版）

- A 发布前自动检查：`scripts/check_consistency.py`（五处版本、
  指纹 golden 独立重算、测试组数、规则 ID、法规样本）+
  `scripts/test_cli.py`（`--version`/`--help` 版本与退出码契约）
  + `moon test` JSON golden（version/fingerprint_version）。
- B 发布前人工复核：README/RULES/docs/ACCEPTANCE/示例说明
  逐处读过（发布批执行，结论见验收报告）。
- C 发布后外部对账：Git tag/Release、mooncakes 元数据、
  注册表消费者实际安装运行版本、发布资产与仓库快照一致；
  结果已补记于本文件与验收报告（消费者运行一步待补，见上）。

## 发布后质量冻结线

0.3.0 发布后除真实 bug、验收阻断、安全问题外不再加功能
扩范围；新想法记录待后续版本评估。
