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
