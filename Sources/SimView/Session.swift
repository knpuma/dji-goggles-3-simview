import AppKit
import SwiftUI
import ScreenCaptureKit
import IOKit
import CoreMedia

enum Phase { case idle, connecting, preparing, awaiting, live, quiet, stopped, failed }
struct Entry: Identifiable {
    let id = UUID(), time = Date()
    let message: Phrase
    let attention: Bool
}

@MainActor final class MonitorImage: ObservableObject {
    @Published var frame: CGImage?
}

func gogglesDetected() -> Bool {
    var iterator: io_iterator_t = 0
    guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOUSBHostDevice"), &iterator) == KERN_SUCCESS else { return false }
    defer { IOObjectRelease(iterator) }
    while true {
        let item = IOIteratorNext(iterator)
        if item == 0 { return false }
        defer { IOObjectRelease(item) }
        let name = IORegistryEntryCreateCFProperty(item, "USB Product Name" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? String ?? ""
        let vid = IORegistryEntryCreateCFProperty(item, "idVendor" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? NSNumber
        let model = name.lowercased().replacingOccurrences(of:" ",with:"")
        if vid?.intValue == 0x2ca3 && (model.contains("goggles3") || model.contains("zv902")) { return true }
    }
}

@MainActor final class Session: ObservableObject {
    let monitor = MonitorImage()
    @Published var mode = Mode.desktop
    @Published var phase = Phase.idle
    @Published var usb = false
    @Published var capturePermissionNeeded = false
    @Published var history: [Reading] = []
    @Published var counts = Counters()
    @Published var entries: [Entry] = []
    @Published private(set) var selectedApp: AppSource?
    func select(_ source: AppSource?) {
        guard !busy, selectedApp != source else { return }
        selectedApp = source
        let label = source.map { Phrase("Fuente seleccionada: " + $0.name, "Selected source: " + $0.name) }
        log(label ?? Phrase("Pantalla principal seleccionada.", "Main display selected."))
    }
    @Published var elapsed = 0
    @Published var detail = Phrase("Selecciona una fuente para comenzar.", "Select a source to begin.")
    var busy: Bool { [.connecting,.preparing,.awaiting,.live,.quiet].contains(phase) }
    var pictureConfirmed: Bool {
        guard phase == .live, mode != .local, let when = counts.confirmedAt else { return false }
        return ProcessInfo.processInfo.systemUptime-when < 4
    }
    private var token = UUID(), meter = Meter()
    private var socket: Receiver?, encoder: Encoder?, capture: SCStream?, delegate: WindowCapture?
    private var systemPicker: SystemCapturePicker?
    private var bridge: GogglesBridge?, bridgeKeepAlive: Task<Void, Never>?, cleanup: Task<Void, Never>?
    private var generator: Task<Void,Never>?, ticker: Task<Void,Never>?
    private var startTime = 0.0, lastSample = 0.0, lastReceipt = 0.0, awaitingSince = 0.0
    private var prior = Counters(), graphTailTicks = 0
    func watch() {
        guard ticker == nil else { return }
        usb = gogglesDetected()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                self?.tick()
            }
        }
    }
    func log(_ m: Phrase) {
        detail = m
        entries.insert(Entry(message: m, attention: phase == .failed || phase == .quiet), at: 0)
        entries = Array(entries.prefix(80))
    }
    private func tick() {
        usb = gogglesDetected()
        guard busy else {
            // Keep the telemetry panel alive after Stop: the last measured values
            // decay over a few ticks instead of making the graph disappear.
            guard (phase == .stopped || phase == .failed), !history.isEmpty else { return }
            let previous = history.last ?? .zero
            let factor = max(0, 1.0 - Double(graphTailTicks + 1) / 5.0)
            history.append(Reading(sent: previous.sent * factor,
                                   received: previous.received * factor,
                                   mbps: previous.mbps * factor))
            history = Array(history.suffix(300))
            graphTailTicks += 1
            return
        }
        let t = ProcessInfo.processInfo.systemUptime, values = meter.snapshot()
        elapsed = Int(t-startTime)
        let seconds = t-lastSample
        guard seconds >= 0.1 else { return }
        history.append(Reading(values, since: prior, seconds: seconds))
        history = Array(history.suffix(300)); counts = values
        if values.received > prior.received {
            lastReceipt = values.confirmedAt ?? t
            if phase != .live {
                phase = .live
                log(mode == .local ? Phrase("El Mac está decodificando el patrón.", "The Mac is decoding the pattern.") :
                    Phrase("El receptor confirma imagen.", "The receiver confirms picture."))
            }
        } else if phase == .live && t-lastReceipt > 4 {
            phase = .quiet
            log(Phrase("Esperando nuevos fotogramas.", "Waiting for new frames."))
        } else if phase == .awaiting && t-awaitingSince > 18 {
            finish(Phrase("El receptor no ha confirmado imagen. Comprueba el enlace y vuelve a iniciar.", "No picture confirmation. Check the link and start again."), failed: true)
            return
        }
        lastSample = t; prior = values
    }
    func start(testPort: UInt16? = nil) async {
        guard !busy else { return }
        if let cleanup {
            await cleanup.value
            self.cleanup = nil
        }
        let id = UUID(), selected = mode
        // A simulator/video window is normally 60 Hz. Capture at that cadence
        // so ScreenCaptureKit and VideoToolbox do not manufacture a 100 Hz
        // schedule only to discard duplicate source pictures. The goggles
        // receiver still negotiates its native 100 Hz display timing below.
        let captureRate = selected == .desktop ? 60 : 100
        let receiverRate = 100
        token = id; history = []; counts = Counters(); prior = Counters(); graphTailTicks = 0; meter = Meter()
        capturePermissionNeeded = false
        let metrics = meter
        startTime = ProcessInfo.processInfo.systemUptime; lastSample = startTime; elapsed = 0
        phase = .connecting
        log(selected == .local ? Phrase("Preparando prueba local.", "Preparing local test.") : Phrase("Conectando con el puente USB. Instalando el receptor si hace falta.", "Connecting to the USB bridge. Installing the receiver if needed."))
        do {
            var link: Receiver?
            if selected != .local {
                guard testPort != nil || gogglesDetected() else { throw Phrase("Conecta las DJI Goggles 3 al Mac por USB y enciéndelas.", "Connect DJI Goggles 3 to the Mac via USB and power them on.") }
                if testPort == nil {
                    detail = Phrase("Conectando con el puente USB.", "Connecting to the USB bridge.")
                    bridge = try await GogglesLink.prepare()
                    bridgeKeepAlive = GogglesLink.startKeepAlive(bridge!)
                    guard token == id else { return }
                }
                var candidate: Receiver?
                let deadline = ProcessInfo.processInfo.systemUptime + 16
                while candidate == nil && ProcessInfo.processInfo.systemUptime < deadline {
                    guard token == id else { return }
                    candidate = await Task.detached { try? Receiver(port: testPort ?? GogglesLink.port, fps: receiverRate, meter: metrics) }.value
                    if candidate == nil { try await Task.sleep(nanoseconds:750_000_000) }
                }
                guard let connected = candidate else { throw Receiver.offline }
                guard token == id else { connected.stop(); return }
                socket = connected; link = connected
                connected.monitor { [weak self] why in Task { @MainActor in self?.fail(why,id) } }
            }
            phase = .preparing
            let local = selected == .local ? LocalDecoder(metrics) : nil
            let video = try Encoder(fps: captureRate, sink: { data, pts, key, sample in
                if let local { try local.decode(sample, bytes: data.count) }
                else { try link?.frame(data, pts: pts, key: key) }
            }, failure: { [weak self] _ in
                Task { @MainActor in self?.fail(Phrase("El envío de vídeo se ha interrumpido.", "Video delivery was interrupted."),id) }
            })
            encoder = video
            let monitorFrames = MonitorFrames { [weak self] frame in
                Task { @MainActor in
                    guard let self, self.token == id else { return }
                    self.monitor.frame = frame
                }
            }
            if selected == .desktop {
                log(Phrase("Preparando la fuente seleccionada.", "Preparing the selected source."))
                let filter: SCContentFilter
                if !ScreenCaptureAccess.isAllowed {
                    if #available(macOS 14.0, *) {
                        log(Phrase("Elige la ventana del simulador en el selector de macOS.", "Choose the simulator window in the macOS picker."))
                        let picker = SystemCapturePicker()
                        systemPicker = picker
                        defer { systemPicker = nil }
                        filter = try await picker.choose()
                    } else {
                        capturePermissionNeeded = true
                        _ = ScreenCaptureAccess.requestAndOpenSettings()
                        throw Phrase("Activa el interruptor de DJI Goggles 3 SimView en Grabación de pantalla y vuelve a la app.", "Turn on DJI Goggles 3 SimView in Screen Recording and return to the app.")
                    }
                } else {
                    capturePermissionNeeded = false
                    let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
                    guard token == id else { return }
                    if let selectedApp {
                        filter = try selectedApp.captureFilter(in:content)
                    } else {
                        guard let display = content.displays.first(where: { $0.displayID == CGMainDisplayID() }) else {
                            throw Phrase("La pantalla principal no está disponible.", "The main display is unavailable.")
                        }
                        filter = SCContentFilter(display: display, excludingWindows: [])
                    }
                }
                let config = SCStreamConfiguration()
                config.width = 1920; config.height = 1080; config.queueDepth = 3
                config.preservesAspectRatio = true; config.scalesToFit = true; config.showsCursor = true
                config.pixelFormat = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
                config.minimumFrameInterval = CMTime(value: 1, timescale: Int32(captureRate))
                let output = WindowCapture(video, monitor: monitorFrames) { [weak self] _ in
                    Task { @MainActor in self?.fail(Phrase("macOS ha detenido la captura.", "macOS stopped screen capture."),id) }
                }
                let stream = SCStream(filter: filter, configuration: config, delegate: output)
                try stream.addStreamOutput(output, type: .screen, sampleHandlerQueue: DispatchQueue(label: "visor.capture"))
                delegate = output; capture = stream
                try await stream.startCapture()
                guard token == id else { try? await stream.stopCapture(); return }
            } else {
                generator = Task.detached(priority: .userInitiated) { [weak self] in
                    var i = 0
                    let clock = ContinuousClock(), start = ContinuousClock.now
                    while !Task.isCancelled {
                        do {
                            try autoreleasepool {
                                let frame = try pattern(i)
                                video.submit(frame, pts: CMTime(value: Int64(i), timescale: Int32(captureRate)))
                                monitorFrames.offer(frame)
                            }
                            i += 1
                            try await clock.sleep(until: max(clock.now, start.advanced(by: .milliseconds(i*10))))
                        } catch {
                            if !Task.isCancelled { await self?.fail(Phrase("Falló el generador de vídeo.", "The video generator failed."),id) }
                            return
                        }
                    }
                }
            }
            phase = .awaiting; awaitingSince = ProcessInfo.processInfo.systemUptime
            log(Phrase("Esperando el primer fotograma confirmado.", "Waiting for the first confirmed frame."))
        } catch {
            let message = error as? Phrase ?? Phrase(GogglesLink.userMessage(error, "es"), GogglesLink.userMessage(error, "en"))
            fail(message, id)
        }
    }
    private func fail(_ why: Phrase, _ id: UUID) { if token == id { finish(why, failed: true) } }
    func finish(_ message: Phrase = Phrase("Sesión finalizada.", "Session ended."), failed: Bool = false) {
        guard busy else { return }
        token = UUID(); monitor.frame = nil; generator?.cancel(); generator = nil
        socket?.stop(); socket = nil
        bridgeKeepAlive?.cancel(); bridgeKeepAlive = nil
        let closingBridge = bridge; bridge = nil
        if let capture { Task { try? await capture.stopCapture() } }
        capture = nil; delegate = nil; encoder = nil
        counts = meter.snapshot()
        graphTailTicks = 0
        phase = failed ? .failed : .stopped; log(message)
        if let closingBridge {
            cleanup = Task.detached(priority: .utility) {
                GogglesLink.close(closingBridge)
            }
        }
    }
}
