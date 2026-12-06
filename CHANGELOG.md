# Changelog

All notable changes to Morning Report are documented here.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)
and this project uses [Semantic Versioning](https://semver.org/).

## [1.0.0] - 2026-12-06

### Added

- Morning report with weather (Open-Meteo), disk space and optional IOT Hub status.
- Telegram delivery with configurable API base.
- Scheduled Task registration (`Register-MorningReport.ps1`).
- Optional `weatherApiBase` config key for mirrors and tests.
- Self test with a local mock server (`Test-MorningReport.ps1`) and GitHub Actions CI.

### Fixed

- Sensor values were never printed on PowerShell 5.1 because `PSObject.Properties[0]`
  returns nothing there.
- Coordinates are formatted with the invariant culture so comma-decimal locales do not
  break the weather URL.
