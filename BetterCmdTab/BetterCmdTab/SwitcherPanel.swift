import Cocoa

final class SwitcherPanel {

    private let panel: NSPanel
    private let contentView: SwitcherView

    private(set) var windows: [WindowInfo] = []
    private(set) var selectedIndex: Int = 0

    init() {
        contentView = SwitcherView()
        panel = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.contentView = contentView
    }

    func show(windows: [WindowInfo]) {
        self.windows = windows
        self.selectedIndex = windows.count > 1 ? 1 : 0
        contentView.update(windows: windows, selectedIndex: selectedIndex)
        positionPanel()
        panel.orderFrontRegardless()
    }

    func hide() {
        panel.orderOut(nil)
        windows = []
        selectedIndex = 0
    }

    func moveSelection(forward: Bool) {
        guard !windows.isEmpty else { return }
        if forward {
            selectedIndex = (selectedIndex + 1) % windows.count
        } else {
            selectedIndex = (selectedIndex - 1 + windows.count) % windows.count
        }
        contentView.update(windows: windows, selectedIndex: selectedIndex)
    }

    var selectedWindow: WindowInfo? {
        guard !windows.isEmpty, selectedIndex < windows.count else { return nil }
        return windows[selectedIndex]
    }

    private func positionPanel() {
        guard let screen = NSScreen.main else { return }
        let panelSize = contentView.desiredSize
        let screenFrame = screen.frame
        let x = screenFrame.midX - panelSize.width / 2
        let y = screenFrame.midY - panelSize.height / 2
        panel.setFrame(NSRect(x: x, y: y, width: panelSize.width, height: panelSize.height), display: true)
    }
}

// MARK: - SwitcherView

private final class SwitcherView: NSView {

    private static let rowHeight: CGFloat = 36
    private static let iconSize: CGFloat = 24
    private static let padding: CGFloat = 12
    private static let cornerRadius: CGFloat = 12
    private static let maxVisibleRows: Int = 10
    private static let panelWidth: CGFloat = 500

    private var windows: [WindowInfo] = []
    private var selectedIndex: Int = 0

    var desiredSize: NSSize {
        let rowCount = min(windows.count, Self.maxVisibleRows)
        let height = CGFloat(rowCount) * Self.rowHeight + Self.padding * 2
        return NSSize(width: Self.panelWidth, height: height)
    }

    func update(windows: [WindowInfo], selectedIndex: Int) {
        self.windows = windows
        self.selectedIndex = selectedIndex
        let newSize = desiredSize
        setFrameSize(newSize)
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard NSGraphicsContext.current != nil else { return }

        let bounds = self.bounds

        // Background: dark semi-transparent rounded rect
        let bgColor = NSColor(white: 0.1, alpha: 0.85)
        let bgPath = NSBezierPath(roundedRect: bounds, xRadius: Self.cornerRadius, yRadius: Self.cornerRadius)
        bgColor.setFill()
        bgPath.fill()

        // Draw rows
        let visibleCount = min(windows.count, Self.maxVisibleRows)
        for i in 0..<visibleCount {
            let rowY = bounds.height - Self.padding - CGFloat(i + 1) * Self.rowHeight
            let rowRect = NSRect(
                x: Self.padding,
                y: rowY,
                width: bounds.width - Self.padding * 2,
                height: Self.rowHeight
            )

            // Selection highlight
            if i == selectedIndex {
                let highlightColor = NSColor(white: 1.0, alpha: 0.15)
                let highlightPath = NSBezierPath(
                    roundedRect: rowRect.insetBy(dx: 2, dy: 1),
                    xRadius: 6,
                    yRadius: 6
                )
                highlightColor.setFill()
                highlightPath.fill()
            }

            let window = windows[i]

            // App icon
            let iconY = rowY + (Self.rowHeight - Self.iconSize) / 2
            let iconRect = NSRect(
                x: Self.padding + 8,
                y: iconY,
                width: Self.iconSize,
                height: Self.iconSize
            )
            window.appIcon.draw(in: iconRect)

            // Window title
            let titleX = Self.padding + 8 + Self.iconSize + 10
            let titleWidth = bounds.width - titleX - Self.padding - 8
            let titleRect = NSRect(
                x: titleX,
                y: rowY + 2,
                width: titleWidth,
                height: Self.rowHeight - 4
            )

            let attrs: [NSAttributedString.Key: Any] = [
                .foregroundColor: NSColor.white,
                .font: NSFont.systemFont(ofSize: 14, weight: i == selectedIndex ? .medium : .regular)
            ]

            let title = window.displayTitle
            let attrStr = NSAttributedString(string: title, attributes: attrs)

            // Vertically center text
            let textSize = attrStr.size()
            let textY = titleRect.origin.y + (titleRect.height - textSize.height) / 2
            let textRect = NSRect(x: titleRect.origin.x, y: textY, width: titleRect.width, height: textSize.height)
            attrStr.draw(with: textRect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
        }
    }
}
