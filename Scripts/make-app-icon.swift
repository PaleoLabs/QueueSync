//
//  make-app-icon.swift
//  QueueSync › Scripts
//
//  PURPOSE
//  Draws QueueSync's app icon (a blue sound wave inside a gray circle of
//  two sync arrows whose tails fade out, on a near-black tile) at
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
                alpha = 0                              // the tail's round cap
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
    let lineWidth: CGFloat = 64   // As wide as the wave's bars.
    ringColor.set()
    for (start, end) in [(CGFloat(165), CGFloat(28)), (CGFloat(345), CGFloat(208))] {
        let arc = CGMutablePath()
        arc.addArc(center: center, radius: radius, startAngle: start * .pi / 180,
                   endAngle: end * .pi / 180, clockwise: true)
        let outline = arc.copy(strokingWithWidth: lineWidth, lineCap: .round, lineJoin: .round, miterLimit: 10)
        let cg = NSGraphicsContext.current!.cgContext
        cg.saveGState()
        cg.clip(to: CGRect(x: 0, y: 0, width: size, height: size), mask: tailFadeMask(start: start, end: end, center: center))
        cg.setFillColor(ringColor.cgColor)
        cg.addPath(outline)
        cg.fillPath()
        cg.restoreGState()
        // Arrowhead at the arc's end: tip along the clockwise tangent,
        // base across the line.
        let angle = end * .pi / 180
        let point = NSPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
        let along = NSPoint(x: sin(angle), y: -cos(angle))
        let across = NSPoint(x: cos(angle), y: sin(angle))
        let length = lineWidth * 1.75, halfBase = lineWidth * 1.3
        let head = NSBezierPath()
        head.move(to: NSPoint(x: point.x + along.x * length, y: point.y + along.y * length))
        head.line(to: NSPoint(x: point.x + across.x * halfBase, y: point.y + across.y * halfBase))
        head.line(to: NSPoint(x: point.x - across.x * halfBase, y: point.y - across.y * halfBase))
        head.close()
        head.fill()
    }
    return true
}

guard let tiff = image.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff),
      let png = bitmap.representation(using: .png, properties: [:]) else {
    fatalError("Couldn't render the icon")
}
try png.write(to: output)
print("Wrote \(output.path)")
