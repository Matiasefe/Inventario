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
    Remove-Item -LiteralPath $statePath -Force -ErrorAction SilentlyContinue
  }
} catch {
  Add-Type -AssemblyName System.Windows.Forms
  [System.Windows.Forms.MessageBox]::Show($_.Exception.Message, 'Inventario') | Out-Null
  exit 1
}
