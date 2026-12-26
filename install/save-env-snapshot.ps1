#requires -Version 5.1
<#
.SYNOPSIS
  install/save-env-snapshot.ps1 —— 导出 X: 持久化环境快照（不含任何密钥）。

.DESCRIPTION
  网吧无盘机每次重启 C: 还原：Machine/User 环境变量、PATH、服务、计划任务都会丢。
  在环境装好之后（阶段 2/3 完成时）运行本脚本，把恢复会话所需的「非密钥」状态
  写到 X:\000777\env-snapshot.json；每次开机由 restore-session.ps1 读取恢复。

  写入内容：
    schema         快照格式版本（1）
    root           持久化根目录（默认 X:\000777）
    machine_path_x Machine PATH 中含 <root> 的条目（保持原顺序）
    user_path_x    User PATH 中含 <root> 的条目
    machine_env    Machine 级非密钥环境变量（白名单变量，或值里出现 <root> 的变量）
    user_env       User 级非密钥环境变量（同上）

  安全口径：
    * 变量名匹配 key/token/password/passwd/secret/credential 的一律不写入；
    * 标准 Windows 变量（Path/SystemRoot/ProgramFiles/...）不写入；
    * 快照里只有路径 / 开关，不包含 super-agent.env 的任何值。

.PARAMETER OutputPath  输出 JSON，默认 X:\000777\env-snapshot.json
.PARAMETER Root        持久化根目录，默认 X:\000777
.PARAMETER PassThru    同时把快照对象输出到管道

.EXAMPLE
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\install\save-env-snapshot.ps1
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\install\save-env-snapshot.ps1 -OutputPath X:\000777\env-snapshot.json
#>
[CmdletBinding()]
param(
  [string]$OutputPath = 'X:\000777\env-snapshot.json',
  [string]$Root = 'X:\000777',
  [switch]$PassThru
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
try {
  [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
  $OutputEncoding = [System.Text.Encoding]::UTF8
} catch { }

# 变量名含这些词的一律视为密钥类，不落快照。
$SecretPattern = '(?i)(key|token|password|passwd|secret|credential)'
# 标准 Windows 变量（不随安装脚本变化，不需要恢复）。
$StandardPattern = '^(Path|PSModulePath|TEMP|TMP|PATHEXT|ComSpec|OS|PROCESSOR_.*|NUMBER_OF_PROCESSORS|USERNAME|USERDOMAIN|USERPROFILE|APPDATA|LOCALAPPDATA|HOMEDRIVE|HOMEPATH|ProgramData|ProgramFiles.*|PUBLIC|ALLUSERSPROFILE|windir|SystemRoot|SystemDrive|COMPUTERNAME|LOGONSERVER|SESSIONNAME|FP_NO_HOST_CHECK|CommonProgramFiles.*|CLASSPATH|DriverData|configsetroot|PSExecutionPolicyPreference)$'
# 007 安装链路会写、必须持久化的变量白名单（即使值里不含 Root 也收录）。
$Whitelist = @(
  'SUPER_AGENT_ENV', 'PYTHONUTF8',
  'PLAYWRIGHT_BROWSERS_PATH',
  'UV_TOOL_DIR', 'UV_TOOL_BIN_DIR', 'UV_CACHE_DIR', 'PIP_CACHE_DIR',
  'npm_config_prefix', 'npm_config_cache',
  'OLLAMA_MODELS', 'OLLAMA_HOST',
  'JAVA_HOME', 'GHIDRA_INSTALL_DIR', 'CHROME_PATH',
  'SUPER_AGENT_REPO_ROOT', 'IMPECCABLE_SKILL_DIR', 'IMPECCABLE_BIN', 'IMPECCABLE_HOME',
  'GOPATH', 'GOMODCACHE', 'GOCACHE', 'GOPROXY', 'GOFLAGS'
)

function Get-RegistryEnvTable {
  param([string]$Scope)
  $keyPath = if ($Scope -eq 'Machine') { 'SYSTEM\CurrentControlSet\Control\Session Manager\Environment' } else { 'Environment' }
  $hive = if ($Scope -eq 'Machine') { [Microsoft.Win32.Registry]::LocalMachine } else { [Microsoft.Win32.Registry]::CurrentUser }
  $table = [ordered]@{}
  $key = $hive.OpenSubKey($keyPath)
  if ($null -eq $key) { return $table }
  try {
    foreach ($name in $key.GetValueNames()) {
      if (-not $name) { continue }
      if ($name -ieq 'Path') { continue }
      if ($name -match $SecretPattern) { continue }
      if ($name -match $StandardPattern) { continue }
      $val = $key.GetValue($name, '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
      $sval = [string]$val
      $touchesRoot = ($sval -match ('(?i)' + [regex]::Escape($Root) + '(\\|;|$)'))
      if (($Whitelist -contains $name) -or $touchesRoot) {
        $table[$name] = $sval
      }
    }
  } finally {
    $key.Close()
  }
  return $table
}

function Get-XPathEntries {
  param([string]$Scope)
  $raw = [Environment]::GetEnvironmentVariable('Path', $Scope)
  $result = @()
  if (-not $raw) { return $result }
  $prefix = '(?i)^' + [regex]::Escape($Root) + '(\\|$)'
  foreach ($entry in ($raw -split ';')) {
    $e = $entry.Trim()
    if (-not $e) { continue }
    if ($e -match $prefix) {
      if (-not ($result -contains $e)) { $result += $e }
    }
  }
  return $result
}

$machineEnv = Get-RegistryEnvTable -Scope 'Machine'
$userEnv = Get-RegistryEnvTable -Scope 'User'
$machinePathX = @(Get-XPathEntries -Scope 'Machine')
$userPathX = @(Get-XPathEntries -Scope 'User')

$snapshot = [ordered]@{
  schema         = 1
  generated_at   = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
  root           = $Root
  machine_path_x = @($machinePathX)
  user_path_x    = @($userPathX)
  machine_env    = $machineEnv
  user_env       = $userEnv
}

$json = $snapshot | ConvertTo-Json -Depth 6
$outDir = Split-Path -Parent $OutputPath
if ($outDir -and -not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }
[System.IO.File]::WriteAllText($OutputPath, ($json + "`n"), (New-Object System.Text.UTF8Encoding($false)))

Write-Host ("[snapshot] wrote {0}" -f $OutputPath)
Write-Host ("[snapshot] machine_path_x={0} user_path_x={1} machine_env={2} user_env={3}" -f $machinePathX.Count, $userPathX.Count, $machineEnv.Count, $userEnv.Count)
Write-Host ("[snapshot] machine_env names: {0}" -f (@($machineEnv.Keys) -join ', '))
if ($userEnv.Count -gt 0) { Write-Host ("[snapshot] user_env names: {0}" -f (@($userEnv.Keys) -join ', ')) }
Write-Host ("[snapshot] excluded secret-named variables (pattern: {0})" -f $SecretPattern)
if ($PassThru) { $snapshot }
exit 0
