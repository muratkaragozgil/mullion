import Foundation

/// Everything Mullion can do to a window.
public enum Action: String, CaseIterable, Codable, Sendable, Identifiable {
    case leftHalf, rightHalf, topHalf, bottomHalf
    case topLeft, topRight, bottomLeft, bottomRight
    case firstThird, centerThird, lastThird, firstTwoThirds, lastTwoThirds
    case nextThird, previousThird
    case maximize, almostMaximize, center
    case larger, smaller
    case nextDisplay, previousDisplay
    case restore

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .leftHalf: "Left Half"
        case .rightHalf: "Right Half"
        case .topHalf: "Top Half"
        case .bottomHalf: "Bottom Half"
        case .topLeft: "Top Left"
        case .topRight: "Top Right"
        case .bottomLeft: "Bottom Left"
        case .bottomRight: "Bottom Right"
        case .firstThird: "First Third"
        case .centerThird: "Center Third"
        case .lastThird: "Last Third"
        case .firstTwoThirds: "First Two Thirds"
        case .lastTwoThirds: "Last Two Thirds"
        case .nextThird: "Next Third"
        case .previousThird: "Previous Third"
        case .maximize: "Maximize"
        case .almostMaximize: "Almost Maximize"
        case .center: "Center"
        case .larger: "Make Larger"
        case .smaller: "Make Smaller"
        case .nextDisplay: "Next Display"
        case .previousDisplay: "Previous Display"
        case .restore: "Restore"
        }
    }

    public enum Group: String, CaseIterable, Sendable {
        case halves = "Halves"
        case corners = "Corners"
        case thirds = "Thirds"
        case whole = "Whole Screen"
        case size = "Size"
        case displays = "Displays"
        case history = "Undo"
    }

    public var group: Group {
        switch self {
        case .leftHalf, .rightHalf, .topHalf, .bottomHalf: .halves
        case .topLeft, .topRight, .bottomLeft, .bottomRight: .corners
        case .firstThird, .centerThird, .lastThird, .firstTwoThirds, .lastTwoThirds, .nextThird, .previousThird: .thirds
        case .maximize, .almostMaximize, .center: .whole
        case .larger, .smaller: .size
        case .nextDisplay, .previousDisplay: .displays
        case .restore: .history
        }
    }

    /// Pressing these again steps the window through ½, ⅔ and ⅓ of the screen.
    public var cyclesThroughSizes: Bool {
        switch group {
        case .halves, .corners: true
        default: false
        }
    }

    /// Whether the action changes the window's size, and so needs a resizable window.
    public var resizes: Bool {
        switch self {
        case .center, .nextDisplay, .previousDisplay, .restore: false
        default: true
        }
    }
}
