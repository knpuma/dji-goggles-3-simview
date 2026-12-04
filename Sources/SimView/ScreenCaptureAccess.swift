import AppKit
import CoreGraphics

/// Keeps the macOS Screen Recording permission flow in one place.
///
/// TCC deliberately leaves the final switch to the user. The app can register
/// a request and take the user to the exact settings page, but it must never
/// attempt to edit the TCC database or automate the switch.
enum ScreenCaptureAccess {
    static var isAllowed: Bool {
        CGPreflightScreenCaptureAccess()
    }

    @discardableResult
    static func requestAndOpenSettings() -> Bool {
        let allowed = CGRequestScreenCaptureAccess()
        guard !allowed, !isAllowed else { return true }
        openSettings()
        return false
    }

    static func openSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") else { return }
        NSWorkspace.shared.open(url)
    }
}
