//
//  make-app-icon.swift
//  QueueSync › Scripts
//
//  PURPOSE
//  Draws QueueSync's app icon (a white, click-wheel player on a teal tile,
//  with a list-and-note symbol on its screen) at 1024×1024 and writes it as
//  a PNG. `Scripts/make-app-icon.sh` then resizes it into every size macOS
//  needs. Teal keeps it apart from Q2 Sync's blue icon of the same style.
//
//  USAGE
//      swift Scripts/make-app-icon.swift <output.png>
//

import AppKit

let size: CGFloat = 1024
let output = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon-1024.png")
// The tile's teal gradient, top to bottom; the screen is a paler teal.
let light = NSColor(srgbRed: 0.22, green: 0.84, blue: 0.78, alpha: 1)
let dark = NSColor(srgbRed: 0.02, green: 0.52, blue: 0.56, alpha: 1)
let symbolName = "music.note.list"
let screenTop = light.blended(withFraction: 0.65, of: .white)!
let screenBottom = light.blended(withFraction: 0.35, of: .white)!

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
    NSColor.white.setFill()
    tilePath.fill()
    NSGraphicsContext.restoreGraphicsState()

    // Teal gradient background.
    NSGradient(starting: light,
               ending: dark)!
        .draw(in: tilePath, angle: -90)

    // The player body: white, with a gentle top-to-bottom shade.
    let body = NSRect(x: 302, y: 190, width: 420, height: 644)
    let bodyPath = NSBezierPath(roundedRect: body, xRadius: 78, yRadius: 78)
    NSGraphicsContext.saveGraphicsState()
    let bodyShadow = NSShadow()
    bodyShadow.shadowColor = NSColor.black.withAlphaComponent(0.25)
    bodyShadow.shadowBlurRadius = 30
    bodyShadow.shadowOffset = NSSize(width: 0, height: -14)
    bodyShadow.set()
    NSColor.white.setFill()
    bodyPath.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(starting: .white, ending: NSColor(white: 0.90, alpha: 1))!.draw(in: bodyPath, angle: -90)

    // The screen.
    let screen = NSRect(x: 342, y: 532, width: 340, height: 256)
    let screenPath = NSBezierPath(roundedRect: screen, xRadius: 30, yRadius: 30)
    NSGradient(starting: screenTop,
               ending: screenBottom)!.draw(in: screenPath, angle: -90)

    // A list with a music note on the screen (SF Symbol), in the icon's dark teal.
    let config = NSImage.SymbolConfiguration(pointSize: 150, weight: .semibold)
        .applying(.init(paletteColors: [dark]))
    if let note = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)?
        .withSymbolConfiguration(config) {
        let noteSize = note.size
        note.draw(in: NSRect(x: screen.midX - noteSize.width / 2, y: screen.midY - noteSize.height / 2,
                             width: noteSize.width, height: noteSize.height))
    }

    // The click wheel and its centre button.
    let wheelCenter = NSPoint(x: body.midX, y: 352)
    let wheel = NSBezierPath(ovalIn: NSRect(x: wheelCenter.x - 124, y: wheelCenter.y - 124, width: 248, height: 248))
    NSGradient(starting: NSColor(white: 0.84, alpha: 1), ending: NSColor(white: 0.95, alpha: 1))!.draw(in: wheel, angle: -90)
    let button = NSBezierPath(ovalIn: NSRect(x: wheelCenter.x - 50, y: wheelCenter.y - 50, width: 100, height: 100))
    NSGradient(starting: light,
               ending: dark)!.draw(in: button, angle: -90)
    return true
}

guard let tiff = image.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff),
      let png = bitmap.representation(using: .png, properties: [:]) else {
    fatalError("Couldn't render the icon")
}
try png.write(to: output)
print("Wrote \(output.path)")
