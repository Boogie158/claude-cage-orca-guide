param([ValidateSet('install','check')][string]$Mode)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\bridge\bridge.ps1"
$bin = Join-Path $env:USERPROFILE '.local\bin'
$env:ORCA_TERMINAL_HANDLE = ''
$utf8 = [Text.UTF8Encoding]::new($false)

$skills = 'orchestration','orca-cli','orca-computer-use'

function Invoke-VM([string]$action) {
    $map = @{}
    if ($action -eq 'install') {
        $items = @('settings.json','CLAUDE.md') + @($skills | ForEach-Object { "skills/$_/SKILL.md" })
        foreach ($item in $items) {
            $map[$item] = [IO.File]::ReadAllText("$PSScriptRoot\vm-templates\$item")
        }
    }
    $code = 'skills = ' + (ConvertTo-Json -InputObject $skills -Compress) + [Environment]::NewLine + "mode = '$action'" + [Environment]::NewLine + 'templates = ' + (ConvertTo-Json -InputObject $map -Compress) + [Environment]::NewLine + [IO.File]::ReadAllText("$PSScriptRoot\vm-setup.py")
    $payload = [Convert]::ToBase64String($utf8.GetBytes($code))
    $ErrorActionPreference = 'Continue'
    $result = & $cage run sh -c "echo $payload | base64 -d | python3" 2>&1
    if ($LASTEXITCODE -ne 0) { throw '虚拟机执行失败，请确认 Cage 已启动且具备 Python 3。' }
    return $result
}

function Install-Bridge {
    $target = 'D:\Cage\orca-bridge\backups\' + [Guid]::NewGuid().ToString('N')
    [void][IO.Directory]::CreateDirectory($bin)
    foreach ($name in 'bridge.ps1','claude-blocked-paths.example.txt','claude','claude.cmd') {
        $dest = Join-Path $bin ($name.Replace('.example',''))
        $src = Join-Path "$PSScriptRoot\bridge" $name
        if ([IO.File]::Exists($dest)) {
            if ($name.EndsWith('.txt')) { continue }
            if ([IO.File]::ReadAllText($src) -ceq [IO.File]::ReadAllText($dest)) { continue }
            [void][IO.Directory]::CreateDirectory($target)
            [IO.File]::Copy($dest,"$target\$name")
        }
        [IO.File]::Copy($src,$dest,$true)
    }
    $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment',$true)
    try {
        $old = [string]$key.GetValue('Path','',[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
        $paths = @($old.Split(';') | Where-Object { $_ -and [Environment]::ExpandEnvironmentVariables($_).TrimEnd('\') -ne $bin })
        $updated = (@($bin) + $paths) -join ';'
        if ($updated -ne $old) {
            $kind = if ($old) { $key.GetValueKind('Path') } else { [Microsoft.Win32.RegistryValueKind]::ExpandString }
            $key.SetValue('Path',$updated,$kind)
        }
    } finally { $key.Dispose() }
    if ((Invoke-VM install) -notcontains 'KIT_INSTALLED') { throw '虚拟机未确认模板写入。' }
    Write-Host '安装完成。重新登录 Windows 或刷新用户环境后运行 check.bat。'
    if (Test-Path -LiteralPath $target) { Write-Host "原桥接文件备份在 $target" }
}

function Report-Check([string]$label,[bool]$ok) {
    if ($ok) { Write-Host "[PASS] $label" }
    else { Write-Host "[FAIL] $label"; $script:failed = $true }
}

function Test-Bridge {
    $script:failed = $false
    $file = Join-Path $bin 'claude.cmd'
    if (!(Test-Path -LiteralPath $file)) { throw '请先安装桥接脚本。' }
    $ErrorActionPreference = 'Continue'
    $version = & $file --version 2>&1
    Report-Check 'Claude CLI 版本' ($LASTEXITCODE -eq 0 -and "$version" -match '\d+\.\d+')
    $n = 0
    $labels = '用户根目录','.ssh','AppData','Cage'
    foreach ($dir in $env:USERPROFILE,"$env:USERPROFILE\.ssh","$env:USERPROFILE\AppData",'D:\Cage') {
        $label = $labels[$n++]
        if (![IO.Directory]::Exists($dir)) { Write-Host '[SKIP] 目标目录不存在'; continue }
        Push-Location -LiteralPath $dir
        try {
            $msg = & $file --help 2>&1
            Report-Check "敏感目录拦截 $label" ($LASTEXITCODE -eq 1 -and "$msg" -match '\[BLOCKED\]')
        } finally { Pop-Location }
    }
    $ErrorActionPreference = 'Stop'
    $orca = "$env:LOCALAPPDATA\Programs\orca\resources\bin\orca.exe"
    if (![IO.File]::Exists($orca)) { $orca = (Get-Command orca.exe -CommandType Application).Source }
    $ErrorActionPreference = 'Continue'
    $installed = & $orca agent installed --json 2>$null | ConvertFrom-Json
    Report-Check 'Orca 已识别 Claude' ($installed.result.agents.id -contains 'claude')
    $catalog = & $orca agent models --agent claude --json 2>$null | ConvertFrom-Json
    $models = @($catalog.result.models | Where-Object { $_.id -match '^claude-.*\d' -and $_.label -match '\d' })
    Report-Check "带版本号的模型数量 $($models.Count)" ($models.Count -gt 0)
    $ErrorActionPreference = 'Stop'
    $flags = Invoke-VM check
    Report-Check '虚拟机中文回复设置' ($flags -contains 'KIT_CHINESE')
    Report-Check '虚拟机语言与时区' ($flags -contains 'KIT_LOCALE')
    Report-Check '虚拟机 HTTPS 连通性' ($flags -contains 'KIT_HTTPS')
    foreach ($name in $skills) {
        Report-Check "技能 /$name" ($flags -contains "KIT_SKILL_$name")
    }
    Report-Check '旧版技能已移除' ($flags -contains 'KIT_MIGRATED')
    if ($script:failed) { exit 1 }
}

try {
    if (Test-Blocked $PSScriptRoot) { throw '请将配置包放在独立的项目子目录。' }
    Assert-PlainDirectory $PSScriptRoot
    $cage = Find-Cage
    if (!(Get-Process -Name Cage -ErrorAction SilentlyContinue)) { throw '请先启动 Claude-Cage。' }
    if ($Mode -eq 'install') { Install-Bridge } else { Test-Bridge }
} catch {
    if ($_.Exception -is [Management.Automation.RuntimeException] -and $_.Exception.Message -match '^[\u4e00-\u9fff]') { [Console]::Error.WriteLine($_.Exception.Message) }
    [Console]::Error.WriteLine("操作未完成，请检查依赖和路径。位置 $($_.InvocationInfo.ScriptLineNumber)，错误类型 $($_.Exception.GetType().Name)")
    exit 1
}
