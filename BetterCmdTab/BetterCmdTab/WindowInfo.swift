import Cocoa

struct WindowInfo {
    let windowID: CGWindowID
    let pid: pid_t
    let appName: String
    let windowTitle: String
    let appIcon: NSImage
    let axWindow: AXUIElement?

    var displayTitle: String {
        if windowTitle.isEmpty {
            return appName
        }
        return "\(appName) — \(windowTitle)"
    }
}
