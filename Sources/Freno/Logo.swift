import AppKit
import FrenoCore
import SwiftUI

/// The face of what is limited, so it is seen and not read. X is drawn, an app's comes from macOS, and a site's was brought by the icon helper.
@MainActor enum Logo {
    /// Where the face goes in a phrase.
    static let slot = "\u{FFFC}"

    static var icons: Icons?

    static func image(_ rule: Rule, _ side: CGFloat) -> NSImage? {
        switch rule.kind {
        case .site: return rule.value == "x.com" ? x(side) : icons?.image(rule.value).map { face in
            NSImage(size: NSSize(width: side, height: side), flipped: false) { box in
                NSBezierPath(roundedRect: box, xRadius: side * 0.225, yRadius: side * 0.225).addClip()
                NSGraphicsContext.current?.imageInterpolation = .high
                face.draw(in: box)
                return true
            }
        }
        case .app:
            guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: rule.value),
                  let icon = NSWorkspace.shared.icon(forFile: url.path).copy() as? NSImage else { return nil }
            icon.size = NSSize(width: side, height: side)
            return icon
        }
    }

    /// A phrase with the face in its slot, or the name when there is no face for it.
    static func text(_ phrase: String, _ rule: Rule?, _ size: CGFloat) -> Text {
        guard let rule, let cut = phrase.range(of: slot) else { return Text(phrase) }
        let before = String(phrase[..<cut.lowerBound]), after = String(phrase[cut.upperBound...])
        guard let image = image(rule, (size * 1.05).rounded()) else { return Text(before + rule.name + after) }
        let face = Text(Image(nsImage: image)).baselineOffset(-size * 0.18).accessibilityLabel(rule.name)
        return Text("\(before)\(face)\(after)")
    }

    private static func x(_ side: CGFloat) -> NSImage {
        NSImage(size: NSSize(width: side, height: side), flipped: true) { box in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: box, xRadius: side * 0.225, yRadius: side * 0.225).fill()
            let k = side / 512, path = NSBezierPath()
            let out: [(CGFloat, CGFloat)] = [(106, 106), (203, 106), (273, 209), (362, 106), (400, 106), (290, 234), (408, 406), (311, 406), (236, 296), (143, 406), (104, 406), (219, 271)]
            for points in [out, [(152, 130), (324, 381), (362, 381), (189, 130)]] {
                for (i, p) in points.enumerated() {
                    let point = NSPoint(x: p.0 * k, y: p.1 * k)
                    if i == 0 { path.move(to: point) } else { path.line(to: point) }
                }
                path.close()
            }
            path.windingRule = .evenOdd
            NSColor.white.setFill()
            path.fill()
            return true
        }
    }
}
