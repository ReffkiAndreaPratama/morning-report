# Morning Report

**Automatic morning summary for your phone: today's weather, disk space and home device status - sent to Telegram.**

One PowerShell script, no dependencies, no cloud service of its own.

![Platform: Windows 10/11](https://img.shields.io/badge/platform-Windows%2010%2F11-0078D6)
![PowerShell 5.1+](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE)
![Dependencies: none](https://img.shields.io/badge/dependencies-none-success)
![License: MIT](https://img.shields.io/badge/license-MIT-green)

## What it does

- Builds a short report: greeting, Indonesian date, weather, disk space and (optional) home status.
- Weather from [Open-Meteo](https://open-meteo.com/) - geocoding by city name, or direct coordinates.
- Disk usage of drive `C:`.
- Optional [IOT Hub](https://github.com/ReffkiAndreaPratama/iot-hub) status: lights/sensors over HTTP.
- Saves the report to `last-report.txt` and sends it to Telegram.
- `Register-MorningReport.ps1` installs it as a daily Windows Scheduled Task.

## Requirements

- Windows 10/11 with Windows PowerShell 5.1+
- Internet for the weather API and Telegram (the script still produces a report offline)
- A Telegram bot token and chat id (only if you want the message delivered)

## Quick start

```powershell
Copy-Item config.example.json config.json
# edit config.json: city, Telegram token/chat id, optional iotHub
powershell -ExecutionPolicy Bypass -File .\morning_report.ps1 -Config .\config.json
```

Preview without sending:

```powershell
.\morning_report.ps1 -Config .\config.json -NoSend
```

Run it every morning at 06:00 (registers a Scheduled Task):

```powershell
.\Register-MorningReport.ps1
# or: .\Register-MorningReport.ps1 -Time 07:30 -TaskName 'Morning Report'
```

## Configuration `config.json`

```json
{
  "city": "Jakarta",
  "latitude": -6.2,
  "longitude": 106.8,
  "iotHub": "http://192.168.1.36:8745",
  "telegram": { "token": "ISI", "chatId": "ISI", "apiBase": "https://api.telegram.org" }
}
```

| Key | Meaning |
| --- | --- |
| `city` | City name for weather (default `Jakarta`). |
| `latitude` / `longitude` | Optional. Skips geocoding when both are set. |
| `iotHub` | Optional. Base URL of an IOT Hub; devices and sensors are added to the report. |
| `weatherApiBase` | Optional. Override the Open-Meteo base URL (mirror or local test server). |
| `telegram.token` | Bot token from BotFather. |
| `telegram.chatId` | Target chat id. |
| `telegram.apiBase` | Optional. Telegram API base, useful for a local mock. |

Example report:

```
Selamat pagi!
Minggu, 6 Desember 2026

Cuaca Bandung: Gerimis, 19-32 C, peluang hujan 31%
Disk C: 58,5 GB bebas dari 117,8 GB
Rumah: Lampu Kamar OFF - Lampu Tamu OFF
```

## How it works

1. If `latitude`/`longitude` are not set, the city is resolved with the Open-Meteo geocoding API.
   Coordinates are formatted with the invariant culture, so a comma decimal separator locale
   cannot break the URL.
2. The daily forecast is fetched and the weather code is mapped to an Indonesian description.
3. Disk free/total of `C:` is read with `Get-PSDrive`.
4. If `iotHub` is configured, `GET /api/data` is merged into the report.
5. The report is written to `last-report.txt` and posted to Telegram `sendMessage`.

## Self test

```powershell
powershell -ExecutionPolicy Bypass -File .\Test-MorningReport.ps1
```

It starts a local mock HTTP server (weather, IOT Hub and Telegram on one port) and checks
the generated report (weather line, disk line, device and sensor lines), that the Telegram
message is really posted, and that `-NoSend` suppresses it. No internet or Telegram
account is needed.

## FAQ

**Weather says "gagal dimuat".** Check the internet connection, or set `latitude`/`longitude`
in the config to skip geocoding.

**Telegram message not sent.** Fill `telegram.token` and `telegram.chatId`; the script prints
why it skipped or failed.

**Task registered but nothing runs.** Open Task Scheduler and check the history of the
"Morning Report" task - usually the user is not logged in at the scheduled time, or the
execution policy blocks the script (the task already passes `-ExecutionPolicy Bypass`).

## License

[MIT](LICENSE) © Reffki Andrea Pratama

Bahasa Indonesia: [README.id.md](README.id.md)
