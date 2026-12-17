import AppKit
import CoreGraphics

let pid = pid_t(CommandLine.arguments[1])!
let confirm = CommandLine.arguments[2] == "confirm"
NSRunningApplication(processIdentifier: pid)?.activate(options: [.activateIgnoringOtherApps])
usleep(400_000)
let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
let windows = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] ?? []
let selected = windows.compactMap { window -> (CGRect, Int)? in
    guard window[kCGWindowOwnerPID as String] as? Int == Int(pid),
          window[kCGWindowLayer as String] as? Int == 0,
          let rawBounds = window[kCGWindowBounds as String] as? [String: Any],
          let rect = CGRect(dictionaryRepresentation: rawBounds as CFDictionary),
          let id = window[kCGWindowNumber as String] as? Int,
          rect.width >= 300, rect.height >= 200 else { return nil }
    return (rect, id)
}.first
guard let (bounds, windowID) = selected else { exit(2) }
if CommandLine.arguments.count > 3 {
    let capture = Process()
    capture.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
    capture.arguments = ["-x", "-l" + String(windowID), CommandLine.arguments[3]]
    capture.standardError = FileHandle.nullDevice
    do {
        try capture.run()
        capture.waitUntilExit()
    } catch {
        // The click and proxy assertions also run on hosts that restrict capture.
    }
}
let position = CGPoint(x: bounds.midX + (confirm ? 90 : -90), y: bounds.midY + 64)
let source = CGEventSource(stateID: .hidSystemState)
print("macOS mouse access: \(CGPreflightPostEventAccess())")
for eventType: CGEventType in [.mouseMoved, .leftMouseDown, .leftMouseUp] {
    guard let event = CGEvent(mouseEventSource: source, mouseType: eventType,
                              mouseCursorPosition: position, mouseButton: .left) else { exit(3) }
    if eventType != .mouseMoved {
        event.setIntegerValueField(.mouseEventClickState, value: 1)
    }
    event.post(tap: .cghidEventTap)
    usleep(80_000)
}
