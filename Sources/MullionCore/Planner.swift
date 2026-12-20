import CoreGraphics

/// What Mullion remembers about a window it has placed: where it was before, and what it did last.
public struct WindowMemory: Sendable, Equatable {
    /// The frame the window had before Mullion first moved it; Restore goes back here.
    public var original: CGRect
    public var lastAction: Action
    public var step: Int
    /// The frame the window actually took after the last action (apps may round or limit sizes).
    public var lastResult: CGRect

    public init(original: CGRect, lastAction: Action, step: Int, lastResult: CGRect) {
        self.original = original
        self.lastAction = lastAction
        self.step = step
        self.lastResult = lastResult
    }
}

public struct Plan: Sendable, Equatable {
    public var target: CGRect
    /// What to remember once the window has moved; nil to forget the window.
    public var memory: WindowMemory?
}

/// Decides where a window goes. Pure: no Accessibility, no AppKit, so all of it is tested.
public enum Planner {
    /// How far a window may be from where Mullion put it and still count as untouched since.
    public static let tolerance: CGFloat = 12

    public static func isClose(_ a: CGRect, _ b: CGRect, tolerance: CGFloat = tolerance) -> Bool {
        abs(a.minX - b.minX) <= tolerance && abs(a.minY - b.minY) <= tolerance
            && abs(a.width - b.width) <= tolerance && abs(a.height - b.height) <= tolerance
    }

    /// The screen the window is mostly on, or the nearest one when it is on none.
    public static func screenIndex(for window: CGRect, in screens: [CGRect]) -> Int? {
        guard !screens.isEmpty else { return nil }
        var best = 0
        var bestArea: CGFloat = 0
        for (index, screen) in screens.enumerated() {
            let overlap = screen.intersection(window)
            let area = overlap.isNull ? 0 : overlap.width * overlap.height
            if area > bestArea {
                best = index
                bestArea = area
            }
        }
        if bestArea > 0 { return best }
        let center = CGPoint(x: window.midX, y: window.midY)
        func distance(_ screen: CGRect) -> CGFloat {
            hypot(screen.midX - center.x, screen.midY - center.y)
        }
        return screens.indices.min { distance(screens[$0]) < distance(screens[$1]) }
    }

    /// Where `action` sends a window at `window`, given the visible frames of the screens and what
    /// Mullion remembers about this window. Nil when there is nothing to do.
    public static func plan(_ action: Action, window: CGRect, screens: [CGRect], memory: WindowMemory?, options: LayoutOptions) -> Plan? {
        guard let index = screenIndex(for: window, in: screens) else { return nil }
        let screen = screens[index]
        // Still where Mullion left it? Then this press continues what the last one started.
        let previous = memory.flatMap { isClose(window, $0.lastResult) ? $0 : nil }
        let original = previous?.original ?? window

        func remembered(_ target: CGRect, step: Int = 0) -> Plan {
            Plan(target: target, memory: WindowMemory(original: original, lastAction: action, step: step, lastResult: target))
        }

        switch action {
        case .restore:
            guard let previous else { return nil }
            return Plan(target: previous.original, memory: nil)

        case .nextDisplay, .previousDisplay:
            guard screens.count > 1 else { return nil }
            let offset = action == .nextDisplay ? 1 : screens.count - 1
            return remembered(Layout.moved(window, from: screen, to: screens[(index + offset) % screens.count]))

        case .nextThird, .previousThird:
            let move = action == .nextThird ? 1 : 2
            let step: Int
            if let previous, previous.lastAction == .nextThird || previous.lastAction == .previousThird {
                step = (previous.step + move) % 3
            } else if let current = Layout.thirdIndex(of: window, in: screen, gap: options.gap) {
                step = (current + move) % 3
            } else {
                step = action == .nextThird ? 0 : 2
            }
            guard let target = Layout.frame(for: action, window: window, screen: screen, step: step, gap: options.gap) else { return nil }
            return remembered(target, step: step)

        default:
            var step = 0
            if action.cyclesThroughSizes, options.cycleSizes, let previous, previous.lastAction == action {
                step = (previous.step + 1) % Layout.cycleFractions.count
            }
            guard let target = Layout.frame(for: action, window: window, screen: screen, step: step, gap: options.gap) else { return nil }
            return remembered(target, step: step)
        }
    }
}
