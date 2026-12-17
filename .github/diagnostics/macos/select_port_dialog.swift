import AppKit
import CoreGraphics

let pid = pid_t(CommandLine.arguments[1])!
let confirm = CommandLine.arguments[2] == "confirm"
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
let position = CGPoint(x: bounds.midX + (confirm ? 90 : -90), y: bounds.midY + 56)
for eventType: CGEventType in [.leftMouseDown, .leftMouseUp] {
    let event = CGEvent(mouseEventSource: nil, mouseType: eventType, mouseCursorPosition: position, mouseButton: .left)
    event?.postToPid(pid)
    usleep(80_000)
}
