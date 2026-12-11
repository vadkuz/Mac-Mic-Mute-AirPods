// Renders Support/AppIcon.iconset and the .icns for Mac-Mic-Mute-AirPods.
//
// Run: swift scripts/make-icon.swift
// The artwork is drawn with Core Graphics so it stays crisp at every size and
// needs no external assets.
import AppKit
import CoreGraphics

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let iconset = root.appendingPathComponent("Support/AppIcon.iconset", isDirectory: true)
let icns = root.appendingPathComponent("Support/AppIcon.icns")

try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

/// Draws the icon into a square context of `size` points.
func drawIcon(size: CGFloat, into ctx: CGContext) {
    let s = size
    ctx.setAllowsAntialiasing(true)
    ctx.interpolationQuality = .high

    // Rounded-square plate with a blue-to-indigo gradient.
    let inset = s * 0.085
    let plate = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let radius = plate.width * 0.225
    let platePath = CGPath(
        roundedRect: plate, cornerWidth: radius, cornerHeight: radius, transform: nil)

    ctx.saveGState()
    ctx.addPath(platePath)
    ctx.clip()

    let colors = [
        CGColor(srgbRed: 0.36, green: 0.55, blue: 0.98, alpha: 1),
        CGColor(srgbRed: 0.11, green: 0.17, blue: 0.45, alpha: 1)
    ] as CFArray
    if let gradient = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
        ctx.drawLinearGradient(
            gradient,
            start: CGPoint(x: plate.minX, y: plate.maxY),
            end: CGPoint(x: plate.maxX, y: plate.minY),
            options: [])
    }

    // Soft light from the top left.
    if let glow = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: [
            CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.22),
            CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0)
        ] as CFArray,
        locations: [0, 1]) {
        ctx.drawRadialGradient(
            glow,
            startCenter: CGPoint(x: plate.minX + plate.width * 0.28,
                                 y: plate.maxY - plate.height * 0.22),
            startRadius: 0,
            endCenter: CGPoint(x: plate.minX + plate.width * 0.28,
                               y: plate.maxY - plate.height * 0.22),
            endRadius: plate.width * 0.75,
            options: [])
    }
    ctx.restoreGState()

    // Inner rim.
    ctx.saveGState()
    ctx.addPath(platePath)
    ctx.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.16))
    ctx.setLineWidth(max(1, s * 0.006))
    ctx.strokePath()
    ctx.restoreGState()

    // Microphone glyph, centred.
    let cx = s * 0.5
    let capsuleWidth = s * 0.175
    let capsuleHeight = s * 0.29
    let capsuleCenterY = s * 0.60
    let capsule = CGRect(
        x: cx - capsuleWidth / 2,
        y: capsuleCenterY - capsuleHeight / 2,
        width: capsuleWidth,
        height: capsuleHeight)
    let capsulePath = CGPath(
        roundedRect: capsule,
        cornerWidth: capsuleWidth / 2,
        cornerHeight: capsuleWidth / 2,
        transform: nil)

    let arcRadius = s * 0.155
    let lineWidth = s * 0.045

    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -s * 0.012),
        blur: s * 0.03,
        color: CGColor(srgbRed: 0.02, green: 0.04, blue: 0.12, alpha: 0.45))

    let glyphColor = CGColor(srgbRed: 0.98, green: 0.99, blue: 1, alpha: 1)
    ctx.setFillColor(glyphColor)
    ctx.addPath(capsulePath)
    ctx.fillPath()

    ctx.setStrokeColor(glyphColor)
    ctx.setLineWidth(lineWidth)
    ctx.setLineCap(.round)

    // U-shaped cradle.
    ctx.beginPath()
    let startAngle = CGFloat.pi * 1.06
    let endAngle = CGFloat.pi * 1.94
    ctx.addArc(
        center: CGPoint(x: cx, y: capsuleCenterY),
        radius: arcRadius,
        startAngle: startAngle,
        endAngle: endAngle,
        clockwise: false)
    ctx.strokePath()

    // Stem and base.
    let bottomOfArc = capsuleCenterY - arcRadius
    ctx.beginPath()
    ctx.move(to: CGPoint(x: cx, y: bottomOfArc))
    ctx.addLine(to: CGPoint(x: cx, y: s * 0.33))
    ctx.strokePath()

    ctx.beginPath()
    ctx.move(to: CGPoint(x: cx - s * 0.075, y: s * 0.33))
    ctx.addLine(to: CGPoint(x: cx + s * 0.075, y: s * 0.33))
    ctx.strokePath()
    ctx.restoreGState()

    ctx.restoreGState()
}

func renderPNG(pixels: Int, to url: URL) throws {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixels, pixelsHigh: pixels,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
        let context = NSGraphicsContext(bitmapImageRep: rep) else {
        throw NSError(domain: "icon", code: 1)
    }
    let cg = context.cgContext
    cg.clear(CGRect(x: 0, y: 0, width: pixels, height: pixels))
    cg.scaleBy(x: CGFloat(pixels) / 1024, y: CGFloat(pixels) / 1024)
    drawIcon(size: 1024, into: cg)

    guard let data = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "icon", code: 2)
    }
    try data.write(to: url)
}

let variants: [(name: String, pixels: Int)] = [
    ("icon_16x16", 16), ("icon_16x16@2x", 32),
    ("icon_32x32", 32), ("icon_32x32@2x", 64),
    ("icon_128x128", 128), ("icon_128x128@2x", 256),
    ("icon_256x256", 256), ("icon_256x256@2x", 512),
    ("icon_512x512", 512), ("icon_512x512@2x", 1024)
]

for variant in variants {
    try renderPNG(
        pixels: variant.pixels,
        to: iconset.appendingPathComponent("\(variant.name).png"))
}

let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", iconset.path, "-o", icns.path]
try process.run()
process.waitUntilExit()
guard process.terminationStatus == 0 else {
    FileHandle.standardError.write(Data("iconutil failed\n".utf8))
    exit(1)
}
print("Wrote \(icns.path)")
