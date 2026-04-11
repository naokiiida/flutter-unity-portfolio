# Flutter Unity Portfolio

ZMK keyboard companion app: Flutter UI + Unity 3D keyboard visualization + BLE.

## Build

Use `just` for all build commands. Run `just` to see available recipes.

```bash
just build          # Flutter APK (debug)
just install        # Install on device
just bi             # Build + install (Flutter-only changes)
just unity-export   # Headless Unity export (C# changes)
just full           # Unity export → build → install (full rebuild)
just analyze        # dart analyze --format=json
just test           # flutter test
```

**When to use which:**
- Dart/Flutter changes only → `just install` (~10s) — incremental, use this for daily dev
- `just build` — full APK build, only needed for CI or clean builds
- `just bi` — `build` + `install` in sequence, use only when you need a verified clean APK
- Unity C# changes → `just full` (~3min)
- New Unity scene objects → `just full-setup` (~4min)

## Architecture

```
lib/
  main.dart                    # App entry, MaterialApp, theme
  providers/
    keyboard_state.dart        # KeyboardState + KeymapData (Riverpod)
    app_state.dart             # AppState with Unity controller
  screens/
    keyboard_screen.dart       # Main screen: Unity 3D + controls
  widgets/
    keyboard_2d.dart           # 2D tappable keyboard layout
    layer_selector.dart        # Layer chip selector

unity/DemoApp/Assets/Keyboard/
  KeyboardController.cs        # 3D keyboard generation + message handling
  OrbitCamera.cs               # Touch/mouse orbit camera
  Editor/SceneSetup.cs         # Headless scene setup script

assets/
  keymap.json                  # Physical layout + Miryoku keybindings
```

## Conventions

- **State management**: Riverpod (StateNotifier pattern)
- **Flutter↔Unity protocol**: `postMessage('KeyboardController', 'HandleEvent', json)`
  - Actions: `keyPress`, `layerChange`, `setLabels`, `setBackground`
- **Unity JSON parsing**: Newtonsoft.Json (bundled in FlutterUnityIntegration)
- **Theme**: Material 3, `ColorScheme.fromSeed`, system dark/light mode
- **Package**: `flutter_unity_widget_2` (NOT the original `flutter_unity_widget`)
- **Test device**: SOG06 Android 14 (`just devices` to verify)

## Testing

- Physical device required (emulators cannot render Unity PlatformView)
- `dart analyze --format=json` for structured analysis
- `flutter test -r json` for structured test output
- BLE/Unity communication: mock via wrapper abstractions (UnityBridge, FlutterBluePlusMockable)
- See testing strategy: `/Users/naokiiida/Documents/Vault/Umami/Flutter Unity BLE App Testing Strategy.md`

## Known Issues

- Unity background light/dark sync has timing issues on first launch
- Auto-rotation not working (AndroidManifest configChanges)
- Increment 6 (visual polish: HRM aura, modState, materials) is TODO

## Research & Constraints

**Critical**: ZMK does NOT expose runtime layer state over BLE (only HID reports + battery). Phase 3 (BLE integration) will require either:
1. Custom ZMK firmware to broadcast layer state
2. Flutter UI simulation of layer state (no synchronization from device)

See: `/Users/naokiiida/Documents/Vault/Umami/ZMK BLE GATT Protocol and Flutter Integration.md`

### Vault Research Notes

All research organized in `/Users/naokiiida/Documents/Vault/Umami/`:

- **ZMK BLE GATT Protocol and Flutter Integration.md** — ZMK HID-over-BLE stack, characteristic discovery, GATT service layout, layer state limitations
- **Unity 3D Keyboard Model Generation.md** — Procedural Cube generation, TextMesh label positioning, non-uniform scale compensation for labels
- **Unity Flutter Message Handling and Keyboard Visualization.md** — JSON postMessage protocol, KeyboardController message dispatch, animation guard arrays
- **ZMK OTA Firmware Update via Flutter.md** — MCUboot, SMP protocol, DFU workflow (Phase 3 blocker)
- **BLE OTA Firmware Distribution Architecture.md** — Binary distribution strategy, firmware versioning, rollback mechanisms
- **Flutter Unity BLE App Testing Strategy.md** — Physical device requirements, mock abstractions (UnityBridge, FlutterBluePlusMockable), test device: SOG06 Android 14
- **Flutter AI Agent Skills Workflows and Pain Points.md** — Agent training data limitations, design token contracts, marionette_mcp for runtime verification

Use these when implementing Phase 2-3 or debugging Unity/BLE integration issues.
