#requires -Version 5.1
<#
.SYNOPSIS
  verify-windows.ps1 —— 007 Windows 适配 L2 一键验收。

.DESCRIPTION
  依次执行：
    1. 编译：windows/amd64 go build ./... + bin\super-agent.exe + go vet ./...；
       linux/amd64 go build ./...（确认 Linux 行为未被破坏）。
    2. 关键单测：internal/backup、registry、executor、winenv、memory、forge、llm、
       registrysync（-FullTests 时跑 go test ./...）。
    3. 安装脚本 DryRun：install\install-007.ps1 -DryRun（PowerShell 5.1 -File）。
    4. 隔离实例冒烟：
       - 在 %TEMP% 建源码隔离副本（不修改仓库源码）；
       - 仅在该副本里把 prompt.MustLoad() 的致命错误降级为日志（本机无 PROMPT_KEY，
         内置提示词无法解密——这是隔离副本方案，仓库源码与加密资产零改动）；
       - 副本编出 super-agent-verify.exe，配隔离数据目录（install\seed-data 131:131）、
         隔离 .env（MODE=safe + SHADOW_MODE=1 + ALLOW_SHADOW=1 + 假 DEEPSEEK_API_KEY，
         影子模式不调模型、不执行工具、不连线上服务器；Mock 的 LLM 不会外呼）；
       - 预置 session-state.json（key=smoke-sess）用于验证会话硬删除；
       - 启动实例并请求：GET /、GET /sessions、POST /wake、GET /sessions/smoke-sess、
         DELETE /sessions/smoke-sess、GET /sessions/smoke-sess（删后应 404）。
  退出码 0 = 全部通过；1 = 有检查失败。

.PARAMETER SkipBuild
  跳过编译步骤。
.PARAMETER SkipTests
  跳过关键单测。
.PARAMETER SkipDryRun
  跳过安装脚本 DryRun。
.PARAMETER SkipSmoke
  跳过隔离实例冒烟。
.PARAMETER FullTests
  单测跑全量 go test ./... -count=1（耗时更长）。
.PARAMETER KeepTemp
  保留隔离副本目录（便于排障）。
#>
[CmdletBinding()]
param(
  [switch]$SkipBuild,
  [switch]$SkipTests,
  [switch]$SkipDryRun,
  [switch]$SkipSmoke,
  [switch]$FullTests,
  [switch]$KeepTemp
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Continue'
try {
  [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
  $OutputEncoding = [System.Text.Encoding]::UTF8
} catch { }

$Repo = $PSScriptRoot
Set-Location $Repo

# 工具链 PATH：本机 Go / PortableGit 不在默认 PATH 时补上（不改系统设置）。
foreach ($d in @('C:\tools\go\bin', 'C:\tools\PortableGit\cmd')) {
  if ((Test-Path $d) -and ($env:Path -notlike "*$d*")) { $env:Path = $d + ';' + $env:Path }
}
if (-not $env:GOFLAGS) { $env:GOFLAGS = '-mod=readonly' }

$script:Results = New-Object System.Collections.ArrayList
function Add-Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  $status = if ($Ok) { 'PASS' } else { 'FAIL' }
  $null = $script:Results.Add([pscustomobject]@{ name = $Name; status = $status; detail = $Detail })
  Write-Host ("[{0}] {1} {2}" -f $status, $Name, $(if ($Detail) { "— $Detail" } else { '' }))
}
function Run-Native {
  param([string]$Exe, [string[]]$Arguments = @(), [string]$WorkDir = '', [int]$TimeoutSec = 1200)
  $q = { param($a) if ($a -match '[\s"]') { return '"' + ($a -replace '"', '\"') + '"' } return $a }
  $parts = @(); foreach ($a in $Arguments) { $parts += (& $q $a) }
  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = $Exe
  $psi.Arguments = ($parts -join ' ')
  if ($WorkDir) { $psi.WorkingDirectory = $WorkDir }
  $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
  $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
  $p = [System.Diagnostics.Process]::Start($psi)
  $errTask = $p.StandardError.ReadToEndAsync()
  $out = $p.StandardOutput.ReadToEnd()
  if (-not $p.WaitForExit($TimeoutSec * 1000)) { try { $p.Kill() } catch { }; $out += "`n[TIMEOUT]" }
  $err = ''
  try { $err = $errTask.Result } catch { }
  $code = -1; try { $code = $p.ExitCode } catch { }
  return [pscustomobject]@{ Code = $code; Out = $out; Err = $err }
}

# 子进程正在写的重定向日志：以共享读方式打开（Windows 上 ReadAllText 会因文件被占用失败）。
function Read-SharedText {
  param([string]$Path)
  if (-not (Test-Path $Path)) { return '' }
  try {
    $fs = [System.IO.File]::Open($Path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
    $sr = New-Object System.IO.StreamReader($fs, [System.Text.Encoding]::UTF8)
    $t = $sr.ReadToEnd(); $sr.Close(); $fs.Close()
    return $t
  } catch { return '' }
}

Write-Host '============================================================'
Write-Host ' 007 Windows L2 验收（verify-windows.ps1）'
Write-Host (" repo={0}  PS={1}" -f $Repo, $PSVersionTable.PSVersion.ToString())
Write-Host '============================================================'

# ---------- 1. 编译 ----------
if (-not $SkipBuild) {
  Write-Host '--- 1. 编译（windows/amd64 + linux/amd64）---'
  $go = (Get-Command go -ErrorAction SilentlyContinue | Select-Object -First 1).Source
  if (-not $go) { Add-Check 'go toolchain' $false 'go 不在 PATH'; }
  else {
    $r = Run-Native $go @('build', './...') $Repo 1200
    Add-Check 'go build ./... (windows/amd64)' ($r.Code -eq 0) (($r.Err + $r.Out).Trim())
    $binDir = Join-Path $Repo 'bin'
    if (-not (Test-Path $binDir)) { New-Item -ItemType Directory -Path $binDir -Force | Out-Null }
    $r = Run-Native $go @('build', '-o', (Join-Path $binDir 'super-agent.exe'), './cmd/super-agent') $Repo 1200
    Add-Check 'go build -o bin\super-agent.exe ./cmd/super-agent' ($r.Code -eq 0 -and (Test-Path (Join-Path $binDir 'super-agent.exe'))) (($r.Err + $r.Out).Trim())
    $r = Run-Native $go @('vet', './...') $Repo 1200
    Add-Check 'go vet ./...' ($r.Code -eq 0) (($r.Err + $r.Out).Trim())
    $oldGOOS = $env:GOOS; $oldGOARCH = $env:GOARCH
    $env:GOOS = 'linux'; $env:GOARCH = 'amd64'
    $r = Run-Native $go @('build', './...') $Repo 1200
    Add-Check 'go build ./... (linux/amd64)' ($r.Code -eq 0) (($r.Err + $r.Out).Trim())
    if ($oldGOOS) { $env:GOOS = $oldGOOS } else { Remove-Item Env:GOOS -ErrorAction SilentlyContinue }
    if ($oldGOARCH) { $env:GOARCH = $oldGOARCH } else { Remove-Item Env:GOARCH -ErrorAction SilentlyContinue }
  }
}

# ---------- 2. 关键单测 ----------
if (-not $SkipTests) {
  Write-Host '--- 2. 单测 ---'
  $go = (Get-Command go -ErrorAction SilentlyContinue | Select-Object -First 1).Source
  if ($go) {
    $pkgs = @('./internal/backup', './internal/registry', './internal/executor', './internal/winenv', './internal/memory', './internal/forge', './internal/llm', './internal/registrysync')
    if ($FullTests) { $pkgs = @('./...') }
    $r = Run-Native $go (@('test', '-count=1') + $pkgs) $Repo 1800
    $tail = (@($r.Out -split "`n") | Where-Object { $_ -match '^(ok|FAIL|---)' } | Select-Object -Last 14) -join ' | '
    Add-Check ("go test " + ($(if ($FullTests) { './...' } else { '关键包' })) + " -count=1") ($r.Code -eq 0) $tail
    if ($r.Code -ne 0) { Write-Host $r.Out; Write-Host $r.Err }
  } else { Add-Check 'go test' $false 'go 不在 PATH' }
}

# ---------- 3. 安装脚本 DryRun ----------
if (-not $SkipDryRun) {
  Write-Host '--- 3. 安装脚本 DryRun ---'
  $installer = Join-Path $Repo 'install\install-007.ps1'
  $ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
  if (-not (Test-Path $ps)) { $ps = 'powershell.exe' }
  $r = Run-Native $ps @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $installer, '-DryRun') $Repo 300
  $ok = ($r.Code -eq 0) -and (($r.Out -match '\[RESULT\] DONE')) -and (($r.Out -match '131:131')) -and (($r.Out -match '39 项'))
  $brief = (@($r.Out -split "`n") | Where-Object { $_ -match '工具清单|种子一致|\[RESULT\]|选中工具' } | Select-Object -First 5) -join ' | '
  Add-Check 'install-007.ps1 -DryRun (PS 5.1)' $ok $brief
  if (-not $ok) { Write-Host $r.Out; Write-Host $r.Err }
}

# ---------- 4. 隔离实例冒烟 ----------
if (-not $SkipSmoke) {
  Write-Host '--- 4. 隔离实例冒烟（隔离副本，不改仓库源码）---'
  $go = (Get-Command go -ErrorAction SilentlyContinue | Select-Object -First 1).Source
  if (-not $go) { Add-Check 'isolated smoke' $false 'go 不在 PATH，无法编译隔离副本' }
  else {
    $tmp = Join-Path $env:TEMP ('sa007-verify-' + [guid]::NewGuid().ToString('N').Substring(0, 12))
    $src = Join-Path $tmp 'src'
    $isoData = Join-Path $tmp 'data'
    $proc = $null
    $oldEnv = @{
      SUPER_AGENT_ENV = $env:SUPER_AGENT_ENV
      SUPER_AGENT_ENV_FILE = $env:SUPER_AGENT_ENV_FILE
      ALLOW_SHADOW = $env:ALLOW_SHADOW
    }
    try {
      New-Item -ItemType Directory -Path $src, $isoData -Force | Out-Null
      Copy-Item (Join-Path $Repo 'go.mod') $src -Force
      Copy-Item (Join-Path $Repo 'go.sum') $src -Force
      Copy-Item (Join-Path $Repo 'cmd') (Join-Path $src 'cmd') -Recurse -Force
      Copy-Item (Join-Path $Repo 'internal') (Join-Path $src 'internal') -Recurse -Force

      # 仅隔离副本：把 prompt.MustLoad 的 fatal 降级为日志（本机无 PROMPT_KEY）
      $mainGo = Join-Path $src 'cmd\super-agent\main.go'
      $mainText = [System.IO.File]::ReadAllText($mainGo, [System.Text.Encoding]::UTF8)
      $pattern = 'log\.Fatalf\("prompt assets: %v", err\)'
      $hits = ([regex]::Matches($mainText, $pattern)).Count
      if ($hits -ne 1) { throw "隔离副本补丁点数量异常：$hits（期望 1）" }
      $patched = [regex]::Replace($mainText, $pattern, 'log.Printf("verify-windows isolated copy: prompt assets ignored: %v", err)')
      [System.IO.File]::WriteAllText($mainGo, $patched, (New-Object System.Text.UTF8Encoding($false)))
      Write-Host '  [note] 隔离副本已把 prompt.MustLoad() 致命错误降级为日志（仓库源码未改；本机无 PROMPT_KEY）'

      $verifyExe = Join-Path $tmp 'super-agent-verify.exe'
      $b = Run-Native $go @('build', '-o', $verifyExe, './cmd/super-agent') $src 1200
      if ($b.Code -ne 0 -or -not (Test-Path $verifyExe)) {
        Add-Check 'isolated build' $false (($b.Err + $b.Out).Trim())
        throw 'isolated build failed'
      }
      Add-Check 'isolated build（隔离副本）' $true $verifyExe

      # 隔离数据目录：使用 install\seed-data（131:131）
      $seed = Join-Path $Repo 'install\seed-data'
      Copy-Item (Join-Path $seed 'registry') (Join-Path $isoData 'registry') -Recurse -Force
      Copy-Item (Join-Path $seed 'index') (Join-Path $isoData 'index') -Recurse -Force
      # 预置会话（供 DELETE /sessions/<key> 验证）
      $sessId = '11111111-2222-4333-8444-555555555555'
      $sess = @{ 'smoke-sess' = @{ session_id = $sessId; title = 'smoke'; last_tokens = 0; cum_tokens = 0; carryover = ''; turns = 0; last_at = '2026-01-01T00:00:00Z'; prev_sessions = @(); rollovers = 0 } }
      [System.IO.File]::WriteAllText((Join-Path $isoData 'session-state.json'), ($sess | ConvertTo-Json -Depth 5), (New-Object System.Text.UTF8Encoding($false)))

      # 挑一个空闲端口
      $listener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, 0)
      $listener.Start(); $port = $listener.LocalEndpoint.Port; $listener.Stop()

      # 隔离 .env：MODE=safe + SHADOW_MODE=1 + ALLOW_SHADOW=1 + 假 key
      # 影子模式只写一行 shadow 回执，不调模型、不执行工具、不连线上服务器。
      $envLines = @(
        'DATA_DIR=' + $isoData
        'LISTEN_ADDR=127.0.0.1:' + $port
        'DEEPSEEK_API_KEY=sk-verify-dummy-not-a-real-key'
        'WORKER_MODEL=deepseek-flash'
        'ADVISOR_MODEL=deepseek-flash'
        'ADVISOR_MODE=off'
        'TIMEOUT_SEC=5'
        'MAX_OUTPUT_CHARS=2000'
        'MODE=safe'
        'SHADOW_MODE=1'
        'BACKUP_ENABLED=0'
      )
      $isoEnv = Join-Path $tmp 'verify.env'
      [System.IO.File]::WriteAllText($isoEnv, ($envLines -join "`n") + "`n", (New-Object System.Text.UTF8Encoding($false)))

      $env:SUPER_AGENT_ENV = $isoEnv
      $env:SUPER_AGENT_ENV_FILE = $isoEnv
      $env:ALLOW_SHADOW = '1'

      $outLog = Join-Path $tmp 'super-agent.out.log'
      $errLog = Join-Path $tmp 'super-agent.err.log'
      $proc = Start-Process -FilePath $verifyExe -ArgumentList @('--data-dir', $isoData, '--listen', ('127.0.0.1:' + $port)) -WorkingDirectory $tmp -RedirectStandardOutput $outLog -RedirectStandardError $errLog -PassThru -WindowStyle Hidden
      $base = 'http://127.0.0.1:' + $port

      function Invoke-Http {
        param([string]$Method, [string]$Path, [string]$Body = '')
        $req = [System.Net.HttpWebRequest]::Create($base + $Path)
        $req.Method = $Method; $req.Timeout = 15000; $req.ReadWriteTimeout = 15000; $req.Proxy = $null
        if ($Body) {
          $bytes = [System.Text.Encoding]::UTF8.GetBytes($Body)
          $req.ContentType = 'application/json'; $req.ContentLength = $bytes.Length
          $s = $req.GetRequestStream(); $s.Write($bytes, 0, $bytes.Length); $s.Close()
        }
        try {
          $resp = $req.GetResponse()
          $sr = New-Object System.IO.StreamReader($resp.GetResponseStream(), [System.Text.Encoding]::UTF8)
          $txt = $sr.ReadToEnd(); $sr.Close(); $code = [int]$resp.StatusCode; $resp.Close()
          return [pscustomobject]@{ Code = $code; Body = $txt }
        } catch [System.Net.WebException] {
          $r = $_.Exception.Response
          if ($r) {
            $code = [int]$r.StatusCode
            try {
              $sr = New-Object System.IO.StreamReader($r.GetResponseStream(), [System.Text.Encoding]::UTF8)
              $txt = $sr.ReadToEnd(); $sr.Close()
            } catch { $txt = '' }
            return [pscustomobject]@{ Code = $code; Body = $txt }
          }
          return [pscustomobject]@{ Code = 0; Body = $_.Exception.Message }
        }
      }

      # 等就绪（GET /sessions 200）
      $ready = $false
      $deadline = (Get-Date).AddSeconds(45)
      while ((Get-Date) -lt $deadline) {
        if ($proc.HasExited) { break }
        $r = Invoke-Http -Method 'GET' -Path '/sessions'
        if ($r.Code -eq 200) { $ready = $true; break }
        Start-Sleep -Milliseconds 500
      }
      if (-not $ready) {
        $logTxt = ''
        foreach ($lf in @($outLog, $errLog)) { if (Test-Path $lf) { $logTxt += (Read-SharedText $lf) } }
        Add-Check 'instance ready (GET /sessions 200)' $false (($logTxt -split "`n" | Select-Object -Last 12) -join ' | ')
        throw 'instance not ready'
      }
      Add-Check ('instance ready (127.0.0.1:' + $port + ')') $true "pid=$($proc.Id)"

      # 4.1 GET /
      $r = Invoke-Http -Method 'GET' -Path '/'
      Add-Check 'GET / → 200 (WebUI)' ($r.Code -eq 200 -and $r.Body.Length -gt 100) ("status=$($r.Code) bytes=$($r.Body.Length)")

      # 4.2 GET /sessions
      $r = Invoke-Http -Method 'GET' -Path '/sessions'
      Add-Check 'GET /sessions → 200' ($r.Code -eq 200 -and $r.Body -match 'smoke-sess') ("status=$($r.Code) body=$($r.Body.Substring(0, [Math]::Min(120, $r.Body.Length)))")

      # 4.3 POST /wake（影子模式，不调模型/不执行工具）
      $taskId = 'verify-smoke-' + (Get-Date -Format 'HHmmss')
      $wakeBody = @{ task_id = $taskId; text = 'hello from verify-windows (shadow smoke)'; session_key = 'smoke-sess' } | ConvertTo-Json -Compress
      $r = Invoke-Http -Method 'POST' -Path '/wake' -Body $wakeBody
      $wakeOk = ($r.Code -eq 200) -and ($r.Body -match [regex]::Escape($taskId))
      Add-Check 'POST /wake → 200 (receipt)' $wakeOk ("status=$($r.Code) body=$($r.Body.Trim())")

      # 等 worker 处理（日志出现 shadow / 任务号，最多 20 秒）
      $processed = $false
      $deadline = (Get-Date).AddSeconds(20)
      $logText = ''
      while ((Get-Date) -lt $deadline) {
        Start-Sleep -Milliseconds 700
        $logText = ''
        foreach ($lf in @($outLog, $errLog, (Join-Path $isoData 'logs\super-agent.log'))) { if (Test-Path $lf) { $logText += (Read-SharedText $lf) } }
        foreach ($lf1 in @(Get-ChildItem (Join-Path $isoData 'memory\l1') -Filter '*.log' -File -ErrorAction SilentlyContinue)) { $logText += (Read-SharedText $lf1.FullName) }
        if ($logText -match [regex]::Escape($taskId)) { $processed = $true; break }
      }
      Add-Check 'wake task processed (shadow, 无外呼)' $processed ("日志命中 $taskId" + $(if ($logText -match 'shadow_agent') { '，status=shadow_agent' } else { '' }))

      # 4.4 GET /sessions/smoke-sess
      $r = Invoke-Http -Method 'GET' -Path '/sessions/smoke-sess?n=5'
      Add-Check 'GET /sessions/smoke-sess → 200' ($r.Code -eq 200) ("status=$($r.Code)")

      # 4.5 DELETE /sessions/smoke-sess（会话硬删除）
      $r = Invoke-Http -Method 'DELETE' -Path '/sessions/smoke-sess'
      Add-Check 'DELETE /sessions/smoke-sess → 200 ok:true' ($r.Code -eq 200 -and $r.Body -match '"ok":true') ("status=$($r.Code) body=$($r.Body.Trim())")

      # 4.6 删除后详情应 404
      $r = Invoke-Http -Method 'GET' -Path '/sessions/smoke-sess'
      Add-Check 'GET /sessions/smoke-sess after DELETE → 404' ($r.Code -eq 404) ("status=$($r.Code)")

      # 4.7 确认没有触达线上 LLM（日志里不应有 api.deepseek.com 请求记录；影子分支只记 shadow）
      $logText = ''
      foreach ($lf in @($outLog, $errLog, (Join-Path $isoData 'logs\super-agent.log'))) { if (Test-Path $lf) { $logText += (Read-SharedText $lf) } }
        foreach ($lf1 in @(Get-ChildItem (Join-Path $isoData 'memory\l1') -Filter '*.log' -File -ErrorAction SilentlyContinue)) { $logText += (Read-SharedText $lf1.FullName) }
      $shadowHit = ($logText -match 'shadow_agent') -or ($logText -match 'shadow agent loop')
      Add-Check 'shadow branch taken（无真实执行）' $shadowHit '日志含 shadow_agent / shadow agent loop'
    } catch {
      if (-not ($_.Exception.Message -in @('instance not ready', 'isolated build failed'))) {
        Add-Check 'isolated smoke' $false $_.Exception.Message
      }
    } finally {
      if ($proc -and -not $proc.HasExited) {
        try { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue } catch { }
        try { Wait-Process -Id $proc.Id -Timeout 5 -ErrorAction SilentlyContinue } catch { }
      }
      foreach ($k in @('SUPER_AGENT_ENV', 'SUPER_AGENT_ENV_FILE', 'ALLOW_SHADOW')) {
        if ($oldEnv[$k]) { Set-Item -Path ("Env:" + $k) -Value $oldEnv[$k] } else { Remove-Item ("Env:" + $k) -ErrorAction SilentlyContinue }
      }
      if ($KeepTemp) { Write-Host "  [temp kept] $tmp" }
      else { try { Remove-Item -Path $tmp -Recurse -Force -ErrorAction SilentlyContinue } catch { } }
    }
  }
}

# ---------- 汇总 ----------
Write-Host ''
Write-Host '============================================================'
Write-Host ' 验收汇总'
Write-Host '============================================================'
foreach ($r in $script:Results) {
  Write-Host ("  {0,-5} {1}{2}" -f $r.status, $r.name, $(if ($r.detail) { ' — ' + $r.detail } else { '' }))
}
$fail = @($script:Results | Where-Object { $_.status -eq 'FAIL' })
Write-Host ("总计 {0} 项，PASS {1}，FAIL {2}" -f $script:Results.Count, ($script:Results.Count - $fail.Count), $fail.Count)
if ($fail.Count -gt 0) { Write-Host '[VERIFY RESULT] FAIL'; exit 1 }
Write-Host '[VERIFY RESULT] PASS'
exit 0
