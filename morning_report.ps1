param(
    [string]$Config = (Join-Path $PSScriptRoot 'config.json'),
    [switch]$NoSend
)

# Laporan pagi otomatis: cuaca, disk, status rumah -> Telegram / file.
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot

$cfg = @{}
if (Test-Path -LiteralPath $Config) {
    $cfg = Get-Content -LiteralPath $Config -Raw -Encoding UTF8 | ConvertFrom-Json
}

$city = 'Jakarta'
if ($cfg.city) { $city = [string]$cfg.city }
$iotHub = ''
if ($cfg.iotHub) { $iotHub = [string]$cfg.iotHub }
$weatherApi = 'https://api.open-meteo.com'
if ($cfg.weatherApiBase) { $weatherApi = ([string]$cfg.weatherApiBase).TrimEnd('/') }

$lines = @()
$now = Get-Date
$days = @('Minggu', 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu')
$months = @('Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember')
$lines += 'Selamat pagi!'
$lines += ('{0}, {1} {2} {3}' -f $days[[int]$now.DayOfWeek], $now.Day, $months[$now.Month - 1], $now.Year)
$lines += ''

# ---------- cuaca ----------
$weatherCodes = @{
    0 = 'Cerah'; 1 = 'Cerah berawan'; 2 = 'Berawan'; 3 = 'Mendung'
    45 = 'Kabut'; 48 = 'Kabut'
    51 = 'Gerimis'; 53 = 'Gerimis'; 55 = 'Gerimis lebat'
    61 = 'Hujan ringan'; 63 = 'Hujan'; 65 = 'Hujan lebat'
    80 = 'Hujan lokal'; 81 = 'Hujan lokal'; 82 = 'Hujan lebat'
    95 = 'Badai petir'; 96 = 'Badai petir'; 99 = 'Badai petir'
}
try {
    $lat = $null
    $lon = $null
    $placeName = $city
    if ($cfg.latitude -and $cfg.longitude) {
        $lat = [double]$cfg.latitude
        $lon = [double]$cfg.longitude
        $placeName = $city
    } else {
        for ($attempt = 1; $attempt -le 2 -and $null -eq $lat; $attempt++) {
            try {
                $geo = Invoke-RestMethod (('{0}/v1/search?name={1}&count=1&language=id&format=json' -f $weatherApi, [uri]::EscapeDataString($city))) -TimeoutSec 20
                $place = $geo.results | Select-Object -First 1
                if ($place) { $lat = $place.latitude; $lon = $place.longitude; $placeName = $place.name }
            } catch { Start-Sleep -Seconds 1 }
        }
    }
    if ($null -ne $lat) {
        # URL harus memakai titik desimal, bukan koma (locale Indonesia)
        $inv = [System.Globalization.CultureInfo]::InvariantCulture
        $latStr = ([double]$lat).ToString('0.######', $inv)
        $lonStr = ([double]$lon).ToString('0.######', $inv)
        $url = ('{0}/v1/forecast?latitude={1}&longitude={2}&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max&timezone=auto&forecast_days=1' -f $weatherApi, $latStr, $lonStr)
        $wx = Invoke-RestMethod $url -TimeoutSec 20
        $code = [int]$wx.daily.weather_code[0]
        $desc = $weatherCodes[$code]
        if (-not $desc) { $desc = 'Cuaca tak dikenal' }
        $lines += ('Cuaca {0}: {1}, {2}-{3} C, peluang hujan {4}%' -f $placeName, $desc,
            [math]::Round($wx.daily.temperature_2m_min[0]), [math]::Round($wx.daily.temperature_2m_max[0]),
            ($wx.daily.precipitation_probability_max[0]))
    } else {
        $lines += 'Cuaca: gagal dimuat (periksa internet atau isi latitude/longitude di config).'
    }
} catch {
    $lines += 'Cuaca: gagal dimuat (periksa internet).'
}

# ---------- disk ----------
try {
    $drive = Get-PSDrive -Name C -ErrorAction Stop
    $freeGb = [math]::Round($drive.Free / 1GB, 1)
    $totalGb = [math]::Round(($drive.Free + $drive.Used) / 1GB, 1)
    $lines += ('Disk C: {0} GB bebas dari {1} GB' -f $freeGb, $totalGb)
} catch { }

# ---------- status rumah ----------
if ($iotHub) {
    try {
        $data = Invoke-RestMethod ($iotHub.TrimEnd('/') + '/api/data') -TimeoutSec 8
        $devices = @($data.devices | ForEach-Object { '{0} {1}' -f $_.name, $_.state.ToUpper() })
        if ($devices.Count) { $lines += ('Rumah: ' + ($devices -join ' - ')) }
        $sensors = @($data.sensors | Select-Object -First 3 | ForEach-Object {
            # index [0] pada PSObject.Properties tidak berfungsi di PowerShell 5.1
            $key = @($_.values.PSObject.Properties.Name) | Select-Object -First 1
            if ($key) { '{0} {1} {2}' -f $_.name, $_.values.$key, $_.unit } else { $_.name }
        })
        if ($sensors.Count) { $lines += ('Sensor: ' + ($sensors -join ' - ')) }
    } catch {
        $lines += 'Rumah: IOT Hub tidak merespons.'
    }
}

# ---------- simpan ----------
$report = ($lines -join "`r`n")
$outFile = Join-Path $here 'last-report.txt'
[System.IO.File]::WriteAllText($outFile, $report, (New-Object System.Text.UTF8Encoding($false)))
Write-Host $report
Write-Host ''
Write-Host "Tersimpan: $outFile" -ForegroundColor DarkGray

# ---------- kirim Telegram ----------
$token = ''
$chatId = ''
$apiBase = 'https://api.telegram.org'
if ($cfg.telegram) {
    if ($cfg.telegram.token) { $token = [string]$cfg.telegram.token }
    if ($cfg.telegram.chatId) { $chatId = [string]$cfg.telegram.chatId }
    if ($cfg.telegram.apiBase) { $apiBase = [string]$cfg.telegram.apiBase }
}

if ($NoSend -or -not $token -or -not $chatId) {
    Write-Host 'Tidak dikirim ke Telegram (NoSend atau token/chatId belum diisi).' -ForegroundColor DarkGray
    return
}

try {
    $body = @{ chat_id = $chatId; text = $report } | ConvertTo-Json
    $resp = Invoke-RestMethod ("$($apiBase.TrimEnd('/'))/bot$token/sendMessage") -Method Post -Body $body -ContentType 'application/json' -TimeoutSec 20
    Write-Host 'Terkirim ke Telegram.' -ForegroundColor Green
} catch {
    Write-Host "Gagal kirim Telegram: $($_.Exception.Message)" -ForegroundColor Red
}
