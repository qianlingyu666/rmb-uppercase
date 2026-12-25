# mooncakes 发布准备清单

状态：**只准备、未发布**。发布需要项目所有者的 MoonBit 账号登录
（`moon login`），未经所有者同意不要执行 `moon publish`。

## 已核查（2026-12-25）

- [x] `moon.mod` 名称：`qianlingyu666/rmb_uppercase`（与 GitHub 账号一致；
      发布账号用户名须与名称前缀一致，否则注册表会拒绝）
- [x] `moon.mod` 描述、关键词、`repository`、`readme`、`license = "MIT"` 齐全
- [x] `LICENSE` 文件存在（MIT，Copyright (c) 2026 qianlingyu666）
- [x] README 第一屏：一句话定位、规则依据、范围说明、完整演示（含命令与预期输出）
- [x] 注册表查重：`moon view qianlingyu666/rmb_uppercase` 返回 404、
      `moon search rmb_uppercase` 无结果——该名称尚未被发布占用
- [x] 独立消费者项目引入验证：临时工作区用 `moon.work` 把本仓库作为本地成员，
      消费者模块在 `moon.mod` 中 `import { "qianlingyu666/rmb_uppercase@0.2.0" }`、
      包内 `import { "qianlingyu666/rmb_uppercase" @rmb }`，实跑
      `audit_csv` / `report_to_text` / `to_uppercase` 均正常
      （本地成员解析走本地源码，版本号被忽略；这验证的是对外 API 表面，
      不等于注册表下载验证）
- [x] `moon publish --dry-run` 已试：当前未登录，注册表要求先 `moon login`
      才能校验——dry-run 本身也需要登录态

## 发布前待定（需所有者拍板）

- [ ] **版本号**：`moon.mod` 与 `audit.mbt` 的 `tool_version` 目前都是 `0.2.0`，
      但 `CHANGELOG.md`「未发布」段含破坏性改名
      （`Options.omit_zheng` → `write_zheng`）。若按语义化版本首次发布，
      建议升为 `0.3.0`，并同步 `moon.mod`、`tool_version`、README 示例输出
      与 CHANGELOG（把「未发布」段落定版为该版本号）。
- [ ] **CHANGELOG 结构**：文件里有两段「## 未发布」——一段在顶部（当前），
      一段夹在 `0.2.0` 与 `0.1.0` 之间（内容含已改名的 `omit_zheng` 旧描述）。
      发布前应合并/订正，避免注册表页面展示自相矛盾的更新日志。
- [ ] 登录账号确认：`moon whoami` 当前为未登录；发布用的 mooncakes 账号
      用户名须为 `qianlingyu666`。

## 发布步骤（所有者同意后）

```bash
export PATH="$HOME/.moon/bin:$PATH"
moon login            # 所有者本人操作
moon whoami           # 确认用户名为 qianlingyu666
moon publish --dry-run  # 先校验，不产生发布
moon publish          # 正式发布（不可撤回同版本，慎重）
moon view qianlingyu666/rmb_uppercase  # 发布后核对注册表信息
```

发布后另建一个**不带本地成员**的消费者项目，
`moon add qianlingyu666/rmb_uppercase` 从注册表拉取再跑一遍审计调用，
才算完成注册表侧的引入验证。
