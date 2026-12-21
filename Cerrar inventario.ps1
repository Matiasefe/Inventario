$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot

function Get-StatePath {
  $sha = [System.Security.Cryptography.SHA1]::Create()
  try {
    $bytes = [Text.Encoding]::UTF8.GetBytes($root.ToLowerInvariant())
    $hash = ([BitConverter]::ToString($sha.ComputeHash($bytes)) -replace '-', '').Substring(0, 16)
  } finally {
    $sha.Dispose()
  }
  return (Join-Path (Join-Path $env:LOCALAPPDATA 'efe-inventario') "$hash.txt")
}

try {
  $statePath = Get-StatePath
  if (Test-Path -LiteralPath $statePath) {
    $lines = Get-Content -LiteralPath $statePath
    $pidLine = $lines | Where-Object { $_ -like 'pid=*' } | Select-Object -First 1
    if ($pidLine) {
      $serverPid = [int]$pidLine.Substring(4)
      $proc = Get-Process -Id $serverPid -ErrorAction SilentlyContinue
      if ($proc -and $proc.ProcessName -match '^(powershell|pwsh)$') {
        Stop-Process -Id $serverPid -Force
      }
    }
    $profile = $statePath -replace '\.txt$', '-chrome'
    $chromeProcs = Get-CimInstance Win32_Process -Filter "Name = 'chrome.exe'" -ErrorAction SilentlyContinue
    foreach ($chromeProc in @($chromeProcs)) {
      if ($chromeProc.CommandLine -and $chromeProc.CommandLine.IndexOf($profile, [StringComparison]::OrdinalIgnoreCase) -ge 0) {
        Stop-Process -Id $chromeProc.ProcessId -Force -ErrorAction SilentlyContinue
      }
    }
    foreach ($chromeProc in @(Get-Process -Name chrome -ErrorAction SilentlyContinue)) {
      if ($chromeProc.MainWindowTitle -and $chromeProc.MainWindowTitle.IndexOf('efe · Electrónica en movimiento', [StringComparison]::OrdinalIgnoreCase) -ge 0) {
        Stop-Process -Id $chromeProc.Id -Force -ErrorAction SilentlyContinue
      }
    }
    Remove-Item -LiteralPath $statePath -Force -ErrorAction SilentlyContinue
  }
} catch {
  Add-Type -AssemblyName System.Windows.Forms
  [System.Windows.Forms.MessageBox]::Show($_.Exception.Message, 'Inventario') | Out-Null
  exit 1
}
