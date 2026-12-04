# DJI Goggles 3 SimView

Native Mac video sender for FPV simulators. Choose a visible window, running app or display with the macOS sharing picker. SimView captures it with ScreenCaptureKit, encodes H.264 with VideoToolbox and speaks the Eyepiece v1 video protocol to a receiver already available through a local USB connection. English and Spanish are available in the window.

[Website and downloads](https://knpuma.github.io/dji-goggles-3-simview/) · [Releases](https://github.com/knpuma/dji-goggles-3-simview/releases)

![SimView during a local codec test](docs/assets/signal-en.png)

## Try it

1. Download the Apple Silicon preview for macOS 14 or newer, expand the ZIP and open the app. The preview has a local ad-hoc signature and is not Apple-notarized. The source build is available below.
2. Connect powered DJI Goggles 3 and use an independently provisioned Eyepiece v1 receiver with its video endpoint already accessible on the Mac at 127.0.0.1:42420. A stock USB connection alone is insufficient. SimView supplies the sender only. A single sender should use the receiver at a time.
3. Open the simulator. Click the **Video source** control and select its window or app in the system picker. The default source is the entire main display.
4. Click **Start streaming**. Allow screen recording if macOS asks. The system picker follows the macOS language. SimView's language can be changed inside its window.

Connection, video preparation and first-picture confirmation have distinct on-screen states. Cancel during startup or stop during playback. A short silence can also occur on a static desktop.

Two independent status lights stay visible on every tab. The goggles light follows the USB device. The video light turns green after a display report matches a recent frame sent in this session. Old and duplicate reports are ignored. Four seconds without fresh feedback expires the confirmation. The red or green symbol is paired with an explicit text label.

## Measurements

The two FPS values count encoded frames delivered and frames confirmed by the receiver over the sampling interval. Bitrate is H.264 payload in decimal Mb/s. Receiver time is the interval from receipt to presentation reported by the receiver. In the local test it is Mac decode time. Neither measurement is glass-to-glass latency. Receiver drops come from the receiver's counter. The chart keeps 60 samples.

## Uso en español

Elige **Español** en la ventana. Conecta las DJI Goggles 3 con un receptor Eyepiece compatible ya disponible por USB y abre el simulador. Pulsa **Fuente de vídeo**, elige su ventana, aplicación o pantalla y pulsa **Transmitir**. La app muestra la etapa, el tiempo transcurrido y cuándo las gafas confirman imagen. El cable por sí solo no prepara el receptor.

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

Release validation covers local encode/decode and the wire format against a simulated receiver that withholds feedback for eleven seconds. Physical playback from this new sender is pending verification.

## Credits

**Roberto Muñoz · KNPuma** — independent project author. Source and site under the [MIT license](LICENSE). Protocol compatibility reference: [Shramko Goggles Link](https://github.com/AndriiShramko/shramko-goggles-link). DJI Goggles 3 is the name of the intended hardware. This project is independent of DJI.
