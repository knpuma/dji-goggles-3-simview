import SwiftUI

let ink = Color(red:0.91, green:0.89, blue:0.83)
let paper = Color(red:0.105, green:0.115, blue:0.120)
let phosphor = Color(red:0.49, green:0.78, blue:0.81)
let amber = Color(red:0.95, green:0.70, blue:0.28)
let scope = Color(red:0.045, green:0.058, blue:0.066)
let bone = Color(red:0.78, green:0.75, blue:0.67)
let signalGreen = Color(red:0.38, green:0.84, blue:0.55)
let signalRed = Color(red:0.95, green:0.42, blue:0.38)
let warningCoral = Color(red:0.95, green:0.50, blue:0.40)
let dial = Font.system(size:11, weight:.semibold, design:.monospaced)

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
        _pane = State(initialValue:pane)
    }

    func t(_ es:String,_ en:String) -> String { language == "es" ? es : en }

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

    private var phaseColor: Color {
        if s.phase == .failed { return warningCoral }
        if s.pictureConfirmed { return signalGreen }
        if s.busy { return amber }
        return bone
    }

    private var starting:Bool { [.connecting,.preparing,.awaiting].contains(s.phase) }
    private var step:Int { s.phase == .awaiting ? 2 : s.phase == .preparing ? 1 : 0 }

    var body: some View {
        VStack(spacing:0) {
            header
            Divider()
            if pane == 0 { signal } else if pane == 1 { activity } else { credits }
            Divider()
            footer
        }
        .background(paper)
        .foregroundStyle(ink)
        .preferredColorScheme(.dark)
        .frame(minWidth:980,minHeight:680)
        .onAppear { s.watch() }
        .sheet(isPresented:$showsGuide) { SetupGuide(language:language) }
    }

    private var header: some View {
        HStack(spacing:12) {
            Mark().frame(width:38,height:31)
            VStack(alignment:.leading,spacing:1) {
                Text("SimView").font(.system(size:24,weight:.heavy)).tracking(-1.1)
                Text("DJI GOGGLES 3  /  SIMULATOR LINK").font(dial).foregroundStyle(bone.opacity(0.72))
            }
            Spacer()
            topStatus("USB",on:s.usb,icon:"cable.connector",hint:t("Gafas detectadas por USB","Goggles detected over USB"))
            topStatus("VIDEO",on:s.pictureConfirmed,icon:"waveform.path.ecg",hint:t("Imagen confirmada por el receptor","Picture confirmed by receiver"))
            Button { showsGuide = true } label: {
                Label(t("Guía","Guide"),systemImage:"questionmark.circle")
                    .font(.system(size:12,weight:.semibold))
            }
            .buttonStyle(.plain)
            .foregroundStyle(ink)
            .padding(.horizontal,9)
            .frame(height:28)
            .background(scope,in:RoundedRectangle(cornerRadius:4))
            .overlay(RoundedRectangle(cornerRadius:4).stroke(.white.opacity(0.15),lineWidth:1))
            paneSelector
            Picker(t("Idioma","Language"),selection:$language) {
                Text("ES").tag("es")
                Text("EN").tag("en")
            }
            .labelsHidden()
            .frame(width:55)
        }
        .padding(.horizontal,24)
        .frame(height:68)
    }

    private var footer: some View {
        HStack(spacing:13) {
            lamp("visionpro",s.usb,
                 s.usb ? t("Gafas conectadas","Goggles connected") : t("Gafas desconectadas","Goggles disconnected"),
                 t("Presencia de las DJI Goggles 3 en el bus USB del Mac.","DJI Goggles 3 presence on the Mac USB bus."))
            Divider().frame(height:15)
            lamp("video",s.pictureConfirmed,
                 s.pictureConfirmed ? t("Imagen confirmada","Picture confirmed") :
                    s.busy && s.mode != .local ? t("Esperando confirmación","Awaiting confirmation") : t("Sin transmisión","Not streaming"),
                 t("Verde cuando el receptor confirma un fotograma reciente de esta sesión.","Green when the receiver acknowledges a recent frame from this session."))
            Spacer()
            Button { pane = 2 } label: {
                Label(t("Créditos","Credits"),systemImage:"person.2")
                    .font(.system(size:12,weight:.medium))
            }
            .buttonStyle(.plain)
            .foregroundStyle(ink.opacity(0.84))
            Text("KNPuma").font(dial).foregroundStyle(bone)
            Text(" /  0.1.1").font(dial).foregroundStyle(.secondary)
        }
        .font(.system(size:12))
        .padding(.horizontal,24)
        .frame(height:39)
    }

    private func topStatus(_ label:String,on:Bool,icon:String,hint:String) -> some View {
        HStack(spacing:5) {
            Image(systemName:icon).font(.system(size:11,weight:.medium))
            Circle().fill(on ? signalGreen : signalRed).frame(width:6,height:6)
            Text(label).font(dial)
        }
        .foregroundStyle(on ? ink : bone.opacity(0.72))
        .help(hint)
        .accessibilityElement(children:.ignore)
        .accessibilityLabel(label + (on ? " · " + t("activo","active") : " · " + t("inactivo","inactive")))
    }

    private var paneSelector: some View {
        let names = [t("Señal","Signal"),t("Actividad","Activity")]
        return HStack(spacing:12) {
            ForEach(names.indices,id:\.self) { i in
                let selected = pane == i
                Button { pane = i } label: {
                    VStack(spacing:5) {
                        Text(names[i]).font(.system(size:12,weight:selected ? .bold : .medium))
                        Rectangle().fill(selected ? amber : Color.clear).frame(width:34,height:2)
                    }
                    .frame(minWidth:58,minHeight:30)
                    .foregroundStyle(selected ? ink : bone.opacity(0.78))
                }
                .buttonStyle(.plain)
                .focusEffectDisabled()
                .accessibilityLabel(names[i])
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(.horizontal,2)
    }

    private func lamp(_ symbol:String,_ on:Bool,_ text:String,_ hint:String) -> some View {
        HStack(spacing:6) {
            Image(systemName:symbol).font(.system(size:14))
            Image(systemName:on ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(on ? signalGreen : signalRed)
            Text(text)
        }
        .help(hint)
        .accessibilityElement(children:.ignore)
        .accessibilityLabel(text)
        .accessibilityHint(hint)
    }

    private var signal: some View {
        VStack(alignment:.leading,spacing:16) {
            HStack(alignment:.top) {
                VStack(alignment:.leading,spacing:4) {
                    Text(t("SEÑAL / CONTROL","SIGNAL / CONTROL")).font(dial).foregroundStyle(amber)
                    Text(t("Lleva tu simulador a las gafas.","Bring your simulator to the goggles."))
                        .font(.system(size:18,weight:.semibold))
                }
                Spacer()
                Text(String(format:"%02d:%02d:%02d",s.elapsed/3600,s.elapsed/60%60,s.elapsed%60))
                    .font(.system(size:18,weight:.medium,design:.monospaced)).foregroundStyle(bone)
            }
            HStack(alignment:.top,spacing:16) {
                signalBoard
                controlRail
            }
            if starting { progressStrip } else { eventStrip }
        }
        .padding(.horizontal,24)
        .padding(.vertical,18)
    }

    private var signalBoard: some View {
        VStack(alignment:.leading,spacing:13) {
            HStack(spacing:8) {
                Circle().fill(phaseColor).frame(width:8,height:8)
                Text(phaseTitle).font(.system(size:17,weight:.semibold))
                Spacer()
                Text(s.mode == .local ? "LOCAL" : "H.264 / 1080p")
                    .font(dial).foregroundStyle(bone.opacity(0.75))
            }
            HStack(spacing:0) {
                metric(t("FPS ENVIADOS","SENT FPS"),headline?.sent,0,ink)
                metric(s.mode == .local ? t("FPS DECODIFICADOS","DECODED FPS") : t("FPS EN GAFAS","GOGGLES FPS"),headline?.received,0,phosphor)
                metric("BITRATE · Mb/s",headline?.mbps,1,amber)
            }
            Trace(history:s.history,idle:t("La gráfica comenzará al iniciar vídeo.","The graph starts with the video signal."))
                .frame(minHeight:170,maxHeight:.infinity)
            HStack {
                Text(t("ÚLTIMOS 60 S","LAST 60 S")).foregroundStyle(bone.opacity(0.72))
                Spacer()
                Text("━  FPS").foregroundStyle(phosphor)
                Text("┄  Mb/s").foregroundStyle(amber)
            }.font(dial)
            HStack(spacing:20) {
                pair(t("Confirmados","Confirmed"),s.history.isEmpty ? "—" : String(s.counts.received))
                pair(t("Descartados","Dropped"),s.mode == .local || s.history.isEmpty ? "—" : String(s.counts.dropped))
                pair(s.mode == .local ? t("Decodificación","Decode time") : t("Tiempo en receptor","Receiver time"),s.counts.receiverMS.map { number($0,1)+" ms" } ?? "—")
                Spacer()
            }
        }
        .padding(18)
        .frame(maxWidth:.infinity,minHeight:365,maxHeight:.infinity,alignment:.topLeading)
        .background(scope,in:RoundedRectangle(cornerRadius:6))
        .overlay(RoundedRectangle(cornerRadius:6).stroke(.white.opacity(0.13),lineWidth:1))
    }

    private var controlRail: some View {
        VStack(alignment:.leading,spacing:15) {
            Text(t("FUENTE DE VÍDEO","VIDEO SOURCE")).font(dial).foregroundStyle(amber)
            HStack(spacing:9) {
                Image(systemName:s.selectedApp == nil ? "display" : "app.fill")
                    .font(.system(size:16)).foregroundStyle(phosphor)
                VStack(alignment:.leading,spacing:2) {
                    Text(s.selectedApp?.name ?? t("Pantalla principal","Main display"))
                        .font(.system(size:14,weight:.semibold)).lineLimit(1)
                    Text(t("Ventana visible","Visible window")).font(.caption).foregroundStyle(.secondary)
                }
            }
            if s.mode == .local {
                Text(t("Señal de validación local","Local validation signal"))
                    .font(.system(size:13)).foregroundStyle(.secondary)
            } else {
                SourceDropdown(session:s,language:language)
                    .frame(maxWidth:.infinity,minHeight:29,maxHeight:29)
                    .background(paper,in:RoundedRectangle(cornerRadius:4))
            }
            Divider().overlay(.white.opacity(0.12))
            connectionPath
            Spacer(minLength:8)
            Button {
                if s.busy { s.finish() } else { Task { await s.start() } }
            } label: {
                HStack(spacing:8) {
                    Image(systemName:s.busy ? "stop.fill" : "play.fill")
                    Text(s.busy ? (starting ? t("Cancelar","Cancel") : t("Detener","Stop")) : t("Transmitir","Start streaming"))
                }
                .font(.system(size:14,weight:.bold))
                .frame(maxWidth:.infinity,minHeight:40,maxHeight:40)
                .foregroundStyle(scope)
                .background(amber,in:RoundedRectangle(cornerRadius:5))
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.return,modifiers:.command)
        }
        .padding(17)
        .frame(width:245)
        .frame(minHeight:365,maxHeight:.infinity,alignment:.topLeading)
        .background(bone.opacity(0.08),in:RoundedRectangle(cornerRadius:6))
        .overlay(RoundedRectangle(cornerRadius:6).stroke(bone.opacity(0.16),lineWidth:1))
    }

    private var connectionPath: some View {
        VStack(alignment:.leading,spacing:10) {
            Text(t("RUTA DE CONEXIÓN","CONNECTION PATH")).font(dial).foregroundStyle(bone.opacity(0.68))
            HStack(spacing:0) {
                pathNode(icon:"desktopcomputer",title:"Mac",active:true)
                Rectangle().fill(s.usb ? signalGreen : bone.opacity(0.22)).frame(height:1)
                pathNode(icon:"cable.connector",title:"USB",active:s.usb)
                Rectangle().fill(s.pictureConfirmed ? signalGreen : bone.opacity(0.22)).frame(height:1)
                pathNode(icon:"visionpro",title:t("Gafas","Goggles"),active:s.pictureConfirmed)
            }
            HStack(spacing:6) {
                Circle().fill(phaseColor).frame(width:6,height:6)
                Text(s.detail.string(language)).font(.system(size:11)).foregroundStyle(.secondary).lineLimit(2)
            }
        }
    }

    private func pathNode(icon:String,title:String,active:Bool) -> some View {
        VStack(spacing:5) {
            Image(systemName:icon).font(.system(size:14,weight:.medium))
                .foregroundStyle(active ? signalGreen : bone.opacity(0.55))
            Text(title).font(.system(size:10,weight:.medium)).foregroundStyle(bone.opacity(0.82))
        }
        .frame(width:52)
        .accessibilityElement(children:.combine)
        .accessibilityLabel(title + (active ? " · " + t("activo","active") : " · " + t("inactivo","inactive")))
    }

    private var progressStrip: some View {
        VStack(alignment:.leading,spacing:8) {
            HStack(spacing:10) {
                ProgressView().controlSize(.small).tint(amber)
                Text(s.detail.string(language)).font(.system(size:13))
                Spacer()
                Text("\(s.elapsed) s").font(dial).foregroundStyle(bone)
            }
            HStack(spacing:5) {
                ForEach(0..<3) { i in
                    VStack(alignment:.leading,spacing:3) {
                        Rectangle().fill(i <= step ? amber : bone.opacity(0.18)).frame(height:3)
                        Text([t("Receptor","Receiver"),t("Vídeo","Video"),t("Primera imagen","First picture")][i]).font(.caption)
                    }
                }
            }
        }
        .padding(.top,2)
        .accessibilityElement(children:.combine)
    }

    private var eventStrip: some View {
        HStack(alignment:.top,spacing:9) {
            Image(systemName:s.phase == .failed ? "exclamationmark.triangle.fill" : "info.circle")
                .foregroundStyle(s.phase == .failed ? warningCoral : phosphor)
            Text(s.phase == .idle && s.mode == .local ? t("Genera y decodifica vídeo en este Mac.","Generate and decode the pattern on this Mac.") : s.detail.string(language))
                .font(.system(size:13)).foregroundStyle(ink.opacity(0.86))
            Spacer()
        }
        .frame(minHeight:30,alignment:.topLeading)
    }

    private func number(_ n:Double,_ digits:Int) -> String {
        n.formatted(.number.locale(Locale(identifier:language)).precision(.fractionLength(digits)))
    }

    private func metric(_ label:String,_ value:Double?,_ digits:Int,_ color:Color) -> some View {
        VStack(alignment:.leading,spacing:0) {
            Text(label).font(dial).foregroundStyle(bone.opacity(0.76))
            Text(value.map { number($0,digits) } ?? "—")
                .font(.system(size:42,weight:.medium,design:.monospaced))
                .tracking(-2)
                .foregroundStyle(color)
        }
        .frame(maxWidth:.infinity,alignment:.leading)
    }

    private func pair(_ caption:String,_ value:String) -> some View {
        VStack(alignment:.leading,spacing:4) {
            Text(caption).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.system(size:15,weight:.semibold,design:.monospaced))
        }
    }

    private var activity: some View {
        VStack(alignment:.leading,spacing:16) {
            HStack(alignment:.firstTextBaseline) {
                VStack(alignment:.leading,spacing:4) {
                    Text(t("ACTIVIDAD","ACTIVITY")).font(dial).foregroundStyle(amber)
                    Text(t("Registro de la sesión","Session log")).font(.system(size:22,weight:.semibold))
                }
                Spacer()
                Text("\(s.entries.count) " + t("eventos","events")).font(dial).foregroundStyle(bone)
            }
            ScrollView {
                LazyVStack(alignment:.leading,spacing:0) {
                    if s.entries.isEmpty {
                        Text(t("Los eventos aparecerán cuando inicies una sesión.","Events will appear when you start a session."))
                            .foregroundStyle(.secondary).padding(.vertical,24)
                    }
                    ForEach(s.entries) { e in
                        HStack(alignment:.top,spacing:14) {
                            Circle().fill(amber).frame(width:6,height:6).padding(.top,5)
                            Text(e.time,style:.time).font(dial).foregroundStyle(bone.opacity(0.7)).frame(width:62,alignment:.leading)
                            Text(e.message.string(language)).font(.system(size:13))
                            Spacer()
                        }
                        .padding(.vertical,11)
                        Divider().overlay(.white.opacity(0.10))
                    }
                }
            }
            .padding(16)
            .background(scope,in:RoundedRectangle(cornerRadius:6))
            .overlay(RoundedRectangle(cornerRadius:6).stroke(.white.opacity(0.13),lineWidth:1))
        }
        .padding(24)
        .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
    }

    private var credits: some View {
        HStack(alignment:.top,spacing:34) {
            VStack(alignment:.leading,spacing:15) {
                Mark().frame(width:88,height:58)
                Text("DJI Goggles 3 SimView").font(.system(size:28,weight:.heavy))
                Text(t("Transmisión del simulador del Mac a tus gafas FPV.","Stream your Mac simulator to your FPV goggles."))
                    .font(.system(size:16)).foregroundStyle(bone)
            }
            Divider()
            VStack(alignment:.leading,spacing:10) {
                Text(t("AUTORÍA","AUTHORSHIP")).font(dial).foregroundStyle(amber)
                Text("Roberto Muñoz").font(.system(size:22,weight:.bold))
                Text("KNPuma").font(.system(size:15,weight:.semibold,design:.monospaced)).foregroundStyle(phosphor)
                Text(t("Proyecto independiente de código abierto. Licencia MIT.","Independent open-source project. MIT license."))
                    .font(.system(size:13)).foregroundStyle(.secondary)
                Link(t("Código fuente en GitHub","Source code on GitHub"),destination:URL(string:"https://github.com/knpuma/dji-goggles-3-simview")!)
                    .foregroundStyle(ink)
            }
            Spacer()
        }
        .padding(34)
        .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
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
        }
        .accessibilityHidden(true)
    }
}
