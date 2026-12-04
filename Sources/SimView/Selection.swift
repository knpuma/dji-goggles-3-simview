import AppKit
import SwiftUI
import ScreenCaptureKit

struct AppSource: Identifiable, Equatable {
    let app: NSRunningApplication
    let name: String
    var id: pid_t { app.processIdentifier }

    static func visible() -> [AppSource] {
        let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                kCGNullWindowID) as? [[String:Any]] ?? []
        let owners = Set(windows.compactMap { row -> pid_t? in
            guard row[kCGWindowLayer as String] as? Int == 0,
                  (row[kCGWindowAlpha as String] as? Double ?? 1) > 0 else { return nil }
            return row[kCGWindowOwnerPID as String] as? pid_t
        })
        return NSWorkspace.shared.runningApplications.compactMap { app in
            guard app.activationPolicy == .regular, !app.isHidden, !app.isTerminated,
                  app.processIdentifier != ProcessInfo.processInfo.processIdentifier,
                  owners.contains(app.processIdentifier), let name = app.localizedName else { return nil }
            return AppSource(app:app, name:name)
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func captureFilter(in content: SCShareableContent) throws -> SCContentFilter {
        let unavailable = Phrase("\(name) ya no tiene una ventana visible.", "\(name) no longer has a visible window.")
        guard !app.isTerminated, let source = content.applications.first(where: {
            $0.processID == id && (app.bundleIdentifier == nil || $0.bundleIdentifier == app.bundleIdentifier)
        }) else { throw unavailable }
        let windows = content.windows.filter { $0.owningApplication?.processID == id && $0.windowLayer == 0 }
        // Select the display with the largest visible portion of an app window.
        let displays = content.displays.map { display in
            let area = windows.map { window -> CGFloat in
                let part = display.frame.intersection(window.frame)
                return part.isNull ? 0 : part.width * part.height
            }.max() ?? 0
            return (display,area)
        }
        guard let (display,area) = displays.max(by: { $0.1 < $1.1 }), area > 0 else { throw unavailable }
        return SCContentFilter(display:display, including:[source], exceptingWindows:[])
    }
}

@MainActor struct SourceDropdown: NSViewRepresentable {
    @ObservedObject var session: Session
    let language: String

    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeNSView(context: Context) -> NSPopUpButton {
        let button = NSPopUpButton(frame:.zero, pullsDown:false)
        let coordinator = context.coordinator
        button.target = coordinator
        button.action = #selector(Coordinator.chosen(_:))
        coordinator.button = button
        button.menu?.delegate = coordinator
        coordinator.refresh()
        return button
    }
    func updateNSView(_ button: NSPopUpButton, context: Context) {
        let c = context.coordinator
        let rebuild = c.parent.language != language || c.selectedID != session.selectedApp?.id
        c.parent = self
        button.isEnabled = !session.busy
        button.setAccessibilityLabel(language == "es" ? "Fuente de vídeo" : "Video source")
        if rebuild { c.refresh() }
    }

    @MainActor final class Coordinator: NSObject, NSMenuDelegate {
        var parent: SourceDropdown
        weak var button: NSPopUpButton?
        var selectedID: pid_t?
        private var items: [AppSource] = []
        init(_ parent: SourceDropdown) { self.parent = parent }
        func menuNeedsUpdate(_ menu:NSMenu) { refresh() }
        func refresh() {
            guard let button, let menu = button.menu else { return }
            var apps = AppSource.visible()
            let selection = parent.session.selectedApp
            // Keep the selected row legible even if the simulator just closed.
            if let selection, !apps.contains(selection) { apps.insert(selection, at:0) }
            let desktop = parent.language == "es" ? "Pantalla principal" : "Main display"
            if items != apps || menu.items.first?.title != desktop {
                items = apps
                menu.removeAllItems()
                let screen = NSMenuItem(title:desktop,action:nil,keyEquivalent:"")
                screen.image = NSImage(systemSymbolName:"display",accessibilityDescription:nil)
                menu.addItem(screen)
                for source in apps {
                    let row = NSMenuItem(title:source.name, action:nil, keyEquivalent:"")
                    let icon = (source.app.icon?.copy() as? NSImage) ?? NSImage(systemSymbolName:"app",accessibilityDescription:nil)
                    icon?.size = NSSize(width:18,height:18)
                    row.image = icon
                    menu.addItem(row)
                }
            }
            selectedID = selection?.id
            button.selectItem(at: selection.flatMap { apps.firstIndex(of:$0) }.map { $0+1 } ?? 0)
        }
        @objc func chosen(_ sender:NSPopUpButton) {
            let i = sender.indexOfSelectedItem
            guard i >= 0, i <= items.count else { return }
            parent.session.select(i == 0 ? nil : items[i-1])
        }
    }
}
