import SwiftUI

struct SignalChart: View {
    let history: [Reading]
    @Binding var period: Int
    let language: String
    private let cyan = Color(red: 0.0, green: 0.73, blue: 0.79)

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 7) {
                Image(systemName: "chart.line.uptrend.xyaxis").foregroundStyle(amber)
                Text(language == "es" ? "FPS y bitrate" : "FPS & Bitrate").font(.system(size: 16, weight: .bold))
                Spacer(minLength: 4)
                legend("FPS", cyan)
                legend("Mbps", amber)
                Menu("\(period / 60) min") {
                    Button("1 min") { period = 60 }
                    Button("5 min") { period = 300 }
                }.menuStyle(.borderlessButton).fixedSize().font(.system(size: 11))
            }
            HStack {
                Text("FPS"); Spacer(); Text("Mbps")
            }.font(.system(size: 10)).foregroundStyle(mutedText)
            Canvas { context, size in
                let samples = history.suffix(period)
                let fpsMax = max(80, ceil((samples.map(\.received).max() ?? 0) / 20) * 20)
                let rateMax = max(70, ceil((samples.map(\.mbps).max() ?? 0) / 10) * 10)
                let area = CGRect(x: 24, y: 5, width: max(1, size.width - 50), height: max(1, size.height - 28))
                let font = Font.system(size: 10)
                func label(_ string: String, _ point: CGPoint, _ anchor: UnitPoint) {
                    context.draw(Text(string).font(font).foregroundColor(mutedText), at: point, anchor: anchor)
                }
                func grid(_ start: CGPoint, _ end: CGPoint) {
                    var path = Path()
                    path.move(to: start); path.addLine(to: end)
                    context.stroke(path, with: .color(gridColor), lineWidth: 0.7)
                }
                for index in 0...4 {
                    let fraction = Double(index) / 4
                    let y = area.maxY - area.height * fraction
                    grid(.init(x: area.minX, y: y), .init(x: area.maxX, y: y))
                    label(String(Int(fpsMax * fraction)), .init(x: area.minX - 4, y: y), .trailing)
                    label(String(Int((rateMax * fraction).rounded())), .init(x: area.maxX + 4, y: y), .leading)
                }
                for index in 0...5 {
                    let x = area.minX + area.width * Double(index) / 5
                    grid(.init(x: x, y: area.minY), .init(x: x, y: area.maxY))
                    let seconds = (5 - index) * period / 5
                    let labelText = seconds == 0 ? (language == "es" ? "Ahora" : "Now") :
                        seconds % 60 == 0 ? "−\(seconds / 60) m" : "−\(seconds) s"
                    label(labelText, .init(x: x, y: area.maxY + 6), .top)
                }
                for bitrate in [false, true] {
                    var path = Path()
                    for (i, sample) in samples.enumerated() {
                        let time = Double(period - samples.count + i) / Double(period - 1)
                        let value = bitrate ? sample.mbps / rateMax : sample.received / fpsMax
                        let point = CGPoint(x: area.minX + area.width * time, y: area.maxY - value * area.height)
                        if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
                    }
                    context.stroke(path, with: .color(bitrate ? amber : cyan), lineWidth: 2)
                }
            }.accessibilityLabel(language == "es" ? "Historial de FPS recibidos y bitrate" : "Received FPS and bitrate history")
        }.padding(12).consoleCard()
    }

    private func legend(_ label: String, _ color: Color) -> some View {
        HStack(spacing: 4) {
            Rectangle().fill(color).frame(width: 17, height: 2)
            Text(label).font(.system(size: 10)).foregroundStyle(mutedText)
        }
    }
}
