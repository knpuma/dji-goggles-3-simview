import SwiftUI
import ScreenCaptureKit
import IOKit
import CoreMedia

enum Phase { case idle, connecting, preparing, awaiting, live, quiet, stopped, failed }
struct Entry: Identifiable {
    let id = UUID(), time = Date()
    let message: Phrase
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
    @Published var mode = Mode.desktop
    @Published var phase = Phase.idle
    @Published var usb = false
    @Published var history: [Reading] = []
    @Published var counts = Counters()
    @Published var entries: [Entry] = []
    @Published var selectionName = Phrase("Pantalla principal", "Main display")
    private var selectedFilter: SCContentFilter?
    private var selector: SelectionObserver?
    func chooseSource() {
        guard !busy else { return }
        let picker = SCContentSharingPicker.shared
        if selector == nil {
            let observer = SelectionObserver { [weak self] filter, failed in
                Task { @MainActor in
                    guard let self, !self.busy else { return }
                    if failed {
                        self.log(Phrase("macOS no pudo abrir el selector de ventanas.", "macOS could not open the window picker."))
                    } else if let filter {
                        self.selectedFilter = filter
                        let label: Phrase
                        switch filter.style {
                        case .window: label = Phrase("Ventana seleccionada","Selected window")
                        case .application: label = Phrase("Aplicación seleccionada","Selected app")
                        default: label = Phrase("Pantalla seleccionada","Selected display")
                        }
                        var title: String?
                        if #available(macOS 15.2, *) {
                            if filter.style == .window { title = filter.includedWindows.first?.title }
                            if filter.style == .application { title = filter.includedApplications.first?.applicationName }
                        }
                        self.selectionName = title.flatMap { $0.isEmpty ? nil : Phrase($0,$0) } ?? label
                        self.log(Phrase("Fuente seleccionada. Puedes iniciar la transmisión.", "Source selected. You can start streaming."))
                    }
                }
            }
            selector = observer; picker.add(observer)
        }
        var config = SCContentSharingPickerConfiguration()
        config.allowedPickerModes = [.singleDisplay,.singleWindow,.singleApplication]
        config.excludedBundleIDs = [Bundle.main.bundleIdentifier ?? "io.github.knpuma.goggles3simview"]
        config.allowsChangingSelectedContent = false
        picker.defaultConfiguration = config; picker.isActive = true; picker.present()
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
    private var generator: Task<Void,Never>?, ticker: Task<Void,Never>?
    private var startTime = 0.0, lastSample = 0.0, lastReceipt = 0.0, awaitingSince = 0.0
    private var prior = Counters()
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
    func log(_ m: Phrase) { detail = m; entries.insert(Entry(message: m), at: 0); entries = Array(entries.prefix(80)) }
    private func tick() {
        usb = gogglesDetected()
        guard busy else { return }
        let t = ProcessInfo.processInfo.systemUptime, values = meter.snapshot()
        elapsed = Int(t-startTime)
        let seconds = t-lastSample
        guard seconds >= 0.1 else { return }
        history.append(Reading(values, since: prior, seconds: seconds))
        history = Array(history.suffix(60)); counts = values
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
        let id = UUID(), selected = mode, rate = 100
        token = id; history = []; counts = Counters(); prior = Counters(); meter = Meter()
        let metrics = meter
        startTime = ProcessInfo.processInfo.systemUptime; lastSample = startTime; elapsed = 0
        phase = .connecting
        log(selected == .local ? Phrase("Preparando prueba local.", "Preparing local test.") : Phrase("Buscando el receptor de vídeo.", "Looking for the video receiver."))
        do {
            var link: Receiver?
            if selected != .local {
                guard testPort != nil || gogglesDetected() else { throw Phrase("Conecta las DJI Goggles 3 al Mac por USB y enciéndelas.", "Connect DJI Goggles 3 to the Mac via USB and power them on.") }
                var candidate: Receiver?
                let deadline = ProcessInfo.processInfo.systemUptime + 16
                while candidate == nil && ProcessInfo.processInfo.systemUptime < deadline {
                    guard token == id else { return }
                    candidate = await Task.detached { try? Receiver(port: testPort ?? 42420, fps: rate, meter: metrics) }.value
                    if candidate == nil { try await Task.sleep(nanoseconds:750_000_000) }
                }
                guard let connected = candidate else { throw Receiver.offline }
                guard token == id else { connected.stop(); return }
                socket = connected; link = connected
                connected.monitor { [weak self] why in Task { @MainActor in self?.fail(why,id) } }
            }
            phase = .preparing
            let local = selected == .local ? LocalDecoder(metrics) : nil
            let video = try Encoder(fps: rate, sink: { data, pts, key, sample in
                if let local { try local.decode(sample, bytes: data.count) }
                else { try link?.frame(data, pts: pts, key: key) }
            }, failure: { [weak self] _ in
                Task { @MainActor in self?.fail(Phrase("El envío de vídeo se ha interrumpido.", "Video delivery was interrupted."),id) }
            })
            encoder = video
            if selected == .desktop {
                log(Phrase("Preparando la fuente seleccionada.", "Preparing the selected source."))
                let filter: SCContentFilter
                if let selectedFilter { filter = selectedFilter } else {
                    guard CGPreflightScreenCaptureAccess() || CGRequestScreenCaptureAccess() else {
                        throw Phrase("Elige la fuente en el selector de macOS o activa Grabación de pantalla para SimView.", "Choose a source in the macOS picker or enable Screen Recording for SimView.")
                    }
                    let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
                    guard token == id else { return }
                    guard let display = content.displays.first(where: { $0.displayID == CGMainDisplayID() }) else {
                        throw Phrase("La pantalla principal no está disponible.", "The main display is unavailable.")
                    }
                    filter = SCContentFilter(display: display, excludingWindows: [])
                }
                let config = SCStreamConfiguration()
                config.width = 1920; config.height = 1080; config.queueDepth = 3
                config.preservesAspectRatio = true; config.scalesToFit = true; config.showsCursor = true
                config.pixelFormat = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
                config.minimumFrameInterval = CMTime(value: 1, timescale: Int32(rate))
                let output = WindowCapture(video) { [weak self] _ in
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
                            try autoreleasepool { video.submit(try pattern(i), pts: CMTime(value: Int64(i), timescale: Int32(rate))) }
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
            fail(error as? Phrase ?? Phrase("No se pudo iniciar el vídeo en este Mac.", "Could not start video on this Mac."), id)
        }
    }
    private func fail(_ why: Phrase, _ id: UUID) { if token == id { finish(why, failed: true) } }
    func finish(_ message: Phrase = Phrase("Sesión finalizada.", "Session ended."), failed: Bool = false) {
        guard busy else { return }
        token = UUID(); generator?.cancel(); generator = nil
        socket?.stop(); socket = nil
        if let capture { Task { try? await capture.stopCapture() } }
        capture = nil; delegate = nil; encoder = nil
        counts = meter.snapshot()
        phase = failed ? .failed : .stopped; log(message)
    }
}
