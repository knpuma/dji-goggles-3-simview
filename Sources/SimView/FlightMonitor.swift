import SwiftUI

struct FlightMonitor: View {
    @ObservedObject var monitor: MonitorImage
    let language: String
    let name: String
    let waiting: Bool
    let expand: () -> Void
    let expanded: Bool

    private static let poster: NSImage? = {
        let url = Bundle.main.url(forResource: "FlightCourse", withExtension: "jpg")
            ?? Bundle.module.url(forResource: "FlightCourse", withExtension: "jpg")
        return url.flatMap { NSImage(contentsOf: $0) }
    }()

    var body: some View {
        let hasImage = monitor.frame != nil
        ZStack {
            Color(white: 0.10)
            if let frame = monitor.frame {
                Image(decorative: frame, scale: 1).resizable().aspectRatio(contentMode: .fit)
            } else if !waiting, let poster = Self.poster {
                Image(nsImage: poster).resizable().aspectRatio(contentMode: .fill)
            } else if waiting {
                ProgressView().controlSize(.small).environment(\.colorScheme, .dark)
            }
        }
        .overlay(alignment: .topLeading) {
            HStack(spacing: 7) {
                Circle().fill(hasImage ? greenLight : amber).frame(width: 9, height: 9)
                Text(hasImage ? name : waiting ? (language == "es" ? "Esperando vídeo" : "Waiting for video") : (language == "es" ? "Ejemplo FPV" : "FPV demo"))
                    .fontWeight(.semibold).lineLimit(1)
            }.monitorBadge().padding(13)
        }
        .overlay(alignment: .topTrailing) {
            Text(hasImage ? "1920 × 1080" : "16:9").monitorBadge().padding(13)
        }
        .overlay(alignment: .bottomTrailing) {
            Button(action: expand) {
                Image(systemName: expanded ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 13, weight: .semibold)).padding(6)
                    .foregroundStyle(.white).background(.black.opacity(0.65), in: RoundedRectangle(cornerRadius: 5))
            }.buttonStyle(.plain).focusEffectDisabled().padding(12)
                .accessibilityLabel(expanded ? (language == "es" ? "Reducir" : "Collapse") : (language == "es" ? "Ampliar vista previa" : "Expand preview"))
        }
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}

private extension View {
    func monitorBadge() -> some View {
        font(.system(size: 11)).foregroundStyle(.white)
            .padding(.horizontal, 9).padding(.vertical, 4)
            .background(.black.opacity(0.62), in: RoundedRectangle(cornerRadius: 5))
    }
}
