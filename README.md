# DJI Goggles 3 SimView

**English** · [Español](README.es.md)

Native Mac video sender for FPV simulators. Choose your simulator from a list of apps with visible windows, or share the main display. SimView captures it with ScreenCaptureKit, encodes H.264 with VideoToolbox and speaks the Eyepiece v1 video protocol to a receiver already available through a local USB connection. English and Spanish are available in the window.

[Website and downloads](https://knpuma.github.io/dji-goggles-3-simview/?lang=en) · [Releases](https://github.com/knpuma/dji-goggles-3-simview/releases)

![SimView during a local codec test](docs/assets/signal-en.png)

## Setup and permissions

1. Download the Apple Silicon preview for macOS 14 or newer from Releases. Unzip the app, move it to Applications and open it. This preview has a local ad-hoc signature. Apple notarization is pending.
2. Power on the DJI Goggles 3 and connect them with a USB data cable. Unlock your Mac and choose **Allow** if macOS asks about the accessory. **Goggles connected** confirms USB detection.
3. A compatible Eyepiece v1 receiver must already be installed on the goggles. SimView activates their temporary USB service mode and starts the installed receiver automatically; it does not redistribute third-party receiver files. If the receiver is unavailable, the app explains that before capture begins.
4. In **System Settings → Privacy & Security → Screen & System Audio Recording**, enable **DJI Goggles 3 SimView**. If it is missing, click **+** and select the app. Quit and reopen SimView if macOS requests it. In this build, **Setup guide** shows the current permission and opens the settings. [Apple’s permission guide](https://support.apple.com/guide/mac-help/mchld6aa7d23/mac)
5. Open your simulator, select its name and icon under **Video source**, then click **Start streaming**. Choose **Main display** to share the desktop. **Picture confirmed** means the receiver acknowledged a recent frame from this session.

Connection, video preparation and first-picture confirmation have distinct on-screen states. Cancel during startup or stop during playback. A short silence can also occur on a static desktop.

Two independent status lights stay visible on every tab. The goggles light follows the USB device. The video light turns green after a display report matches a recent frame sent in this session. Old and duplicate reports are ignored. Four seconds without fresh feedback expires the confirmation. The red or green symbol is paired with an explicit text label.

## Measurements

The two FPS values count encoded frames delivered and frames confirmed by the receiver over the sampling interval. Bitrate is H.264 payload in decimal Mb/s. Receiver time is the interval from receipt to presentation reported by the receiver. In the local test it is Mac decode time. Neither measurement is glass-to-glass latency. Receiver drops come from the receiver's counter. The chart keeps 60 samples.

The streaming profile targets 40 Mb/s at 1080p/100 Hz, keeps frame reordering disabled and bounds the encoder to two frames in flight. A static desktop can be far below that target because H.264 spends fewer bits on unchanged content. This is intentional: it preserves headroom for simulator scenes while avoiding a growing latency queue.

## Build and verification

Use the macOS 14+ SDK with Swift 5.9 or newer. From the project root:

```sh
swift build -c release
swift test
swift run -c release SimView --self-test
bash scripts/package.sh
```

The output app and ZIP are in `dist/`. The integration check uses Python 3 and FFmpeg on the developer's Mac. They are unnecessary for normal app operation.

```sh
python3 scripts/test_delayed_receiver.py "$(swift build -c release --show-bin-path)/SimView"
```

Release validation covers local encode/decode and the wire format against a simulated receiver that withholds feedback for eleven seconds. Physical validation with DJI Goggles 3 reached **Picture confirmed** at 60 sent / 60 confirmed FPS and 2.6 ms receiver time in the optimized smoke run. A second live reconnect reached 58 sent / 58 confirmed FPS and 2.7 ms receiver time. The measured receiver interval is not glass-to-glass latency. The receiver was already installed on the goggles; SimView handled its USB bridge lifecycle.

## Credits

**Roberto Muñoz · KNPuma** — independent project author. Source and site under the [MIT license](LICENSE). Protocol compatibility reference: [Shramko Goggles Link](https://github.com/AndriiShramko/shramko-goggles-link). DJI Goggles 3 is the name of the intended hardware. This project is independent of DJI.
