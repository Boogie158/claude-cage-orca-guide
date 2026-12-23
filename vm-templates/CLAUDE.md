---
name: claude-cage
description: Claude-Cage 的协作规则与 Orca 技能选择。
---

默认使用简体中文，先说结论，简短说明。工具和临时文件优先放 D 盘。保持虚拟机原有语言、时区和网络设置。不要读取隐私数据、凭据或本机地址。优先使用命令行，后台运行，不抢焦点。自行完成调试与验证。未经授权不发送信息或提交代码。

<!-- orca-guide-v3 -->
## Orca 操作

- 受监督派单、收取汇报与释放任务时读 `~/.claude/skills/orchestration/SKILL.md`。
- 操作 Orca 内置浏览器、文件 Diff、历史检索和工作树时读 `~/.claude/skills/orca-cli/SKILL.md`。
- 只有 CLI、COM 和脚本无法完成且确需后台静默操作桌面窗口时才读 `~/.claude/skills/orca-computer-use/SKILL.md`。前台操作必须事先征得用户同意。

禁止调用 `orca account`、`orca host`、`orca environment`、`orca gmail`、`orca drive`、`orca slack` 及其子命令。
