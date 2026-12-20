// Draws Mullion's app icon and writes Resources/AppIcon.icns (plus docs/icon.png).
//
// The mark is a window divided by its mullion and transom into panes: the left half lit in amber,
// the way Mullion places a window, the right half in glass, split into quarters. Dark outlines, as
// in Facet's and Tuck's icons. Core Graphics only: no image files, no SF Symbols (their licence does
// not allow them in app icons), no third-party tools.
//
//   swift scripts/make-icon.swift Resources/AppIcon.icns docs/icon.png
import AppKit

let arguments = CommandLine.arguments
let icnsURL = URL(fileURLWithPath: arguments.count > 1 ? arguments[1] : "AppIcon.icns")
let previewURL = arguments.count > 2 ? URL(fileURLWithPath: arguments[2]) : nil

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255, alpha: alpha
    )
}

func gradient(_ stops: [(UInt32, CGFloat, CGFloat)]) -> CGGradient {
    CGGradient(
        colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
        colors: stops.map { color($0.0, $0.1) } as CFArray,
        locations: stops.map(\.2)
    )!
}

// Palette.
let outline: UInt32 = 0x0A0C14
let backgroundTop: UInt32 = 0x1B1A2E
let backgroundBottom: UInt32 = 0x08080F
let glow: UInt32 = 0xF59E0B
let frameFill: UInt32 = 0x2A2F45
let amberTop: UInt32 = 0xFCD34D
let amberBottom: UInt32 = 0xF97316
let glassTop: UInt32 = 0xE8EEF7
let glassBottom: UInt32 = 0xB9C6DA

func roundedPath(_ rect: CGRect, _ radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

func pane(_ ctx: CGContext, _ rect: CGRect, top: UInt32, bottom: UInt32, glint: CGFloat) {
    let path = roundedPath(rect, 22)
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    ctx.drawLinearGradient(gradient([(top, 1, 0), (bottom, 1, 1)]),
                           start: CGPoint(x: 0, y: rect.minY), end: CGPoint(x: 0, y: rect.maxY), options: [])
    // A diagonal glint, the way light catches glass.
    let band = CGMutablePath()
    band.move(to: CGPoint(x: rect.minX + rect.width * 0.18, y: rect.minY))
    band.addLine(to: CGPoint(x: rect.minX + rect.width * 0.42, y: rect.minY))
    band.addLine(to: CGPoint(x: rect.minX - rect.width * 0.1, y: rect.minY + rect.height * 0.62))
    band.addLine(to: CGPoint(x: rect.minX - rect.width * 0.34, y: rect.minY + rect.height * 0.62))
    band.closeSubpath()
    ctx.addPath(band)
    ctx.setFillColor(color(0xFFFFFF, glint))
    ctx.fillPath()
    ctx.restoreGState()
    ctx.addPath(path)
    ctx.setStrokeColor(color(outline))
    ctx.setLineWidth(14)
    ctx.strokePath()
}

/// Draws the icon at 1024 × 1024 points, top-left origin.
func drawIcon(_ ctx: CGContext) {
    let side: CGFloat = 1024
    ctx.drawLinearGradient(
        gradient([(backgroundTop, 1, 0), (backgroundBottom, 1, 1)]),
        start: CGPoint(x: 0, y: 0), end: CGPoint(x: side, y: side), options: [])
    ctx.drawRadialGradient(
        gradient([(glow, 0.34, 0), (glow, 0.12, 0.5), (glow, 0, 1)]),
        startCenter: CGPoint(x: 512, y: 520), startRadius: 0,
        endCenter: CGPoint(x: 512, y: 520), endRadius: 480, options: [])

    // The window frame, with a soft shadow under it.
    let frame = CGRect(x: 168, y: 226, width: 688, height: 572)
    let framePath = roundedPath(frame, 70)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: 22), blur: 48, color: color(0x000000, 0.55))
    ctx.addPath(framePath)
    ctx.setFillColor(color(frameFill))
    ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(framePath)
    ctx.clip()
    ctx.drawLinearGradient(gradient([(0x353B55, 1, 0), (0x1F2335, 1, 1)]),
                           start: CGPoint(x: 0, y: frame.minY), end: CGPoint(x: 0, y: frame.maxY), options: [])
    ctx.restoreGState()
    ctx.addPath(framePath)
    ctx.setStrokeColor(color(outline))
    ctx.setLineWidth(24)
    ctx.strokePath()

    // Panes: the mullion runs down the middle, the transom across the right half.
    let inset: CGFloat = 46
    let bar: CGFloat = 30
    let inner = frame.insetBy(dx: inset, dy: inset)
    let leftWidth = (inner.width - bar) / 2
    let left = CGRect(x: inner.minX, y: inner.minY, width: leftWidth, height: inner.height)
    let rightX = inner.minX + leftWidth + bar
    let rightHeight = (inner.height - bar) / 2
    let topRight = CGRect(x: rightX, y: inner.minY, width: inner.maxX - rightX, height: rightHeight)
    let bottomRight = CGRect(x: rightX, y: inner.minY + rightHeight + bar, width: inner.maxX - rightX, height: rightHeight)

    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 40, color: color(glow, 0.65))
    ctx.addPath(roundedPath(left, 22))
    ctx.setFillColor(color(amberBottom))
    ctx.fillPath()
    ctx.restoreGState()
    pane(ctx, left, top: amberTop, bottom: amberBottom, glint: 0.22)
    pane(ctx, topRight, top: glassTop, bottom: glassBottom, glint: 0.35)
    pane(ctx, bottomRight, top: glassTop, bottom: glassBottom, glint: 0.35)
}

func render(pixels: Int) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let context = NSGraphicsContext(bitmapImageRep: rep)!
    let ctx = context.cgContext
    let scale = CGFloat(pixels) / 1024
    ctx.translateBy(x: 0, y: CGFloat(pixels))
    ctx.scaleBy(x: scale, y: -scale)
    ctx.interpolationQuality = .high
    drawIcon(ctx)
    context.flushGraphics()
    return rep
}

let sizes: [(name: String, pixels: Int)] = [
    ("icon_16x16", 16), ("icon_16x16@2x", 32), ("icon_32x32", 32), ("icon_32x32@2x", 64),
    ("icon_128x128", 128), ("icon_128x128@2x", 256), ("icon_256x256", 256), ("icon_256x256@2x", 512),
    ("icon_512x512", 512), ("icon_512x512@2x", 1024),
]

let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("Mullion-\(UUID().uuidString).iconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: iconset) }
for size in sizes {
    let png = render(pixels: size.pixels).representation(using: .png, properties: [:])!
    try png.write(to: iconset.appendingPathComponent(size.name + ".png"))
}

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", icnsURL.path]
try iconutil.run()
iconutil.waitUntilExit()
guard iconutil.terminationStatus == 0 else { exit(1) }
print("Wrote \(icnsURL.path)")

if let previewURL {
    try FileManager.default.createDirectory(at: previewURL.deletingLastPathComponent(), withIntermediateDirectories: true)
    try render(pixels: 1024).representation(using: .png, properties: [:])!.write(to: previewURL)
    print("Wrote \(previewURL.path)")
}
