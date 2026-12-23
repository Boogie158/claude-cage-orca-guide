# Windows PowerShell 5.1. No stdout except for the cmd plan or the CLI itself.
$ErrorActionPreference = 'Stop'
function Find-Cage {
    foreach ($path in @($env:CAGE_EXE,'D:\Cage\resources\cage.exe',
        "$env:LOCALAPPDATA\Programs\Cage\resources\cage.exe",
        "$env:ProgramFiles\Cage\resources\cage.exe")) {
        if ($path -match '^[A-Za-z]:\\' -and [IO.File]::Exists($path)) { return $path }
    }
    # Only search PATH. Never pick up a project-local executable implicitly.
    $ErrorActionPreference = 'Continue'
    $paths = & "$env:SystemRoot\System32\where.exe" '$PATH:cage.exe' 2>$null
    $ErrorActionPreference = 'Stop'
    foreach ($path in $paths) {
        if ($path -match '^[A-Za-z]:\\' -and [IO.File]::Exists($path)) { return $path }
    }
    throw '找不到 cage.exe，请设置 CAGE_EXE 为完整路径。'
}

function Test-Blocked([string]$dir) {
    $rules = @(
        '= %USERPROFILE%', '= C:\', '= D:\', '= D:\Orca_project',
        '+ D:\Cage', '+ %USERPROFILE%\.ssh', '+ %USERPROFILE%\.claude-cage',
        '+ %USERPROFILE%\.claude', '+ %USERPROFILE%\AppData',
        '+ C:\Windows', '+ C:\Program Files', '+ C:\Program Files (x86)'
    )
    $file = Join-Path $PSScriptRoot 'claude-blocked-paths.txt'
    if ([IO.File]::Exists($file)) {
        $rules += [IO.File]::ReadAllLines($file,[Text.UTF8Encoding]::new($false,$true))
    }
    $dir = $dir.TrimEnd('\')
    foreach ($line in $rules) {
        $rule = $line.Trim()
        if (!$rule -or $rule.StartsWith('#')) { continue }
        if ($rule -notmatch '^([=+])\s*(.+)$') { throw '黑名单格式错误，请使用 = 或 +。' }
        $tree = $Matches[1] -eq '+'
        $path = [Environment]::ExpandEnvironmentVariables($Matches[2]).Replace('/','\').TrimEnd('\')
        if ($path -notmatch '^[a-z]:($|\\)' -or $path -match '%[^%]+%') { throw '请核对黑名单中的路径或变量。' }
        if ($dir -eq $path -or ($tree -and $dir.StartsWith($path+'\',[StringComparison]::OrdinalIgnoreCase))) { return $true }
    }
    return $false
}

function Assert-PlainDirectory([string]$path) {
    if ($path -notmatch '^[A-Za-z]:\\' -or $path -match '~[0-9]+(\.|\\|$)') { throw '请在本地磁盘的完整路径下运行。' }
    for ($p = [IO.DirectoryInfo]::new($path); $null -ne $p; $p = $p.Parent) {
        if ($p.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw '拒绝使用目录链接。' }
    }
}

function Save-Handle([string]$dir) {
    $h = $env:ORCA_TERMINAL_HANDLE
    if (!$h -or $h -notmatch '^[a-z0-9_.:-]{1,256}$') { return }
    $root = 'D:\Cage\orca-bridge'
    $file = "$root\active-handles.json"
    $guard = $null
    $tmp = $null
    try {
        [void][IO.Directory]::CreateDirectory($root)
        Assert-PlainDirectory $root
        for ($i=0; $i -lt 8; $i++) {
            try { $guard = [IO.File]::Open("$root\handles.lock",'OpenOrCreate','ReadWrite','None'); break }
            catch [IO.IOException] { Start-Sleep -Milliseconds 30 }
        }
        if (!$guard) { return }
        $worktree = $env:ORCA_WORKTREE_PATH
        if (!$worktree) { $worktree = $dir }
        $rows = @([ordered]@{cwd=$dir;handle=$h;worktree=$worktree;updatedAt=[DateTime]::UtcNow.ToString('o')})
        if ([IO.File]::Exists($file)) {
            foreach ($row in ([IO.File]::ReadAllText($file) | ConvertFrom-Json)) {
                if ($row.handle -and $row.handle -ne $h -and $rows.Count -lt 64) {
                    $rows += $row | Select-Object cwd,handle,worktree,updatedAt
                }
            }
        }
        $tmp = "$file.$PID.tmp"
        [IO.File]::WriteAllText($tmp,(ConvertTo-Json -InputObject $rows -Compress),[Text.UTF8Encoding]::new($false))
        if ([IO.File]::Exists($file)) { [IO.File]::Replace($tmp,$file,"$tmp.bak"); [IO.File]::Delete("$tmp.bak") }
        else { [IO.File]::Move($tmp,$file) }
    } catch { } finally {
        if ($guard) { $guard.Dispose() }
        if ($tmp) { try { [IO.File]::Delete($tmp) } catch { } }
    }
}

function Get-BridgePlan([bool]$hintProbe) {
    $dir = [Environment]::CurrentDirectory
    $probe = $false
    foreach ($name in 'rate-limit-pty-cwd','acp-listing-sessions','acp-temp','acp-tool-free') {
        if ($dir -eq "$env:APPDATA\orca\$name") { $probe = $true }
    }
    if (!$probe) {
        if (Test-Blocked $dir) { throw '[BLOCKED] 敏感目录已拦截，请切换到干净的项目目录。' }
        Assert-PlainDirectory $dir
    }
    $exe = Find-Cage
    if (!(Get-Process -Name Cage -ErrorAction SilentlyContinue)) { throw '请先启动 Claude-Cage，等虚拟机就绪后重试。' }
    if ($probe -or $hintProbe) {
        $safe = 'D:\Cage\safe-probe'
        [void][IO.Directory]::CreateDirectory($safe)
        Assert-PlainDirectory $safe
        if ([IO.Directory]::GetFileSystemEntries($safe).Length) { throw '安全探测目录必须为空。' }
    }
    if (!$probe) { Save-Handle $dir }
    if ($probe -or $hintProbe) { return "probe|$exe" }
    return "run|$exe"
}

if ($MyInvocation.InvocationName -eq '.') { return }
try {
    if ($args[0] -eq 'plan') {
        Get-BridgePlan ($env:BRIDGE_HINT -eq 'probe')
        exit 0
    }
    if ($args[0] -ne 'shell') { throw '请通过 claude 启动。' }
    $plan = (Get-BridgePlan ($args[1] -in '--version','-v','--help','-h')).Split('|')
    if ($plan[0] -eq 'probe') { [Environment]::CurrentDirectory = 'D:\Cage\safe-probe' }
    # Use inherited console handles and Windows argv quoting, without a second cmd parse.
    $info = [Diagnostics.ProcessStartInfo]::new()
    $info.FileName = $plan[1]
    $info.UseShellExecute = $false
    $info.WorkingDirectory = [Environment]::CurrentDirectory
    $info.Arguments = 'claude'
    for ($i=1; $i -lt $args.Count; $i++) {
        $value = $args[$i] -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1'
        $info.Arguments += ' "' + $value + '"'
    }
    $child = [Diagnostics.Process]::Start($info)
    $child.WaitForExit()
    exit $child.ExitCode
} catch {
    [Console]::Error.WriteLine('[Claude-Cage] ' + $_.Exception.Message)
    exit 1
}
