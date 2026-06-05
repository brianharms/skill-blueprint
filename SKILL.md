---
name: blueprint
description: "Activate UI Blueprint mode to visualize layout structure. Use when the user says 'blueprint', 'show layout', 'debug layout', 'visualize UI', 'show dimensions', 'show padding', or wants to understand/debug UI element positioning."
user-invocable: true
argument-hint: "[target page or view, e.g., 'login page', 'settings screen']"
---

# UI Blueprint Skill

When activated, inject or apply the UI Blueprint overlay to help the user visualize and debug layout structure in their current project.

## Step 1: Detect Platform

Determine the project type by checking for platform-specific files:

- **Swift/SwiftUI**: Look for `Package.swift`, any `.xcodeproj` bundle, or any `.xcworkspace` bundle in the project root or nearby directories.
- **Web/Electron**: Look for `package.json`, `.html` files, or `electron.vite.config.ts` in the project root.
- **Ambiguous**: If markers for both platforms are present or neither is found, ask the user which platform they are targeting.

---

## Step 2a: Web / Electron Path

The blueprint tool lives at ``web/blueprint.js` (in this repo)`.

Try the following options in order of preference:

### Option A: Claude-in-Chrome MCP Injection (preferred)

If the Claude-in-Chrome MCP server is available, use `mcp__claude-in-chrome__javascript_tool` to inject the full contents of ``web/blueprint.js` (in this repo)` directly into the active browser tab, then execute:

```js
UIBlueprint.activate();
```

This requires no file changes and works instantly.

### Option B: Script Tag Injection

If Claude-in-Chrome is not available but you have access to the project's HTML files, add a script tag to the target HTML file:

```html
<script src="/path/to/blueprint.js"></script>
<script>UIBlueprint.activate();</script>
```

Adjust the `src` path to be correct relative to the HTML file, or use an absolute path like ``./web/blueprint.js`` during local development.

### Option C: Manual Console Paste

If neither of the above options is feasible, tell the user:

> You can activate the blueprint overlay manually by copying the contents of ``web/blueprint.js` (in this repo)` and pasting them into your browser's developer console, then running `UIBlueprint.activate()`.

### Keyboard Controls (Web)

After activation, inform the user of the keyboard controls:

- **1** -- Toggle Red layer (element outlines + position coordinates)
- **2** -- Toggle Yellow layer (padding/margin visualization)
- **3** -- Toggle Blue layer (alignment info: flex/stack direction, justify, align)
- **4** -- Toggle Magenta layer (width/height dimension lines)
- **5** -- Toggle Green layer (gap/spacing visualization between flex/grid children)
- **0** -- Toggle text labels on/off
- **`** (backtick) -- Toggle all layers on/off (hide everything, press again to restore)
- **Escape** -- Deactivate the blueprint overlay entirely

---

## Step 2b: Swift / SwiftUI Path

The blueprint modifier lives at ``swift/Blueprint.swift` (in this repo)`.

### Setup

1. Copy `Blueprint.swift` from ``swift/Blueprint.swift` (in this repo)` into the project's source directory (typically alongside other Swift files in the main target).
2. Add the `.blueprint()` modifier to the target view the user wants to debug. For example:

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

### Controls (Swift)

Inform the user of the available controls:

- **macOS**: Use keyboard shortcuts just like the web version:
  - **1** -- Toggle Red layer (outlines + positions)
  - **2** -- Toggle Yellow layer (padding/margins)
  - **3** -- Toggle Blue layer (alignment info)
  - **4** -- Toggle Magenta layer (dimensions)
  - **5** -- Toggle Green layer (gaps/spacing)
  - **0** -- Toggle text labels on/off
  - **`** (backtick) -- Toggle all layers on/off
  - **Escape** -- Deactivate blueprint entirely

- **iOS**: Shake the device to toggle the blueprint on/off. Once active, use the floating control strip that appears on screen to toggle individual layers.

---

## Layer Reference

| Key | Color   | Layer      | Shows                                          |
|-----|---------|------------|-------------------------------------------------|
| 1   | Red     | Outlines   | Element borders + position coordinates          |
| 2   | Yellow  | Padding    | Padding/margin regions with values              |
| 3   | Blue    | Alignment  | Flex/stack direction, justify, align, grid info |
| 4   | Magenta | Dimensions | Width/height measurement lines                  |
| 5   | Green   | Gaps       | Gap/spacing between flex/grid children           |
| 0   | --      | Labels     | Toggle text labels on/off                       |
| `   | --      | --         | Toggle all layers on/off                        |
| Esc | --      | --         | Deactivate blueprint entirely                   |

---

## Full Documentation

Refer to ``README.md` (in this repo)` for complete documentation including API reference, advanced options, and architecture details.
