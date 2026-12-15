import AppKit

/// A window of another app, in global Quartz coordinates
/// (origin at the top left of the main screen, y grows downwards).
struct TrackedWindow {
    let id: Int
    let rect: CGRect
}

/// Finds the normal app windows on screen, front to back, so that snow
/// can settle on their top edges. Window bounds are readable without any
/// extra permission (only window titles need Screen Recording access).
final class WindowTracker {
    func refresh() -> [TrackedWindow] {
        guard let info = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID
        ) as? [[String: Any]] else { return [] }

        let myPID = ProcessInfo.processInfo.processIdentifier
        var result: [TrackedWindow] = []
        for entry in info {
            guard let layer = entry[kCGWindowLayer as String] as? Int, layer == 0 else { continue }
            if let pid = entry[kCGWindowOwnerPID as String] as? Int, pid == Int(myPID) { continue }
            if let alpha = entry[kCGWindowAlpha as String] as? Double, alpha < 0.1 { continue }
            guard let number = entry[kCGWindowNumber as String] as? Int,
                  let boundsDict = entry[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: boundsDict as CFDictionary),
                  rect.width >= 80, rect.height >= 40
            else { continue }
            result.append(TrackedWindow(id: number, rect: rect))
        }
        return result
    }
}
