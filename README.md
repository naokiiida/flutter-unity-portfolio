# Sync24 Viewer

A companion app for the [Sync24](https://github.com/user/zmk-config-sync24) split keyboard, combining Flutter UI, Unity 3D visualization, and BLE connectivity.

Built as a portfolio project to demonstrate Flutter + Unity integration, BLE communication, and OTA firmware updates on a real hardware product.

## Features

**3D Keyboard Visualization** -- Procedurally generated 3D model of the Sync24 split keyboard rendered in Unity, embedded in Flutter via PlatformView. Orbit camera with touch controls.

**Layer-Aware Key Labels** -- Displays [Miryoku](https://github.com/manna-harbour/miryoku) keybindings across 7 layers (Base, Nav, Mouse, Media, Num, Sym, Fun). Tap the 2D keyboard to trigger key press animations in 3D.

**BLE Connection** -- Scan, connect, and read battery level from the Sync24 keyboard over Bluetooth Low Energy.

**OTA Firmware Update** -- Flash ZMK firmware to the keyboard wirelessly via BLE DFU (Adafruit bootloader protocol).

## Screenshots

<p align="center">
  <img src="screenshots/keyboard-3d-dark.png" width="270" alt="3D keyboard with Miryoku labels">
  <img src="screenshots/ble-screen.png" width="270" alt="BLE connection screen">
  <img src="screenshots/ota-progress.png" width="270" alt="OTA firmware transfer at 43%">
</p>

## Tech Stack

| Layer | Technology |
|-------|-----------|
| UI | Flutter 3.x, Material 3, Riverpod |
| 3D | Unity 6 (embedded via `flutter_unity_widget_2`) |
| BLE | `flutter_blue_plus` |
| OTA | `nordic_dfu` (Adafruit nRF52 bootloader) |
| Firmware | ZMK (Zephyr RTOS) on nRF52840 (Seeed XIAO BLE) |
| Build | Justfile, lefthook, headless Unity export |

## Architecture

```
lib/
  main.dart                    # App entry, routes, Material 3 theme
  providers/
    keyboard_state.dart        # KeyboardState + KeymapData (Riverpod)
    app_state.dart             # AppState with Unity controller
    ble_provider.dart          # BLE scan, connect, battery
  screens/
    keyboard_screen.dart       # Main: Unity 3D + 2D keyboard + layer selector
    ble_screen.dart            # BLE connection management
    ota_screen.dart            # OTA DFU 3-step UI

unity/DemoApp/Assets/Keyboard/
    KeyboardController.cs      # Procedural 3D keyboard + message handling
    OrbitCamera.cs             # Touch orbit camera
```

Flutter communicates with Unity via JSON messages:

```
Flutter --postMessage--> Unity KeyboardController.HandleEvent(json)

{"action": "keyPress",    "keyIndex": 12}
{"action": "layerChange", "layer": 2}
{"action": "setLabels",   "labels": ["Q","W","E",...]}
{"action": "setBackground","r": 0.07, "g": 0.07, "b": 0.09}
```

## Getting Started

See [DEVELOPMENT.md](DEVELOPMENT.md) for full setup instructions.

```bash
# Prerequisites: Flutter 3.16+, Unity 6, physical Android device

# Install dependencies
flutter pub get

# Export Unity project (first time or after C# changes)
just unity-export    # ~2 min

# Install on device
just install         # ~10s incremental
```

## Build Commands

```bash
just install        # Daily dev -- incremental install (~10s)
just build          # Full APK build
just unity-export   # Headless Unity export
just full           # Unity export + build + install
just analyze        # Static analysis
just test           # Run tests
```

## License

This project uses code from [flutter-unity-view-widget](https://github.com/juicycleff/flutter-unity-view-widget) under the BSD-3-Clause license. See [LICENSE-flutter-unity-widget](LICENSE-flutter-unity-widget).
