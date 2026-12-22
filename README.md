<div align="center">

<img src="Flickr.png" width="128" height="128" alt="Flickr Logo" />

# Flickr

**An honest, minimalist network speed test app for Android built with Flutter — measured against neutral servers your ISP doesn't control.**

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

- **Real-Time Speed Gauge** — Custom animated iOS-style gauge (`lib/ui/widgets/speed_gauge.dart`) tracking ~10 s sustained download and upload transfers live.
- **Unbiased Measurement Backends** — Pure-Dart modular engine (`lib/engine/`) supporting **M-Lab NDT7** (default) and **Cloudflare** (selectable, with automatic fallback).
- **Idle & Loaded Latency (Bufferbloat)** — 20 idle probes with server processing time subtracted via `Server-Timing`, plus active probing during transfer graded **A+ to F** to reflect real-world call and gaming responsiveness.
- **Packet Loss & Network Metadata** — Reports TCP retransmission rates (M-Lab) or unanswered probes (Cloudflare), along with ISP, public IP, and server location.
- **Private On-Device History** — Local test history (`lib/ui/history_screen.dart`) with averages and detailed per-run breakdowns — never uploaded or shared.
- **Customizable Experience** — Clean settings screen (`lib/ui/settings_screen.dart`) with backend selection, **Mbps / MB/s** units, and **Light, Dark, or System** appearance.
- **Standalone CLI Runner** — Run the exact same measurement engine directly from your terminal (`tool/speedtest_cli.dart`) without launching the Flutter UI.

---

## Speed Test Backends

Most mainstream speed tests pick a server *inside your ISP's own network*, where traffic can be directly peered or prioritized. Flickr tests against independent infrastructure so results reflect your actual internet path. Switch backends anytime in **Settings**.

| Backend | Source File | How It Works |
| :--- | :--- | :--- |
| **[M-Lab NDT7](https://www.measurementlab.net/)** *(Default)* | `lib/engine/ndt7_backend.dart` | Open-source academic measurement platform hosted at neutral transit/IXP locations over WebSockets; ISPs cannot host or whitelist test servers. |
| **[Cloudflare](https://speed.cloudflare.com/)** *(Fallback / Selectable)* | `lib/engine/cloudflare_backend.dart` | Real-world global edge network measured using 4 parallel HTTP streams, also used automatically if M-Lab is unavailable. |

---

## CLI Tool

Run a speed test directly from your terminal using the included pure-Dart utility:

```bash
# Run with default backend (M-Lab NDT7, 10s transfer)
dart run tool/speedtest_cli.dart

# Specify a backend and optional transfer duration (in seconds)
dart run tool/speedtest_cli.dart mlab 10
dart run tool/speedtest_cli.dart cloudflare 10
```

---

## Getting Started

### Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) (Dart SDK `^3.14.0`)
- Android SDK / Android Studio (for Android builds) or Xcode (for iOS builds)

### Run & Build

```bash
# Install dependencies
flutter pub get

# Run on a connected Android device or emulator
flutter run

# Build a release Android APK (build/app/outputs/flutter-apk/app-release.apk)
flutter build apk --release

# Build for iOS (macOS with Xcode)
flutter build ios
```

### Project Structure

```text
lib/
├── engine/                     # Pure Dart measurement engine (no Flutter dependency)
│   ├── ndt7_backend.dart       # M-Lab NDT7 WebSocket client
│   ├── cloudflare_backend.dart # Cloudflare multi-stream HTTP client + ISP lookup
│   ├── latency_prober.dart     # Idle & loaded latency / bufferbloat probes
│   ├── speed_test_engine.dart  # End-to-end test orchestrator
│   ├── stats.dart              # Statistical & grading helpers
│   └── models.dart             # Result, progress, and provider models
├── state/                      # Settings, history stores, and test controller
├── ui/                         # Cupertino screens and custom speed gauge widget
│   ├── test_screen.dart
│   ├── history_screen.dart
│   ├── settings_screen.dart
│   ├── style.dart
│   └── widgets/speed_gauge.dart
└── main.dart                   # App entry point
tool/
└── speedtest_cli.dart          # Terminal runner for the engine
```

---

## License

This project is licensed under the **MIT License** — see the [LICENSE](LICENSE) file for details.
