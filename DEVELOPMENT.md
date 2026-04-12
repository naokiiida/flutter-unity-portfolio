# Development Setup

## Prerequisites

| Tool | Version | Notes |
|------|---------|-------|
| Flutter | >= 3.16.0 | `flutter doctor` must pass |
| Unity | 6.x (6000.x) | Apple Silicon build if on ARM Mac |
| Xcode | 26+ | iOS build support |
| Android SDK | 36+ | `flutter doctor --android-licenses` |
| Git LFS | any | Required before cloning — Unity binary assets |
| Java | 17 | Required by Gradle 8.x |

## Quick Start

```bash
# 1. Clone
git lfs install
git clone <repo-url>
cd flutter-unity-portfolio

# 2. Flutter dependencies
flutter pub get

# 3. Open Unity project, export for target platform
#    See "Unity Export" section below

# 4. Run on physical device (emulators not supported)
flutter run
```

## Unity Hub

Homebrew does **not** have a Unity Hub formula. Install via DMG from [unity.com/download](https://unity.com/download).

On Apple Silicon Macs, download `UnityHubSetup-arm64.dmg` specifically. The x64 build is not supported on ARM hardware.

When installing Unity editors via Hub CLI, pass `--architecture arm64` explicitly — the CLI defaults to x86_64 even on M-series Macs.

## Unity Editor + Modules

Install via Unity Hub:

- **Editor**: Unity 6 LTS (6000.x), Apple Silicon build
- **Modules**: Android Build Support (incl. SDK & NDK), iOS Build Support

## Unity Export

The Unity project lives in `unity/` inside this repo.

1. Open the Unity project via Unity Hub
2. Use the **Flutter** export menu (not the standard platform build)
3. Export targets:
   - Android → `android/unityLibrary/`
   - iOS → `ios/UnityLibrary/`

**Before re-exporting**, always delete stale artifacts:

```bash
rm -rf android/unityLibrary ios/UnityLibrary
```

The Flutter export menu is provided by a Unity package included in the project. If it's missing, import the `.unitypackage` from [flutter-unity-view-widget/unitypackages](https://github.com/juicycleff/flutter-unity-view-widget/tree/master/unitypackages).

## Unity Export (Headless)

The export can also run headlessly via Unity's batch mode (no GUI needed):

```bash
UNITY=/Applications/Unity/Hub/Editor/6000.4.2f1/Unity.app/Contents/MacOS/Unity

# Android
$UNITY -batchmode -quit -projectPath unity/DemoApp \
  -executeMethod FlutterUnityIntegration.Editor.Build.DoBuildAndroidLibraryDebug -logFile -

# iOS
$UNITY -batchmode -quit -buildTarget iOS -projectPath unity/DemoApp \
  -executeMethod FlutterUnityIntegration.Editor.Build.DoBuildIOSDebug -logFile -
```

## Android

`android/app/build.gradle`:
- `minSdk >= 25` (Unity 6 requires 25, not 24)
- `dependencies` must include `implementation project(':unityLibrary')`

`android/gradle.properties` — Unity 6's Il2Cpp build reads these via `getProperty()`:
```properties
unity.androidNdkPath=/Applications/Unity/Hub/Editor/6000.4.2f1/PlaybackEngines/AndroidPlayer/NDK
unity.androidSdkPath=<path-to-android-sdk>
```

The NDK (27.2) is bundled with Unity's Android module — you do **not** need to install it separately.

`MainActivity.kt` must extend `FlutterUnityActivity`:

```kotlin
import com.xraph.plugin.flutter_unity_widget.FlutterUnityActivity

class MainActivity : FlutterUnityActivity()
```

> Note: The Java package name is `com.xraph.plugin.flutter_unity_widget` for both the original package and `flutter_unity_widget_2`. No import change needed.

Requires Gradle 8.x + Java 17 (matches Flutter 3.16+ defaults).

## iOS

```bash
cd ios && pod install
```

- Open `.xcworkspace` (not `.xcodeproj`) in Xcode
- `UnityLibrary` project is added automatically by the export
- Modify `AppDelegate` per [flutter_unity_widget_2 README](https://pub.dev/packages/flutter_unity_widget_2)
- **Physical device required** — Simulator support is limited/broken

## Key Packages

| Package | Purpose | Status |
|---------|---------|--------|
| [`flutter_unity_widget_2`](https://pub.dev/packages/flutter_unity_widget_2) | Embed Unity in Flutter | Build-verified with Unity 6 |
| [`flutter_riverpod`](https://pub.dev/packages/flutter_riverpod) | State management (StateNotifier) | In use |
| [`flutter_blue_plus`](https://pub.dev/packages/flutter_blue_plus) | BLE scan, connect, battery reading | In use |
| [`nordic_dfu`](https://pub.dev/packages/nordic_dfu) | OTA firmware update (Adafruit bootloader) | In use |
| [`permission_handler`](https://pub.dev/packages/permission_handler) | Android BLE permission requests | In use |
| [`file_picker`](https://pub.dev/packages/file_picker) | DFU ZIP file selection | In use |

> The original `flutter_unity_widget` (upstream) has a Kotlin compilation error with Unity 6 (`UnityPlayerUtils.kt` type mismatch). The fork `flutter_unity_widget_2` fixes this. Both share the same Java package name (`com.xraph.plugin.flutter_unity_widget`).

## Known Limitations

- **No emulator support** — test on physical Android/iOS devices only
- **No web support** — Flutter PlatformView does not work on web for this plugin
- **App size** — Unity engine adds ~50-100MB to the binary

## License

This project uses code from [flutter-unity-view-widget](https://github.com/juicycleff/flutter-unity-view-widget) under the BSD-3-Clause license. See `LICENSE-flutter-unity-widget`.
