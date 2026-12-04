import SwiftUI

let ink = Color(red:0.91, green:0.90, blue:0.87)
let paper = Color(red:0.125, green:0.129, blue:0.133)
let phosphor = Color(red:0.73, green:0.77, blue:0.78)
let amber = Color(red:0.93, green:0.68, blue:0.34)
let scope = Color(red:0.063, green:0.070, blue:0.075)
let dial = Font.system(size: 11, weight: .semibold, design: .monospaced)
struct Mark: View {
    var body: some View {
        Canvas { canvas,size in
            let k=min(size.width/100,size.height/72)
            canvas.translateBy(x:(size.width-100*k)/2,y:(size.height-72*k)/2)
            canvas.scaleBy(x:k,y:k)
            canvas.fill(Path(Optics.visor),with:.color(ink))
            canvas.stroke(Path(Optics.lens),with:.color(paper),style:.init(lineWidth:3.5,lineCap:.round))
            canvas.stroke(Path(Optics.radio),with:.color(amber),style:.init(lineWidth:5,lineCap:.round))
        }.accessibilityHidden(true)
    }
}
struct Console: View {
    @ObservedObject var s: Session
    @AppStorage("language") var language = Locale.preferredLanguages.first?.hasPrefix("es") == true ? "es" : "en"
    @State var pane = 0
    @State private var showsGuide = false
    init(s: Session, pane: Int = 0) {
        self.s = s
        _pane = State(initialValue: pane)
    }
    func t(_ es:String, _ en:String) -> String { language == "es" ? es : en }
    var phaseTitle: String {
        switch s.phase {
        case .idle: return t("En espera","Standby")
        case .connecting: return t("Conectando","Connecting")
        case .preparing: return t("Preparando vídeo","Preparing video")
        case .awaiting: return t("Esperando imagen","Awaiting picture")
        case .live: return s.mode == .local ? t("Prueba local activa","Local test running") : t("En directo","Live")
        case .quiet: return t("Esperando señal","Waiting for signal")
        case .failed: return t("Requiere atención","Needs attention")
        case .stopped: return t("Sesión finalizada","Session ended")
        }
    }
    private var headline: Reading? {
        if s.phase == .stopped || s.phase == .failed { return .zero }
        return s.history.last
    }
    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:10) {
                Mark().frame(width:42,height:36)
                Text("SimView").font(.system(size:30, weight:.heavy)).tracking(-1.6)
                Divider().frame(height:20).padding(.horizontal,6)
                Text("DJI GOGGLES 3").font(dial)
                Spacer()
                Button { showsGuide = true } label: {
                    Label(t("Guía de conexión","Setup guide"), systemImage:"questionmark.circle")
                }.buttonStyle(.borderless)
                paneSelector
                Picker(t("Idioma","Language"),selection:$language) {
                    Text("Español").tag("es"); Text("English").tag("en")
                }.labelsHidden().frame(width:92).padding(.leading,8)
            }.padding(.horizontal,26).frame(height:64)
            Divider()
            if pane == 0 { signal } else if pane == 1 { activity } else { credits }
            Divider()
            HStack {
                lamp("visionpro",s.usb,
                     s.usb ? t("Gafas conectadas","Goggles connected") : t("Gafas desconectadas","Goggles disconnected"),
                     t("Presencia de las DJI Goggles 3 en el bus USB del Mac.","DJI Goggles 3 presence on the Mac USB bus."))
                Divider().frame(height:15).padding(.horizontal,6)
                lamp("video",s.pictureConfirmed,
                     s.pictureConfirmed ? t("Imagen confirmada","Picture confirmed") :
                        s.busy && s.mode != .local ? t("Sin confirmar imagen","Awaiting picture") : t("Sin transmisión","Not streaming"),
                     t("Verde cuando el receptor confirma un fotograma reciente de esta sesión.","Green when the receiver acknowledges a recent frame from this session."))
                Spacer()
                Button { pane = 2 } label: {
                    Label(t("Créditos","Credits"), systemImage:"person.2")
                }.buttonStyle(.borderless)
                Text("KNPuma").font(dial)
                Text(" /  0.1.1").font(dial).foregroundStyle(.secondary)
            }.font(.system(size:12)).padding(.horizontal,26).frame(height:37)
        }.background(paper).foregroundStyle(ink).preferredColorScheme(.dark)
        .frame(minWidth:790,minHeight:600).onAppear { s.watch() }
        .sheet(isPresented: $showsGuide) { SetupGuide(language: language) }
    }
    private var paneSelector: some View {
        let names = [t("Señal","Signal"), t("Actividad","Activity")]
        return HStack(spacing:2) {
            ForEach(names.indices, id: \.self) { i in
                let selected = pane == i
                Button { pane = i } label: {
                    HStack(spacing:5) {
                        if selected {
                            Image(systemName:"checkmark")
                                .font(.system(size:10, weight:.heavy)).accessibilityHidden(true)
                        }
                        Text(names[i]).font(.system(size:13, weight:selected ? .bold : .medium))
                    }
                    .frame(width:83, height:28)
                    .foregroundStyle(selected ? scope : ink)
                    .background(selected ? amber : Color.clear, in:RoundedRectangle(cornerRadius:4))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .focusEffectDisabled()
                .accessibilityLabel(names[i])
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(scope, in:RoundedRectangle(cornerRadius:6))
        .overlay {
            RoundedRectangle(cornerRadius:6).strokeBorder(.white.opacity(0.18))
                .allowsHitTesting(false)
        }
    }

    private func lamp(_ symbol:String,_ on:Bool,_ text:String,_ hint:String) -> some View {
        HStack(spacing:6) {
            Image(systemName:symbol).font(.system(size:15))
            Image(systemName:on ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(on ? Color(red:0.36,green:0.83,blue:0.53) : Color(red:0.95,green:0.45,blue:0.42))
            Text(text)
        }.help(hint).accessibilityElement(children:.ignore).accessibilityLabel(text).accessibilityHint(hint)
    }
    private var signal: some View {
        VStack(alignment:.leading,spacing:15) {
            HStack(alignment:.center) {
                VStack(alignment:.leading,spacing:4) {
                    Text(t("Fuente de vídeo","Video source")).font(.caption).foregroundStyle(.secondary)
                    if s.mode == .local {
                        Text(t("Señal de validación local","Local validation signal"))
                    } else {
                        SourceDropdown(session:s,language:language).frame(width:235,height:26)
                    }
                }
                Spacer()
                Button {
                    if s.busy { s.finish() } else { Task { await s.start() } }
                } label: {
                    Label(s.busy ? (starting ? t("Cancelar","Cancel") : t("Detener","Stop")) : t("Transmitir","Start streaming"),
                          systemImage:s.busy ? "stop.fill" : "play.fill")
                    .font(.system(size:14,weight:.bold)).padding(.horizontal,18).frame(height:37)
                    .foregroundStyle(scope).background(amber,in:RoundedRectangle(cornerRadius:4))
                }.buttonStyle(.plain).keyboardShortcut(.return,modifiers:.command)
            }
            VStack(alignment:.leading,spacing:12) {
                HStack {
                    Circle().fill(s.phase == .live || s.phase == .failed ? amber : .gray).frame(width:7,height:7)
                    Text(phaseTitle).font(.system(size:19,weight:.semibold))
                    Spacer()
                    Text(String(format:"%02d:%02d:%02d",s.elapsed/3600,s.elapsed/60%60,s.elapsed%60)).font(.system(size:17,design:.monospaced))
                }
                HStack(spacing:0) {
                    metric(t("FPS ENVIADOS","SENT FPS"),headline?.sent,0,.white)
                    metric(s.mode == .local ? t("FPS DECODIFICADOS","DECODED FPS") : t("FPS EN GAFAS","GOGGLES FPS"),headline?.received,0,phosphor)
                    metric("BITRATE · Mb/s",headline?.mbps,1,amber)
                }
                Trace(history:s.history, idle:t("La gráfica comenzará al iniciar vídeo.","The graph starts with the video signal."))
                    .frame(minHeight:90,maxHeight:.infinity)
                HStack {
                    Text(t("Últimos 60 s","Last 60 s")); Spacer()
                    Text("━  FPS").foregroundStyle(phosphor); Text("┄  Mb/s").foregroundStyle(amber)
                }.font(dial).foregroundStyle(.white.opacity(0.7))
            }.padding(20).foregroundStyle(ink).background(scope,in:RoundedRectangle(cornerRadius:3))
                .overlay(RoundedRectangle(cornerRadius:3).stroke(.white.opacity(0.13),lineWidth:1))
            HStack(spacing:22) {
                pair(t("Formato objetivo","Target format"),"1080p · H.264")
                pair(t("Confirmados","Confirmed"),s.history.isEmpty ? "—" : String(s.counts.received))
                pair(t("Descartados","Dropped"),s.mode == .local || s.history.isEmpty ? "—" : String(s.counts.dropped))
                pair(s.mode == .local ? t("Decodificación","Decode time") : t("Tiempo en receptor","Receiver time"),s.counts.receiverMS.map { number($0,1)+" ms" } ?? "—")
                Spacer()
            }.padding(.vertical,3)
            Divider()
            if starting {
                VStack(alignment:.leading,spacing:8) {
                    HStack(spacing:10) {
                        ProgressView().controlSize(.small)
                        Text(s.detail.string(language))
                        Spacer(); Text("\(s.elapsed) s").font(dial)
                    }
                    HStack(spacing:6) {
                        ForEach(0..<3) { i in
                            VStack(alignment:.leading,spacing:3) {
                                Rectangle().fill(i <= step ? amber : ink.opacity(0.18)).frame(height:3)
                                Text([t("Receptor","Receiver"),t("Vídeo","Video"),t("Primera imagen","First picture")][i]).font(.caption)
                            }
                        }
                    }
                    if s.elapsed >= 8 { Text(s.phase == .awaiting ? t("El vídeo está en marcha. Seguimos esperando la confirmación de imagen.","Video is running. Waiting for the first picture confirmation.") : t("La conexión sigue en curso. Puedes cancelar en cualquier momento.","Connection is still in progress. You can cancel at any time.")).font(.caption) }
                }.accessibilityElement(children:.combine)
            } else { HStack(alignment:.top,spacing:8) {
                Image(systemName:s.phase == .failed ? "exclamationmark.triangle.fill" : "info.circle").foregroundStyle(s.phase == .failed ? amber : ink)
                Text(s.phase == .idle && s.mode == .local ? t("Genera y decodifica vídeo en este Mac.","Generate and decode video on this Mac.") : s.detail.string(language))
                Spacer()
            }.font(.system(size:13)).frame(minHeight:30,alignment:.topLeading) }
        }.padding(.horizontal,26).padding(.vertical,17)
    }
    private var starting:Bool { [.connecting,.preparing,.awaiting].contains(s.phase) }
    private var step:Int { s.phase == .awaiting ? 2 : s.phase == .preparing ? 1 : 0 }
    private func number(_ n:Double,_ digits:Int) -> String {
        n.formatted(.number.locale(Locale(identifier:language)).precision(.fractionLength(digits)))
    }
    private func metric(_ label:String,_ value:Double?,_ digits:Int,_ color:Color) -> some View {
        VStack(alignment:.leading,spacing:0) {
            Text(label).font(dial).foregroundStyle(.white.opacity(0.74))
            Text(value.map { number($0,digits) } ?? "—").font(.system(size:47,weight:.medium,design:.monospaced)).tracking(-3).foregroundStyle(color)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    private func pair(_ caption:String,_ v:String) -> some View {
        VStack(alignment:.leading,spacing:4) { Text(caption).font(.caption).foregroundStyle(.secondary); Text(v).font(.system(size:16,weight:.semibold,design:.monospaced)) }
    }
    private var activity: some View {
        VStack(alignment:.leading,spacing:14) {
            Text(t("Actividad de sesión","Session activity")).font(.title.bold())
            if s.entries.isEmpty { Text(t("Los eventos aparecerán cuando inicies una sesión.","Events appear when you start a session.")) }
            ScrollView {
                VStack(alignment:.leading,spacing:12) {
                    ForEach(s.entries) { e in
                        HStack(alignment:.top,spacing:18) {
                            Text(e.time,style:.time).font(dial); Text(e.message.string(language)); Spacer()
                        }; Divider()
                    }
                }
            }
        }.padding(26).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
    }
    private var credits: some View {
        VStack(alignment:.leading,spacing:16) {
            Mark().frame(width:84,height:55)
            Text("DJI Goggles 3 SimView").font(.largeTitle.bold())
            Text(t("Transmisión del simulador del Mac a tus gafas FPV.","Stream your Mac simulator to your FPV goggles."))
            Divider()
            Text(t("Autor","Author")).font(dial)
            Text("Roberto Muñoz · KNPuma").font(.title2.bold())
            Text(t("Proyecto independiente de código abierto. Licencia MIT.","Independent open-source project. MIT license."))
            Link(t("Código fuente en GitHub","Source code on GitHub"),destination:URL(string:"https://github.com/knpuma/dji-goggles-3-simview")!)
        }.padding(34).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
    }
}

struct Trace: View {
    let history:[Reading]
    let idle:String
    var body: some View {
        Canvas { ctx,s in
            let rect = CGRect(x:31,y:9,width:s.width-68,height:max(1,s.height-21))
            let fpsMax = max(100.0, ceil((history.map(\.received).max() ?? 0)/25)*25)
            let rateMax = max(20.0, ceil((history.map(\.mbps).max() ?? 0)/10)*10)
            for i in 0...4 {
                let f = Double(i)/4, y = rect.maxY-rect.height*f
                var line = Path(); line.move(to:.init(x:rect.minX,y:y)); line.addLine(to:.init(x:rect.maxX,y:y))
                ctx.stroke(line,with:.color(.white.opacity(0.16)),lineWidth:1)
                if i%2 == 0 {
                    ctx.draw(Text(String(Int(fpsMax*f))).font(dial).foregroundColor(phosphor),at:.init(x:rect.minX-5,y:y),anchor:.trailing)
                    ctx.draw(Text(String(Int(rateMax*f))).font(dial).foregroundColor(amber),at:.init(x:rect.maxX+5,y:y),anchor:.leading)
                }
            }
            for i in 0...6 {
                let x=rect.minX+rect.width*CGFloat(i)/6
                var p=Path(); p.move(to:.init(x:x,y:rect.minY)); p.addLine(to:.init(x:x,y:rect.maxY))
                ctx.stroke(p,with:.color(.white.opacity(0.15)),style:StrokeStyle(lineWidth:0.6,dash:[2,4]))
            }
            if history.isEmpty {
                ctx.draw(Text(idle).font(.callout).foregroundColor(.white.opacity(0.8)),at:.init(x:rect.midX,y:rect.midY-13))
            }
            for bitrate in [false,true] {
                var path=Path()
                for (i,p) in history.enumerated() {
                    let v = bitrate ? p.mbps/rateMax : p.received/fpsMax
                    let point=CGPoint(x:rect.minX+rect.width*CGFloat(60-history.count+i)/59,y:rect.maxY-rect.height*v)
                    if i==0 { path.move(to:point) } else { path.addLine(to:point) }
                }
                ctx.stroke(path,with:.color(bitrate ? amber:phosphor),style:StrokeStyle(lineWidth:2,dash:bitrate ? [5,3]:[]))
            }
        }.accessibilityHidden(true)
    }
}
