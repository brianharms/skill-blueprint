# /blueprint

> ## ⚠️ Before you start
>
> Your AI agent can install this skill (copy into `~/.claude/skills/blueprint/`, then restart Claude Code to load it). A few things need **you** or your environment:
>
> - For the web overlay: either a **Claude-in-Chrome MCP** connected, or you paste one JS file into your browser console (the skill walks you through it). For SwiftUI: you copy one file into your project.


UI layout debug overlay for web + SwiftUI — see every element's outline, padding, alignment, dimensions, and gaps without leaving your project.

## What it does

`/blueprint` drops a color-coded layout inspector on top of your running UI so you can *see* how it's actually laid out — not how you think it is. Five toggleable layers reveal element outlines and coordinates, padding and margins, flex/stack alignment, width/height measurements, and the gaps between flex/grid children. It works in two worlds: a zero-dependency JavaScript overlay for any web or Electron app, and a single-file SwiftUI modifier for iOS and macOS. Invoke it in Claude Code, point it at the view you're debugging, and Claude detects your platform and wires up the overlay for you.

Think of it as the browser's "Inspect Element" box model, generalized to every element at once — and ported to SwiftUI, where no such tool exists.

## Install

This is a Claude Code skill. Install it by placing the folder at `~/.claude/skills/blueprint/` so that `~/.claude/skills/blueprint/SKILL.md` exists.

Clone the repo and copy it in:

```bash
git clone https://github.com/brianharms/skill-blueprint.git
mkdir -p ~/.claude/skills
cp -R skill-blueprint ~/.claude/skills/blueprint
```

Or, if you downloaded the repo as a ZIP, unzip it and move the folder:

```bash
mv ~/Downloads/skill-blueprint ~/.claude/skills/blueprint
```

Verify the layout — Claude reads `SKILL.md` and expects the `web/` and `swift/` companion files beside it:

```
~/.claude/skills/blueprint/
├── SKILL.md
├── web/blueprint.js
└── swift/Blueprint.swift
```

There is no build step and no install script. Once the folder is in place, restart Claude Code (or start a new session) and invoke the skill by typing `/blueprint` in any project.

## Usage

In Claude Code, from inside the project you want to inspect:

```
/blueprint
```

You can also point it at a specific view:

```
/blueprint login page
/blueprint settings screen
```

Claude detects whether you're in a web/Electron project (`package.json`, `.html`, Vite config) or a Swift/SwiftUI project (`Package.swift`, `.xcodeproj`, `.xcworkspace`), then sets up the overlay.

**Web / Electron.** If the Claude-in-Chrome MCP is connected, Claude injects `web/blueprint.js` straight into your active browser tab and calls `UIBlueprint.activate()` — no file changes, instant. Otherwise it either adds a `<script>` tag to your HTML, or hands you the file contents to paste into the DevTools console and run `UIBlueprint.activate()` yourself.

The web API:

```js
UIBlueprint.activate();                       // overlay everything
UIBlueprint.activate({ selector: '.card' });  // scope to matching elements
UIBlueprint.toggle();
UIBlueprint.deactivate();
```

**SwiftUI.** Claude copies `swift/Blueprint.swift` into your target's source directory and adds the `.blueprint()` modifier to the view you're debugging:

```swift
struct ContentView: View {
    var body: some View {
        VStack {
            Text("Hello")
            Text("World")
        }
        .blueprint()
    }
}
```

On macOS the overlay is keyboard-driven; on iOS, shake the device to toggle it, then use the floating control strip that appears at the bottom of the screen.

**Keyboard controls** (web, and macOS for SwiftUI):

| Key | Layer | Shows |
|-----|-------|-------|
| `1` | Red — Outlines | Element borders + position coordinates |
| `2` | Yellow — Padding | Padding/margin regions with values |
| `3` | Blue — Alignment | Flex/stack direction, justify, align, grid, position, z-index |
| `4` | Magenta — Dimensions | Width/height measurement lines |
| `5` | Green — Gaps | Gap/spacing between flex/grid children |
| `0` | Labels | Toggle all text labels on/off |
| `` ` `` (backtick) | All | Hide every layer; press again to restore |
| `Esc` | Off | Deactivate the overlay entirely |

A small HUD in the bottom-left shows which layers are currently lit.

## Requirements / Dependencies

- **Claude Code CLI** — this is a skill; it's invoked with `/blueprint` inside Claude Code.
- **Web path:** any modern browser (or Electron's renderer). The overlay is plain ES5 JavaScript with zero dependencies and runs anywhere a console does. For one-shot, no-edit injection, the **Claude-in-Chrome MCP** is recommended but optional — without it, Claude falls back to a `<script>` tag or a console paste.
- **SwiftUI path:** **iOS 17+ or macOS 14+** (the modifier uses the `@Observable` macro, `@Entry`, and `onKeyPress`). Xcode and a Swift project. The shake-to-toggle gesture is iOS-only; macOS uses keyboard shortcuts. `Blueprint.swift` is a single file with no third-party dependencies.

No external packages, no network access, nothing to compile ahead of time.

## For AI coding agents

This section is for an agent working **on** the skill itself.

**Repo layout** (also the installed layout under `~/.claude/skills/blueprint/`):

```
SKILL.md              # the contract Claude reads when /blueprint is invoked
web/blueprint.js      # the web/Electron overlay — IIFE exposing window.UIBlueprint
swift/Blueprint.swift # the SwiftUI overlay — `.blueprint()` View modifier
LICENSE               # MIT
.gitignore
README.md             # this file
```

**`SKILL.md` is the contract.** Its YAML frontmatter (`name`, `description`, `argument-hint`, `user-invocable`) is what Claude Code uses to surface and trigger the skill; the body is the step-by-step procedure Claude follows — detect platform, then run the web path (Chrome MCP injection → script tag → console paste, in that order) or the Swift path (copy the file, add `.blueprint()`). If you change how the tool is activated, change `SKILL.md` to match, or Claude will give users stale instructions. The `description` field is the trigger surface — edit it carefully; it's what decides whether `/blueprint`, "show layout", "debug layout", etc. fire the skill.

**How to test a change:** install into `~/.claude/skills/blueprint/` (see Install), start a fresh Claude Code session, and invoke `/blueprint` in a real web project and a real SwiftUI project. For the web overlay you can skip Claude entirely — open any page, paste the contents of `web/blueprint.js` into the DevTools console, and run `UIBlueprint.activate()`. For the Swift overlay, drop `Blueprint.swift` into a sample app, add `.blueprint()`, and exercise the keys (macOS) or shake + control strip (iOS). There is no test harness; verification is visual — confirm each layer renders and each key toggles correctly.

**Invariants — do not break these:**

- **Keep the web and Swift behaviors in sync.** Both implement the same five layers with the same meaning and the same color assignments (1=red outlines, 2=yellow padding, 3=blue alignment, 4=magenta dimensions, 5=green gaps), the same `0` labels toggle, the same backtick save/restore-all behavior, and the same `Esc` deactivate. The dimension magenta is specifically `#d926d9` (`Color(red: 0.85, green: 0.15, blue: 0.85)` in Swift, `#ff00ff`-family in CSS) and the gap green is `#00cc66` — when you touch one platform's colors or controls, mirror the change in the other and in the layer tables in both `SKILL.md` and this README.
- **Web overlay must stay zero-dependency and self-contained.** `web/blueprint.js` is a single IIFE that attaches exactly one global, `window.UIBlueprint`, with `activate(options?)`, `deactivate()`, and `toggle(options?)`. It has to survive being pasted raw into a console, so keep it ES5-safe (no imports, no build step) and keep every injected node tagged with the `data-uibp` attribute / `bp-label` class so cleanup in `removeAllOverlays()` and the `getTargetElements` filter never measure or destroy the overlay's own elements.
- **Swift overlay must stay a single drop-in file with no third-party dependencies.** `swift/Blueprint.swift` is copied verbatim into users' projects; it must compile standalone on iOS 17+/macOS 14+. Preserve the public surface: the `extension View { func blueprint() }` modifier is the only thing users touch. Keep the `#if os(iOS)` / `#if os(macOS)` and `canImport(UIKit)` / `canImport(AppKit)` branches intact — the file targets both platforms from one source.
- **`activate()` is non-destructive.** It saves and restores original outlines and `position` values (`originalOutlines` / `originalPositions` in JS) and `deactivate()` must leave the page exactly as it found it. Don't introduce mutations that aren't reverted.

When in doubt, treat `SKILL.md` as the source of truth for *what Claude does*, and the two companion files as the source of truth for *what the overlay does* — and keep all three describing the same tool.

## License

MIT © 2026 Brian Harms / Ritual Industries — [ritual.industries](https://ritual.industries)
