---
name: orca-computer-use
description: 仅在命令行、COM 和脚本无法完成时，用 Orca 在后台操作本地桌面窗口和控件。
---

# 后台操作桌面窗口

能用 CLI、COM、脚本或接口完成就不用 GUI。网页验收优先读 `orca-cli`，使用 Orca 内置浏览器。以下命令都通过 `mcp__computer__run_command` 在 Windows 宿主机执行，路径从 `/d/...` 转为 `D:/...`。

**不抢前台焦点，不碰用户鼠标键盘。** 不能保证静默时先停下，向用户说明原因和影响，得到明确同意才可接管前台。不得自行加 `--activate` 或 `--restore-window`。不要读取私人窗口、凭据或无关内容。

## 识别目标

先核实平台能力。只查获授权应用，已运行则跳过启动。部分应用启动时会自行置前，有此风险先征得同意。用实际应用标识或进程选择器替换 APP，按窗口列表替换 WINDOW。无窗口 ID 时改用 `--window-index`。

```powershell
orca computer capabilities --json
orca computer list-apps --json
orca computer launch-app APP --json
orca computer list-windows --app APP --json
orca computer get-app-state --app APP --window-id WINDOW --no-screenshot --json
```

## 操作与复核

每次按最新状态选控件编号，优先后台控件操作。下面是独立示例。状态变化后重新读取，等待设超时。仅在必要时截取已确认无隐私的目标窗口。

```powershell
orca computer click --app APP --window-id WINDOW --element-index 42 --no-screenshot --json
orca computer type-text --app APP --window-id WINDOW --element-index 17 --text '示例' --no-screenshot --json
orca computer wait --app APP --window-id WINDOW --text '已保存' --timeout 5000 --json
```

每步检查 `action.delivery` 或启动结果的 `delivery`。出现 `foreground` 立即停下并告知用户。遇 `background_unavailable` 先找后台接口，禁止自动切前台或盲目重试。

Windows 的坐标点击、拖动、无控件编号的输入及 `orca computer hotkey --app APP --window-id WINDOW --key CmdOrCtrl+A --json` 需要前台。仅获明确同意后才可按帮助加 `--restore-window`。更多限制见 `orca skills get computer-use`。
