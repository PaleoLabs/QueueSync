//
//  make-app-icon.swift
//  QueueSync › Scripts
//
//  PURPOSE
//  Draws QueueSync's app icon (a rainbow sound wave on a near-black tile)
//  at 1024×1024 and writes it as a PNG. `Scripts/make-app-icon.sh` then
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
// The bars, left to right: red, orange, yellow, green, cyan, blue, purple.
func rgb(_ hex: Int) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}
let barColors = [0xFF5F57, 0xFF9F0A, 0xFFD60A, 0x30D158, 0x64D2FF, 0x0A84FF, 0xBF5AF2].map(rgb)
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
    let barWidth: CGFloat = 60
    let gap: CGFloat = 30
    let tallest: CGFloat = 520
    let total = CGFloat(barColors.count) * barWidth + CGFloat(barColors.count - 1) * gap
    var x = tile.midX - total / 2
    for (color, share) in zip(barColors, barHeights) {
        let height = tallest * share
        let bar = NSRect(x: x, y: tile.midY - height / 2, width: barWidth, height: height)
        color.setFill()
        NSBezierPath(roundedRect: bar, xRadius: barWidth / 2, yRadius: barWidth / 2).fill()
        x += barWidth + gap
    }
    return true
}

guard let tiff = image.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff),
      let png = bitmap.representation(using: .png, properties: [:]) else {
    fatalError("Couldn't render the icon")
}
try png.write(to: output)
print("Wrote \(output.path)")
