# Claude-Cage × Orca 完整教学指南与一键桥接包

让 Windows 上的 Orca 安全接入 **Claude-Cage** 隔离虚拟机内的 Claude Code，并附带手机 KYC 订阅防直连配置与避坑指南。模型列表由 Orca 实时探测，实际可选模型取决于当前环境。

## 快速入口

- **完整教学与避坑指南**：[`docs/完整配置与避坑教学指南.md`](docs/完整配置与避坑教学指南.md)（重点覆盖：**手机 KYC 与订阅防直连三把锁**、**Claude-Cage 防止国内直连 6 道防线**、**一键接入 Orca 全流程**、**8 大实战踩坑速查表**）
- **安卓正版 `v2rayNG` 安装包**：请点击右侧 **Releases** 页面直接下载（来源于开源项目 [`2dust/v2rayNG`](https://github.com/2dust/v2rayNG) 官方发布，避开应用商店山寨软件）

---

## 一键桥接包前置条件

- Windows 10 或 11、Windows PowerShell 5.1、可写的 D 盘。使用本地磁盘上的普通项目目录。
- 已启动 Orca 和 Claude-Cage。虚拟机内已有可用的 Claude Code、Python 3.9 以上、base64 和 curl。使用 Orca 技能还需 Cage 提供宿主机命令接口。
- 桥接按顺序查找 `CAGE_EXE` 指定的完整路径、`D:\Cage\resources\cage.exe`、当前用户程序目录和 Program Files 下的 `Cage\resources\cage.exe`，最后在 PATH 查找。只使用可信安装路径。

## 四步上手

1. 把整个目录解压到独立目录，例如 `D:\tools\cage-orca`，不要放在磁盘根目录、个人主目录或 Cage 数据目录。
2. 检查 `bridge\claude-blocked-paths.example.txt`，补上本机敏感目录。每行用 `= D:\projects` 只禁止这个目录，或用 `+ D:\private` 禁止整棵子树。支持 `%USERPROFILE%` 等环境变量，行首 `#` 表示注释。
3. 在该目录的命令提示符运行 `install.bat`。它会安装到 `%USERPROFILE%\.local\bin`，将该目录加入用户 PATH，通过 Cage 注入虚拟机模板。已有桥接程序会先备份到 `D:\Cage\orca-bridge\backups`，保留已有黑名单、设置文件和个人规则，更新技能指引并移除旧版合并技能。升级时请把新增的个人路径写进安装目录里的 `claude-blocked-paths.txt`。重新登录 Windows 可让应用获取新 PATH。
4. 运行 `check.bat`，确认三份技能文件均通过检查、旧版技能已移除。在 Orca 的干净项目子目录新开 Claude 会话。

## 三个技能怎么选

技能名与 Orca 官方完全一致：`/orchestration`、`/orca-cli`、`/orca-computer-use`，不用多记一套命令。Claude 会按需读取，也可以直接输入技能名。

| 技能 | 什么时候用 |
| --- | --- |
| `/orchestration` | 派发受监督子任务、接收汇报、验收后释放会话 |
| `/orca-cli` | 内置浏览器验收网页、查看文件和 Diff、检索项目历史、查看工作树与端口 |
| `/orca-computer-use` | 只有命令行、COM 和脚本无法完成时，才用它在后台操作桌面窗口。涉及前台操作须先征得同意 |

安装位置为 `~/.claude/skills/<技能名>/SKILL.md`。重复安装保留同名的有效技能和已有设置。若旧技能目录包含额外文件，安装器会停止，避免误删。

## 防封与隐私红线

- 保持现有虚拟机登录、语言、时区和网络设置。只在获授权环境中使用，遵守服务条款。本工具不保证账号状态。
- 不在 Windows 安装原生 Claude 或登录原生 Claude 账号。不要把用户主目录、系统目录、凭据目录或整个磁盘共享给 Cage。黑名单只检查启动目录，不能替代磁盘共享权限。
- 仅四个 Orca 探测目录允许重定向。探测在空的 `D:\Cage\safe-probe` 运行，不共享 AppData。其他敏感路径连帮助命令也会拦截。内置规则始终生效。
- 终端记录只在本机 `D:\Cage\orca-bridge\active-handles.json` 保存最近 64 条启动记录。通过宿主机接口按项目查找。不要分享这份文件、备份、日志或个人黑名单。只分享未填入个人路径的原始包。

## 常见问题

**只有模型别名**　确认 Cage 正在运行、探测目录为空，并在干净目录执行 `orca agent models --agent claude --json`。检查模型的 id 和 label。请勿放开整个 AppData。

**看不到中文回复**　安装器只在设置文件不存在时写入中文模板。已有设置请保留原字段，仅合并 `"language": "Chinese"`。自检按原环境核对 `LANG=en_US.UTF-8` 与 `TZ=America/Los_Angeles`，不修改它们。

**网络检查失败**　自检只向 Anthropic 官网发 HTTPS HEAD 请求，丢弃响应和错误详情。网络连通不代表登录有效。

**找不到命令或被拦截**　检查 Cage 安装位置、用户 PATH 和自定义规则。使用完整的普通本地路径，不通过目录链接启动。不存在的测试目录会显示 SKIP。自检失败返回非零退出码。
