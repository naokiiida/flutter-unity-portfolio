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
- Dart/Flutter changes only → `just bi` (~10s)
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
