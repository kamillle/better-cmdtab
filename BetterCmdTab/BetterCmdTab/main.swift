import Cocoa

// If already running, signal existing process to show menu bar icon and exit
let runningApps = NSRunningApplication.runningApplications(withBundleIdentifier: "com.yuji.BetterCmdTab")
let isAlreadyRunning = runningApps.contains { $0 != NSRunningApplication.current }

if isAlreadyRunning {
    DistributedNotificationCenter.default().postNotificationName(
        NSNotification.Name("com.yuji.BetterCmdTab.showStatusItem"),
        object: nil
    )
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate

withExtendedLifetime(delegate) {
    app.run()
}
