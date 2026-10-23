import Cocoa
import ApplicationServices

final class WindowManager {

    // Private API to get CGWindowID from AXUIElement
    @_silgen_name("_AXUIElementGetWindow")
    static func _AXUIElementGetWindow(_ element: AXUIElement, _ windowID: UnsafeMutablePointer<CGWindowID>) -> AXError

    func listWindows() -> [WindowInfo] {
        let selfPID = ProcessInfo.processInfo.processIdentifier

        // Step 1: Get on-screen windows in z-order via CGWindowList
        guard let windowList = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[CFString: Any]] else {
            return []
        }

        // Step 2: Filter to normal windows (layer 0), non-zero size, exclude self
        var cgWindows: [(windowID: CGWindowID, pid: pid_t, appName: String)] = []
        for entry in windowList {
            guard let layer = entry[kCGWindowLayer] as? Int, layer == 0,
                  let windowID = entry[kCGWindowNumber] as? CGWindowID,
                  let pid = entry[kCGWindowOwnerPID] as? pid_t,
                  pid != selfPID,
                  let bounds = entry[kCGWindowBounds] as? [String: CGFloat],
                  let width = bounds["Width"], let height = bounds["Height"],
                  width > 0, height > 0
            else { continue }

            let appName = entry[kCGWindowOwnerName] as? String ?? "Unknown"
            cgWindows.append((windowID: windowID, pid: pid, appName: appName))
        }

        // Step 3: Group by PID and get AX windows
        // Only regular apps (excludes helper processes like "LINE Audio Service")
        let uniquePIDs = Set(cgWindows.map { $0.pid }).filter {
            NSRunningApplication(processIdentifier: $0)?.activationPolicy == .regular
        }
        var axWindowsByID: [CGWindowID: AXUIElement] = [:]
        var titlesByID: [CGWindowID: String] = [:]

        for pid in uniquePIDs {
            let axApp = AXUIElementCreateApplication(pid)
            var axWindowsRef: CFTypeRef?
            guard AXUIElementCopyAttributeValue(axApp, kAXWindowsAttribute as CFString, &axWindowsRef) == .success,
                  let axWindows = axWindowsRef as? [AXUIElement]
            else { continue }

            for axWindow in axWindows {
                var cgID: CGWindowID = 0
                if Self._AXUIElementGetWindow(axWindow, &cgID) == .success && cgID != 0 {
                    // Skip auxiliary windows such as Chrome's find bar
                    var subroleRef: CFTypeRef?
                    guard AXUIElementCopyAttributeValue(axWindow, kAXSubroleAttribute as CFString, &subroleRef) == .success,
                          let subrole = subroleRef as? String,
                          subrole == kAXStandardWindowSubrole || subrole == kAXDialogSubrole
                    else { continue }

                    axWindowsByID[cgID] = axWindow

                    var titleRef: CFTypeRef?
                    if AXUIElementCopyAttributeValue(axWindow, kAXTitleAttribute as CFString, &titleRef) == .success,
                       let title = titleRef as? String {
                        titlesByID[cgID] = title
                    }
                }
            }
        }

        // Step 4: Build WindowInfo list in z-order
        var results: [WindowInfo] = []
        for cg in cgWindows {
            // Drop windows that have no standard AX window counterpart
            guard let axWindow = axWindowsByID[cg.windowID] else { continue }
            let app = NSRunningApplication(processIdentifier: cg.pid)
            let icon = app?.icon ?? NSWorkspace.shared.icon(for: .init(filenameExtension: "app")!)

            let info = WindowInfo(
                windowID: cg.windowID,
                pid: cg.pid,
                appName: cg.appName,
                windowTitle: titlesByID[cg.windowID] ?? "",
                appIcon: icon,
                axWindow: axWindow
            )
            results.append(info)
        }

        return results
    }

    func activateWindow(_ window: WindowInfo) {
        // Step 1: Raise the window within its app
        if let ax = window.axWindow {
            AXUIElementPerformAction(ax, kAXRaiseAction as CFString)
        }

        // Step 2: Activate the app
        if let app = NSRunningApplication(processIdentifier: window.pid) {
            app.activate()
        }

        // Step 3: Set as main window
        if let ax = window.axWindow {
            AXUIElementSetAttributeValue(ax, kAXMainAttribute as CFString, kCFBooleanTrue)
        }
    }
}
