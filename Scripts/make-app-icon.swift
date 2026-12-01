//
//  make-app-icon.swift
//  QueueSync › Scripts
//
//  PURPOSE
//  Draws QueueSync's app icon at 1024×1024 and writes it as a PNG: a white
//  player with a sync symbol on its blue screen, on a brushed-aluminium tile,
//  circled by a blue orbit that passes behind the player at the top and in
//  front of it at the bottom. No music note: QueueSync syncs more than music.
//  `Scripts/make-app-icon.sh` then resizes it into every size macOS needs.
//
//  USAGE
//      swift Scripts/make-app-icon.swift <output.png>
//

import AppKit

let size: CGFloat = 1024
let output = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon-1024.png")

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: a)
}

// A fixed seed, so the brushed-metal streaks come out the same every run.
var seed: UInt64 = 42
func rnd() -> CGFloat {
    seed = seed &* 6364136223846793005 &+ 1442695040888963407
    return CGFloat(seed >> 33) / CGFloat(UInt32.max >> 1)
}

func symbol(_ name: String, _ pt: CGFloat, _ color: NSColor, center: NSPoint, weight: NSFont.Weight = .bold) {
    let cfg = NSImage.SymbolConfiguration(pointSize: pt, weight: weight)
        .applying(.init(paletteColors: [color]))
    guard let img = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(cfg) else {
        print("missing symbol \(name)"); return
    }
    let s = img.size
    img.draw(in: NSRect(x: center.x - s.width / 2, y: center.y - s.height / 2, width: s.width, height: s.height))
}

// The orbit: a crescent band (thick at the front, tapering to nothing at the top),
// tilted. `front` draws only the half that passes in front of the player.
func drawOrbit(front: Bool) {
    guard let ctx = NSGraphicsContext.current?.cgContext else { return }
    ctx.saveGState()
    ctx.translateBy(x: 512, y: 470)
    ctx.rotate(by: 22 * .pi / 180)
    let outer = NSBezierPath(ovalIn: NSRect(x: -415, y: -160, width: 830, height: 320))
    let inner = NSBezierPath(ovalIn: NSRect(x: -382, y: -96, width: 764, height: 252))
    outer.append(inner)
    outer.windingRule = .evenOdd
    NSRect(x: -500, y: front ? -400 : 0, width: 1000, height: 400).clip()
    // Shadow the front half onto the player.
    if front {
        NSGraphicsContext.saveGraphicsState()
        let sh = NSShadow()
        sh.shadowColor = NSColor.black.withAlphaComponent(0.30)
        sh.shadowBlurRadius = 22
        sh.shadowOffset = NSSize(width: 0, height: -12)
        sh.set()
        rgb(20, 90, 220).setFill()
        outer.fill()
        NSGraphicsContext.restoreGraphicsState()
    }
    outer.addClip()
    NSGradient(colors: [rgb(60, 170, 255), rgb(22, 110, 240), rgb(10, 60, 190)])!
        .draw(in: NSRect(x: -420, y: -160, width: 840, height: 320), angle: -90)
    // Glossy highlight along the band.
    NSGradient(starting: NSColor.white.withAlphaComponent(0.35), ending: NSColor.white.withAlphaComponent(0))!
        .draw(in: NSRect(x: -420, y: -150, width: 840, height: 60), angle: 90)
    ctx.restoreGState()
}

// The screen shows a sync symbol, in white.
func drawScreenContent(_ screen: NSRect) {
    symbol("arrow.triangle.2.circlepath", 130, .white, center: NSPoint(x: screen.midX, y: screen.midY), weight: .semibold)
}

let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { _ in
    let tile = NSRect(x: 100, y: 100, width: 824, height: 824)
    let tilePath = NSBezierPath(roundedRect: tile, xRadius: 185, yRadius: 185)

    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.30)
    shadow.shadowBlurRadius = 26
    shadow.shadowOffset = NSSize(width: 0, height: -12)
    shadow.set()
    NSColor.white.setFill()
    tilePath.fill()
    NSGraphicsContext.restoreGraphicsState()

    // Brushed aluminium.
    NSGraphicsContext.saveGraphicsState()
    tilePath.addClip()
    NSGradient(colors: [NSColor(white: 0.96, alpha: 1), NSColor(white: 0.86, alpha: 1), NSColor(white: 0.74, alpha: 1)])!
        .draw(in: tilePath, angle: -90)
    NSGradient(starting: NSColor.white.withAlphaComponent(0.55), ending: NSColor.white.withAlphaComponent(0))!
        .draw(fromCenter: NSPoint(x: 380, y: 760), radius: 0, toCenter: NSPoint(x: 380, y: 760), radius: 620, options: [])
    let center = NSPoint(x: 512, y: 512)
    for _ in 0..<3000 {
        let a = rnd() * 2 * .pi
        let r1 = rnd() * 700, len = 15 + rnd() * 70
        let p = NSBezierPath()
        p.move(to: NSPoint(x: center.x + cos(a) * r1, y: center.y + sin(a) * r1))
        p.line(to: NSPoint(x: center.x + cos(a) * (r1 + len), y: center.y + sin(a) * (r1 + len)))
        p.lineWidth = 1.2
        (rnd() > 0.5 ? NSColor.white.withAlphaComponent(0.07) : NSColor.black.withAlphaComponent(0.022)).setStroke()
        p.stroke()
    }
    NSGraphicsContext.restoreGraphicsState()
    // Rim.
    let rim = NSBezierPath(roundedRect: tile.insetBy(dx: 2, dy: 2), xRadius: 183, yRadius: 183)
    rim.lineWidth = 4
    NSColor.white.withAlphaComponent(0.7).setStroke()
    rim.stroke()

    drawOrbit(front: false)

    // Player body.
    let body = NSRect(x: 322, y: 168, width: 380, height: 690)
    let bodyPath = NSBezierPath(roundedRect: body, xRadius: 62, yRadius: 62)
    NSGraphicsContext.saveGraphicsState()
    let bs = NSShadow()
    bs.shadowColor = NSColor.black.withAlphaComponent(0.32)
    bs.shadowBlurRadius = 34
    bs.shadowOffset = NSSize(width: 0, height: -16)
    bs.set()
    NSColor(white: 0.30, alpha: 1).setFill()
    bodyPath.fill()
    NSGraphicsContext.restoreGraphicsState()
    // Dark bezel edge, then the face inset inside it.
    NSGradient(starting: NSColor(white: 0.45, alpha: 1), ending: NSColor(white: 0.22, alpha: 1))!.draw(in: bodyPath, angle: -90)
    let face = body.insetBy(dx: 12, dy: 12)
    let facePath = NSBezierPath(roundedRect: face, xRadius: 52, yRadius: 52)
    NSGradient(colors: [NSColor(white: 1.0, alpha: 1), NSColor(white: 0.93, alpha: 1), NSColor(white: 0.86, alpha: 1)])!
        .draw(in: facePath, angle: -90)

    // Screen with a dark bezel.
    let screenBezel = NSRect(x: 362, y: 530, width: 300, height: 272)
    NSColor(white: 0.25, alpha: 1).setFill()
    NSBezierPath(roundedRect: screenBezel, xRadius: 22, yRadius: 22).fill()
    let screen = screenBezel.insetBy(dx: 10, dy: 10)
    let screenPath = NSBezierPath(roundedRect: screen, xRadius: 14, yRadius: 14)
    NSGradient(colors: [rgb(70, 190, 255), rgb(25, 120, 235), rgb(15, 80, 200)])!.draw(in: screenPath, angle: -90)
    NSGraphicsContext.saveGraphicsState()
    screenPath.addClip()
    let glare = NSBezierPath()
    glare.move(to: NSPoint(x: screen.minX, y: screen.maxY))
    glare.line(to: NSPoint(x: screen.minX + screen.width * 0.75, y: screen.maxY))
    glare.line(to: NSPoint(x: screen.minX, y: screen.minY + screen.height * 0.35))
    glare.close()
    NSColor.white.withAlphaComponent(0.12).setFill()
    glare.fill()
    drawScreenContent(screen)
    NSGraphicsContext.restoreGraphicsState()

    // Wheel.
    let wc = NSPoint(x: 512, y: 345)
    let wheel = NSBezierPath(ovalIn: NSRect(x: wc.x - 132, y: wc.y - 132, width: 264, height: 264))
    NSGradient(starting: NSColor(white: 0.84, alpha: 1), ending: NSColor(white: 0.98, alpha: 1))!.draw(in: wheel, angle: -90)
    wheel.lineWidth = 3
    NSColor(white: 0.78, alpha: 1).setStroke()
    wheel.stroke()
    let btn = NSBezierPath(ovalIn: NSRect(x: wc.x - 52, y: wc.y - 52, width: 104, height: 104))
    NSGradient(starting: NSColor(white: 1.0, alpha: 1), ending: NSColor(white: 0.85, alpha: 1))!.draw(in: btn, angle: -90)
    btn.lineWidth = 3
    NSColor(white: 0.75, alpha: 1).setStroke()
    btn.stroke()

    drawOrbit(front: true)
    return true
}

guard let tiff = image.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff),
      let png = bitmap.representation(using: .png, properties: [:]) else { fatalError("Couldn't render the icon") }
try png.write(to: output)
print("Wrote \(output.path)")
