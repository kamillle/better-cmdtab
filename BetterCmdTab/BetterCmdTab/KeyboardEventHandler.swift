import Cocoa

protocol KeyboardEventHandlerDelegate: AnyObject {
    func onCmdTabPressed()
    func onTabPressed(shift: Bool)
    func onCmdReleased()
    func onEscapePressed()
}

final class KeyboardEventHandler {

    weak var delegate: KeyboardEventHandlerDelegate?

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var isSwitcherActive = false

    var isRunning: Bool { eventTap != nil }

    func start() {
        guard eventTap == nil else {
            print("[BetterCmdTab] Event tap already exists")
            return
        }

        let eventMask: CGEventMask = (1 << CGEventType.keyDown.rawValue)
            | (1 << CGEventType.keyUp.rawValue)
            | (1 << CGEventType.flagsChanged.rawValue)

        let refcon = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())

        // Use cghidEventTap to intercept before WindowServer handles Cmd+Tab
        guard let tap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: eventMask,
            callback: eventTapCallback,
            userInfo: refcon
        ) else {
            print("[BetterCmdTab] ERROR: Failed to create event tap. Permissions missing?")
            print("[BetterCmdTab]   Accessibility: %@", PermissionHelper.isAccessibilityGranted ? "YES" : "NO")
            print("[BetterCmdTab]   Input Monitoring: %@", PermissionHelper.isInputMonitoringGranted ? "YES" : "NO")
            return
        }

        eventTap = tap
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        NSLog("[BetterCmdTab] Event tap created and enabled successfully")
    }

    func stop() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            if let source = runLoopSource {
                CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes)
            }
        }
        eventTap = nil
        runLoopSource = nil
    }

    func setSwitcherActive(_ active: Bool) {
        isSwitcherActive = active
    }

    fileprivate func handleEvent(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent) -> CGEvent? {
        // Re-enable tap if disabled by timeout
        if type == .tapDisabledByTimeout {
            print("[BetterCmdTab] Event tap was disabled by timeout, re-enabling")
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return event
        }

        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        let flags = event.flags

        switch type {
        case .keyDown:
            // Tab key (keyCode 48) with Cmd held
            if keyCode == 48 && flags.contains(.maskCommand) {
                let shift = flags.contains(.maskShift)
                if !isSwitcherActive {
                    isSwitcherActive = true
                    DispatchQueue.main.async { [weak self] in
                        self?.delegate?.onCmdTabPressed()
                    }
                } else {
                    DispatchQueue.main.async { [weak self] in
                        self?.delegate?.onTabPressed(shift: shift)
                    }
                }
                return nil // consume event
            }
            // Arrow keys while switcher is active (left=123, right=124, up=126, down=125)
            if isSwitcherActive && (keyCode == 123 || keyCode == 124 || keyCode == 125 || keyCode == 126) {
                let forward = keyCode == 124 || keyCode == 125 // right/down = forward
                DispatchQueue.main.async { [weak self] in
                    self?.delegate?.onTabPressed(shift: !forward)
                }
                return nil
            }
            // Escape key (keyCode 53)
            if keyCode == 53 && isSwitcherActive {
                isSwitcherActive = false
                DispatchQueue.main.async { [weak self] in
                    self?.delegate?.onEscapePressed()
                }
                return nil
            }
            // Consume all other key events while switcher is active
            if isSwitcherActive {
                return nil
            }

        case .keyUp:
            if isSwitcherActive {
                return nil
            }

        case .flagsChanged:
            // Cmd released (maskCommand no longer present)
            if isSwitcherActive && !flags.contains(.maskCommand) {
                isSwitcherActive = false
                DispatchQueue.main.async { [weak self] in
                    self?.delegate?.onCmdReleased()
                }
                return nil
            }

        default:
            break
        }

        return event
    }
}

private func eventTapCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    refcon: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let refcon = refcon else { return Unmanaged.passUnretained(event) }
    let handler = Unmanaged<KeyboardEventHandler>.fromOpaque(refcon).takeUnretainedValue()

    if let result = handler.handleEvent(proxy: proxy, type: type, event: event) {
        return Unmanaged.passUnretained(result)
    }
    return nil
}
