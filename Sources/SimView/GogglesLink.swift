import Darwin
import Foundation
import SimViewUSB

struct GogglesBridge: Sendable {
    let adb: String
    let serial: String?
    let port: UInt16
}

enum GogglesLinkError: Error {
    case adbMissing
    case gogglesNotReady
    case usbActivationFailed(String)
    case bridgeUnavailable
    case receiverPayloadMissing
    case receiverInstallFailed(String)
}

struct ADBCommandResult: Sendable {
    let status: Int32
    let output: String
}

enum GogglesLink {
    static let port: UInt16 = 42420

    static func prepare() async throws -> GogglesBridge {
        try await Task.detached(priority: .userInitiated) {
            guard let adb = findADB() else { throw GogglesLinkError.adbMissing }
            _ = run(adb, ["start-server"])

            if let device = findGoggles(adb: adb) {
                let target = ["-s", device.serial]
                if isBridgeListening(adb: adb, target: target) {
                    _ = run(adb, target + ["forward", "tcp:\(port)", "tcp:\(port)"])
                    return GogglesBridge(adb: adb, serial: device.serial, port: port)
                }
                if try startInstalledReceiver(adb: adb, target: target) {
                    _ = run(adb, target + ["forward", "tcp:\(port)", "tcp:\(port)"])
                    return GogglesBridge(adb: adb, serial: device.serial, port: port)
                }
            }

            if localPortIsOpen(port) {
                return GogglesBridge(adb: adb, serial: nil, port: port)
            }

            // Stock Goggles 3 do not expose ADB until the temporary service mode
            // is requested over their control USB interface. This is intentionally
            // implemented in SimViewUSB, not by launching the reference app or a
            // helper process. The goggles reboot only their USB personality; no
            // persistent firmware setting is written by this call.
            if findGoggles(adb: adb) == nil {
                var message = [CChar](repeating: 0, count: 512)
                let result = message.withUnsafeMutableBufferPointer { buffer in
                    simview_usb_enable_service_mode(buffer.baseAddress, buffer.count)
                }
                guard result == 0 else {
                    let detail = message.withUnsafeBufferPointer { buffer in
                        buffer.baseAddress.map { String(cString: $0) } ?? "USB activation failed"
                    }
                    throw GogglesLinkError.usbActivationFailed(detail)
                }

                let deadline = ProcessInfo.processInfo.systemUptime + 18
                while ProcessInfo.processInfo.systemUptime < deadline {
                    if let device = findGoggles(adb: adb) {
                        let target = ["-s", device.serial]
                        if isBridgeListening(adb: adb, target: target) {
                            _ = run(adb, target + ["forward", "tcp:\(port)", "tcp:\(port)"])
                            return GogglesBridge(adb: adb, serial: device.serial, port: port)
                        }
                        if try startInstalledReceiver(adb: adb, target: target) {
                            _ = run(adb, target + ["forward", "tcp:\(port)", "tcp:\(port)"])
                            return GogglesBridge(adb: adb, serial: device.serial, port: port)
                        }
                    }
                    if localPortIsOpen(port) {
                        return GogglesBridge(adb: adb, serial: nil, port: port)
                    }
                    usleep(250_000)
                }
            }

            throw GogglesLinkError.bridgeUnavailable
        }.value
    }

    static func startKeepAlive(_ bridge: GogglesBridge) -> Task<Void, Never> {
        Task.detached(priority: .utility) {
            guard let serial = bridge.serial else { return }
            while !Task.isCancelled {
                _ = run(bridge.adb, ["-s", serial, "shell", "touch", "/data/local/tmp/natartos_watchdog.alive"])
                try? await Task.sleep(nanoseconds: 5_000_000_000)
            }
        }
    }

    static func close(_ bridge: GogglesBridge?) {
        guard let bridge, let serial = bridge.serial else { return }
        let target = ["-s", serial]
        // Ask the receiver's safety watchdog to restore dji_glasses and SELinux
        // before removing the ADB forward. This is the same lifecycle boundary
        // as a normal goggles disconnect, rather than leaving the injected UI up.
        _ = run(bridge.adb, target + ["shell", "touch", "/data/local/tmp/natartos_watchdog.stop"])
        for _ in 0..<20 {
            let state = run(bridge.adb, target + ["shell", "cat", "/data/local/tmp/natartos_watchdog.state"])
                .output.trimmingCharacters(in: .whitespacesAndNewlines)
            if state.isEmpty || state == "done" || state == "blocked" { break }
            usleep(250_000)
        }
        // The watchdog normally starts the stock UI again. If it reported done
        // while the service was still coming back, give init one bounded retry
        // before removing the forward; otherwise the next session can inherit a
        // half-restored goggles process.
        _ = run(bridge.adb, target + ["shell", "if [ -z \"$(pidof dji_glasses 2>/dev/null)\" ]; then start dji_glasses 2>/dev/null || true; fi"])
        for _ in 0..<16 {
            let process = run(bridge.adb, target + ["shell", "pidof", "dji_glasses"]).output
            if !process.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { break }
            usleep(250_000)
        }
        // A full reboot is the final ownership boundary for the temporary
        // service mode. Some Goggles firmware builds reject remote reboot
        // even for the root ADB shell, so never make the next connection wait
        // for a reboot that did not happen. Try both native entry points and
        // observe the transport for a short bounded window.
        let propertyReboot = run(bridge.adb, target + ["shell", "setprop", "sys.powerctl", "reboot"])
        let commandReboot = run(bridge.adb, target + ["shell", "reboot"])
        let rebootRequested = propertyReboot.status == 0 || commandReboot.status == 0 ||
            propertyReboot.output.localizedCaseInsensitiveContains("success") ||
            commandReboot.output.localizedCaseInsensitiveContains("success")
        if rebootRequested {
            for _ in 0..<12 {
                // A successful reboot normally drops ADB before the new USB
                // personality appears. If this firmware keeps ADB alive, the
                // loop still ends after three seconds and cleanup remains
                // non-blocking.
                let state = run(bridge.adb, ["get-state"])
                if state.status != 0 { break }
                usleep(250_000)
            }
        }
        _ = run(bridge.adb, target + ["forward", "--remove", "tcp:\(bridge.port)"])
    }

    static func userMessage(_ error: Error, _ language: String) -> String {
        let isSpanish = language == "es"
        if let linkError = error as? GogglesLinkError {
            switch linkError {
            case .adbMissing:
                return isSpanish
                    ? "Falta el componente USB de SimView. Vuelve a descargar la aplicación completa."
                    : "SimView's USB component is missing. Download the complete application again."
            case .gogglesNotReady:
                return isSpanish
                    ? "Las gafas aún no están disponibles en modo USB."
                    : "The goggles are not available in USB mode yet."
            case .usbActivationFailed(let detail):
                return isSpanish
                    ? "No se pudo activar el modo USB de las gafas. \(detail)"
                    : "The goggles' USB service mode could not be activated. \(detail)"
            case .bridgeUnavailable:
                return isSpanish
                    ? "El modo USB está disponible, pero el receptor de vídeo no está instalado o activo en las gafas."
                    : "USB mode is available, but the video receiver is not installed or active on the goggles."
            case .receiverPayloadMissing:
                return isSpanish
                    ? "Faltan los archivos del receptor dentro de SimView. Vuelve a descargar la aplicación completa."
                    : "SimView's receiver payload is missing. Download the complete application again."
            case .receiverInstallFailed(let detail):
                return isSpanish
                    ? "No se pudo instalar el receptor en las gafas. \(detail)"
                    : "The receiver could not be installed on the goggles. \(detail)"
            }
        }
        return isSpanish
            ? "No se pudo preparar el enlace USB."
            : "The USB link could not be prepared."
    }

    private static func findADB() -> String? {
        // The release packager copies PlatformTools into the app's main
        // Resources directory. Do not touch Bundle.module here: Swift's
        // generated accessor traps when the standalone .app has no package
        // resource bundle, which used to close SimView as soon as streaming
        // was started.
        let bundled = Bundle.main.url(forResource: "adb", withExtension: nil, subdirectory: "PlatformTools")
            .map { [$0.path] } ?? []
        let candidates = bundled + ["/opt/homebrew/bin/adb", "/usr/local/bin/adb", "/usr/bin/adb"]
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    private static func findGoggles(adb: String) -> (serial: String, description: String)? {
        let result = run(adb, ["devices", "-l"])
        guard result.status == 0 else { return nil }
        for line in result.output.split(whereSeparator: \.isNewline).dropFirst() {
            let parts = line.split(whereSeparator: \.isWhitespace).map(String.init)
            guard parts.count >= 2, parts[1] == "device" else { continue }
            let identity = parts.dropFirst(2).joined(separator: " ").lowercased()
            guard identity.contains("e3t_zv902") || identity.contains("goggles3") else { continue }
            return (parts[0], identity)
        }
        return nil
    }

    private static func isBridgeListening(adb: String, target: [String]) -> Bool {
        let result = run(adb, target + ["shell", "cat", "/proc/net/tcp"])
        guard result.status == 0 else { return false }
        // A recently closed client leaves a TIME_WAIT row whose *remote* port
        // is A5B4. Only state 0A with A5B4 as the local port is a listener.
        return result.output.split(whereSeparator: \.isNewline).contains { line in
            let columns = line.split(whereSeparator: \.isWhitespace)
            guard columns.count > 3 else { return false }
            return columns[1].uppercased().hasSuffix(":A5B4") && columns[3] == "0A"
        }
    }

    private struct ReceiverPayloadFile {
        let name: String
        let remote: String
        let expectedSHA256: String
    }

    // The Mac-side installer is original SimView code. These are the separately
    // licensed goggles-side receiver artifacts, kept as a versioned payload so
    // a clean download can provision a stock Goggles 3 without another app.
    private static let receiverPayload: [ReceiverPayloadFile] = [
        .init(name: "natartos_loader.so", remote: "/vendor/natartos/natartos_loader.so", expectedSHA256: "fd27b876a6f72faf1ab587605d53f3ca7e1ea6077d26f7a891b4692dc55ac03a"),
        .init(name: "hook_overlay.so", remote: "/vendor/natartos/mods/hook_overlay.so", expectedSHA256: "f7694142bd48a8bf3153cefcecdf2ca4b087cd1c30e1675ca3923101ea09d247"),
        .init(name: "hook_menu.so", remote: "/vendor/natartos/mods/hook_menu.so", expectedSHA256: "f16e997d0623298c5a1d36cf95e25f95a38e1f559beab2c97c6bbf4bdd4c452c"),
        .init(name: "mod_zuim_eyepiece.so", remote: "/vendor/natartos/mods/mod_zuim_eyepiece.so", expectedSHA256: "9597d47b2c69fa561877a1964a46d0638a449efbca530dc9263267c4268865ea"),
        .init(name: "eyepiece_bridge", remote: "/vendor/natartos/apps/eyepiece/eyepiece_bridge", expectedSHA256: "1f2dc24341766e5a0ab935bacf0047f7492e431990dbff61c34e21e69b17cce2"),
        .init(name: "inject.sh", remote: "/vendor/natartos/inject.sh", expectedSHA256: "c7f9fbf8ffed428d87336cb307773c1d54c72eb568c4193bc1d60d46efeb30f5"),
        .init(name: "natartos_watchdog.sh", remote: "/data/local/tmp/natartos_watchdog.sh", expectedSHA256: "1f66bc6a0ac3d9603ad931ccd70a0398a143ca087ee8e1f9a9927fe913bdaff0")
    ]

    private static func receiverPayloadRoot() -> URL? {
        // ReceiverPayload is copied into the main app bundle by
        // scripts/package.sh. Keep this lookup non-fatal for standalone
        // packages and development builds.
        Bundle.main.url(forResource: "ReceiverPayload", withExtension: nil)
    }

    private static func localPayloadURL(_ file: ReceiverPayloadFile) throws -> URL {
        guard let root = receiverPayloadRoot() else { throw GogglesLinkError.receiverPayloadMissing }
        let url = root.appendingPathComponent(file.name)
        guard FileManager.default.isReadableFile(atPath: url.path) else { throw GogglesLinkError.receiverPayloadMissing }
        return url
    }

    private static func remoteSHA256(adb: String, target: [String], path: String) -> String {
        let result = run(adb, target + ["shell", "sha256sum", path])
        guard result.status == 0 else { return "" }
        return result.output.split(whereSeparator: \.isWhitespace).first.map(String.init) ?? ""
    }

    private static func pushVerified(_ file: ReceiverPayloadFile, adb: String, target: [String]) throws {
        let local = try localPayloadURL(file)
        let temporary = "\(file.remote).simview-tmp"
        _ = run(adb, target + ["shell", "rm", "-f", temporary])
        let pushed = run(adb, target + ["push", local.path, temporary])
        guard pushed.status == 0 else {
            throw GogglesLinkError.receiverInstallFailed("No se pudo copiar \(file.name) por USB.")
        }
        guard remoteSHA256(adb: adb, target: target, path: temporary) == file.expectedSHA256 else {
            _ = run(adb, target + ["shell", "rm", "-f", temporary])
            throw GogglesLinkError.receiverInstallFailed("La verificación de \(file.name) no coincide.")
        }
        let moved = run(adb, target + ["shell", "mv", "-f", temporary, file.remote])
        guard moved.status == 0 else {
            _ = run(adb, target + ["shell", "rm", "-f", temporary])
            throw GogglesLinkError.receiverInstallFailed("No se pudo activar \(file.name) en las gafas.")
        }
    }

    private static func receiverPayloadInstalled(adb: String, target: [String]) -> Bool {
        guard receiverPayload.allSatisfy({ remoteSHA256(adb: adb, target: target, path: $0.remote) == $0.expectedSHA256 }) else {
            return false
        }
        let modules = run(adb, target + ["shell", "for m in hook_overlay.so hook_menu.so mod_zuim_eyepiece.so; do [ -f /vendor/natartos/enabled/$m ] || exit 1; done"])
        return modules.status == 0
    }

    private static func installReceiverPayload(adb: String, target: [String]) throws {
        guard receiverPayloadRoot() != nil else { throw GogglesLinkError.receiverPayloadMissing }
        let remount = run(adb, target + ["shell", "mount -o remount,rw /vendor"])
        guard remount.status == 0 else { throw GogglesLinkError.receiverInstallFailed("/vendor no acepta escritura en este firmware.") }
        defer { _ = run(adb, target + ["shell", "mount -o remount,ro /vendor"]) }
        let setup = run(adb, target + ["shell", "mkdir -p /vendor/natartos /vendor/natartos/mods /vendor/natartos/enabled /vendor/natartos/apps/eyepiece /data/local/tmp"])
        guard setup.status == 0 else { throw GogglesLinkError.receiverInstallFailed("No se pudieron preparar las carpetas del receptor.") }
        for file in receiverPayload where file.remote.hasPrefix("/vendor/") {
            try pushVerified(file, adb: adb, target: target)
        }
        let permissions = run(adb, target + ["shell", "chmod 644 /vendor/natartos/natartos_loader.so /vendor/natartos/mods/*.so; chmod 755 /vendor/natartos/apps/eyepiece/eyepiece_bridge /vendor/natartos/inject.sh; for m in hook_overlay.so hook_menu.so mod_zuim_eyepiece.so; do touch /vendor/natartos/enabled/$m; done; sync"])
        guard permissions.status == 0 else { throw GogglesLinkError.receiverInstallFailed("No se pudieron activar los módulos del receptor.") }
    }

    private static func startWatchdog(adb: String, target: [String]) -> Bool {
        let launch = "rm -f /data/local/tmp/natartos_watchdog.stop /data/local/tmp/natartos_watchdog.state /data/local/tmp/natartos_watchdog.alive /data/local/tmp/natartos_watchdog.pid; chmod 755 /data/local/tmp/natartos_watchdog.sh; setsid sh /data/local/tmp/natartos_watchdog.sh </dev/null >/dev/null 2>&1 &"
        _ = run(adb, target + ["shell", launch])
        for _ in 0..<20 {
            let state = run(adb, target + ["shell", "cat", "/data/local/tmp/natartos_watchdog.state"])
                .output.trimmingCharacters(in: .whitespacesAndNewlines)
            if state == "watching" { return true }
            usleep(250_000)
        }
        return false
    }

    /// Installs the separately licensed goggles-side payload on first use, then
    /// starts the installed receiver. The sender and this installer are original
    /// SimView code; the payload remains identified by its own notices.
    private static func startInstalledReceiver(adb: String, target: [String]) throws -> Bool {
        guard receiverPayloadRoot() != nil else { throw GogglesLinkError.receiverPayloadMissing }
        let installed = receiverPayloadInstalled(adb: adb, target: target)

        // A stop request can leave the old safety watchdog in its final few
        // ticks. Never start a second watchdog over it: the receiver will
        // correctly protect the goggles by stopping both sessions.
        _ = run(adb, target + ["shell", "touch /data/local/tmp/natartos_watchdog.stop 2>/dev/null || true"])
        for _ in 0..<60 {
            let state = run(adb, target + ["shell", "cat", "/data/local/tmp/natartos_watchdog.state"])
                .output.trimmingCharacters(in: .whitespacesAndNewlines)
            if state.isEmpty || state == "done" || state == "blocked" { break }
            let old = run(adb, target + ["shell", "for P in $(pidof sh 2>/dev/null); do [ \"$P\" = \"$$\" ] && continue; case \"$(cat /proc/$P/cmdline 2>/dev/null)\" in *natartos_watchdog.sh*) echo alive;; esac; done"])
            if old.output.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { break }
            usleep(250_000)
        }
        let oldStillRunning = run(adb, target + ["shell", "for P in $(pidof sh 2>/dev/null); do [ \"$P\" = \"$$\" ] && continue; case \"$(cat /proc/$P/cmdline 2>/dev/null)\" in *natartos_watchdog.sh*) echo alive;; esac; done"])
        guard oldStillRunning.output.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        if remoteSHA256(adb: adb, target: target, path: "/data/local/tmp/natartos_watchdog.sh") != receiverPayload.last(where: { $0.name == "natartos_watchdog.sh" })?.expectedSHA256 {
            guard let watchdog = receiverPayload.last(where: { $0.name == "natartos_watchdog.sh" }) else { throw GogglesLinkError.receiverPayloadMissing }
            try pushVerified(watchdog, adb: adb, target: target)
        }
        guard enableReceiverSecurity(adb: adb, target: target) else { return false }
        guard startWatchdog(adb: adb, target: target) else {
            abortInstalledReceiver(adb: adb, target: target)
            throw GogglesLinkError.receiverInstallFailed("El watchdog de seguridad no pudo arrancar.")
        }
        if !installed {
            do {
                try installReceiverPayload(adb: adb, target: target)
            } catch {
                abortInstalledReceiver(adb: adb, target: target)
                throw error
            }
        }

        // Start the already-installed loader directly. The vendor helper has
        // fixed five-second sleeps intended for a manual recovery workflow;
        // they are unnecessary here because SimView has already stopped the
        // old watchdog and owns the bounded readiness checks below.
        let bootstrap = """
        rm -f /data/local/tmp/fb_stop /data/local/tmp/fb_override; \
        busybox pkill -9 eyepiece_bridge 2>/dev/null; \
        stop dji_glasses 2>/dev/null; \
        for P in $(pidof dji_glasses 2>/dev/null); do kill -9 "$P" 2>/dev/null; done; \
        for I in 1 2 3 4 5 6 7 8 9 10; do [ -z "$(pidof dji_glasses 2>/dev/null)" ] && break; busybox usleep 200000; done; \
        rm -f /data/local/tmp/fb_shared; \
        P=/vendor/natartos/natartos_loader.so; \
        for SO in /vendor/natartos/mods/*.so; do S=${SO##*/}; [ -f /vendor/natartos/enabled/"$S" ] && P="$P:$SO"; done; \
        export LD_PRELOAD="$P"; \
        setsid /system/bin/dji_glasses -g -f </dev/null >/dev/null 2>&1 &
        """
        _ = run(adb, target + ["shell", bootstrap])

        // The injected stock UI has to restart before the bridge can attach.
        // Keep this wait bounded so a partial/old install becomes a useful
        // connection error instead of leaving the UI spinning indefinitely.
        var loaderReady = false
        for _ in 0..<24 {
            let state = run(adb, target + ["shell", "for P in $(pidof dji_glasses); do case \"$(cat /proc/$P/environ 2>/dev/null)\" in *LD_PRELOAD=*natartos_loader.so*) echo loader=ready;; esac; done"])
            if state.status == 0, state.output.contains("loader=ready") {
                loaderReady = true
                break
            }
            usleep(500_000)
        }
        guard loaderReady else {
            abortInstalledReceiver(adb: adb, target: target)
            return false
        }

        let launch = "rm -f /data/local/tmp/eyepiece.lock /data/local/tmp/eyepiece.log; setsid sh -c 'exec /vendor/natartos/apps/eyepiece/eyepiece_bridge -l /data/local/tmp/eyepiece.log' </dev/null >/dev/null 2>&1 &"
        _ = run(adb, target + ["shell", launch])
        for _ in 0..<12 {
            if isBridgeListening(adb: adb, target: target) { return true }
            usleep(500_000)
        }
        abortInstalledReceiver(adb: adb, target: target)
        return false
    }

    /// Abort a partial receiver start before the outer prepare loop retries.
    /// Without this boundary an unsuccessful loader start leaves a live
    /// watchdog and the next attempt races that old session.
    private static func abortInstalledReceiver(adb: String, target: [String]) {
        _ = run(adb, target + ["shell", "touch /data/local/tmp/natartos_watchdog.stop 2>/dev/null || true"])
        _ = run(adb, target + ["shell", "busybox pkill -9 eyepiece_bridge 2>/dev/null || true"])
        for _ in 0..<60 {
            let state = run(adb, target + ["shell", "cat", "/data/local/tmp/natartos_watchdog.state"])
                .output.trimmingCharacters(in: .whitespacesAndNewlines)
            if state.isEmpty || state == "done" || state == "blocked" { break }
            usleep(250_000)
        }
        _ = run(adb, target + ["shell", "if [ -z \"$(pidof dji_glasses 2>/dev/null)\" ]; then start dji_glasses 2>/dev/null || true; fi"])
    }

    /// The installed receiver needs the goggles' temporary service-mode
    /// privilege to be usable. The development firmware used by this device
    /// exposes the SELinux enforcing byte at this address; a complete reboot
    /// in close() always clears it again. Unknown device products fail closed.
    private static func enableReceiverSecurity(adb: String, target: [String]) -> Bool {
        // The firmware string is returned by the DUML identity exchange, not
        // by Android getprop on this model. Gate the write by the exact device
        // product instead of looking for a property that stock Android omits.
        let product = run(adb, target + ["shell", "getprop", "ro.product.device"])
            .output.trimmingCharacters(in: .whitespacesAndNewlines)
        guard product == "e3t_zv902" else { return false }
        let address = "0x17E6889"
        let before = run(adb, target + ["shell", "busybox", "devmem", address, "8"])
        let isPermissive = before.output.localizedCaseInsensitiveContains("0x00")
        let isEnforcing = before.output.localizedCaseInsensitiveContains("0x01")
        guard isPermissive || isEnforcing else { return false }

        // The watchdog restores the one-byte change only when this exact,
        // validated record exists. Write it before switching state so a
        // failed launch cannot leave the device without an ownership record.
        let restore = "printf '0x17E6888 0x17E6889 0x01000000\\n' > /data/local/tmp/natartos_watchdog.restore"
        guard run(adb, target + ["shell", restore]).status == 0 else { return false }
        if isPermissive { return true }
        _ = run(adb, target + ["shell", "busybox", "devmem", address, "8", "0x00"])
        for _ in 0..<24 {
            let after = run(adb, target + ["shell", "busybox", "devmem", address, "8"])
            if after.status == 0, after.output.localizedCaseInsensitiveContains("0x00") { return true }
            usleep(500_000)
        }
        _ = run(adb, target + ["shell", "rm", "-f", "/data/local/tmp/natartos_watchdog.restore"])
        return false
    }

    private static func localPortIsOpen(_ port: UInt16) -> Bool {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return false }
        defer { Darwin.close(fd) }

        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = port.bigEndian
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        return withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) == 0
            }
        }
    }

    private static func run(_ executable: String, _ arguments: [String]) -> ADBCommandResult {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.standardOutput = output
        process.standardError = output
        do {
            try process.run()
            process.waitUntilExit()
            let data = output.fileHandleForReading.readDataToEndOfFile()
            return ADBCommandResult(status: process.terminationStatus,
                                    output: String(decoding: data, as: UTF8.self))
        } catch {
            return ADBCommandResult(status: -1, output: error.localizedDescription)
        }
    }
}
