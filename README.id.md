# Morning Report

**Ringkasan pagi otomatis untuk HP Anda: cuaca hari ini, ruang disk, dan status perangkat rumah - dikirim ke Telegram.**

Satu skrip PowerShell, tanpa dependensi, tanpa layanan cloud sendiri.

![Platform: Windows 10/11](https://img.shields.io/badge/platform-Windows%2010%2F11-0078D6)
![PowerShell 5.1+](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE)
![Dependencies: none](https://img.shields.io/badge/dependencies-none-success)
![License: MIT](https://img.shields.io/badge/license-MIT-green)

## Fitur

- Laporan singkat: sapaan, tanggal Indonesia, cuaca, ruang disk dan (opsional) status rumah.
- Cuaca dari [Open-Meteo](https://open-meteo.com/) - geocoding nama kota, atau koordinat langsung.
- Pemakaian disk drive `C:`.
- Status [IOT Hub](https://github.com/ReffkiAndreaPratama/iot-hub) opsional: lampu/sensor lewat HTTP.
- Laporan disimpan ke `last-report.txt` dan dikirim ke Telegram.
- `Register-MorningReport.ps1` mendaftarkannya sebagai Scheduled Task harian Windows.

## Kebutuhan

- Windows 10/11 dengan Windows PowerShell 5.1+
- Internet untuk API cuaca dan Telegram (laporan tetap dibuat saat offline)
- Token bot Telegram dan chat id (hanya jika ingin pesan terkirim)

## Mulai cepat

```powershell
Copy-Item config.example.json config.json
# edit config.json: kota, token/chat id Telegram, iotHub opsional
powershell -ExecutionPolicy Bypass -File .\morning_report.ps1 -Config .\config.json
```

Pratinjau tanpa mengirim:

```powershell
.\morning_report.ps1 -Config .\config.json -NoSend
```

Jalankan tiap pagi jam 06:00 (mendaftarkan Scheduled Task):

```powershell
.\Register-MorningReport.ps1
# atau: .\Register-MorningReport.ps1 -Time 07:30 -TaskName 'Morning Report'
```

## Konfigurasi `config.json`

```json
{
  "city": "Jakarta",
  "latitude": -6.2,
  "longitude": 106.8,
  "iotHub": "http://192.168.1.36:8745",
  "telegram": { "token": "ISI", "chatId": "ISI", "apiBase": "https://api.telegram.org" }
}
```

| Kunci | Arti |
| --- | --- |
| `city` | Nama kota untuk cuaca (default `Jakarta`). |
| `latitude` / `longitude` | Opsional. Melewati geocoding bila keduanya diisi. |
| `iotHub` | Opsional. URL dasar IOT Hub; perangkat dan sensor ikut dilaporkan. |
| `weatherApiBase` | Opsional. Ganti URL dasar Open-Meteo (mirror atau server tes lokal). |
| `telegram.token` | Token bot dari BotFather. |
| `telegram.chatId` | Chat id tujuan. |
| `telegram.apiBase` | Opsional. URL dasar API Telegram, berguna untuk mock lokal. |

Contoh laporan:

```
Selamat pagi!
Minggu, 6 Desember 2026

Cuaca Bandung: Gerimis, 19-32 C, peluang hujan 31%
Disk C: 58,5 GB bebas dari 117,8 GB
Rumah: Lampu Kamar OFF - Lampu Tamu OFF
```

## Cara kerja

1. Bila `latitude`/`longitude` kosong, nama kota dicari lewat API geocoding Open-Meteo.
   Koordinat diformat dengan culture invariant, jadi locale dengan koma desimal tidak
   merusak URL.
2. Prakiraan harian diambil dan kode cuaca dipetakan ke deskripsi Indonesia.
3. Ruang disk `C:` dibaca dengan `Get-PSDrive`.
4. Bila `iotHub` diisi, `GET /api/data` digabungkan ke laporan.
5. Laporan ditulis ke `last-report.txt` dan dikirim ke `sendMessage` Telegram.

## Tes mandiri

```powershell
powershell -ExecutionPolicy Bypass -File .\Test-MorningReport.ps1
```

Tes menjalankan server HTTP tiruan lokal (cuaca, IOT Hub dan Telegram di satu port) lalu
memeriksa laporan yang dihasilkan (baris cuaca, disk, perangkat dan sensor), memastikan
pesan Telegram benar-benar terkirim, dan bahwa `-NoSend` tidak mengirim. Tidak butuh
internet atau akun Telegram.

## FAQ

**Cuaca "gagal dimuat".** Cek koneksi internet, atau isi `latitude`/`longitude` di config
agar tidak perlu geocoding.

**Pesan Telegram tidak terkirim.** Isi `telegram.token` dan `telegram.chatId`; skrip akan
mencetak alasan saat dilewati atau gagal.

**Task terdaftar tapi tidak jalan.** Buka Task Scheduler dan cek riwayat task
"Morning Report" - biasanya pengguna belum login pada jam terjadwal, atau execution
policy memblokir skrip (task sudah memakai `-ExecutionPolicy Bypass`).

## Lisensi

[MIT](LICENSE) © Reffki Andrea Pratama

English: [README.md](README.md)
