# Tes mandiri Morning Report - memakai server tiruan lokal (tanpa internet).
# Pakai: powershell -ExecutionPolicy Bypass -File .\Test-MorningReport.ps1

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$script:Pass = 0
$script:Fail = 0

function Test-Item {
    param([string]$Name, [scriptblock]$Body)
    try {
        & $Body
        Write-Host "  PASS  $Name" -ForegroundColor Green
        $script:Pass++
    } catch {
        Write-Host "  FAIL  $Name" -ForegroundColor Red
        Write-Host "        $($_.Exception.Message)" -ForegroundColor DarkRed
        $script:Fail++
    }
}

function Get-FreePort {
    $listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, 0)
    $listener.Start()
    $port = $listener.LocalEndpoint.Port
    $listener.Stop()
    return $port
}

function Wait-Port {
    param([int]$Port)
    for ($i = 0; $i -lt 40; $i++) {
        Start-Sleep -Milliseconds 250
        $client = [System.Net.Sockets.TcpClient]::new()
        try {
            if ($client.ConnectAsync('127.0.0.1', $Port).Wait(500) -and $client.Connected) { return }
        } catch { } finally { $client.Dispose() }
    }
    throw "Server tiruan tidak siap di port $Port"
}

# Server tiruan: cuaca (Open-Meteo), IOT Hub, dan Telegram - semua di satu port.
function Start-MockApi {
    param([int]$Port, [string]$CaptureFile)
    return Start-Job -ScriptBlock {
        param($Port, $CaptureFile)

        function Read-HttpLine {
            param($Stream)
            $bytes = [System.Collections.Generic.List[byte]]::new()
            while ($true) {
                $b = $Stream.ReadByte()
                if ($b -lt 0) { return $null }
                if ($b -eq 10) { break }
                if ($b -eq 13) { continue }
                $bytes.Add([byte]$b)
            }
            return [System.Text.Encoding]::ASCII.GetString($bytes.ToArray())
        }

        $listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, $Port)
        $listener.Start()
        try {
            while ($true) {
                # Pending() agar job bisa dihentikan (AcceptTcpClient memblokir dan tidak
                # merespons permintaan stop dari Stop-Job).
                if (-not $listener.Pending()) { Start-Sleep -Milliseconds 100; continue }
                $client = $listener.AcceptTcpClient()
                try {
                    $stream = $client.GetStream()
                    $requestLine = Read-HttpLine -Stream $stream
                    if (-not $requestLine) { continue }
                    $parts = $requestLine -split ' '
                    $target = $parts[1]
                    $headers = @{}
                    while ($true) {
                        $line = Read-HttpLine -Stream $stream
                        if ($null -eq $line -or $line -eq '') { break }
                        $idx = $line.IndexOf(':')
                        if ($idx -gt 0) { $headers[$line.Substring(0, $idx).Trim().ToLowerInvariant()] = $line.Substring($idx + 1).Trim() }
                    }
                    $length = 0
                    if ($headers.ContainsKey('content-length')) { $length = [int]$headers['content-length'] }
                    $body = ''
                    if ($length -gt 0) {
                        $buffer = New-Object byte[] $length
                        $read = 0
                        while ($read -lt $length) {
                            $n = $stream.Read($buffer, $read, $length - $read)
                            if ($n -le 0) { break }
                            $read += $n
                        }
                        $body = [System.Text.Encoding]::UTF8.GetString($buffer, 0, $read)
                    }

                    $path = ($target -split '\?')[0]
                    $code = 404
                    $json = '{"ok":false}'
                    if ($path -eq '/v1/search') {
                        $code = 200
                        $json = '{"results":[{"latitude":-6.9,"longitude":107.6,"name":"Bandung"}]}'
                    } elseif ($path -eq '/v1/forecast') {
                        $code = 200
                        $json = '{"daily":{"weather_code":[3],"temperature_2m_max":[30.6],"temperature_2m_min":[21.2],"precipitation_probability_max":[40]}}'
                    } elseif ($path -eq '/api/data') {
                        $code = 200
                        $json = '{"devices":[{"name":"Lampu Kamar","state":"on"}],"sensors":[{"name":"Suhu","values":{"c":27.5},"unit":"C"}]}'
                    } elseif ($path -like '/bot*/sendMessage') {
                        $code = 200
                        Add-Content -LiteralPath $CaptureFile -Value $body
                        $json = '{"ok":true}'
                    }

                    $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
                    $head = "HTTP/1.1 $code OK`r`nContent-Type: application/json`r`nContent-Length: $($bytes.Length)`r`nConnection: close`r`n`r`n"
                    $hb = [System.Text.Encoding]::ASCII.GetBytes($head)
                    $stream.Write($hb, 0, $hb.Length)
                    $stream.Write($bytes, 0, $bytes.Length)
                    $stream.Flush()
                } finally {
                    $client.Close()
                }
            }
        } finally {
            $listener.Stop()
        }
    } -ArgumentList $Port, $CaptureFile
}

Write-Host ''
Write-Host '  Morning Report - Tes Mandiri' -ForegroundColor Cyan
Write-Host '  ----------------------------' -ForegroundColor Cyan
Write-Host ''

$temp = Join-Path $env:TEMP ('morning_report_test_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $temp | Out-Null
$Port = Get-FreePort
$capture = Join-Path $temp 'telegram.txt'
$job = Start-MockApi -Port $Port -CaptureFile $capture
$reportFile = Join-Path $Root 'last-report.txt'
$backup = $null
if (Test-Path -LiteralPath $reportFile) { $backup = Get-Content -LiteralPath $reportFile -Raw }

try {
    Wait-Port -Port $Port

    $configFile = Join-Path $temp 'config.json'
    @{
        city           = 'Bandung'
        weatherApiBase = "http://127.0.0.1:$Port"
        iotHub         = "http://127.0.0.1:$Port"
        telegram       = @{ token = 'TEST'; chatId = '12345'; apiBase = "http://127.0.0.1:$Port" }
    } | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $configFile -Encoding UTF8

    & (Join-Path $Root 'morning_report.ps1') -Config $configFile | Out-Null

    Test-Item 'Laporan berisi cuaca, disk, dan status rumah' {
        if (-not (Test-Path -LiteralPath $reportFile)) { throw 'last-report.txt tidak dibuat' }
        $report = Get-Content -LiteralPath $reportFile -Raw
        if ($report -notmatch 'Selamat pagi!') { throw 'sapaan tidak ada' }
        if ($report -notmatch 'Cuaca Bandung: Mendung, 21-31 C, peluang hujan 40%') { throw "baris cuaca salah: $report" }
        if ($report -notmatch 'Disk C:') { throw 'baris disk tidak ada' }
        if ($report -notmatch 'Rumah: Lampu Kamar ON') { throw 'status perangkat tidak ada' }
        if ($report -notmatch 'Sensor: Suhu 27[,.]5 C') { throw 'baris sensor tidak ada' }
    }

    Test-Item 'Pesan terkirim ke Telegram (tiruan)' {
        if (-not (Test-Path -LiteralPath $capture)) { throw 'Telegram tidak menerima pesan' }
        $sent = Get-Content -LiteralPath $capture -Raw
        if ($sent -notmatch '12345') { throw 'chat_id tidak ada di pesan' }
        if ($sent -notmatch 'Selamat pagi') { throw 'isi laporan tidak ada di pesan' }
    }

    Test-Item 'NoSend tidak mengirim pesan' {
        $before = @(Get-Content -LiteralPath $capture).Count
        & (Join-Path $Root 'morning_report.ps1') -Config $configFile -NoSend | Out-Null
        $after = @(Get-Content -LiteralPath $capture).Count
        if ($after -ne $before) { throw "pesan bertambah dari $before ke $after" }
    }
} finally {
    if ($job) { Stop-Job $job -ErrorAction SilentlyContinue; Remove-Job $job -Force -ErrorAction SilentlyContinue }
    if ($null -ne $backup) { [System.IO.File]::WriteAllText($reportFile, $backup, (New-Object System.Text.UTF8Encoding($false))) }
    elseif (Test-Path -LiteralPath $reportFile) { Remove-Item -LiteralPath $reportFile -Force -ErrorAction SilentlyContinue }
    Remove-Item $temp -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host ''
    Write-Host "  Hasil: $script:Pass lulus, $script:Fail gagal" -ForegroundColor $(if ($script:Fail -eq 0) { 'Green' } else { 'Red' })
    Write-Host ''
    if ($script:Fail -gt 0) { exit 1 }
}
