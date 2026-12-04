import AppKit
import CoreGraphics
import SwiftUI

struct SetupGuide: View {
    let language: String
    @Environment(\.dismiss) private var dismiss
    @State private var captureAllowed = ScreenCaptureAccess.isAllowed

    private let green = Color(red: 0.12, green: 0.46, blue: 0.18)
    private let red = redLight

    private func t(_ es: String, _ en: String) -> String {
        language == "es" ? es : en
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(t("Preparar una transmisión", "Prepare a stream"))
                        .font(.system(size: 19, weight: .semibold))
                    Text(t("Sigue estos pasos en orden. SimView te avisará cuando el receptor haya confirmado la primera imagen.",
                           "Follow these steps in order. SimView will tell you when the receiver confirms the first picture."))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    step(number: "1",
                         title: t("Conecta las DJI Goggles 3", "Connect the DJI Goggles 3"),
                         text: t("Enciende las gafas y conéctalas directamente al Mac con un cable USB de datos. Déjalas desbloqueadas y despiertas durante la conexión.",
                                 "Power on the goggles and connect them directly to the Mac with a USB data cable. Keep them unlocked and awake while connecting."),
                         detail: t("En el panel Conexión, «Conectado» se pone verde cuando el Mac detecta las gafas.",
                                   "In the Connection panel, “Connected” turns green when the Mac detects the goggles."))

                    step(number: "2",
                         title: t("Instala el receptor automáticamente", "Install the receiver automatically"),
                         text: t("La primera vez, SimView instala automáticamente el receptor compatible en las gafas y después lo inicia al pulsar Transmitir. Las siguientes sesiones reutilizan la instalación verificada.",
                                 "The first time, SimView automatically installs the compatible receiver on the goggles and starts it when you click Start streaming. Later sessions reuse the verified installation."),
                         detail: t("La app incluye el puente USB y verifica los hashes antes de reutilizar los archivos. El receptor de las gafas conserva sus avisos y licencia AGPL-3.0.",
                                   "The app includes the USB bridge and verifies hashes before reusing the files. The goggles receiver keeps its own AGPL-3.0 notices and license."))

                    step(number: "3",
                         title: t("Autoriza la captura de pantalla", "Allow screen capture"),
                         text: t("Pulsa «Abrir permisos» para abrir directamente Grabación de pantalla. Si aparece «DJI Goggles 3 SimView», activa su interruptor y vuelve a la app.",
                                 "Click “Open permissions” to open Screen Recording directly. If “DJI Goggles 3 SimView” is listed, turn on its switch and return to the app."),
                         detail: t("No necesitas Terminal ni una contraseña del llavero. Si la fila aún no aparece, cierra esta guía y pulsa «Transmitir»: macOS mostrará su selector oficial para elegir la ventana del simulador. macOS no permite que una app active su propio interruptor.",
                                   "No Terminal or keychain password is needed. If the row is not listed yet, close this guide and click “Start streaming”: macOS will show its official picker so you can choose the simulator window. macOS does not allow an app to turn on its own switch."))

                    step(number: "4",
                         title: t("Elige la fuente y transmite", "Choose a source and stream"),
                         text: t("Abre el simulador, selecciónalo en Aplicación / Fuente y pulsa Transmitir. «Transmitiendo» se pone verde cuando las gafas confirman que reciben vídeo.",
                                 "Open the simulator, select it under App / Source, and click Start streaming. “Streaming” turns green when the goggles confirm they are receiving video."),
                         detail: t("La primera imagen puede tardar unos segundos. No pulses Transmitir varias veces mientras aparece «Esperando imagen».",
                                   "The first picture can take a few seconds. Do not press Start streaming repeatedly while “Awaiting picture” is shown."))

                    permissionCard
                    receiverCard
                }
                .padding(24)
            }
            Divider()
            HStack {
                Text(t("USB · receptor Eyepiece v1 · 127.0.0.1:42420", "USB · Eyepiece v1 receiver · 127.0.0.1:42420"))
                    .font(dial)
                    .foregroundStyle(.secondary)
                Spacer()
                Button(t("Cerrar", "Close")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 24)
            .frame(height: 52)
        }
        .frame(width: 620, height: 680)
        .background(canvasColor)
        .foregroundStyle(textColor)
        .preferredColorScheme(.light)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            captureAllowed = ScreenCaptureAccess.isAllowed
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            Mark().frame(width: 54, height: 42)
            VStack(alignment: .leading, spacing: 3) {
                Text(t("Guía de conexión", "Setup guide"))
                    .font(.system(size: 24, weight: .bold))
                Text("DJI GOGGLES 3  /  SIMVIEW")
                    .font(dial)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            HStack(spacing: 7) {
                Image(systemName: captureAllowed ? "checkmark.circle.fill" : "xmark.circle.fill")
                Text(captureAllowed ? t("Listo para capturar", "Capture ready") : t("Falta permiso", "Permission needed"))
                    .font(.system(size: 12, weight: .semibold))
            }
            .foregroundStyle(captureAllowed ? green : red)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background((captureAllowed ? green : red).opacity(0.12), in: Capsule())
            .overlay(Capsule().stroke((captureAllowed ? green : red).opacity(0.35), lineWidth: 1))
        }
        .padding(.horizontal, 24)
        .frame(height: 78)
    }

    private func step(number: String, title: String, text: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Text(number)
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .foregroundStyle(scope)
                .frame(width: 28, height: 28)
                .background(amber, in: Circle())
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.system(size: 14, weight: .semibold))
                Text(text)
                    .font(.system(size: 13))
                    .foregroundStyle(textColor)
                    .fixedSize(horizontal: false, vertical: true)
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.32), in: RoundedRectangle(cornerRadius: 5))
        .overlay(RoundedRectangle(cornerRadius: 5).stroke(gridColor, lineWidth: 1))
    }

    private var permissionCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: captureAllowed ? "checkmark.circle.fill" : "xmark.circle.fill")
                .font(.system(size: 20))
                .foregroundStyle(captureAllowed ? green : red)
            VStack(alignment: .leading, spacing: 5) {
                Text(captureAllowed ? t("Captura autorizada", "Capture allowed") : t("Captura sin autorizar", "Capture permission needed"))
                    .font(.system(size: 14, weight: .semibold))
                Text(captureAllowed
                     ? t("Puedes seleccionar una ventana o aplicación y empezar la transmisión.",
                         "You can select a window or app and start streaming.")
                     : t("Activa el interruptor si la app aparece en el panel de macOS. Si no aparece, pulsa «Transmitir» y el selector oficial te permitirá elegir la ventana.",
                         "Turn on the switch if the app appears in the macOS panel. If it does not, click “Start streaming” and the official picker will let you choose the window."))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Button {
                requestCapturePermission()
            } label: {
                Label(t("Abrir permisos", "Open permissions"), systemImage: "lock.open.rotation")
            }
            .buttonStyle(.borderedProminent)
            .tint(amber)
            .foregroundStyle(textColor)
        }
        .padding(15)
        .background(.white.opacity(0.32), in: RoundedRectangle(cornerRadius: 5))
        .overlay(RoundedRectangle(cornerRadius: 5).stroke((captureAllowed ? green : red).opacity(0.38), lineWidth: 1))
    }

    private func requestCapturePermission() {
        guard !captureAllowed else {
            refreshCapturePermission()
            return
        }

        _ = ScreenCaptureAccess.requestAndOpenSettings()
        refreshCapturePermission()
    }

    private func refreshCapturePermission() {
        captureAllowed = ScreenCaptureAccess.isAllowed
    }

    private var receiverCard: some View {
        VStack(alignment: .leading, spacing: 7) {
            Label(t("Si no aparece la imagen", "If no picture appears"), systemImage: "wrench.and.screwdriver")
                .font(.system(size: 14, weight: .semibold))
            Text(t("Comprueba que las gafas siguen encendidas, vuelve a conectar el USB y pulsa Transmitir una sola vez. SimView muestra la instalación, el arranque y la confirmación de imagen. Si el firmware no permite escribir /vendor, la app lo indicará y detendrá el arranque.",
                   "Make sure the goggles are still on, reconnect USB, and click Start streaming once. SimView shows installation, startup and picture confirmation. If the firmware refuses /vendor writes, the app reports it and stops startup."))
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.32), in: RoundedRectangle(cornerRadius: 5))
        .overlay(RoundedRectangle(cornerRadius: 5).stroke(gridColor, lineWidth: 1))
    }
}
