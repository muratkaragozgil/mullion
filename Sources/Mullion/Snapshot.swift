import AppKit
import MullionCore
import SwiftUI

/// Draws the README's pictures: a sheet of every layout (drawn by the same code that moves
/// windows), the ½ → ⅔ → ⅓ cycle, and the Settings panes. No window of any other app is read.
@MainActor
enum Snapshot {
    private static let canvas = NSSize(width: 1360, height: 850)

    static func render(to folder: String) -> Int32 {
        let directory = URL(fileURLWithPath: folder, isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        if Bundle.main.bundleIdentifier == nil {
            if let icon = NSImage(contentsOfFile: "Resources/AppIcon.icns") { NSApp.applicationIconImage = icon }
            AboutPane.infoOverride = NSDictionary(contentsOfFile: "Resources/Info.plist") as? [String: Any]
        }

        guard write(layoutSheet(), to: directory.appendingPathComponent("layouts.png")),
              write(cycleSheet(), to: directory.appendingPathComponent("cycle.png")) else { return 1 }

        let settings = AppSettings(defaults: UserDefaults(suiteName: "io.target1m.mullion.demo") ?? .standard)
        let app = AppController(settings: settings)
        app.status.accessibilityGranted = true
        let panes: [(file: String, index: Int, colors: (NSColor, NSColor))] = [
            ("settings-shortcuts.png", 1, (rgb(0xFCD34D), rgb(0xF97316))),
            ("settings-general.png", 0, (rgb(0xFDE68A), rgb(0xFB923C))),
            ("settings-about.png", 2, (rgb(0xFBBF24), rgb(0xEA580C))),
        ]
        for pane in panes {
            let window = SettingsWindowController.makeWindow(app: app)
            window.appearance = NSAppearance(named: .aqua)
            (window.contentViewController as? NSTabViewController)?.selectedTabViewItemIndex = pane.index
            window.setFrameOrigin(NSPoint(x: -20_000, y: -20_000))
            window.orderFrontRegardless()
            RunLoop.main.run(until: Date().addingTimeInterval(0.4))
            guard let frameView = window.contentView?.superview,
                  let picture = image(of: frameView, appearance: window.effectiveAppearance, cornerRadius: 12) else { return 1 }
            window.orderOut(nil)
            guard write(framed(picture, colors: pane.colors), to: directory.appendingPathComponent(pane.file)) else { return 1 }
        }
        return 0
    }

    // MARK: Layout sheet

    private static let shown: [Action] = [
        .leftHalf, .rightHalf, .topHalf, .bottomHalf,
        .topLeft, .topRight, .bottomLeft, .bottomRight,
        .previousThird, .nextThird, .maximize, .center,
        .smaller, .larger, .nextDisplay, .restore,
    ]

    private static func layoutSheet() -> NSBitmapImageRep {
        drawCanvas(background: (rgb(0x1B1A2E), rgb(0x0B0B14))) { bounds in
            title("Every layout, one shortcut", subtitle: "Spectacle’s keys by default; change any of them in Settings.", in: bounds)
            let columns = 4
            let cell = NSSize(width: 290, height: 150)
            let spacing = NSSize(width: 24, height: 22)
            let gridWidth = CGFloat(columns) * cell.width + CGFloat(columns - 1) * spacing.width
            let originX = (bounds.width - gridWidth) / 2
            let top = bounds.height - 150
            for (index, action) in shown.enumerated() {
                let column = index % columns
                let row = index / columns
                let rect = NSRect(
                    x: originX + CGFloat(column) * (cell.width + spacing.width),
                    y: top - CGFloat(row + 1) * cell.height - CGFloat(row) * spacing.height,
                    width: cell.width, height: cell.height)
                drawCell(action, in: rect)
            }
        }
    }

    private static func cycleSheet() -> NSBitmapImageRep {
        drawCanvas(background: (rgb(0x1B1A2E), rgb(0x0B0B14))) { bounds in
            title("Press again, and again", subtitle: "A half or a corner steps through ½, ⅔ and ⅓ of the screen.", in: bounds)
            let size = NSSize(width: 330, height: 206)
            let spacing: CGFloat = 70
            let total = size.width * 3 + spacing * 2
            let y = (bounds.height - size.height) / 2 - 40
            let screen = CGRect(x: 0, y: 0, width: 100, height: 62)
            for step in 0..<3 {
                let rect = NSRect(x: (bounds.width - total) / 2 + CGFloat(step) * (size.width + spacing), y: y,
                                  width: size.width, height: size.height)
                let region = Layout.frame(for: .leftHalf, window: screen, screen: screen, step: step, gap: 0) ?? screen
                drawScreen(region: region, in: rect)
                keycaps(["⌥", "⌘", "←"], centeredAt: NSPoint(x: rect.midX, y: rect.minY - 46), size: 44)
                let label = ["½", "⅔", "⅓"][step]
                text(label, at: NSPoint(x: rect.midX, y: rect.maxY + 34), size: 34, weight: .bold, color: .white)
                if step < 2 {
                    text("→", at: NSPoint(x: rect.maxX + spacing / 2, y: rect.midY), size: 38, weight: .semibold,
                         color: NSColor.white.withAlphaComponent(0.6))
                }
            }
        }
    }

    private static func drawCell(_ action: Action, in rect: NSRect) {
        let card = NSBezierPath(roundedRect: rect, xRadius: 16, yRadius: 16)
        NSColor.white.withAlphaComponent(0.06).setFill()
        card.fill()
        NSColor.white.withAlphaComponent(0.10).setStroke()
        card.lineWidth = 1
        card.stroke()

        let screenRect = NSRect(x: rect.minX + 16, y: rect.minY + 30, width: 128, height: 80)
        switch action {
        case .larger, .smaller, .nextDisplay, .restore:
            drawScreen(region: nil, in: screenRect)
            let symbol = switch action {
            case .larger: "arrow.up.left.and.arrow.down.right"
            case .smaller: "arrow.down.right.and.arrow.up.left"
            case .nextDisplay: "arrow.right.square"
            default: "arrow.uturn.backward"
            }
            if let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
                .withSymbolConfiguration(.init(pointSize: 30, weight: .semibold).applying(.init(paletteColors: [rgb(0xFBBF24)]))) {
                let size = image.size
                image.draw(in: NSRect(x: screenRect.midX - size.width / 2, y: screenRect.midY - size.height / 2,
                                      width: size.width, height: size.height))
            }
        default:
            drawScreen(region: ActionIcon.region(for: action), in: screenRect, screenSize: CGSize(width: 100, height: 64))
        }

        let textX = screenRect.maxX + 14
        let titleRect = NSRect(x: textX, y: rect.minY + 84, width: rect.maxX - textX - 12, height: 44)
        (action.title as NSString).draw(
            with: titleRect, options: [.usesLineFragmentOrigin],
            attributes: [.font: NSFont.systemFont(ofSize: 16, weight: .semibold), .foregroundColor: NSColor.white])
        if let combo = HotKeyCombo.defaults[action] {
            let symbols = combo.display.map { String($0) }
            keycaps(symbols, leftAt: NSPoint(x: textX, y: rect.minY + 34), size: 23)
        }
    }

    /// A little screen (in the Accessibility layout space, so y runs down) with one region lit.
    private static func drawScreen(region: CGRect?, in rect: NSRect, screenSize: CGSize = CGSize(width: 100, height: 62)) {
        let screenPath = NSBezierPath(roundedRect: rect, xRadius: 10, yRadius: 10)
        NSGradient(starting: rgb(0x2A2F45), ending: rgb(0x1F2335))?.draw(in: screenPath, angle: -90)
        NSColor.white.withAlphaComponent(0.18).setStroke()
        screenPath.lineWidth = 1.5
        screenPath.stroke()
        guard let region else { return }
        let scaleX = rect.width / screenSize.width
        let scaleY = rect.height / screenSize.height
        let lit = NSRect(
            x: rect.minX + region.minX * scaleX,
            y: rect.maxY - region.maxY * scaleY,
            width: region.width * scaleX, height: region.height * scaleY).insetBy(dx: 5, dy: 5)
        let window = NSBezierPath(roundedRect: lit, xRadius: 6, yRadius: 6)
        NSGradient(starting: rgb(0xFCD34D), ending: rgb(0xF97316))?.draw(in: window, angle: -90)
    }

    private static func keycaps(_ symbols: [String], centeredAt center: NSPoint, size: CGFloat) {
        let width = CGFloat(symbols.count) * size + CGFloat(symbols.count - 1) * size * 0.2
        keycaps(symbols, leftAt: NSPoint(x: center.x - width / 2, y: center.y - size / 2), size: size)
    }

    private static func keycaps(_ symbols: [String], leftAt origin: NSPoint, size: CGFloat) {
        var x = origin.x
        for symbol in symbols {
            let rect = NSRect(x: x, y: origin.y, width: size, height: size)
            let cap = NSBezierPath(roundedRect: rect, xRadius: size * 0.22, yRadius: size * 0.22)
            NSColor.white.withAlphaComponent(0.14).setFill()
            cap.fill()
            NSColor.white.withAlphaComponent(0.25).setStroke()
            cap.lineWidth = 1
            cap.stroke()
            text(symbol, at: NSPoint(x: rect.midX, y: rect.midY), size: size * 0.52, weight: .semibold, color: .white)
            x += size * 1.2
        }
    }

    private static func title(_ title: String, subtitle: String, in bounds: NSRect) {
        text(title, at: NSPoint(x: bounds.midX, y: bounds.height - 62), size: 34, weight: .bold, color: .white)
        text(subtitle, at: NSPoint(x: bounds.midX, y: bounds.height - 104), size: 18, weight: .regular,
             color: NSColor.white.withAlphaComponent(0.65))
    }

    private static func text(_ string: String, at center: NSPoint, size: CGFloat, weight: NSFont.Weight, color: NSColor) {
        let attributes: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color]
        let measured = (string as NSString).size(withAttributes: attributes)
        (string as NSString).draw(at: NSPoint(x: center.x - measured.width / 2, y: center.y - measured.height / 2),
                                  withAttributes: attributes)
    }

    // MARK: Drawing helpers

    private static func rgb(_ hex: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }

    private static func drawCanvas(background: (NSColor, NSColor), _ draw: (NSRect) -> Void) -> NSBitmapImageRep {
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(canvas.width * 2), pixelsHigh: Int(canvas.height * 2),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = canvas
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let bounds = NSRect(origin: .zero, size: canvas)
        NSGradient(starting: background.0, ending: background.1)?.draw(in: bounds, angle: -60)
        NSGradient(colors: [rgb(0xF59E0B).withAlphaComponent(0.07), rgb(0xF59E0B).withAlphaComponent(0)])?
            .draw(in: NSBezierPath(ovalIn: bounds.insetBy(dx: 200, dy: 120)), relativeCenterPosition: .zero)
        draw(bounds)
        NSGraphicsContext.restoreGraphicsState()
        return rep
    }

    /// The view drawn at 2× on its window's background colour, with rounded corners.
    private static func image(of view: NSView, appearance: NSAppearance, cornerRadius: CGFloat) -> NSImage? {
        view.layoutSubtreeIfNeeded()
        let bounds = view.bounds
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(bounds.width * 2), pixelsHigh: Int(bounds.height * 2),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0) else { return nil }
        rep.size = bounds.size
        view.cacheDisplay(in: bounds, to: rep)
        let result = NSImage(size: bounds.size)
        result.lockFocus()
        appearance.performAsCurrentDrawingAppearance {
            let shape = NSBezierPath(roundedRect: bounds, xRadius: cornerRadius, yRadius: cornerRadius)
            shape.addClip()
            NSColor.windowBackgroundColor.setFill()
            bounds.fill()
            rep.draw(in: bounds)
            NSColor.separatorColor.setStroke()
            shape.lineWidth = 1
            shape.stroke()
        }
        result.unlockFocus()
        return result
    }

    private static func framed(_ picture: NSImage, colors: (NSColor, NSColor)) -> NSBitmapImageRep {
        drawCanvas(background: colors) { bounds in
            let size = picture.size
            let origin = NSPoint(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2)
            let shadow = NSShadow()
            shadow.shadowColor = NSColor.black.withAlphaComponent(0.45)
            shadow.shadowBlurRadius = 40
            shadow.shadowOffset = NSSize(width: 0, height: -14)
            shadow.set()
            picture.draw(in: NSRect(origin: origin, size: size))
        }
    }

    private static func write(_ rep: NSBitmapImageRep, to url: URL) -> Bool {
        guard let png = rep.representation(using: .png, properties: [:]) else { return false }
        do {
            try png.write(to: url)
            print(url.path)
            return true
        } catch {
            print("Could not write \(url.path): \(error)")
            return false
        }
    }
}
