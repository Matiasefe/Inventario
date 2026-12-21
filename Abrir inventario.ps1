$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$excelName = 'Stock-efe Electroncia.xlsx'
$maxBody = 20MB

function Show-InventoryError([string]$text) {
  Add-Type -AssemblyName System.Windows.Forms
  [System.Windows.Forms.MessageBox]::Show($text, 'Inventario') | Out-Null
}

function Get-StatePath {
  $sha = [System.Security.Cryptography.SHA1]::Create()
  try {
    $bytes = [Text.Encoding]::UTF8.GetBytes($root.ToLowerInvariant())
    $hash = ([BitConverter]::ToString($sha.ComputeHash($bytes)) -replace '-', '').Substring(0, 16)
  } finally {
    $sha.Dispose()
  }
  $dir = Join-Path $env:LOCALAPPDATA 'efe-inventario'
  if (-not (Test-Path -LiteralPath $dir)) {
    New-Item -ItemType Directory -Path $dir | Out-Null
  }
  return (Join-Path $dir "$hash.txt")
}

function Read-State([string]$path) {
  if (-not (Test-Path -LiteralPath $path)) { return $null }
  $pidValue = $null
  $portValue = $null
  foreach ($line in Get-Content -LiteralPath $path) {
    if ($line -like 'pid=*') { $pidValue = [int]$line.Substring(4) }
    if ($line -like 'port=*') { $portValue = [int]$line.Substring(5) }
  }
  if (-not $pidValue -or -not $portValue) { return $null }
  return @{ Pid = $pidValue; Port = $portValue }
}

function Test-Inventory([int]$port) {
  try {
    $req = [System.Net.HttpWebRequest]::Create("http://127.0.0.1:$port/index.html")
    $req.Timeout = 1500
    $req.ReadWriteTimeout = 1500
    $resp = $req.GetResponse()
    $resp.Close()
    return $true
  } catch {
    return $false
  }
}

function Get-ChromeProfile {
  return ((Get-StatePath) -replace '\.txt$', '-chrome')
}

function Find-Chrome {
  $candidates = @(
    (Join-Path $env:ProgramFiles 'Google\Chrome\Application\chrome.exe'),
    (Join-Path ${env:ProgramFiles(x86)} 'Google\Chrome\Application\chrome.exe'),
    (Join-Path $env:LOCALAPPDATA 'Google\Chrome\Application\chrome.exe')
  )
  foreach ($root in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\chrome.exe', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\chrome.exe')) {
    try {
      $registered = (Get-ItemProperty -LiteralPath $root -ErrorAction Stop).'(default)'
      if ($registered) { $candidates += $registered }
    } catch {}
  }
  foreach ($candidate in $candidates) {
    if ($candidate -and (Test-Path -LiteralPath $candidate -PathType Leaf)) { return $candidate }
  }
  return $null
}

function Test-InventoryChrome {
  $profile = Get-ChromeProfile
  $procs = Get-CimInstance Win32_Process -Filter "Name = 'chrome.exe'" -ErrorAction SilentlyContinue
  foreach ($proc in @($procs)) {
    if ($proc.CommandLine -and $proc.CommandLine.IndexOf($profile, [StringComparison]::OrdinalIgnoreCase) -ge 0) {
      return $true
    }
  }
  foreach ($proc in @(Get-Process -Name chrome -ErrorAction SilentlyContinue)) {
    if ($proc.MainWindowTitle -and $proc.MainWindowTitle.IndexOf('efe · Electrónica en movimiento', [StringComparison]::OrdinalIgnoreCase) -ge 0) {
      return $true
    }
  }
  return $false
}

function Start-InventoryChrome([string]$url) {
  $chrome = Find-Chrome
  if (-not $chrome) { throw 'No se encontró Google Chrome en esta PC.' }
  $profile = Get-ChromeProfile
  if (-not (Test-Path -LiteralPath $profile)) {
    New-Item -ItemType Directory -Path $profile | Out-Null
  }
  $startInfo = New-Object System.Diagnostics.ProcessStartInfo
  $startInfo.FileName = $chrome
  $startInfo.Arguments = "--user-data-dir=`"$profile`" --no-first-run --no-default-browser-check --new-window `"$url`""
  $startInfo.UseShellExecute = $false
  [void][System.Diagnostics.Process]::Start($startInfo)
}

function Find-Port([int]$start) {
  for ($p = $start; $p -lt ($start + 40); $p++) {
    $probe = $null
    try {
      $probe = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, $p)
      $probe.Start()
      $probe.Stop()
      return $p
    } catch {
      if ($probe) { try { $probe.Stop() } catch {} }
    }
  }
  throw 'No hay un puerto local libre para abrir el inventario.'
}

function Get-Mime([string]$path) {
  switch ([IO.Path]::GetExtension($path).ToLowerInvariant()) {
    '.html' { 'text/html; charset=utf-8' }
    '.js'   { 'application/javascript; charset=utf-8' }
    '.svg'  { 'image/svg+xml' }
    '.png'  { 'image/png' }
    '.xlsx' { 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet' }
    '.css'  { 'text/css; charset=utf-8' }
    default { 'application/octet-stream' }
  }
}

function Read-HttpRequest($stream) {
  $buffer = New-Object byte[] 8192
  $ms = New-Object IO.MemoryStream
  $headerEnd = -1
  while ($headerEnd -lt 0) {
    $n = $stream.Read($buffer, 0, $buffer.Length)
    if ($n -le 0) { break }
    $ms.Write($buffer, 0, $n)
    $bytes = $ms.ToArray()
    $limit = $bytes.Length - 4
    for ($i = 0; $i -le $limit; $i++) {
      if ($bytes[$i] -eq 13 -and $bytes[$i + 1] -eq 10 -and $bytes[$i + 2] -eq 13 -and $bytes[$i + 3] -eq 10) {
        $headerEnd = $i
        break
      }
    }
    if ($ms.Length -gt 65536) { throw 'Pedido demasiado grande.' }
  }
  if ($headerEnd -lt 0) { return $null }

  $all = $ms.ToArray()
  $headerText = [Text.Encoding]::ASCII.GetString($all, 0, $headerEnd)
  $lines = $headerText -split "`r`n"
  $parts = $lines[0].Split(' ')
  if ($parts.Length -lt 2) { return $null }
  $headers = @{}
  for ($i = 1; $i -lt $lines.Length; $i++) {
    $idx = $lines[$i].IndexOf(':')
    if ($idx -gt 0) {
      $headers[$lines[$i].Substring(0, $idx).Trim().ToLowerInvariant()] = $lines[$i].Substring($idx + 1).Trim()
    }
  }
  $contentLength = 0
  if ($headers.ContainsKey('content-length')) { $contentLength = [int]$headers['content-length'] }
  if ($contentLength -lt 0 -or $contentLength -gt $maxBody) { throw 'Pedido demasiado grande.' }

  $bodyStart = $headerEnd + 4
  $have = $all.Length - $bodyStart
  $body = New-Object byte[] $contentLength
  $copied = 0
  if ($have -gt 0 -and $contentLength -gt 0) {
    $copied = [Math]::Min($have, $contentLength)
    [Array]::Copy($all, $bodyStart, $body, 0, $copied)
  }
  while ($copied -lt $contentLength) {
    $n = $stream.Read($body, $copied, $contentLength - $copied)
    if ($n -le 0) { break }
    $copied += $n
  }
  return @{ Method = $parts[0]; Target = $parts[1]; Body = $body; Length = $copied; Headers = $headers }
}

function Write-Http($stream, [int]$status, [string]$reason, [string]$type, [byte[]]$bytes) {
  if (-not $bytes) { $bytes = [byte[]]@() }
  $head = "HTTP/1.1 $status $reason`r`nContent-Type: $type`r`nContent-Length: $($bytes.Length)`r`nConnection: close`r`nCache-Control: no-store`r`n`r`n"
  $headerBytes = [Text.Encoding]::ASCII.GetBytes($head)
  $stream.Write($headerBytes, 0, $headerBytes.Length)
  if ($bytes.Length -gt 0) { $stream.Write($bytes, 0, $bytes.Length) }
  $stream.Flush()
}

function Resolve-SafePath([string]$urlPath) {
  $pathOnly = $urlPath.Split('?')[0]
  $decoded = [Uri]::UnescapeDataString($pathOnly)
  if ([string]::IsNullOrWhiteSpace($decoded) -or $decoded -eq '/') { $decoded = '/index.html' }
  $relative = $decoded.TrimStart('/').Replace('/', [IO.Path]::DirectorySeparatorChar)
  if ($relative.Contains('..')) { return $null }
  $full = [IO.Path]::GetFullPath((Join-Path $root $relative))
  $rootFull = [IO.Path]::GetFullPath($root)
  if (-not $rootFull.EndsWith([string][IO.Path]::DirectorySeparatorChar)) {
    $rootFull = $rootFull + [IO.Path]::DirectorySeparatorChar
  }
  if (-not $full.StartsWith($rootFull, [StringComparison]::OrdinalIgnoreCase)) { return $null }
  if (-not (Test-Path -LiteralPath $full -PathType Leaf)) { return $null }
  return $full
}

$statePath = $null
$ownsServer = $false
try {
if (-not (Test-Path -LiteralPath (Join-Path $root 'index.html') -PathType Leaf)) {
  throw 'No está index.html en esta carpeta.'
}

$statePath = Get-StatePath
$existing = Read-State $statePath
if ($existing) {
  $proc = Get-Process -Id $existing.Pid -ErrorAction SilentlyContinue
  if ($proc -and (Test-Inventory $existing.Port)) {
    Start-InventoryChrome ("http://127.0.0.1:$($existing.Port)/index.html")
    return
  }
  Remove-Item -LiteralPath $statePath -Force -ErrorAction SilentlyContinue
}

$port = Find-Port 8765
$server = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, $port)
$server.Start()
$ownsServer = $true
$url = "http://127.0.0.1:$port/index.html"
Set-Content -LiteralPath $statePath -Value @("pid=$PID", "port=$port") -Encoding ASCII
Start-InventoryChrome $url
$chromeDeadline = (Get-Date).AddSeconds(30)
while (-not (Test-InventoryChrome) -and (Get-Date) -lt $chromeDeadline) {
  Start-Sleep -Milliseconds 200
}
if (-not (Test-InventoryChrome)) { throw 'No se pudo abrir la ventana de Chrome. Revisá que Google Chrome esté instalado y se pueda abrir en esta PC.' }
  while (Test-InventoryChrome) {
    if (-not $server.Pending()) {
      Start-Sleep -Milliseconds 150
      continue
    }
    $client = $server.AcceptTcpClient()
    try {
      $client.NoDelay = $true
      $client.ReceiveTimeout = 20000
      $client.SendTimeout = 20000
      $stream = $client.GetStream()
      $req = Read-HttpRequest $stream
      if (-not $req) { continue }

      $pathOnly = $req.Target.Split('?')[0]
      $fetchSite = ''
      if ($req.Headers -and $req.Headers.ContainsKey('sec-fetch-site')) { $fetchSite = $req.Headers['sec-fetch-site'] }
      if ($req.Method -eq 'POST' -and $fetchSite -and $fetchSite -ne 'same-origin' -and $fetchSite -ne 'none') {
        Write-Http $stream 403 'Forbidden' 'text/plain; charset=utf-8' ([Text.Encoding]::UTF8.GetBytes('Pedido rechazado.'))
        continue
      }
      if ($req.Method -eq 'POST' -and $pathOnly -eq '/__registrar-ingreso') {
        $text = [Text.Encoding]::UTF8.GetString($req.Body)
        $nombre = ''
        try { $nombre = [string](($text | ConvertFrom-Json).nombre) } catch { $nombre = '' }
        $nombre = (($nombre -replace '[\r\n\t]', ' ') -replace '\s+', ' ').Trim()
        if ($nombre.Length -lt 2 -or $nombre.Length -gt 60) {
          Write-Http $stream 400 'Bad Request' 'text/plain; charset=utf-8' ([Text.Encoding]::UTF8.GetBytes('Nombre inválido.'))
        } else {
          $stamp = Get-Date -Format 'dd/MM/yyyy HH:mm:ss'
          $logPath = Join-Path $root 'registro-ingresos.txt'
          $line = "$stamp | $nombre`r`n"
          if (Test-Path -LiteralPath $logPath) {
            $utf8 = New-Object System.Text.UTF8Encoding $false
            [IO.File]::AppendAllText($logPath, $line, $utf8)
          } else {
            $utf8 = New-Object System.Text.UTF8Encoding $true
            [IO.File]::WriteAllText($logPath, "Registro de ingresos`r`n$line", $utf8)
          }
          Write-Http $stream 200 'OK' 'application/json; charset=utf-8' ([Text.Encoding]::UTF8.GetBytes('{"ok":true}'))
        }
        continue
      }
      if ($req.Method -eq 'POST' -and $pathOnly -eq '/__guardar-excel') {
        $okZip = $req.Length -ge 4 -and $req.Body[0] -eq 0x50 -and $req.Body[1] -eq 0x4B
        if (-not $okZip -or $req.Length -ne $req.Body.Length) {
          Write-Http $stream 400 'Bad Request' 'text/plain; charset=utf-8' ([Text.Encoding]::UTF8.GetBytes('El archivo no es un Excel.'))
        } else {
          $target = Join-Path $root $excelName
          $tmp = Join-Path $root ($excelName + '.tmp')
          [IO.File]::WriteAllBytes($tmp, $req.Body)
          if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Force }
          Move-Item -LiteralPath $tmp -Destination $target
          Write-Http $stream 200 'OK' 'application/json; charset=utf-8' ([Text.Encoding]::UTF8.GetBytes('{"ok":true}'))
        }
        continue
      }

      if ($req.Method -ne 'GET' -and $req.Method -ne 'HEAD') {
        Write-Http $stream 405 'Method Not Allowed' 'text/plain; charset=utf-8' ([Text.Encoding]::UTF8.GetBytes('Metodo no permitido.'))
        continue
      }

      $full = Resolve-SafePath $req.Target
      if (-not $full) {
        Write-Http $stream 404 'Not Found' 'text/plain; charset=utf-8' ([Text.Encoding]::UTF8.GetBytes('No encontrado.'))
        continue
      }
      $bytes = [IO.File]::ReadAllBytes($full)
      Write-Http $stream 200 'OK' (Get-Mime $full) $bytes
    } catch {
      try {
        Write-Http $client.GetStream() 500 'Error' 'text/plain; charset=utf-8' ([Text.Encoding]::UTF8.GetBytes('Error al servir el inventario.'))
      } catch {}
    } finally {
      $client.Close()
    }
  }
} catch {
  Show-InventoryError $_.Exception.Message
  exit 1
} finally {
  if ($ownsServer) {
    if ($server) { $server.Stop() }
    if ($statePath -and (Test-Path -LiteralPath $statePath)) {
      Remove-Item -LiteralPath $statePath -Force -ErrorAction SilentlyContinue
    }
  }
}
