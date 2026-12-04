// Draws the Claude Badge app icon and writes assets/AppIcon.icns.
//
//   swiftc scripts/make-icon.swift -o /tmp/make-icon && /tmp/make-icon
//
// A dark window tile in the macOS icon grid (824 pt squircle on a 1024 pt canvas):
// traffic lights, a glowing orange badge centered in the title bar, content lines below.
// Needs iconutil, which ships with macOS.

import Cocoa

let root = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : FileManager.default.currentDirectoryPath)
let output = root.appendingPathComponent("assets/AppIcon.icns")

func color(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255, alpha: alpha)
}

/// Draws the icon at `size` pixels. Coordinates below are on the 1024 grid, y pointing down.
func render(size: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let cg = NSGraphicsContext.current!.cgContext
    let scale = CGFloat(size) / 1024
    cg.scaleBy(x: scale, y: scale)
    cg.translateBy(x: 0, y: 1024)
    cg.scaleBy(x: 1, y: -1)  // y down, like the design grid

    // Tile with a soft drop shadow.
    let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
    let tilePath = NSBezierPath(roundedRect: tile, xRadius: 185, yRadius: 185)
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: 12), blur: 28, color: color(0x000000, 0.45).cgColor)
    color(0x1F1F1E).setFill()
    tilePath.fill()
    cg.restoreGState()

    cg.saveGState()
    tilePath.addClip()
    NSGradient(starting: color(0x2B2B29), ending: color(0x171716))!.draw(in: tile, angle: 90)  // y is flipped: top to bottom
    // Title bar band and divider.
    color(0x323230).setFill()
    CGRect(x: 100, y: 100, width: 824, height: 200).fill()
    color(0x000000, 0.35).setFill()
    CGRect(x: 100, y: 300, width: 824, height: 4).fill()
    cg.restoreGState()

    // Traffic lights.
    for (i, hex) in [0xFF5F57, 0xFEBC2E, 0x28C840].enumerated() {
        color(hex).setFill()
        NSBezierPath(ovalIn: CGRect(x: 205 + CGFloat(i) * 52 - 18, y: 200 - 18, width: 36, height: 36)).fill()
    }

    // Badge: glowing orange pill, centered in the title bar.
    let pill = CGRect(x: 512 - 145, y: 200 - 58, width: 290, height: 116)
    let pillPath = NSBezierPath(roundedRect: pill, xRadius: 58, yRadius: 58)
    cg.saveGState()
    cg.setShadow(offset: .zero, blur: 60, color: color(0xE8743B, 0.85).cgColor)
    color(0xD2581F).setFill()
    pillPath.fill()
    cg.restoreGState()
    cg.saveGState()
    pillPath.addClip()
    NSGradient(starting: color(0xEB8152), ending: color(0xC74B0D))!.draw(in: pill, angle: 90)
    cg.restoreGState()
    color(0xFFFFFF, 0.9).setStroke()
    let ring = NSBezierPath(roundedRect: pill.insetBy(dx: 3, dy: 3), xRadius: 55, yRadius: 55)
    ring.lineWidth = 6
    ring.stroke()
    // White dot and a text bar.
    color(0xFFFFFF).setFill()
    NSBezierPath(ovalIn: CGRect(x: pill.minX + 44, y: 200 - 17, width: 34, height: 34)).fill()
    NSBezierPath(roundedRect: CGRect(x: pill.minX + 100, y: 200 - 14, width: 146, height: 28), xRadius: 14, yRadius: 14).fill()

    // Content lines.
    color(0x46463F, 0.9).setFill()
    for (y, width) in [(430, 520), (530, 620), (630, 420)] as [(CGFloat, CGFloat)] {
        NSBezierPath(roundedRect: CGRect(x: 190, y: y, width: width, height: 34), xRadius: 17, yRadius: 17).fill()
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon-\(getpid()).iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    try render(size: points).write(to: iconset.appendingPathComponent("icon_\(points)x\(points).png"))
    try render(size: points * 2).write(to: iconset.appendingPathComponent("icon_\(points)x\(points)@2x.png"))
}
try FileManager.default.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", output.path]
try iconutil.run()
iconutil.waitUntilExit()
try? FileManager.default.removeItem(at: iconset)
guard iconutil.terminationStatus == 0 else { fatalError("iconutil failed") }
print("Wrote \(output.path)")
