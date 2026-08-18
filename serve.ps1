# Serves the Gym app on this PC and to the local Wi-Fi (so the iPhone can open it).
# Just right-click this file > "Run with PowerShell", then leave the window open.
$port = 8123
$root = $PSScriptRoot
if (-not $root) { $root = (Get-Location).Path }

$ips = Get-NetIPAddress -AddressFamily IPv4 |
       Where-Object { $_.IPAddress -notlike "127.*" -and $_.IPAddress -notlike "169.254.*" } |
       Select-Object -ExpandProperty IPAddress

Write-Host ""
Write-Host "  GYM app is being served." -ForegroundColor White
Write-Host "  On this PC : http://localhost:$port/"
foreach ($ip in $ips) { Write-Host "  On iPhone  : http://${ip}:$port/   (same Wi-Fi)" -ForegroundColor Green }
Write-Host ""
Write-Host "  Keep this window open. Press Ctrl+C to stop." -ForegroundColor DarkGray
Write-Host ""

$listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Any, $port)
$listener.Start()

while ($true) {
  $client = $listener.AcceptTcpClient()
  try {
    $stream = $client.GetStream()
    $reader = New-Object System.IO.StreamReader($stream)
    $requestLine = $reader.ReadLine()
    while ($true) { $l = $reader.ReadLine(); if ($null -eq $l -or $l -eq "") { break } }
    if (-not $requestLine) { $client.Close(); continue }

    $path = ($requestLine -split " ")[1]
    $path = ($path -split "\?")[0]
    if ($path -eq "/" -or $path -eq "") { $path = "/index.html" }
    $path = [System.Uri]::UnescapeDataString($path)
    $file = Join-Path $root ($path.TrimStart("/") -replace "/", "\")

    $full = $null
    try { $full = [System.IO.Path]::GetFullPath($file) } catch {}
    $inside = $full -and $full.StartsWith([System.IO.Path]::GetFullPath($root), [StringComparison]::OrdinalIgnoreCase)

    if ($inside -and (Test-Path $full -PathType Leaf)) {
      $bytes = [System.IO.File]::ReadAllBytes($full)
      $ext = [System.IO.Path]::GetExtension($full).ToLower()
      $mime = switch ($ext) {
        ".html" { "text/html; charset=utf-8" }
        ".css"  { "text/css; charset=utf-8" }
        ".js"   { "text/javascript; charset=utf-8" }
        ".json" { "application/json; charset=utf-8" }
        ".png"  { "image/png" }
        ".svg"  { "image/svg+xml" }
        default { "application/octet-stream" }
      }
      $head = "HTTP/1.1 200 OK`r`nContent-Type: $mime`r`nContent-Length: $($bytes.Length)`r`nCache-Control: no-store`r`nConnection: close`r`n`r`n"
    } else {
      $bytes = [System.Text.Encoding]::UTF8.GetBytes("Not found")
      $head = "HTTP/1.1 404 Not Found`r`nContent-Type: text/plain`r`nContent-Length: $($bytes.Length)`r`nConnection: close`r`n`r`n"
    }

    $hb = [System.Text.Encoding]::ASCII.GetBytes($head)
    $stream.Write($hb, 0, $hb.Length)
    $stream.Write($bytes, 0, $bytes.Length)
    $stream.Flush()
  } catch {
  } finally {
    try { $client.Close() } catch {}
  }
}
