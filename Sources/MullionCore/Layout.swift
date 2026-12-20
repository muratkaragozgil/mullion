import CoreGraphics

/// Every rectangle in this module is in the Accessibility coordinate space, the one window
/// positions are read and written in: origin at the top-left corner of the main display, y growing
/// downwards. `Coordinates.flip` converts from AppKit's space.
public enum Coordinates {
    /// Converts between AppKit's space (origin at the main display's bottom-left, y up) and the
    /// Accessibility space. The conversion is its own inverse.
    public static func flip(_ rect: CGRect, mainDisplayHeight: CGFloat) -> CGRect {
        CGRect(x: rect.minX, y: mainDisplayHeight - rect.maxY, width: rect.width, height: rect.height)
    }
}

public struct LayoutOptions: Sendable, Equatable {
    /// Space left between windows and around the screen's edges, in points.
    public var gap: CGFloat
    /// Whether pressing a half or corner again steps through ½, ⅔ and ⅓.
    public var cycleSizes: Bool

    public init(gap: CGFloat = 0, cycleSizes: Bool = true) {
        self.gap = gap
        self.cycleSizes = cycleSizes
    }
}

public enum Layout {
    /// The widths (or heights) a half or a corner steps through when its shortcut is pressed again.
    public static let cycleFractions: [CGFloat] = [1.0 / 2, 2.0 / 3, 1.0 / 3]
    /// The thirds of the screen, as fractions along its long side.
    public static let thirds: [(from: CGFloat, to: CGFloat)] = [(0, 1.0 / 3), (1.0 / 3, 2.0 / 3), (2.0 / 3, 1)]
    /// How much Make Larger and Make Smaller move each edge.
    public static let resizeStep: CGFloat = 30
    /// Make Smaller stops here.
    public static let minimumSize = CGSize(width: 320, height: 200)

    /// Where `action` puts a window on `screen` (its visible frame: no menu bar, no Dock), or nil for
    /// the actions that need more than one screen or a memory (displays, restore).
    public static func frame(for action: Action, window: CGRect, screen: CGRect, step: Int, gap: CGFloat) -> CGRect? {
        let size = cycleFractions[((step % cycleFractions.count) + cycleFractions.count) % cycleFractions.count]
        func part(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat) -> CGRect {
            region(x0, y0, x1, y1, in: screen, gap: gap)
        }
        switch action {
        case .leftHalf: return part(0, 0, size, 1)
        case .rightHalf: return part(1 - size, 0, 1, 1)
        case .topHalf: return part(0, 0, 1, size)
        case .bottomHalf: return part(0, 1 - size, 1, 1)
        case .topLeft: return part(0, 0, size, 0.5)
        case .topRight: return part(1 - size, 0, 1, 0.5)
        case .bottomLeft: return part(0, 0.5, size, 1)
        case .bottomRight: return part(1 - size, 0.5, 1, 1)
        case .firstThird: return third(0, 1.0 / 3, of: screen, gap: gap)
        case .centerThird: return third(1.0 / 3, 2.0 / 3, of: screen, gap: gap)
        case .lastThird: return third(2.0 / 3, 1, of: screen, gap: gap)
        case .firstTwoThirds: return third(0, 2.0 / 3, of: screen, gap: gap)
        case .lastTwoThirds: return third(1.0 / 3, 1, of: screen, gap: gap)
        case .nextThird, .previousThird:
            let index = ((step % 3) + 3) % 3
            return third(thirds[index].from, thirds[index].to, of: screen, gap: gap)
        case .maximize: return part(0, 0, 1, 1)
        case .almostMaximize: return part(0.05, 0.05, 0.95, 0.95)
        case .center: return centered(window.size, in: screen.insetBy(dx: gap, dy: gap))
        case .larger: return resized(window, by: resizeStep, within: screen.insetBy(dx: gap, dy: gap))
        case .smaller: return resized(window, by: -resizeStep, within: screen.insetBy(dx: gap, dy: gap))
        case .nextDisplay, .previousDisplay, .restore: return nil
        }
    }

    /// A part of the screen given as fractions of its width and height. The gap is kept around the
    /// screen's edges and, halved, on each side of an inner edge, so two neighbours are one gap apart.
    /// Edges are rounded to whole points, so neighbouring parts meet exactly.
    public static func region(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat, in screen: CGRect, gap: CGFloat) -> CGRect {
        let area = screen.insetBy(dx: gap, dy: gap)
        let half = gap / 2
        let left = (area.minX + area.width * x0 + (x0 > 0 ? half : 0)).rounded()
        let right = (area.minX + area.width * x1 - (x1 < 1 ? half : 0)).rounded()
        let top = (area.minY + area.height * y0 + (y0 > 0 ? half : 0)).rounded()
        let bottom = (area.minY + area.height * y1 - (y1 < 1 ? half : 0)).rounded()
        return CGRect(x: left, y: top, width: right - left, height: bottom - top)
    }

    /// Thirds run along the screen's long side: columns on a landscape screen, rows on a portrait one.
    public static func third(_ from: CGFloat, _ to: CGFloat, of screen: CGRect, gap: CGFloat) -> CGRect {
        screen.width >= screen.height
            ? region(from, 0, to, 1, in: screen, gap: gap)
            : region(0, from, 1, to, in: screen, gap: gap)
    }

    /// Which third the window is in now, if it is in one.
    public static func thirdIndex(of window: CGRect, in screen: CGRect, gap: CGFloat) -> Int? {
        thirds.indices.first { Planner.isClose(window, third(thirds[$0].from, thirds[$0].to, of: screen, gap: gap)) }
    }

    public static func centered(_ size: CGSize, in area: CGRect) -> CGRect {
        let width = min(size.width, area.width).rounded()
        let height = min(size.height, area.height).rounded()
        return CGRect(x: (area.midX - width / 2).rounded(), y: (area.midY - height / 2).rounded(), width: width, height: height)
    }

    /// Moves every edge out (or in) by `step`, keeping the window inside `area` and no smaller than
    /// `minimumSize`.
    public static func resized(_ window: CGRect, by step: CGFloat, within area: CGRect) -> CGRect {
        var frame = window.insetBy(dx: -step, dy: -step)
        frame.size.width = min(max(frame.width, min(minimumSize.width, window.width)), area.width)
        frame.size.height = min(max(frame.height, min(minimumSize.height, window.height)), area.height)
        frame.origin.x = window.midX - frame.width / 2
        frame.origin.y = window.midY - frame.height / 2
        return clamped(frame, to: area)
    }

    /// The same place relative to another screen: a window on the left half of one display lands on
    /// the left half of the next, whatever their sizes.
    public static func moved(_ window: CGRect, from source: CGRect, to target: CGRect) -> CGRect {
        let scaleX = target.width / source.width
        let scaleY = target.height / source.height
        let frame = CGRect(
            x: target.minX + (window.minX - source.minX) * scaleX,
            y: target.minY + (window.minY - source.minY) * scaleY,
            width: min(window.width * scaleX, target.width),
            height: min(window.height * scaleY, target.height))
        return clamped(frame, to: target)
    }

    /// Shifts the frame (never resizing it beyond the area) so it lies inside `area`.
    public static func clamped(_ frame: CGRect, to area: CGRect) -> CGRect {
        let width = min(frame.width, area.width)
        let height = min(frame.height, area.height)
        let x = min(max(frame.minX, area.minX), area.maxX - width)
        let y = min(max(frame.minY, area.minY), area.maxY - height)
        return CGRect(x: x.rounded(), y: y.rounded(), width: width.rounded(), height: height.rounded())
    }
}
