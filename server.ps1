param(
    [int]$Port = 8765,
    [switch]$NoOpen
)

$ErrorActionPreference = "Continue"
$Root = [System.IO.Path]::GetFullPath((Split-Path -Parent $MyInvocation.MyCommand.Path))

$MimeTypes = @{
    ".html" = "text/html; charset=utf-8"
    ".htm"  = "text/html; charset=utf-8"
    ".js"   = "application/javascript; charset=utf-8"
    ".mjs"  = "application/javascript; charset=utf-8"
    ".css"  = "text/css; charset=utf-8"
    ".json" = "application/json; charset=utf-8"
    ".glb"  = "model/gltf-binary"
    ".gltf" = "model/gltf+json"
    ".png"  = "image/png"
    ".jpg"  = "image/jpeg"
    ".svg"  = "image/svg+xml"
    ".ico"  = "image/x-icon"
    ".wasm" = "application/wasm"
}

$listener = $null
foreach ($p in @($Port, ($Port + 1), ($Port + 2), ($Port + 15), 0)) {
    try {
        $l = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, $p)
        $l.Start()
        $listener = $l
        break
    } catch {}
}

if ($null -eq $listener) {
    Write-Host "[ERROR] Failed to bind local port." -ForegroundColor Red
    exit 1
}

$actualPort = ([System.Net.IPEndPoint]$listener.LocalEndpoint).Port
$url = "http://127.0.0.1:$actualPort/index.html"

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "  3D Digital Twin Ready: $url" -ForegroundColor Green
Write-Host "  Keep this window open; close it to stop the server." -ForegroundColor Gray
Write-Host "==========================================================" -ForegroundColor Cyan

if (-not $NoOpen) {
    Start-Process $url
}

$buf = New-Object byte[] 65536
try {
    while ($true) {
        $client = $listener.AcceptTcpClient()
        try {
            $client.ReceiveTimeout = 3000
            $client.SendTimeout = 15000
            $ns = $client.GetStream()
            $sr = New-Object System.IO.StreamReader($ns, [System.Text.Encoding]::ASCII, $false, 4096, $true)
            $reqLine = $sr.ReadLine()
            if ([string]::IsNullOrEmpty($reqLine)) { continue }
            while ($true) {
                $h = $sr.ReadLine()
                if ([string]::IsNullOrEmpty($h)) { break }
            }
            $parts = $reqLine.Split(' ')
            if ($parts.Length -lt 2) { continue }
            $rawPath = $parts[1]
            $qIdx = $rawPath.IndexOf('?')
            if ($qIdx -ge 0) { $rawPath = $rawPath.Substring(0, $qIdx) }
            $rawPath = [System.Uri]::UnescapeDataString($rawPath)
            if ($rawPath -eq "/" -or $rawPath -eq "") { $rawPath = "/index.html" }

            $rel = $rawPath.TrimStart('/').Replace('/', [System.IO.Path]::DirectorySeparatorChar)
            $full = [System.IO.Path]::GetFullPath([System.IO.Path]::Combine($Root, $rel))

            if (-not $full.StartsWith($Root, [System.StringComparison]::OrdinalIgnoreCase) -or -not [System.IO.File]::Exists($full)) {
                $body = [System.Text.Encoding]::UTF8.GetBytes("404 Not Found")
                $hdr = "HTTP/1.1 404 Not Found`r`nContent-Length: $($body.Length)`r`nConnection: close`r`n`r`n"
                $hb = [System.Text.Encoding]::ASCII.GetBytes($hdr)
                $ns.Write($hb, 0, $hb.Length)
                $ns.Write($body, 0, $body.Length)
                continue
            }

            $ext = [System.IO.Path]::GetExtension($full).ToLowerInvariant()
            $mime = if ($MimeTypes.ContainsKey($ext)) { $MimeTypes[$ext] } else { "application/octet-stream" }
            $fi = New-Object System.IO.FileInfo($full)
            $cache = if ($ext -eq ".html" -or $ext -eq ".json") {
                "no-store, no-cache, must-revalidate, max-age=0"
            } else {
                "public, max-age=3600"
            }
            $hdr = "HTTP/1.1 200 OK`r`nContent-Type: $mime`r`nContent-Length: $($fi.Length)`r`nCache-Control: $cache`r`nConnection: close`r`n`r`n"
            $hb = [System.Text.Encoding]::ASCII.GetBytes($hdr)
            $ns.Write($hb, 0, $hb.Length)

            $fs = [System.IO.File]::OpenRead($full)
            try {
                while (($read = $fs.Read($buf, 0, $buf.Length)) -gt 0) {
                    $ns.Write($buf, 0, $read)
                }
            } finally {
                $fs.Close()
            }
        } catch {
            # Ignore client disconnect
        } finally {
            $client.Close()
        }
    }
} finally {
    $listener.Stop()
}
