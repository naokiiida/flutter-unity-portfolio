set dotenv-load

unity := "/Applications/Unity/Hub/Editor/6000.4.2f1/Unity.app/Contents/MacOS/Unity"
unity_project := "unity/DemoApp"
# SOG06 (mobile)  • QV77223BCK • android-arm64  • Android 14 (API 34)
device := env("DEVICE_ID", "QV77223BCK")

# List available recipes
default:
    @just --list

# Full APK build (slow, ~2min) — use only for CI or clean builds
build:
    flutter build apk --debug

# Release APK build (optimized, smaller size)
build-release:
    flutter build apk --release

# Release App Bundle for Play Store (recommended for distribution)
build-appbundle:
    flutter build appbundle --release

# Release APK split by CPU architecture (arm64-v8a, armeabi-v7a, x86_64)
build-split:
    flutter build apk --release --split-per-abi

# Release IPA for App Store (iOS, recommended for distribution)
build-ipa:
    flutter build ipa --release

# Release iOS build (Xcode project, for local testing or enterprise)
build-ios-release:
    flutter build ios --release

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

# ZMK firmware build + DFU package (requires adafruit-nrfutil)
zmk_config := "/Users/naokiiida/Documents/1_personal/keyboard/zmk-config-sync24"

# Build ZMK left half and generate DFU zip
zmk-left:
    cd {{zmk_config}} && make left
    adafruit-nrfutil dfu genpkg \
        --dev-type 0x0052 \
        --application {{zmk_config}}/build/zephyr/zmk.hex \
        {{zmk_config}}/build/zmk-left-dfu.zip
    @echo "DFU package: {{zmk_config}}/build/zmk-left-dfu.zip"

# Build ZMK right half and generate DFU zip
zmk-right:
    cd {{zmk_config}} && make right
    adafruit-nrfutil dfu genpkg \
        --dev-type 0x0052 \
        --application {{zmk_config}}/build/zephyr/zmk.hex \
        {{zmk_config}}/build/zmk-right-dfu.zip
    @echo "DFU package: {{zmk_config}}/build/zmk-right-dfu.zip"

# Generate DFU zip from existing build (no rebuild)
dfu-package side="left":
    adafruit-nrfutil dfu genpkg \
        --dev-type 0x0052 \
        --application {{zmk_config}}/build/zephyr/zmk.hex \
        {{zmk_config}}/build/zmk-{{side}}-dfu.zip
    @echo "DFU package: {{zmk_config}}/build/zmk-{{side}}-dfu.zip"

# BLE dev: run with debug flag
ble-test:
    flutter run -d {{device}} --dart-define=BLE_DEBUG=true

# Check what device is connected
devices:
    flutter devices
