# Flickr

**An honest internet speed test.** Minimal, iOS-style, and measured against
servers your ISP doesn't control.

Most popular speed tests pick a server *inside your ISP's own network*. ISPs
host those servers, peer directly with them and can prioritise their traffic,
so the number you see often says more about the path to that one box than
about your real internet experience.

Flickr tests against:

| Backend | Why |
|---|---|
| **[M-Lab](https://www.measurementlab.net/) ndt7** (default) | Open-source, academic measurement platform with servers in neutral transit/IXP locations. ISPs can't host or whitelist them. |
| **[Cloudflare](https://speed.cloudflare.com/)** | Huge edge network that carries real-world traffic, measured with 4 parallel HTTP streams. Also used automatically if M-Lab is unavailable. |

## What it measures

- **Download / upload**: about 10 s of sustained transfer, with a live gauge
- **Ping & jitter**: 20 idle probes; server processing time is subtracted
  using `Server-Timing`
- **Loaded latency / bufferbloat**: ping measured *during* download and upload,
  graded A+ to F. This is what decides how calls and games feel.
- **Packet loss**: TCP retransmission rate reported by the M-Lab server, or
  unanswered probes on Cloudflare
- **ISP, IP and server location**
- **History**: kept on your device only, with averages and per-test details
- Light, dark or system appearance; Mbps or MB/s

## Project layout

```
lib/
  engine/            Pure Dart, no Flutter dependency
    ndt7_backend.dart      M-Lab ndt7 WebSocket client
    cloudflare_backend.dart Cloudflare multi-stream HTTP client + ISP lookup
    latency_prober.dart    Idle and loaded latency probes
    speed_test_engine.dart Orchestrates a full test
    stats.dart, models.dart
  state/             Settings, history and the test controller
  ui/                Cupertino screens and the custom gauge
tool/speedtest_cli.dart    Runs the engine from the terminal
```

## Run

```bash
flutter pub get
flutter run                      # on a connected Android device / emulator
flutter build apk --release      # build/app/outputs/flutter-apk/app-release.apk

# Run the engine without the UI:
dart run tool/speedtest_cli.dart mlab        # or: cloudflare
```

Built with Flutter, so an iOS build is possible later (`flutter build ios`).

## License

MIT
