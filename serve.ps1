# Simple static file server for PowerShell using HttpListener
param(
    [int]$Port = 8000
)
$prefix = "http://+:$Port/"
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add($prefix)
try {
    $listener.Start()
} catch {
    Write-Error "Failed to start HttpListener on port $Port. Try running PowerShell as Administrator or choose a different port. $_"
    exit 1
}
Write-Output "Serving $PWD on http://localhost:$Port/"
while ($listener.IsListening) {
    $context = $listener.GetContext()
    Start-Job -ScriptBlock {
        param($ctx, $root)
        try {
            $req = $ctx.Request
            $res = $ctx.Response
            $urlPath = [System.Uri]::UnescapeDataString($req.Url.AbsolutePath.TrimStart('/'))
            if ([string]::IsNullOrEmpty($urlPath)) { $urlPath = 'index.html' }
            $filePath = Join-Path $root $urlPath
            if (-not (Test-Path $filePath)) {
                $res.StatusCode = 404
                $buffer = [System.Text.Encoding]::UTF8.GetBytes("404 Not Found")
                $res.OutputStream.Write($buffer, 0, $buffer.Length)
                $res.Close()
                return
            }
            $bytes = [System.IO.File]::ReadAllBytes($filePath)
            $ext = [System.IO.Path]::GetExtension($filePath).ToLower()
            $mimeMap = @{ '.html'='text/html'; '.htm'='text/html'; '.css'='text/css'; '.js'='application/javascript';
                          '.png'='image/png'; '.jpg'='image/jpeg'; '.jpeg'='image/jpeg'; '.gif'='image/gif';
                          '.svg'='image/svg+xml'; '.json'='application/json'; '.txt'='text/plain'; '.woff'='font/woff';
                          '.woff2'='font/woff2'; '.ttf'='font/ttf' }
            $mime = $mimeMap[$ext]
            if (-not $mime) { $mime = 'application/octet-stream' }
            $res.ContentType = $mime
            $res.ContentLength64 = $bytes.Length
            $res.OutputStream.Write($bytes, 0, $bytes.Length)
            $res.Close()
        } catch {
            Write-Error $_
        }
    } -ArgumentList $context, (Get-Item -LiteralPath .).FullName | Out-Null
}
$listener.Stop()
$listener.Close()
