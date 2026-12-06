# Morning Report

Ringkasan pagi otomatis yang dikirim ke Telegram: cuaca hari ini, ruang disk, dan
status perangkat rumah.

## Pakai

```powershell
# jalankan sekali
powershell -ExecutionPolicy Bypass -File .\morning_report.ps1 -Config .\config.json

# hanya tampilkan, tanpa kirim
.\morning_report.ps1 -Config .\config.json -NoSend

# daftarkan jalan otomatis tiap pagi jam 06:00
.\Register-MorningReport.ps1
```

## Config (`config.json`)

```json
{
  "city": "Jakarta",
  "latitude": -6.2,
  "longitude": 106.8,
  "iotHub": "http://192.168.1.36:8745",
  "telegram": { "token": "ISI", "chatId": "ISI", "apiBase": "https://api.telegram.org" }
}
```

- `latitude`/`longitude` opsional - jika diisi, tidak perlu geocoding kota.
- `iotHub` opsional - status lampu/sensor ikut dilaporkan.
- `telegram.apiBase` bisa diganti untuk tes.

Contoh hasil:

```
Selamat pagi!
Minggu, 6 Desember 2026

Cuaca Bandung: Gerimis, 19-32 C, peluang hujan 31%
Disk C: 58,5 GB bebas dari 117,8 GB
Rumah: Lampu Kamar OFF - Lampu Tamu OFF
```

Laporan terakhir juga disimpan di `last-report.txt`.

## Sudah diuji

Dijalankan dengan mock Telegram lokal: laporan tersusun dengan cuaca sungguhan
(Open-Meteo), disk asli, status IOT Hub; pesan diterima mock; file laporan tersimpan.

Satu bug ditemukan & diperbaiki saat tes: di locale Indonesia, koordinat
`-6.9147` diformat dengan koma (`-6,9147`) sehingga URL API invalid - kini URL
memakai format invariant.
