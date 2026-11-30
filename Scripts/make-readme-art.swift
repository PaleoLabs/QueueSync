//
//  make-readme-art.swift
//  QueueSync › Scripts
//
//  PURPOSE
//  Draws the README's logo from the app icon:
//    docs/images/logo-light.png      wordmark (app icon + "QueueSync") for light mode
//    docs/images/logo-dark.png       the same for dark mode
//
//  USAGE (from the repository root)
//      swift Scripts/make-readme-art.swift
//

import AppKit

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let images = root.appendingPathComponent("docs/images")
let icon = NSImage(contentsOf: root.appendingPathComponent("QueueSync/Assets.xcassets/AppIcon.appiconset/icon-1024.png"))!

let blue = NSColor(srgbRed: 0.04, green: 0.33, blue: 0.86, alpha: 1)
let ink = NSColor(srgbRed: 0.11, green: 0.11, blue: 0.12, alpha: 1)

func font(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont {
    NSFont.systemFont(ofSize: size, weight: weight)
}

/// Draws `text` horizontally centred on `midX` with its baseline at `y`.
func drawCentered(_ text: String, font: NSFont, color: NSColor, midX: CGFloat, y: CGFloat, kern: CGFloat = 0) {
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .kern: kern]
    let s = NSAttributedString(string: text, attributes: attrs)
    s.draw(at: NSPoint(x: midX - s.size().width / 2, y: y))
}

/// The width "QueueSync" takes at `size`, to fit the canvas around it.
func wordmarkWidth(size: CGFloat) -> CGFloat {
    let f = font(size, .bold)
    return NSAttributedString(string: "QueueSync", attributes: [.font: f, .kern: -size * 0.02]).size().width
}

/// Draws "QueueSync" with "Sync" in the icon's blue gradient look.
func wordmark(at origin: NSPoint, size: CGFloat, color: NSColor) -> CGFloat {
    let f = font(size, .bold)
    let queue = NSAttributedString(string: "Queue", attributes: [.font: f, .foregroundColor: color, .kern: -size * 0.02])
    let sync = NSAttributedString(string: "Sync", attributes: [.font: f, .foregroundColor: NSColor(srgbRed: 0.16, green: 0.47, blue: 1.0, alpha: 1), .kern: -size * 0.02])
    queue.draw(at: origin)
    sync.draw(at: NSPoint(x: origin.x + queue.size().width, y: origin.y))
    return queue.size().width + sync.size().width
}

func render(_ name: String, width: CGFloat, height: CGFloat, _ draw: @escaping (NSRect) -> Void) {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(width), pixelsHigh: Int(height),
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current?.imageInterpolation = .high
    draw(NSRect(x: 0, y: 0, width: width, height: height))
    NSGraphicsContext.restoreGraphicsState()
    let url = images.appendingPathComponent(name)
    try! rep.representation(using: .png, properties: [:])!.write(to: url)
    print("Wrote docs/images/\(name)")
}

// MARK: - Wordmarks

for (name, color) in [("logo-light.png", ink), ("logo-dark.png", NSColor.white)] {
    render(name, width: (360 + wordmarkWidth(size: 190) + 20).rounded(.up), height: 360) { r in
        icon.draw(in: NSRect(x: 0, y: 0, width: 360, height: 360))
        _ = wordmark(at: NSPoint(x: 360, y: 100), size: 190, color: color)
    }
}
