import AppKit

/// Finds where another app's window is. Needs no permission: only positions are read, never titles or contents.
@MainActor enum Windows {
    /// The front window of `pid` in Cocoa coordinates. With `near` (what the browser says), the window that matches it wins.
    static func front(of pid: pid_t, near: CGRect? = nil) -> CGRect? {
        guard let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return nil }
        let frames = all.compactMap { info -> CGRect? in
            guard info[kCGWindowOwnerPID as String] as? pid_t == pid, info[kCGWindowLayer as String] as? Int == 0,
                  (info[kCGWindowAlpha as String] as? Double ?? 1) > 0.05,
                  let dict = info[kCGWindowBounds as String], let r = CGRect(dictionaryRepresentation: dict as! CFDictionary),
                  r.width >= 200, r.height >= 150 else { return nil }
            return r
        }
        let match = near.flatMap { n in frames.first { abs($0.minX - n.minX) < 4 && abs($0.minY - n.minY) < 4 && abs($0.width - n.width) < 4 } }
        guard let r = match ?? frames.first, let main = NSScreen.screens.first else { return nil }
        return CGRect(x: r.minX, y: main.frame.height - r.maxY, width: r.width, height: r.height)
    }
}
