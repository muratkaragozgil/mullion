<div align="center">

<img src="docs/icon.png" width="128" height="128" alt="Mullion's icon: a dark window frame divided into panes by its mullion, the left half lit in amber and the right half split into two glass quarters">

# Mullion

**Keyboard window management for the Mac.**

Send the window in front to a half, a corner, a third, the middle of the screen or the next display,
with one shortcut. Press it again for two thirds, then one third. Spectacle's keys out of the box.

[![Download](https://img.shields.io/github/v/release/muratkaragozgil/mullion?label=download&color=F59E0B)](https://github.com/muratkaragozgil/mullion/releases/latest)
[![macOS](https://img.shields.io/badge/macOS-14%2B-000000?logo=apple&logoColor=white)](#install)
[![Swift](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)](#build-from-source)
[![Dependencies](https://img.shields.io/badge/dependencies-none-2EA44F)](#how-it-is-put-together)
[![Network](https://img.shields.io/badge/network-none-2EA44F)](#privacy)
[![Keystrokes](https://img.shields.io/badge/keystroke%20watching-none-2EA44F)](#privacy)
[![License](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

<img src="docs/screenshots/layouts.png" width="100%" alt="A sheet of sixteen layouts, each a small screen with the window's place lit in amber and its shortcut in keycaps: the four halves, the four corners, previous and next third, maximize, center, make smaller, make larger, next display and restore">

</div>

Mullion is a native Mac app written from scratch with Apple's frameworks only (AppKit, SwiftUI,
ApplicationServices and Carbon). No third-party code, no network access, no account. It moves
windows through Accessibility, only when you press one of its shortcuts, and it never watches what
you type.

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/cycle.png" alt="Three small screens: pressing Option-Command-Left Arrow once gives the left half, again gives the left two thirds, a third time the left third"></td>
    <td width="50%"><img src="docs/screenshots/settings-shortcuts.png" alt="Settings, Shortcuts pane: every action with a picture of where it puts the window, its shortcut and a button to remove it"></td>
  </tr>
  <tr>
    <td><b>Press again.</b> A half or a corner steps through ½, ⅔ and ⅓ of the screen.</td>
    <td><b>Shortcuts.</b> 23 actions, every shortcut yours to change or remove.</td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/settings-general.png" alt="Settings, General pane: Accessibility granted, the size cycle switch, the gap between windows and Open at login"></td>
    <td><img src="docs/screenshots/settings-about.png" alt="Settings, About pane: Mullion's icon and version, and its promises: no network access, no third-party code, only the window in front, no keystroke monitoring, no updater or analytics"></td>
  </tr>
  <tr>
    <td><b>Settings.</b> Gaps between windows, the size cycle, and which shortcuts another app holds.</td>
    <td><b>Promises.</b> What Mullion does and doesn't do, and <a href="#privacy">how each is checked</a>.</td>
  </tr>
</table>

## Features

| Feature | What it does |
|---|---|
| **Halves** | Left, right, top and bottom half. Pressing the same shortcut again gives two thirds, then one third, then a half again |
| **Corners** | The four quarters, cycling through widths the same way |
| **Thirds** | Next and previous third walk across the screen (columns on a landscape screen, rows on a portrait one); first, center and last third and both two-thirds can have shortcuts too |
| **Whole screen** | Maximize, almost maximize, center (keeping the size) |
| **Size** | Make larger and smaller by 30 points on every edge, staying on the screen |
| **Displays** | Move to the next or previous display, keeping the window's place: a left half stays a left half |
| **Restore** | Back to where the window was before Mullion first moved it, however many moves ago |
| **Gaps** | 0 to 24 points between windows and around the screen's edges |
| **Menu bar** | Every action with its shortcut and a picture of where it puts the window. Choosing one acts on the window in front. Hide the icon in Settings (or ⌘-drag it away) and the shortcuts keep working |
| **Conflicts** | Shows which of its shortcuts another app (Raycast, Rectangle, Magnet…) already holds |

### Shortcuts

Spectacle's, which Rectangle and Raycast offer too. Every one can be changed or removed in
Settings → Shortcuts.

| Shortcut | Action |
|---|---|
| ⌥⌘← · ⌥⌘→ · ⌥⌘↑ · ⌥⌘↓ | Left, right, top, bottom half (again: ⅔, then ⅓) |
| ⌃⌘← · ⌃⌘→ | Top left, top right |
| ⌃⇧⌘← · ⌃⇧⌘→ | Bottom left, bottom right |
| ⌃⌥← · ⌃⌥→ | Previous third, next third |
| ⌥⌘F | Maximize |
| ⌥⌘C | Center |
| ⌃⌥⇧← · ⌃⌥⇧→ | Make smaller, make larger |
| ⌃⌥⌘← · ⌃⌥⌘→ | Previous display, next display |
| ⌥⌘Z | Restore |

## Install

1. Download the `.dmg` from the [latest release](https://github.com/muratkaragozgil/mullion/releases/latest),
   open it and drag Mullion to Applications.
2. Open Mullion. It is signed but not notarized, so the first time macOS says it can't verify the
   app: click **Done**, then go to System Settings → Privacy & Security and click **Open Anyway**
   next to Mullion. (Or build it yourself, below.)
3. Mullion asks for **Accessibility**, which is how one app moves another app's windows: System
   Settings → Privacy & Security → Accessibility, turn Mullion on.
4. If Raycast, Rectangle or Magnet use the same shortcuts, Settings → General lists the ones they
   hold. Remove them there, or give Mullion other keys.

The app is universal (Apple silicon and Intel) and needs macOS 14 or later.

## Privacy

Mullion has no network code at all: no cloud, no updater, no analytics, no crash reports. Each
promise is kept by the code and checked by the build or the app itself:

| Promise | How it holds | How it is checked |
|---|---|---|
| No network | There is no networking code. Mullion can't be sandboxed: the App Sandbox stops the Accessibility calls that move other apps' windows (they fail with `kAXErrorCannotComplete`, even with Accessibility granted), so like Facet it runs unsandboxed with no entitlements at all | `scripts/audit.sh` fails the build on a networking API in the source or a networking function in the binary |
| No keystroke watching | Each shortcut is registered with macOS through Carbon's `RegisterEventHotKey`, which tells Mullion about that key combination and nothing else. No event tap, no global event monitor, no HID access | `audit.sh` fails the build if any of them appears in the source or the binary |
| Only the window in front, only on a shortcut | Mullion reads and sets the position and size of the focused window (and whether it is full screen or resizable) when you press a shortcut or choose a menu item. It never reads window titles or contents | |
| No third-party code | `Package.swift` has no dependencies | `audit.sh` fails on a dependency, a `Package.resolved`, a library outside `/System` and `/usr/lib`, an unexpected file in the bundle, or any entitlement |
| Keeps nothing | Its settings in its preferences, nothing else on disk. What Restore needs is held in memory and gone when Mullion quits | |

`Mullion --self-test` checks a signed build from the inside: no entitlements, shortcuts register, and,
once Accessibility is granted, it moves a window of a helper it starts itself (never one of yours)
to a half, two thirds, the center and the whole screen, then restores it.

## Build from source

Requirements: Xcode 27 or later.

```sh
git clone https://github.com/muratkaragozgil/mullion.git
cd mullion
swift test
```

**With your own certificate** (recommended: macOS keeps the Accessibility permission across
rebuilds), copy `Config/Signing.local.example` to `Config/Signing.local`, name your Apple Development
certificate in it, then:

```sh
scripts/install.sh
```

That builds a universal release, signs it with the hardened runtime, runs the audit, replaces
`/Applications/Mullion.app` and opens it.

**Without a certificate**, the same scripts sign ad hoc (macOS asks for Accessibility again after
each rebuild). `scripts/build.sh` only builds into `build/`.

`scripts/make-dmg.sh` (add `--adhoc` without a certificate) builds the disk image in `dist/`.
`swift scripts/make-icon.swift Resources/AppIcon.icns docs/icon.png` redraws the icon, which is made
in code, and `scripts/snapshot.sh` redraws these pictures; the layout sheet is drawn by the same code
that moves windows. To run the self-test with the app's own Accessibility permission (not your
terminal's), start it through Launch Services:
`open -W --stdout /dev/stdout /Applications/Mullion.app --args --self-test`.

## How it is put together

A Swift package with no dependencies: a library that holds everything testable, and the app.

| Folder | What lives there |
|---|---|
| `Sources/MullionCore` | The actions, the layouts (halves, thirds, corners, gaps, displays), the ½ → ⅔ → ⅓ cycle and what Restore remembers. No AppKit, no Accessibility; what `swift test` covers |
| `Sources/Mullion` | The app: Accessibility (reading and moving the window in front), global shortcuts (Carbon), the menu bar item, Settings, the self-test and the picture renderer |
| `Resources` | `Info.plist`, the (empty) entitlements and the icon |
| `scripts` | Build, audit, install, disk image, icon, pictures |

## License

[MIT](LICENSE) © 2026 Murat Karagozgil
