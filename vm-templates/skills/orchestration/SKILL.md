---
name: orchestration
description: 在 Orca 派发受监督子任务，分配工作树、收取汇报并释放完成的 worker。
---

# Orca 协作

所有 Orca 命令通过 `mcp__computer__run_command` 在宿主机项目目录运行。缺少该接口时停止，不扩大磁盘共享范围。

## 第 1 步　定位当前终端

先通过 `mcp__computer__run_command` 在 Windows 项目目录执行下列 PowerShell，获取当前项目的候选记录。将示例项目路径改为实际路径，虚拟机的 `/d/projects/demo` 对应 `D:\projects\demo`。不要把宿主机配置目录挂载到虚拟机。

```powershell
$project = 'D:\projects\demo'
$file = 'D:\Cage\orca-bridge\active-handles.json'
if (Test-Path -LiteralPath $file) {
    (Get-Content -LiteralPath $file -Raw -Encoding UTF8 | ConvertFrom-Json) |
        Where-Object { $_.cwd -eq $project -or $_.worktree -eq $project } |
        Sort-Object updatedAt -Descending | Select-Object handle,updatedAt
}
```

唯一且确定属于本次启动的记录，其 `handle` 就是宿主机传入的 `ORCA_TERMINAL_HANDLE`。仅将它用于本会话的 `--from`。记录是启动快照，可能已过期。没有可用记录、身份不符或同项目多终端时才执行下面的回退查询，按当前项目路径、Claude 身份和会话信息核对。仍有歧义就停止派单，不猜测，不把其他终端的句柄当成自己的。

```powershell
orca terminal list --json
```

## 第 2 步　按授权派单

把 HANDLE、工作区、任务和智能体换成实际值。明确目标、文件范围、验收标准、隐私与收口要求。高成本任务先说明方案和成本，获准后再派。单任务使用当前项目。多人并行改代码时每人用独立工作树，两种示例按需选一。

```powershell
orca orchestration worker-start --environment local --from HANDLE --worktree path:D:/projects/demo --agent codex --spec "只读审查指定模块，运行测试并汇报，禁止读取私人数据" --json
orca orchestration worker-start --environment local --from HANDLE --worktree new-child --repo path:D:/projects/demo --name fix-demo --agent codex --spec-file D:/projects/demo/task.md --json
```

记录返回的任务和派发 ID。失败时按 CLI 提示恢复，避免重复派单。

## 第 3 步　收取汇报

派完结束当前轮，等 Orca 自动唤醒。用 check 收信，按需用实际派发 ID 查看状态或输出，不循环轮询。收到提问时用 reply 回复对应消息。

```powershell
orca orchestration check --environment local --from HANDLE --json
orca orchestration worker-show --environment local --dispatch DISPATCH_ID --json
orca orchestration worker-read --environment local --dispatch DISPATCH_ID --json
```

## 第 4 步　验收并释放

当前工作区的 worker 通常自动关闭。对独立工作树或回执标记 `keepOpenByDefault` 的 worker，读完汇报、完成验收与必要合并，确认任务已结束且无需续问后再释放。释放终端不等于删除工作树。

```powershell
orca orchestration worker-release --environment local --dispatch DISPATCH_ID --json
```

当前版本详情见 `orca skills get orchestration`。
