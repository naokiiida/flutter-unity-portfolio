set dotenv-load

unity := "/Applications/Unity/Hub/Editor/6000.4.2f1/Unity.app/Contents/MacOS/Unity"
unity_project := "unity/DemoApp"
device := env("DEVICE_ID", "QV77223BCK")

# List available recipes
default:
    @just --list

# Full APK build (slow, ~2min) — use only for CI or clean builds
build:
    flutter build apk --debug

# Incremental install (~10s) — USE THIS for daily Flutter/Dart dev
install:
    flutter install -d {{device}} --debug

# Clean APK build + install — use when install alone acts stale
bi: build install

# Unity headless export for Android
unity-export:
    rm -rf android/unityLibrary
    {{unity}} -batchmode -quit \
        -projectPath {{unity_project}} \
        -executeMethod FlutterUnityIntegration.Editor.Build.DoBuildAndroidLibraryDebug \
        -logFile -

# Unity headless export for iOS
unity-export-ios:
    rm -rf ios/UnityLibrary
    {{unity}} -batchmode -quit -buildTarget iOS \
        -projectPath {{unity_project}} \
        -executeMethod FlutterUnityIntegration.Editor.Build.DoBuildIOSDebug \
        -logFile -

# Unity scene setup (run after modifying C# scripts that need scene changes)
unity-setup:
    {{unity}} -batchmode -quit \
        -projectPath {{unity_project}} \
        -executeMethod Keyboard.Editor.SceneSetup.Setup \
        -logFile -

# Full rebuild: Unity export → Flutter build → install
full: unity-export build install

# Full rebuild with scene setup
full-setup: unity-setup unity-export build install

# Run on device with hot reload
run:
    flutter run -d {{device}}

# Static analysis (JSON for agents)
analyze:
    dart analyze --format=json

# Run tests
test:
    flutter test

# Run tests with JSON reporter (for agents)
test-json:
    flutter test -r json

# Format code
fmt:
    dart format lib/ test/

# Clean all build artifacts
clean:
    flutter clean
    rm -rf android/unityLibrary ios/UnityLibrary

# BLE dev: run with debug flag
ble-test:
    flutter run -d {{device}} --dart-define=BLE_DEBUG=true

# Check what device is connected
devices:
    flutter devices
