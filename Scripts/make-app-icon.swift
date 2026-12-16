//
//  make-app-icon.swift
//  QueueSync › Scripts
//
//  PURPOSE
//  Draws QueueSync's app icon (a blue sound wave inside a gray circle of
//  two sync arrows that widen from a faint, thin tail to the head, on a near-black tile) at
//  1024×1024 and writes it as a PNG. `Scripts/make-app-icon.sh` then
//  resizes it into every size macOS needs. The wave stands for music on
//  any player, not one kind of device.
//
//  USAGE
//      swift Scripts/make-app-icon.swift <output.png>
//

import AppKit

let size: CGFloat = 1024
let output = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon-1024.png")
// The tile's gradient, top to bottom: charcoal to near black.
let tileTop = NSColor(srgbRed: 0.17, green: 0.17, blue: 0.19, alpha: 1)
let tileBottom = NSColor(srgbRed: 0.05, green: 0.05, blue: 0.06, alpha: 1)
// The bars, left to right: light blue at the ends, darkest in the middle.
func rgb(_ hex: Int) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}
let barColors = [0x8FD3FF, 0x5AB8FF, 0x0A84FF, 0x5AB8FF, 0x8FD3FF].map(rgb)
// The sync arrows' light gray.
let ringColor = NSColor(white: 0.78, alpha: 1)
// Each bar's height as a share of the tallest.
// The same five-bar wave as the menu bar icon (`DockIconController.menuBarImage`).
let barHeights: [CGFloat] = [0.35, 0.68, 1.0, 0.68, 0.35]

// How much of each arc, from its tail, fades in from transparent; the rest
// of the arc and its arrowhead are fully opaque.
let fadeShare: CGFloat = 0.8

/// A grayscale mask, by angle around `center`, for the arc running clockwise
/// from `start` to `end` degrees: 0 at the tail, easing to 1 at `fadeShare`
/// of the way along, and 1 past the arc's end (where the arrowhead is).
func tailFadeMask(start: CGFloat, end: CGFloat, center: NSPoint) -> CGImage {
    let n = Int(size)
    let sweep = start - end
    var pixels = [UInt8](repeating: 0, count: n * n)
    for row in 0..<n {
        let y = size - CGFloat(row) - 0.5 - center.y   // image rows run top down
        for col in 0..<n {
            let x = CGFloat(col) + 0.5 - center.x
            var along = (start - atan2(y, x) * 180 / .pi).truncatingRemainder(dividingBy: 360)
            if along < 0 { along += 360 }
            let alpha: CGFloat
            if along <= sweep {
                let t = min(1, along / sweep / fadeShare)
                alpha = t * t * (3 - 2 * t)            // smoothstep
            } else if along > 330 {
                alpha = 0                              // just before the tail
            } else {
                alpha = 1                              // the arrowhead
            }
            pixels[row * n + col] = UInt8(alpha * 255)
        }
    }
    return CGImage(width: n, height: n, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: n,
                   space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: 0),
                   provider: CGDataProvider(data: Data(pixels) as CFData)!, decode: nil,
                   shouldInterpolate: true, intent: .defaultIntent)!
}

let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { _ in
    // macOS icon grid: an 824-point rounded square centred on the canvas,
    // leaving room for the system's drop shadow.
    let tile = NSRect(x: 100, y: 100, width: 824, height: 824)
    let tilePath = NSBezierPath(roundedRect: tile, xRadius: 185, yRadius: 185)

    // Soft shadow under the tile.
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.28)
    shadow.shadowBlurRadius = 24
    shadow.shadowOffset = NSSize(width: 0, height: -10)
    shadow.set()
    NSColor.black.setFill()
    tilePath.fill()
    NSGraphicsContext.restoreGraphicsState()

    // Dark gradient background.
    NSGradient(starting: tileTop, ending: tileBottom)!.draw(in: tilePath, angle: -90)

    // The sound wave: five rounded bars, centred on the tile, the same
    // shape as the menu bar icon (bar:gap 2.5:1).
    let barWidth: CGFloat = 64
    let gap: CGFloat = 25
    let tallest: CGFloat = 364
    let total = CGFloat(barColors.count) * barWidth + CGFloat(barColors.count - 1) * gap
    var x = tile.midX - total / 2
    for (color, share) in zip(barColors, barHeights) {
        let height = tallest * share
        let bar = NSRect(x: x, y: tile.midY - height / 2, width: barWidth, height: height)
        color.setFill()
        NSBezierPath(roundedRect: bar, xRadius: barWidth / 2, yRadius: barWidth / 2).fill()
        x += barWidth + gap
    }

    // The sync circle: two arcs, each ending in an arrowhead that points
    // clockwise (over the top to the right, under the bottom to the left).
    let center = NSPoint(x: tile.midX, y: tile.midY)
    let radius: CGFloat = 300
    let tailWidth: CGFloat = 6, neckWidth: CGFloat = 76   // The line's width at each end.
    let headLength: CGFloat = 150, halfBase: CGFloat = 104
    let corner: CGFloat = 12                              // The head's corner radius.
    let turn: CGFloat = 14 * .pi / 180                    // Turns the head inward, along the circle.
    ringColor.set()
    for (start, end) in [(CGFloat(165), CGFloat(28)), (CGFloat(345), CGFloat(208))] {
        // The line, widening from tail to head: out along its outer edge
        // and back along its inner one.
        let steps = 240
        func edge(_ step: Int, side: CGFloat) -> CGPoint {
            let t = CGFloat(step) / CGFloat(steps)
            let width = tailWidth + (neckWidth - tailWidth) * pow(t, 1.25)
            let angle = (start + (end - start) * t) * .pi / 180
            let r = radius + side * width / 2
            return CGPoint(x: center.x + r * cos(angle), y: center.y + r * sin(angle))
        }
        let outline = CGMutablePath()
        outline.addLines(between: (0...steps).map { edge($0, side: 1) }
            + (0...steps).reversed().map { edge($0, side: -1) })
        outline.closeSubpath()
        let cg = NSGraphicsContext.current!.cgContext
        cg.saveGState()
        cg.clip(to: CGRect(x: 0, y: 0, width: size, height: size), mask: tailFadeMask(start: start, end: end, center: center))
        cg.setFillColor(ringColor.cgColor)
        cg.addPath(outline)
        cg.fillPath()
        cg.restoreGState()
        // Arrowhead at the arc's end: tip along the clockwise tangent,
        // turned inward, base across the line. Drawn smaller by the corner
        // radius, then outlined by it, which rounds the corners.
        let angle = end * .pi / 180
        let point = NSPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
        let along = NSPoint(x: sin(angle - turn), y: -cos(angle - turn))
        let across = NSPoint(x: cos(angle - turn), y: sin(angle - turn))
        let slant = hypot(headLength, halfBase)
        let length = headLength - corner - corner * slant / halfBase
        let half = halfBase - corner * (slant + halfBase) / headLength
        // Set back a little, so the turned base leaves no gap at the line.
        let back = corner - 2 - tan(turn) * neckWidth * 0.62
        let base = NSPoint(x: point.x + along.x * back, y: point.y + along.y * back)
        let head = NSBezierPath()
        head.move(to: NSPoint(x: base.x + along.x * length, y: base.y + along.y * length))
        head.line(to: NSPoint(x: base.x + across.x * half, y: base.y + across.y * half))
        head.line(to: NSPoint(x: base.x - across.x * half, y: base.y - across.y * half))
        head.close()
        head.lineWidth = corner * 2
        head.lineJoinStyle = .round
        head.fill()
        head.stroke()
    }
    return true
}

guard let tiff = image.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff),
      let png = bitmap.representation(using: .png, properties: [:]) else {
    fatalError("Couldn't render the icon")
}
try png.write(to: output)
print("Wrote \(output.path)")
