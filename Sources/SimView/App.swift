import SwiftUI
import AppKit

struct PlayerApp: App {
    @StateObject private var model = Session()
    var body: some Scene {
        Window("DJI Goggles 3 SimView",id:"console") {
            Console(s:model).onDisappear { model.finish() }
        }.windowStyle(.hiddenTitleBar).defaultSize(width:1130,height:800)
    }
}

@main enum SimViewMain {
    @MainActor static func main() {
        let args=CommandLine.arguments
        let wirePort=args.firstIndex(of:"--test-peer").flatMap { $0+1 < args.count ? UInt16(args[$0+1]) : nil }
        guard args.contains("--self-test") || wirePort != nil else { PlayerApp.main(); return }
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        Task { @MainActor in
            let s = Session()
            s.mode = wirePort == nil ? .local : .pattern; s.watch(); await s.start(testPort:wirePort)
            var observedWait = false, didConfirm = false, didExpire = false, didRecover = false
            for _ in 0..<(wirePort == nil ? 18 : 32) {
                try? await Task.sleep(nanoseconds:1_000_000_000)
                if wirePort != nil && s.elapsed >= 8 && s.phase == .awaiting && s.counts.received == 0 { observedWait = true }
                if wirePort != nil {
                    if s.pictureConfirmed {
                        didConfirm = true
                        if didExpire { didRecover = true }
                    } else if didConfirm && s.phase == .quiet { didExpire = true }
                }
                if s.phase == .failed { break }
            }
            if wirePort != nil {
                guard observedWait, didConfirm, didExpire, didRecover, s.phase == .failed, !s.pictureConfirmed else {
                    print("Receiver indicator state sequence failed", observedWait, didConfirm, didExpire, didRecover, s.phase); exit(3)
                }
                print("Verified red → green → red → green → disconnected"); exit(0)
            }
            print("sent=\(s.counts.sent) decoded=\(s.counts.received) payload_bytes=\(s.counts.bytes)")
            guard s.phase == .live, s.counts.received >= 30, s.counts.bytes > 0 else {
                print(s.detail.en); exit(1)
            }
            if let arg = CommandLine.arguments.firstIndex(of:"--screenshots"), arg+1 < CommandLine.arguments.count {
                let folder=URL(fileURLWithPath:CommandLine.arguments[arg+1])
                for lang in ["es","en"] {
                  for screen in ["signal","ready","credits"] {
                    let store = UserDefaults(suiteName:"SimView-QA-"+lang)!
                    store.set(lang,forKey:"language")
                    let model = screen == "signal" ? s : Session()
                    let view = Console(s:model,pane:screen == "credits" ? 2 : 0).defaultAppStorage(store).frame(width:1130,height:800)
                    let host = NSHostingView(rootView:view)
                    host.appearance = NSAppearance(named:.darkAqua)
                    let window=NSWindow(contentRect:NSRect(x:0,y:0,width:1130,height:800),styleMask:[.borderless],backing:.buffered,defer:false)
                    window.contentView=host
                    host.layoutSubtreeIfNeeded(); window.display()
                    guard let rep=host.bitmapImageRepForCachingDisplay(in:host.bounds) else { exit(2) }
                    host.cacheDisplay(in:host.bounds,to:rep)
                    do { try rep.representation(using:.png,properties:[:])!.write(to:folder.appendingPathComponent(screen+"-"+lang+".png")) }
                    catch { print(error); exit(2) }
                  }
                }
            }
            s.finish(); exit(0)
        }
        app.run()
    }
}
