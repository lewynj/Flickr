<div align="center">

<img src="Flickr.png" width="128" height="128" alt="Flickr Logo" />

# Flickr

**A fast, minimalist network speed test app for Android built with Flutter, featuring real-time throughput measurement, latency probing, test history, and selectable backends.**

[![Latest Release](https://img.shields.io/github/v/release/lewynj/Flickr?style=for-the-badge&label=Release&color=2EA043)](https://github.com/lewynj/Flickr/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/lewynj/Flickr/total?style=for-the-badge&label=Downloads&color=1F6FEB)](https://github.com/lewynj/Flickr/releases)
[![Android](https://img.shields.io/badge/Android-Flutter-3DDC84?style=for-the-badge&logo=android&logoColor=white)](https://developer.android.com)
[![License: MIT](https://img.shields.io/badge/License-MIT-F59E0B?style=for-the-badge)](LICENSE)

<br />

[![Download Latest APK](https://img.shields.io/badge/Download_Flickr_APK-Tap_to_Download-111827?style=for-the-badge&logo=android&logoColor=3DDC84)](https://github.com/lewynj/Flickr/releases/latest/download/Flickr.apk)

<p>
  <a href="#download">Download</a> ·
  <a href="#highlights">Highlights</a> ·
  <a href="#speed-test-backends">Backends</a> ·
  <a href="#cli-tool">CLI Tool</a> ·
  <a href="#getting-started">Getting Started</a> ·
  <a href="#license">License</a>
</p>

</div>

---

## Download

Tap the button below to download the latest **Flickr** Android APK, or browse all versions on [Releases](https://github.com/lewynj/Flickr/releases).

<div align="center">

| Package | Platform | Direct Download |
| :--- | :--- | :---: |
| **Flickr (APK)** | Android | [![Download APK](https://img.shields.io/badge/Download-Flickr.apk-2EA043?style=flat-square&logo=android&logoColor=white)](https://github.com/lewynj/Flickr/releases/latest/download/Flickr.apk) |

</div>

> **Installation tip:** On your Android device, tap **Download**, open `Flickr.apk`, and allow *Install unknown apps* if prompted.

---

## Highlights

- **Real-Time Speed Gauge** — Custom animated gauge widget (`lib/ui/widgets/speed_gauge.dart`) displaying live download and upload throughput as tests run.
- **Dual Measurement Backends** — Modular speed test engine (`lib/engine/`) supporting both **Cloudflare** and **NDT7** for flexible, accurate testing.
- **Latency Probing & Stats** — Dedicated latency prober and statistical helpers for measuring response times and aggregating test results.
- **Test History** — Built-in history screen (`lib/ui/history_screen.dart`) to review and compare past speed test runs.
- **Configurable Settings** — Dedicated settings screen (`lib/ui/settings_screen.dart`) backed by structured state controllers and local stores (`lib/state/`).
- **Command-Line Runner** — Includes a standalone Dart CLI script (`tool/speedtest_cli.dart`) for quick terminal diagnostics without launching the UI.

---

## Speed Test Backends

Switch between measurement backends directly inside the app settings.

| Backend | Source File | Role |
| :--- | :--- | :--- |
| **Cloudflare** | `lib/engine/cloudflare_backend.dart` | Throughput testing against Cloudflare endpoints |
| **NDT7** | `lib/engine/ndt7_backend.dart` | Network Diagnostic Tool v7 speed measurement |

---

## CLI Tool

Run a speed test directly from your terminal using the included Dart utility:

```bash
dart run tool/speedtest_cli.dart
