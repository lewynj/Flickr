# Flickr (Flutter Speed Test App)

A network speed test application built with **Flutter**, featuring real-time throughput measurement, latency probing, test history, and configurable backends.

![Flickr Mascot](Flickr.png)

## Overview

**Flickr** is a Flutter-based speed test utility designed to measure connection quality across multiple test engines—including **Cloudflare** and **NDT7**—alongside a command-line runner for quick diagnostics.

## Key Features

- **Speed Test Engine (`lib/engine/`)**: Modular measurement pipeline supporting Cloudflare and NDT7 backends, latency probing, statistical aggregation, and typed models.
- **Interactive UI (`lib/ui/`)**: Live speed gauge, test execution screen, historical results view, and settings management.
- **State Management (`lib/state/`)**: Centralized controller and stores coordinating test runs and persisted state.
- **CLI Support (`tool/speedtest_cli.dart`)**: Run speed diagnostics from the terminal without launching the full UI.

## Project Structure

```text
├── android/               # Android runner and Gradle configuration
├── lib/
│   ├── engine/            # Speed test backends, latency prober, stats, and models
│   ├── state/             # Controllers and state stores
│   ├── ui/                # Screens, styling, and custom widgets (speed gauge)
│   └── main.dart          # Application entry point
├── test/                  # Widget and unit tests
├── tool/                  # CLI utilities (speedtest_cli.dart)
└── pubspec.yaml           # Flutter dependencies and metadata
