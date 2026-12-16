#requires -Version 5.1
<#
  根目录转发：install-windows.ps1 → install\install-007.ps1（参数原样透传）。
  用法：
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\install-windows.ps1 -DryRun
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\install-windows.ps1 -InstallDir C:\sa007 -Tools core
#>
$ErrorActionPreference = 'Stop'
$target = Join-Path $PSScriptRoot 'install\install-007.ps1'
if (-not (Test-Path $target)) {
  Write-Host "[FAIL] 找不到 $target"
  exit 2
}
& $target @args
if ($null -ne $LASTEXITCODE) { exit $LASTEXITCODE }
exit 0
