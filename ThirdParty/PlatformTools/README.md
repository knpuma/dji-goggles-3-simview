# Bundled Android Platform-Tools

SimView bundles the arm64 macOS `adb` executable from Android SDK
Platform-Tools 37.0.1. It is included so a non-technical user does not need
Android Studio, Homebrew or a terminal installation before connecting DJI
Goggles 3.

The binary is a separate Apache-2.0 component and is not SimView source code.
The upstream notice is included in `NOTICE.txt` and remains in the application
bundle. SimView uses only `adb`; it does not bundle `fastboot` or any Android
SDK image.
