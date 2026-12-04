import AppKit
import SwiftUI

let paper = Color(red: 0.13, green: 0.13, blue: 0.14)
let scope = Color(red: 0.09, green: 0.095, blue: 0.10)
let amber = Color(red: 1.0, green: 0.71, blue: 0.0)
let dial = Font.system(size: 11, weight: .medium, design: .monospaced)
let canvasColor = Color(red: 0.957, green: 0.941, blue: 0.916)
let textColor = Color(red: 0.09, green: 0.09, blue: 0.115)
let mutedText = Color(red: 0.31, green: 0.31, blue: 0.34)
let turquoise = Color(red: 0.28, green: 0.91, blue: 0.93)
let gridColor = Color.black.opacity(0.13)
let greenLight = Color(red: 0.21, green: 0.65, blue: 0.18)
let redLight = Color(red: 0.78, green: 0.22, blue: 0.19)

struct Mark: View {
    var body: some View {
        Image(systemName: "visionpro")
            .resizable().scaledToFit().foregroundStyle(amber)
            .accessibilityHidden(true)
    }
}

extension View {
    func consoleCard() -> some View {
        background(canvasColor, in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(gridColor, lineWidth: 0.8))
    }
}

struct Console: View {
    @ObservedObject var s: Session
    @AppStorage("language") var language = Locale.preferredLanguages.first?.hasPrefix("es") == true ? "es" : "en"
    @State var pane = 0
    @State private var showsGuide = false
    @State private var didAutoOpenGuide = false
    @State private var expanded = false
    @State private var period = 300
    @State private var issuesOnly = false
    @State private var apps: [AppSource] = []

    init(s: Session, pane: Int = 0) {
        self.s = s
        _pane = State(initialValue: pane)
    }

    private func t(_ es: String, _ en: String) -> String { language == "es" ? es : en }

    private var stateTitle: String {
        switch s.phase {
        case .idle: return t("Listo", "Ready")
        case .stopped: return t("Detenido", "Stopped")
        case .connecting: return t("Conectando", "Connecting")
        case .preparing: return t("Preparando vídeo", "Preparing video")
        case .awaiting: return t("Esperando imagen", "Awaiting picture")
        case .live: return s.mode == .local ? t("Prueba local", "Local test") : t("En directo", "Live")
        case .quiet: return t("Esperando señal", "Waiting for signal")
        case .failed: return t("Revisar enlace", "Check connection")
        }
    }

    var body: some View {
        GeometryReader { geo in
            let rail = max(124, min(164, geo.size.width * 0.11))
            VStack(spacing: 0) {
                HStack(spacing: 17) {
                    Text("SimView").font(.system(size: 17, weight: .bold))
                    Rectangle().fill(.white.opacity(0.55)).frame(width: 1, height: 17)
                    Text(t("Simuladores FPV en DJI Goggles 3", "FPV Simulator Streaming to DJI Goggles 3"))
                        .font(.system(size: 12)).foregroundStyle(.white.opacity(0.78))
                    Spacer()
                }
                .foregroundStyle(.white).padding(.leading, rail + 16)
                .frame(height: 40).background(Color(white: 0.16))
                HStack(spacing: 0) {
                    sidebar.frame(width: rail)
                    VStack(alignment: .leading, spacing: 0) {
                        heading
                        if pane == 0 { signal }
                        else if pane == 1 { events.padding([.horizontal, .bottom], 18) }
                        else { credits }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(canvasColor, in: RoundedRectangle(cornerRadius: 10))
                    .foregroundStyle(textColor)
                }
            }
            .background(paper)
        }
        .ignoresSafeArea(.container, edges: .top)
        .frame(minWidth: 895, minHeight: 610)
        .preferredColorScheme(.light)
        .onAppear {
            s.watch()
            guard !didAutoOpenGuide,
                  !ProcessInfo.processInfo.arguments.contains("--screenshots"),
                  !ScreenCaptureAccess.isAllowed else { return }
            didAutoOpenGuide = true
            DispatchQueue.main.async { showsGuide = true }
        }
        .task {
            while !Task.isCancelled {
                let visible = AppSource.visible()
                if apps != visible { apps = visible }
                do { try await Task.sleep(for: .seconds(3)) } catch { break }
            }
        }
        .sheet(isPresented: $showsGuide) { SetupGuide(language: language) }
        .onChange(of: s.capturePermissionNeeded) { _, needed in
            guard needed else { return }
            didAutoOpenGuide = true
            showsGuide = true
        }
        .sheet(isPresented: $expanded) {
            VStack(alignment: .trailing, spacing: 10) {
                preview.frame(width: 800, height: 450)
                Button(t("Cerrar", "Close")) { expanded = false }.keyboardShortcut(.cancelAction)
            }.padding(12).background(canvasColor)
        }
    }

    private var heading: some View {
        HStack(spacing: 14) {
            Text([t("Señal", "Signal"), t("Actividad", "Activity"), t("Créditos", "Credits")][pane])
                .font(.system(size: 28, weight: .bold)).tracking(-0.7)
            Rectangle().fill(gridColor).frame(width: 1, height: 22)
            Text([t("Transmite tu simulador del Mac a las DJI Goggles 3", "Stream a simulator from your Mac to DJI Goggles 3"),
                  t("Registro de la sesión", "Session log"), "DJI Goggles 3 SimView"][pane])
                .font(.system(size: 13)).foregroundStyle(mutedText)
        }
        .padding(.horizontal, 22).frame(height: 60)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Mark().frame(width: 50, height: 30)
                Text("SimView").font(.system(size: 23, weight: .bold)).tracking(-0.6)
            }.padding(.leading, 17).padding(.top, 23).padding(.bottom, 29)
            nav(t("Señal", "Signal"), "dot.radiowaves.left.and.right", pane == 0 && !showsGuide) { pane = 0 }
            nav(t("Actividad", "Activity"), "list.bullet", pane == 1 && !showsGuide) { pane = 1 }
            nav(t("Guía", "Guide"), "book", showsGuide) { showsGuide = true }
            Spacer()
            nav(t("Créditos", "Credits"), "person.2", pane == 2 && !showsGuide) { pane = 2 }
            HStack(spacing: 8) {
                Image(systemName: "globe").foregroundStyle(.white.opacity(0.65))
                Menu(language == "es" ? "Español" : "English") {
                    Button("Español") { language = "es" }
                    Button("English") { language = "en" }
                }.menuStyle(.borderlessButton).fixedSize()
            }.font(.system(size: 11)).padding(.leading, 17).padding(.vertical, 11)
            Rectangle().fill(.white.opacity(0.18)).frame(height: 1).padding(.horizontal, 12)
            HStack(spacing: 8) {
                Circle().fill(s.phase == .failed ? redLight : (s.busy && !s.pictureConfirmed ? amber : greenLight)).frame(width: 9, height: 9)
                Text(stateTitle).font(.system(size: 11)).lineLimit(2)
            }.padding(16)
        }
        .foregroundStyle(.white).background(paper).environment(\.colorScheme, .dark)
    }

    private func nav(_ label: String, _ symbol: String, _ selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol).frame(width: 19).foregroundStyle(selected ? amber : .white)
                Text(label).font(.system(size: 14, weight: selected ? .semibold : .regular))
                    .lineLimit(1).minimumScaleFactor(0.90)
                Spacer(minLength: 0)
            }.padding(.horizontal, 10).frame(height: 39)
                .background(selected ? Color(red: 0.34, green: 0.26, blue: 0.10) : .clear, in: RoundedRectangle(cornerRadius: 8))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).focusEffectDisabled().padding(.horizontal, 7).padding(.bottom, 4)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var signal: some View {
        GeometryReader { geo in
            let inset: CGFloat = 16, gap: CGFloat = 11
            let usable = geo.size.width - 2 * inset - gap
            let left = floor(usable * 0.655), right = usable - left
            let videoHeight = left * 9 / 16
            let metricsHeight: CGFloat = 72
            let upperHeight = videoHeight + gap + metricsHeight
            let chartHeight = max(175, geo.size.height - upperHeight - gap - 18)
            ScrollView {
                VStack(alignment: .leading, spacing: gap) {
                    HStack(alignment: .top, spacing: gap) {
                        VStack(spacing: gap) {
                            preview.frame(height: videoHeight)
                            metrics.frame(height: metricsHeight)
                        }.frame(width: left)
                        VStack(spacing: gap) {
                            sources
                            connection.fixedSize(horizontal: false, vertical: true)
                        }.frame(width: right, height: upperHeight)
                    }
                    HStack(spacing: gap) {
                        SignalChart(history: s.history, period: $period, language: language)
                            .frame(width: left)
                        events.frame(width: right)
                    }.frame(height: chartHeight)
                }
                .padding(.horizontal, inset).padding(.bottom, 16)
            }.scrollIndicators(.automatic)
        }
    }

    private var preview: some View {
        FlightMonitor(monitor: s.monitor, language: language, name: s.mode == .local ? t("Patrón local", "Local pattern") : s.selectedApp?.name ?? t("Pantalla principal", "Main display"),
                      waiting: s.busy, expand: { expanded.toggle() }, expanded: expanded)
    }

    private var sources: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(t("Aplicación / Fuente", "App / Source")).font(.system(size: 16, weight: .bold))
                Spacer()
                Menu {
                    Button { s.select(nil) } label: { Label(t("Pantalla principal", "Main display"), systemImage: "display") }
                    ForEach(apps) { app in
                        Button { s.select(app) } label: {
                            if let icon = app.app.icon {
                                Label { Text(app.name) } icon: { Image(nsImage: icon) }
                            } else { Text(app.name) }
                        }
                    }
                } label: { Image(systemName: "chevron.down") }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                .accessibilityLabel(t("Elegir fuente", "Choose source")).disabled(s.busy)
            }
            ScrollViewReader { reader in
                ScrollView {
                    VStack(spacing: 0) {
                        source(nil).id(pid_t(0))
                        ForEach(apps) { app in source(app).id(app.id) }
                    }
                }
                .onChange(of: s.selectedApp?.id) { _, id in reader.scrollTo(id ?? 0) }
            }
            .frame(maxHeight: .infinity)
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(gridColor, lineWidth: 0.8))
            .disabled(s.busy)
            Button {
                if s.busy { s.finish() } else { Task { await s.start() } }
            } label: {
                Label(s.busy ? t("Detener", "Stop streaming") : t("Transmitir", "Start streaming"), systemImage: s.busy ? "stop.fill" : "play.fill")
                    .font(.system(size: 16, weight: .bold)).frame(maxWidth: .infinity, minHeight: 37)
                    .background(amber, in: RoundedRectangle(cornerRadius: 7))
            }.buttonStyle(.plain).focusEffectDisabled().keyboardShortcut(.return, modifiers: .command)
        }.padding(12).consoleCard()
    }

    private func source(_ app: AppSource?) -> some View {
        let selected = s.selectedApp?.id == app?.id
        return Button { s.select(app) } label: {
            HStack(spacing: 10) {
                if let icon = app?.app.icon { Image(nsImage: icon).resizable().scaledToFit().frame(width: 22, height: 20) }
                else { Image(systemName: "display").frame(width: 22) }
                Text(app?.name ?? t("Pantalla principal", "Main display")).lineLimit(1)
                Spacer()
                if selected { Image(systemName: "checkmark").fontWeight(.bold) }
            }
            .padding(.horizontal, 12).frame(height: 33)
            .background(selected ? amber.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 6))
            .overlay(alignment: .bottom) { if !selected { Divider() } }
            .overlay { if selected { RoundedRectangle(cornerRadius: 6).strokeBorder(amber, lineWidth: 1.2) } }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).focusEffectDisabled().accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var connection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(t("Conexión", "Connection")).font(.system(size: 16, weight: .bold))
                Spacer()
                Text("DJI Goggles 3").font(.caption).foregroundStyle(mutedText)
            }
            HStack(spacing: 8) {
                indicator(s.usb, t("Conectado", "Connected"), symbol: "visionpro")
                indicator(s.pictureConfirmed, t("Transmitiendo", "Streaming"), symbol: "video")
            }
            if s.busy && !s.pictureConfirmed || s.phase == .failed {
                Text(s.detail.string(language) + (s.busy ? " · \(s.elapsed) s" : ""))
                    .font(.system(size: 11)).foregroundStyle(mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }.padding(12).consoleCard()
    }

    private func indicator(_ active: Bool, _ label: String, symbol: String) -> some View {
        let color = active ? greenLight : redLight
        return VStack(spacing: 5) {
            Image(systemName: symbol).font(.system(size: 24, weight: .medium))
                .frame(height: 27)
            Text(label).font(.system(size: 12, weight: .semibold)).lineLimit(1)
        }
        .foregroundStyle(textColor)
        .frame(maxWidth: .infinity, minHeight: 65)
        .background(color.opacity(0.055), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(color.opacity(0.28)))
        .overlay(alignment: .topTrailing) {
            Image(systemName: active ? "checkmark.circle.fill" : "xmark.circle.fill")
                .font(.system(size: 13)).symbolRenderingMode(.palette)
                .foregroundStyle(.white, color).padding(5)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(active ? t("Sí", "Yes") : t("No", "No"))
    }

    private var metrics: some View {
        let value = s.busy ? s.history.last ?? .zero : .zero
        return HStack(spacing: 0) {
            metric(t("FPS enviados", "Sent FPS"), value.sent, "FPS")
            rule
            metric(s.mode == .local ? t("FPS locales", "Local FPS") : t("FPS en gafas", "Goggles FPS"), value.received, "FPS")
            rule
            metric("Bitrate", value.mbps, "Mbps")
            rule
            metric(t("Tiempo en receptor", "Receiver time"), s.busy ? s.counts.receiverMS : 0, "ms")
        }.padding(.vertical, 12).background(Color(white: 0.175), in: RoundedRectangle(cornerRadius: 7))
    }

    private var rule: some View { Rectangle().fill(.white.opacity(0.34)).frame(width: 1) }

    private func metric(_ label: String, _ value: Double?, _ unit: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.system(size: 11, weight: .semibold)).lineLimit(1)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value.map { $0.formatted(.number.locale(Locale(identifier: language)).precision(.fractionLength(1))) } ?? "—")
                    .font(.system(size: 27, weight: .bold)).monospacedDigit().foregroundStyle(turquoise)
                Text(unit).font(.system(size: 10))
            }.lineLimit(1).minimumScaleFactor(0.75)
        }.foregroundStyle(.white).padding(.horizontal, 10).frame(maxWidth: .infinity, alignment: .leading)
    }

    private var events: some View {
        let rows = issuesOnly ? s.entries.filter { $0.attention } : s.entries
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "list.bullet").foregroundStyle(amber)
                Text(t("Actividad", "Activity")).font(.system(size: 16, weight: .bold))
                Spacer()
                Menu(issuesOnly ? t("Avisos", "Alerts") : t("Todos", "All events")) {
                    Button(t("Todos los eventos", "All events")) { issuesOnly = false }
                    Button(t("Solo avisos", "Alerts only")) { issuesOnly = true }
                }.menuStyle(.borderlessButton).fixedSize().font(.system(size: 11))
            }
            Divider()
            if rows.isEmpty {
                Text(issuesOnly ? t("Sin avisos", "No alerts") : t("Sin eventos de sesión", "No session events"))
                    .font(.system(size: 12)).foregroundStyle(mutedText).padding(.vertical, 7)
            }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(rows) { entry in
                        HStack(alignment: .firstTextBaseline, spacing: 7) {
                            Image(systemName: entry.attention ? "exclamationmark.circle.fill" : "info.circle")
                                .foregroundStyle(entry.attention ? redLight : mutedText)
                            Text(entry.time.formatted(date: .omitted, time: .standard)).monospacedDigit()
                                .font(.system(size: 10)).foregroundStyle(mutedText)
                            Text(entry.message.string(language)).font(.system(size: 12))
                        }.padding(.vertical, 7)
                        Divider()
                    }
                }
            }
        }.padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).consoleCard()
    }

    private var credits: some View {
        VStack(alignment: .leading, spacing: 8) {
            Mark().frame(width: 64, height: 40)
            Text("Roberto Muñoz").font(.system(size: 25, weight: .bold))
            Text("KNPuma").font(.headline)
            Text(t("Proyecto independiente de código abierto con licencia MIT.", "Independent open-source project under the MIT license."))
            Link(t("Código fuente en GitHub", "Source code on GitHub"), destination: URL(string: "https://github.com/knpuma/dji-goggles-3-simview")!)
            if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String {
                Text("SimView \(version)").font(.caption).foregroundStyle(mutedText)
            }
        }.padding(22).frame(maxWidth: .infinity, alignment: .leading).consoleCard().padding(.horizontal, 16)
    }
}
