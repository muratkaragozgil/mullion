import CoreGraphics
import Testing
@testable import MullionCore

/// A 1512 × 944 visible frame below a 38-point menu bar, as on a 14-inch MacBook Pro.
let laptop = CGRect(x: 0, y: 38, width: 1512, height: 944)
/// A 2560 × 1415 display to the laptop's right.
let external = CGRect(x: 1512, y: 25, width: 2560, height: 1415)
let window = CGRect(x: 200, y: 200, width: 700, height: 500)

func frame(_ action: Action, step: Int = 0, gap: CGFloat = 0, on screen: CGRect = laptop, window: CGRect = window) -> CGRect? {
    Layout.frame(for: action, window: window, screen: screen, step: step, gap: gap)
}

@Suite("Layouts")
struct LayoutTests {
    @Test("Halves split the visible frame exactly")
    func halves() {
        #expect(frame(.leftHalf) == CGRect(x: 0, y: 38, width: 756, height: 944))
        #expect(frame(.rightHalf) == CGRect(x: 756, y: 38, width: 756, height: 944))
        #expect(frame(.topHalf) == CGRect(x: 0, y: 38, width: 1512, height: 472))
        #expect(frame(.bottomHalf) == CGRect(x: 0, y: 510, width: 1512, height: 472))
    }

    @Test("Further presses step through two thirds and one third")
    func cycleSteps() {
        #expect(frame(.leftHalf, step: 1) == CGRect(x: 0, y: 38, width: 1008, height: 944))
        #expect(frame(.leftHalf, step: 2) == CGRect(x: 0, y: 38, width: 504, height: 944))
        #expect(frame(.rightHalf, step: 1) == CGRect(x: 504, y: 38, width: 1008, height: 944))
        #expect(frame(.rightHalf, step: 2) == CGRect(x: 1008, y: 38, width: 504, height: 944))
    }

    @Test("Corners are quarters")
    func corners() {
        #expect(frame(.topLeft) == CGRect(x: 0, y: 38, width: 756, height: 472))
        #expect(frame(.bottomRight) == CGRect(x: 756, y: 510, width: 756, height: 472))
    }

    @Test("Thirds are columns on a landscape screen and rows on a portrait one")
    func thirds() {
        #expect(frame(.firstThird) == CGRect(x: 0, y: 38, width: 504, height: 944))
        #expect(frame(.centerThird) == CGRect(x: 504, y: 38, width: 504, height: 944))
        #expect(frame(.lastTwoThirds) == CGRect(x: 504, y: 38, width: 1008, height: 944))
        let portrait = CGRect(x: 0, y: 0, width: 900, height: 1500)
        #expect(frame(.firstThird, on: portrait) == CGRect(x: 0, y: 0, width: 900, height: 500))
    }

    @Test("Maximize fills the visible frame; Almost Maximize leaves a margin")
    func whole() {
        #expect(frame(.maximize) == laptop)
        let almost = try! #require(frame(.almostMaximize))
        #expect(laptop.contains(almost) && almost.width < laptop.width && almost.midX == laptop.midX)
    }

    @Test("Center keeps the size and centres the window")
    func center() {
        let centered = try! #require(frame(.center))
        #expect(centered.size == window.size)
        #expect(centered.midX == laptop.midX && centered.midY == laptop.midY)
        let huge = CGRect(x: 0, y: 0, width: 4000, height: 3000)
        #expect(frame(.center, window: huge) == laptop)
    }

    @Test("A gap separates neighbours and the screen's edges")
    func gaps() {
        let left = try! #require(frame(.leftHalf, gap: 10))
        let right = try! #require(frame(.rightHalf, gap: 10))
        #expect(left.minX == 10 && left.minY == 48 && left.maxY == 972)
        #expect(right.minX - left.maxX == 10)
        #expect(right.maxX == 1502)
    }

    @Test("Make Larger grows the window inside the screen; Make Smaller stops at a minimum")
    func resizing() {
        let larger = try! #require(frame(.larger))
        #expect(larger.width == window.width + 60 && larger.height == window.height + 60)
        #expect(larger.midX == window.midX)
        let maxed = try! #require(frame(.larger, window: laptop))
        #expect(maxed == laptop)
        var shrinking = window
        for _ in 0..<50 { shrinking = Layout.frame(for: .smaller, window: shrinking, screen: laptop, step: 0, gap: 0)! }
        #expect(shrinking.size == Layout.minimumSize)
    }

    @Test("Moving to another display keeps the window's place relative to the screen")
    func displays() {
        let leftHalf = try! #require(frame(.leftHalf))
        let moved = Layout.moved(leftHalf, from: laptop, to: external)
        #expect(moved == CGRect(x: 1512, y: 25, width: 1280, height: 1415))
    }

    @Test("Converting between AppKit and Accessibility coordinates is its own inverse")
    func coordinates() {
        let appKit = CGRect(x: 100, y: 50, width: 300, height: 200)
        let ax = Coordinates.flip(appKit, mainDisplayHeight: 982)
        #expect(ax == CGRect(x: 100, y: 732, width: 300, height: 200))
        #expect(Coordinates.flip(ax, mainDisplayHeight: 982) == appKit)
    }
}

@Suite("Planner")
struct PlannerTests {
    let screens = [laptop, external]
    let options = LayoutOptions()

    @Test("Pressing a half again steps through ½, ⅔ and ⅓, then back")
    func cycling() throws {
        var current = window
        var memory: WindowMemory?
        var widths: [CGFloat] = []
        for _ in 0..<4 {
            let plan = try #require(Planner.plan(.leftHalf, window: current, screens: screens, memory: memory, options: options))
            current = plan.target
            memory = plan.memory
            widths.append(current.width)
        }
        #expect(widths == [756, 1008, 504, 756])
    }

    @Test("Cycling can be turned off")
    func noCycling() throws {
        let first = try #require(Planner.plan(.leftHalf, window: window, screens: screens, memory: nil, options: LayoutOptions(cycleSizes: false)))
        let second = try #require(Planner.plan(.leftHalf, window: first.target, screens: screens, memory: first.memory, options: LayoutOptions(cycleSizes: false)))
        #expect(second.target == first.target)
    }

    @Test("A window moved by hand since starts over")
    func movedByHand() throws {
        let first = try #require(Planner.plan(.leftHalf, window: window, screens: screens, memory: nil, options: options))
        let elsewhere = CGRect(x: 300, y: 300, width: 600, height: 400)
        let second = try #require(Planner.plan(.leftHalf, window: elsewhere, screens: screens, memory: first.memory, options: options))
        #expect(second.target.width == 756)
        #expect(second.memory?.original == elsewhere)
    }

    @Test("Restore goes back to the frame before the first press, however many followed")
    func restore() throws {
        var current = window
        var memory: WindowMemory?
        for action in [Action.leftHalf, .leftHalf, .maximize, .center, .larger] {
            let plan = try #require(Planner.plan(action, window: current, screens: screens, memory: memory, options: options))
            current = plan.target
            memory = plan.memory
        }
        let back = try #require(Planner.plan(.restore, window: current, screens: screens, memory: memory, options: options))
        #expect(back.target == window)
        #expect(back.memory == nil)
        #expect(Planner.plan(.restore, window: window, screens: screens, memory: nil, options: options) == nil)
    }

    @Test("A window that settled a little off where it was sent still counts as placed")
    func appRounding() throws {
        let first = try #require(Planner.plan(.leftHalf, window: window, screens: screens, memory: nil, options: options))
        // Terminal rounds to whole character cells.
        var settled = first.target
        settled.size.width -= 7
        settled.size.height -= 5
        var memory = try #require(first.memory)
        memory.lastResult = settled
        let second = try #require(Planner.plan(.leftHalf, window: settled, screens: screens, memory: memory, options: options))
        #expect(second.target.width == 1008)
    }

    @Test("Next Third walks across the screen and wraps; Previous Third walks back")
    func thirds() throws {
        var current = window
        var memory: WindowMemory?
        var positions: [CGFloat] = []
        for _ in 0..<4 {
            let plan = try #require(Planner.plan(.nextThird, window: current, screens: screens, memory: memory, options: options))
            current = plan.target
            memory = plan.memory
            positions.append(current.minX)
        }
        #expect(positions == [0, 504, 1008, 0])
        let back = try #require(Planner.plan(.previousThird, window: current, screens: screens, memory: memory, options: options))
        #expect(back.target.minX == 1008)
    }

    @Test("Next Display moves to the other screen and wraps around")
    func nextDisplay() throws {
        let there = try #require(Planner.plan(.nextDisplay, window: window, screens: screens, memory: nil, options: options))
        #expect(external.contains(there.target))
        let back = try #require(Planner.plan(.nextDisplay, window: there.target, screens: screens, memory: there.memory, options: options))
        #expect(laptop.contains(back.target))
        #expect(Planner.plan(.nextDisplay, window: window, screens: [laptop], memory: nil, options: options) == nil)
    }

    @Test("The screen a window is mostly on is the one it acts on")
    func screenChoice() {
        let straddling = CGRect(x: 1400, y: 100, width: 600, height: 400)
        #expect(Planner.screenIndex(for: straddling, in: screens) == 1)
        let lost = CGRect(x: -5000, y: -5000, width: 100, height: 100)
        #expect(Planner.screenIndex(for: lost, in: screens) == 0)
    }
}
