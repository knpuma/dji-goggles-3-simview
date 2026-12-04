<p align="center">
  <img src="docs/assets/icon.png" width="88" alt="SimView icon">
</p>

<h1 align="center">DJI Goggles 3 SimView</h1>

<p align="center">
  <strong>FPV simulator streaming from your Mac to DJI Goggles 3.</strong><br>
  Select a simulator window, start the link and see the connection confirmed in the app.
</p>

<p align="center">
  <a href="https://github.com/knpuma/dji-goggles-3-simview/releases/download/v0.3.1/SimView-macOS-arm64.zip"><strong>Download v0.3.1</strong></a> ·
  <a href="https://github.com/knpuma/dji-goggles-3-simview/releases/tag/v0.3.1">Release notes</a> ·
  <a href="https://knpuma.github.io/dji-goggles-3-simview/en/">Project website</a>
</p>

<p align="center">
  <a href="README.es.md">Español</a> · <strong>English</strong>
</p>

<p align="center">
  <img src="docs/assets/ready-en.webp" alt="SimView main window with a simulator source selected, connection status and streaming controls" width="1100">
</p>

## What SimView does

SimView is a native macOS video sender for FPV simulators. It lists apps with visible windows, lets you choose the simulator you want to send, or share the main display. The app captures the selected source with ScreenCaptureKit, encodes H.264 with VideoToolbox and sends it over the local USB link to a compatible receiver inside the DJI Goggles 3. The app bundles the USB `adb` helper and installs the receiver automatically on first use.

The interface is deliberately explicit about the two states that matter:

- **Connected** — the goggles are detected over USB.
- **Streaming** — the receiver has confirmed a recent video frame from this session.

The telemetry panel shows sent FPS, confirmed FPS, bitrate, receiver time and the recent graph. Spanish and English are available in the app and on the project website.

## Current release

| | |
| --- | --- |
| Version | **0.3.1** (preview release) |
| Mac | Apple Silicon |
| macOS | 14 or newer |
| Video | H.264 · 1080p · VideoToolbox / GPU-assisted encoding |
| Link | USB · compatible Eyepiece v1 receiver |
| License | MIT (SimView) · AGPL-3.0 (goggles receiver payload) |

## Download

- **[Download SimView 0.3.1 for Apple Silicon](https://github.com/knpuma/dji-goggles-3-simview/releases/download/v0.3.1/SimView-macOS-arm64.zip)**
- [View the full release and checksums](https://github.com/knpuma/dji-goggles-3-simview/releases/tag/v0.3.1)
- [Open the bilingual project website](https://knpuma.github.io/dji-goggles-3-simview/en/)

This preview is locally signed and is not notarized by Apple yet. macOS may ask you to confirm the first launch in **System Settings → Privacy & Security**.

## First use

1. Download the ZIP, unzip it and move **DJI Goggles 3 SimView.app** to **Applications**.
2. Power on the DJI Goggles 3 and connect them with a USB data cable. SimView includes the USB helper; no Android Studio, Homebrew or terminal setup is required.
3. On the first transmission, SimView activates the temporary USB service mode, installs the compatible Eyepiece v1 receiver into the goggles and starts it. Later sessions verify the installed files and reuse them. The goggles-side payload keeps its separate AGPL-3.0 notices.
4. If macOS asks for screen capture, allow **DJI Goggles 3 SimView** in **System Settings → Privacy & Security → Screen & System Audio Recording**. This is the only macOS permission the app cannot grant on the user's behalf.
5. Open your simulator. In **App / Source**, choose its name and icon, or select **Main display**, then press **Start streaming**.
6. Wait for **Connected** and then **Streaming** to turn green. The second state is based on a confirmed frame, not only on pressing the button.

The first picture can take several seconds while the receiver starts. SimView reports each stage in the activity feed so the delay is visible instead of looking like a frozen button.

## Measurements

Sent FPS counts encoded frames delivered to the link. Confirmed FPS counts frames acknowledged by the receiver over the sampling interval. Bitrate is the H.264 payload in decimal Mb/s. Receiver time is the interval from receipt to presentation reported by the receiver; it is not a full glass-to-glass latency measurement. The graph keeps the latest 60 samples and falls back to zero when streaming stops.

The streaming profile targets 40 Mb/s at 1080p/100 Hz, disables frame reordering and limits the encoder to two frames in flight. A static desktop can use far fewer bits because H.264 needs less data when the image does not change; this is expected and preserves headroom for simulator scenes without building a latency queue.

## Security and scope

- This repository contains no access tokens, API keys, passwords, signing secrets or private keys.
- SimView does not require an online account or a cloud service to stream.
- The first-run installer bundles the goggles-side receiver as a separately licensed AGPL-3.0 component. It verifies every file before copying it over ADB and does not install a boot hook.
- The app bundles the arm64 macOS `adb` helper and its Apache-2.0 notice, so users do not need to install Android Studio or Homebrew.
- The SimView sender, UI and installer are original project code under the root MIT license; the goggles-side payload keeps its own license and notices in `ThirdParty/Receiver/`.
- The project is independent of DJI. “DJI Goggles 3” is the name of the intended hardware.

## Build and verify

Use the macOS 14+ SDK with Swift 5.9 or newer:

```sh
swift build -c release
swift test
swift run -c release SimView --self-test
bash scripts/package.sh
```

The app and ZIP are generated in `dist/`. The integration check uses Python 3 and FFmpeg on the development Mac:

```sh
python3 scripts/test_delayed_receiver.py "$(swift build -c release --show-bin-path)/SimView"
```

The automated checks cover local encode/decode and the wire format against a simulated receiver that delays its first valid confirmation. A real DJI Goggles 3 session reached **Streaming**, and the user reported fluid movement after the first picture appeared. That session did not produce an independent lens-side FPS or glass-to-glass latency measurement.

## Credits

**Roberto Muñoz · KNPuma** — independent project author. SimView's source and website are released under the [MIT license](LICENSE); the goggles-side receiver keeps its AGPL-3.0 license and notices in `ThirdParty/Receiver/`. Protocol compatibility reference: [Shramko Goggles Link](https://github.com/AndriiShramko/shramko-goggles-link).
