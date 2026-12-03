//
//  make-app-icon.swift
//  QueueSync › Scripts
//
//  PURPOSE
//  Draws QueueSync's app icon (a blue sound wave inside a gray circle of
//  two sync arrows, on a near-black tile) at 1024×1024 and writes it as a
//  PNG. `Scripts/make-app-icon.sh` then resizes it into every size macOS
//  needs. The wave stands for music on any player, not one kind of device.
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
let barColors = [0x8FD3FF, 0x5AB8FF, 0x2E9BFF, 0x0A84FF, 0x2E9BFF, 0x5AB8FF, 0x8FD3FF].map(rgb)
// The sync arrows' light gray.
let ringColor = NSColor(white: 0.78, alpha: 1)
// Each bar's height as a share of the tallest.
let barHeights: [CGFloat] = [0.25, 0.5, 0.78, 1.0, 0.78, 0.5, 0.25]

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

    // The sound wave: seven rounded bars, centred on the tile.
    let barWidth: CGFloat = 42
    let gap: CGFloat = 21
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
    let lineWidth: CGFloat = 56
    ringColor.set()
    for (start, end) in [(CGFloat(165), CGFloat(28)), (CGFloat(345), CGFloat(208))] {
        let arc = NSBezierPath()
        arc.lineWidth = lineWidth
        arc.lineCapStyle = .round
        arc.appendArc(withCenter: center, radius: radius, startAngle: start, endAngle: end, clockwise: true)
        arc.stroke()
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
