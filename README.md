<div align="center">
  <img src="Resources/Preview/AppIcon.png" alt="ShelfPaste App Icon" width="96" height="96" />
  <h1>ShelfPaste</h1>
  <p><strong>A fast, local-first macOS clipboard manager with visual history cards, pinboards, on-device OCR search, and a sequential paste stack.</strong></p>

  <p>
    <strong>English</strong> · <a href="README.zh-CN.md">简体中文</a>
  </p>

  <p>
    <a href="https://github.com/0xAllenChen/ShelfPaste/releases/latest"><img src="https://img.shields.io/github/v/release/0xAllenChen/ShelfPaste?label=Release&color=0071E3" alt="Latest Release" /></a>
    <img src="https://img.shields.io/badge/macOS-14%2B-0071E3?logo=apple&logoColor=white" alt="macOS 14+" />
    <img src="https://img.shields.io/badge/Swift-5.9%2B-F05138?logo=swift&logoColor=white" alt="Swift 5.9+" />
    <img src="https://img.shields.io/badge/Dependencies-Zero-2EA043" alt="Zero Dependencies" />
    <img src="https://img.shields.io/badge/Storage-100%25%20Local-6E40C9" alt="100% Local" />
  </p>

  <p>
    <a href="https://github.com/0xAllenChen/ShelfPaste/releases/latest/download/ShelfPaste-macOS-arm64.zip">Download Latest Release (Apple Silicon)</a> ·
    <a href="https://github.com/0xAllenChen/ShelfPaste/releases/latest">Release Notes</a> ·
    <a href="#quick-start">Quick Start</a> ·
    <a href="#30-second-walkthrough">30-Second Guide</a> ·
    <a href="#keyboard-shortcuts">Shortcuts</a> ·
    <a href="#faq--permissions">FAQ</a>
  </p>
</div>

<br />

<p align="center">
  <img src="Resources/Preview/Clipboard.png" alt="ShelfPaste bottom clipboard shelf showing text, image, link, and color cards" width="100%" />
</p>

Press <kbd>⇧</kbd><kbd>⌘</kbd><kbd>V</kbd> (or click the menu bar icon) from any app to slide open a visual shelf of everything you've copied. Pick a card with <kbd>←</kbd> / <kbd>→</kbd> or <kbd>⌘</kbd><kbd>1</kbd>–<kbd>9</kbd>, and press <kbd>Return</kbd> or double-click to paste right back into your active app.

Built natively in SwiftUI & AppKit with **zero third-party dependencies** and **100% offline storage**. Supports **English** and **Simplified Chinese** out of the box (follows your macOS system language automatically, or switch anytime in **Settings → General → Language**).

---

## Highlights

- **Visual Bottom Shelf** — Horizontal card layout grouped by source app color & icon. Supports plain & rich text (RTF/RTFD/HTML), links, images, hex colors (`#RGB` / `#RRGGBB` / `#RRGGBBAA`), files, and PDFs. Drag the top edge to resize or collapse into **Compact Mode**.
- **Pinboards** — Organize frequently used snippets, links, and assets into color-coded boards. Drag cards to pin or reorder; pinned clips stay safe even after history retention expires.
- **Instant Search & On-Device OCR** — Just start typing (or press <kbd>⌘</kbd><kbd>F</kbd>) to search across history and all pinboards. Filter by content type, source app, or date range (1 / 7 / 30 days). Apple Vision OCR indexes text inside newly copied images locally and lets you extract it.
- **Sequential Paste Stack** — Queue multiple clips and paste them one by one with <kbd>⌘</kbd><kbd>V</kbd>, reorder via drag-and-drop, reverse order, toggle plain text, or paste everything at once with <kbd>⌃</kbd><kbd>⌥</kbd><kbd>⌘</kbd><kbd>V</kbd>.
- **Fast Editing & Preview** — Quick Look any card with <kbd>Space</kbd> (including sandboxed web preview for links), rename (<kbd>⌘</kbd><kbd>R</kbd>), edit text or rotate/OCR images (<kbd>⌘</kbd><kbd>E</kbd>), create new text snippets (<kbd>⌘</kbd><kbd>N</kbd>), and undo edits/deletions (<kbd>⌘</kbd><kbd>Z</kbd>).
- **Privacy First** — Zero network telemetry. Automatically skips concealed, transient, auto-generated, and 1Password pasteboard items, plus a customizable per-app ignore list and one-key recording pause (<kbd>⌘</kbd><kbd>T</kbd>).

---

## Screenshots

### Search Bar & Quick-Paste Badges (<kbd>⌘</kbd><kbd>1</kbd>–<kbd>⌘</kbd><kbd>9</kbd>)
Hold <kbd>⌘</kbd> to display numbered quick-paste badges on the first nine items; press <kbd>⌘</kbd><kbd>F</kbd> again inside search to filter by content type, source app, or date range.

<p align="center">
  <img src="Resources/Preview/Search.png" alt="Search bar with filter toggle and quick-paste badges" width="100%" />
</p>

### Compact Mode
Drag the top edge of the shelf down below 216 pt to hide card headers and scan more clips in less screen space.

<p align="center">
  <img src="Resources/Preview/Compact.png" alt="Compact strip mode hiding card headers" width="88%" />
</p>

### Floating Paste Stack (<kbd>⇧</kbd><kbd>⌘</kbd><kbd>C</kbd>)
Copy items into an always-on-top floating queue, drag to reorder, reverse, or paste sequentially into forms and documents.

<p align="center">
  <img src="Resources/Preview/Stack.png" alt="Floating Paste Stack window with queued clips" width="320" />
</p>

---

## Quick Start

### Requirements
- **macOS 14 (Sonoma)** or later
- Building from source requires **Swift 5.9+** (Xcode or Apple Command Line Tools); running tests requires **Swift 6** with Swift Testing

### Option 1: Direct Download (Apple Silicon)

1. Download **`ShelfPaste-macOS-arm64.zip`** from **[GitHub Releases](https://github.com/0xAllenChen/ShelfPaste/releases/latest)** ([direct download](https://github.com/0xAllenChen/ShelfPaste/releases/latest/download/ShelfPaste-macOS-arm64.zip), with `SHA256SUMS.txt` included).
2. Unzip it and drag **`ShelfPaste.app`** into your **`/Applications`** folder.
3. Open **ShelfPaste**.

> **First-launch Gatekeeper note:** Because the prebuilt app uses ad-hoc signing (`codesign --sign -`), macOS may warn that the developer cannot be verified on first launch. Right-click `ShelfPaste.app` → **Open** (or go to **System Settings → Privacy & Security → Open Anyway**), or run:
> ```bash
> xattr -dr com.apple.quarantine /Applications/ShelfPaste.app
> ```

### Option 2: Build from Source (Apple Silicon & Intel)

```bash
git clone https://github.com/0xAllenChen/ShelfPaste.git
cd ShelfPaste
./scripts/build.sh
```

Then drag `dist/ShelfPaste.app` into `/Applications` and launch it.

> You can sign with your own developer certificate by passing `CODE_SIGN_IDENTITY`:
> ```bash
> CODE_SIGN_IDENTITY="Developer ID Application: Your Name" ./scripts/build.sh
> ```

---

## 30-Second Walkthrough

New to clipboard managers? You only need 4 steps to get productive:

1. **Copy as usual (`⌘C`)** — Copy text, screenshots, links, hex colors, or files from any app. ShelfPaste saves them locally in the background.
2. **Open the shelf (`⇧⌘V`)** — Press <kbd>⇧</kbd><kbd>⌘</kbd><kbd>V</kbd> (or click the clipboard icon in the top menu bar) to slide up the bottom shelf.
3. **Pick & paste (`Return` or `⌘1`–`⌘9`)** — Use <kbd>←</kbd> / <kbd>→</kbd> to choose a card and hit <kbd>Return</kbd> (or double-click / press <kbd>⌘</kbd><kbd>1</kbd>–<kbd>9</kbd>) to paste. Start typing anytime to search!
4. **Pin favorites** — Drag frequently used snippets onto a pinboard tab (`Important` / `Frequent`) at the top of the shelf so they stay saved forever.

> **Built-in Help:** Press <kbd>⌘</kbd><kbd>/</kbd> inside the shelf (or click **Menu Bar Icon → Right-click → Quick Guide & Shortcuts…**) anytime to open the in-app Quick Guide & Shortcut Cheatsheet.

---

## First-Time Setup

When you launch ShelfPaste for the first time, a 3-step onboarding window walks you through:

1. **Activation Shortcut** — Default is <kbd>⇧</kbd><kbd>⌘</kbd><kbd>V</kbd>. If another clipboard app (such as Paste) already occupies it, record a different shortcut right away, or open **Menu Bar Icon → Right-click → Settings… → Shortcuts** later.
2. **History Retention** — Choose how long history is kept (`1`, `7`, `30`, `90`, `365` days, or `Forever`). Items pinned to any pinboard are never expired.
3. **Direct Paste Permission (Optional)** — Click **"Open Permission Settings…"** to open macOS System Settings and allow ShelfPaste so <kbd>Return</kbd> or double-clicking pastes directly at your previous cursor position.
   - On **macOS 14–26**, this setting is under **System Settings → Privacy & Security → Accessibility**.
   - On **newer macOS (macOS 27+)**, Apple renamed this pane for productivity apps to **System Settings → Privacy & Security → System & App Protection Override**. That is completely normal — see [FAQ & Permissions](#faq--permissions) below.
   - **Skip if you prefer:** Without this permission, ShelfPaste still works smoothly — pressing <kbd>Return</kbd> copies the selected item back to your clipboard so you just press <kbd>⌘</kbd><kbd>V</kbd> manually.

If macOS prompts to allow reading from the clipboard, click **Allow** to enable automatic history recording.

---

## Keyboard Shortcuts

| Action | Shortcut / Gesture |
| --- | --- |
| Show / hide clipboard shelf | <kbd>⇧</kbd><kbd>⌘</kbd><kbd>V</kbd> / <kbd>Esc</kbd> |
| Copy to the clipboard and move to the front of history while keeping the shelf open | Click a card |
| Select card / extend selection | <kbd>←</kbd> <kbd>→</kbd> / <kbd>⇧</kbd><kbd>←</kbd> <kbd>⇧</kbd><kbd>→</kbd> (or <kbd>⇧</kbd> / <kbd>⌘</kbd> + Click) |
| Jump to first / last card / select all | <kbd>⌘</kbd><kbd>↑</kbd> / <kbd>⌘</kbd><kbd>↓</kbd> / <kbd>⌘</kbd><kbd>A</kbd> |
| Paste / paste as plain text | <kbd>Return</kbd> / <kbd>⇧</kbd><kbd>Return</kbd> (or double-click) |
| Quick-paste first 9 items | <kbd>⌘</kbd><kbd>1</kbd> – <kbd>⌘</kbd><kbd>9</kbd> (add <kbd>⇧</kbd> for plain text) |
| Copy selected item(s) without pasting | <kbd>⌘</kbd><kbd>C</kbd> |
| Search / toggle filters | Just start typing or <kbd>⌘</kbd><kbd>F</kbd>, press <kbd>⌘</kbd><kbd>F</kbd> again for filters |
| Switch focus between search & cards | <kbd>Tab</kbd> / <kbd>↓</kbd> |
| Quick Look preview / open link or file | <kbd>Space</kbd> / <kbd>⌘</kbd><kbd>O</kbd> |
| Rename / edit text or image / new text clip | <kbd>⌘</kbd><kbd>R</kbd> / <kbd>⌘</kbd><kbd>E</kbd> / <kbd>⌘</kbd><kbd>N</kbd> |
| New pinboard / switch pinboards | <kbd>⇧</kbd><kbd>⌘</kbd><kbd>N</kbd> / <kbd>⌘</kbd><kbd>←</kbd> <kbd>⌘</kbd><kbd>→</kbd> |
| Pin to a pinboard | Drag card onto a pinboard tab, or right-click → Pin |
| Delete item / undo last edit or deletion | <kbd>Delete</kbd> / <kbd>⌘</kbd><kbd>Z</kbd> |
| Open Paste Stack / paste all stacked items | <kbd>⇧</kbd><kbd>⌘</kbd><kbd>C</kbd> / <kbd>⌃</kbd><kbd>⌥</kbd><kbd>⌘</kbd><kbd>V</kbd> |
| Pause / resume clipboard recording | <kbd>⌘</kbd><kbd>T</kbd> |
| Open Quick Guide / Settings | <kbd>⌘</kbd><kbd>/</kbd> / <kbd>⌘</kbd><kbd>,</kbd> (or right-click menu bar icon) |

> **Tip:** Both vertical trackpad/mouse-wheel scrolling and horizontal scrolling scroll the card shelf smoothly. Modifier keys for Quick Paste and Plain Text Paste can be customized in **Settings → Shortcuts**.

---

## Using the Paste Stack

1. Press <kbd>⇧</kbd><kbd>⌘</kbd><kbd>C</kbd> from any app (or select cards in the shelf and press <kbd>⇧</kbd><kbd>⌘</kbd><kbd>C</kbd>) to open the floating **Paste Stack**.
2. Keep copying items normally — each copy is appended to the stack (or prepended when **Reverse Order** is toggled). You can also drag cards or external files/text straight onto the stack window.
3. With Direct Paste enabled, press <kbd>⌘</kbd><kbd>V</kbd> in your target app to pop and paste items one by one, or press <kbd>⌃</kbd><kbd>⌥</kbd><kbd>⌘</kbd><kbd>V</kbd> to paste all items at once. Once empty, the stack closes and releases <kbd>⌘</kbd><kbd>V</kbd>.

---

## Privacy & Local Data

- **Storage path:** `~/Library/Application Support/ShelfPaste/` (created with `0700` owner-only permissions).
- **Sensitive items skipped automatically:** Pasteboard entries tagged with `org.nspasteboard.ConcealedType`, `org.nspasteboard.TransientType`, `org.nspasteboard.AutoGeneratedType`, `com.agilebits.onepassword`, or `de.petermaurer.TransientPasteboardType` are ignored.
- **Per-app exclusions & OCR control:** Add ignored apps or disable on-device image OCR anytime in **Settings → Privacy**.
- **File items:** Store file paths and pasteboard representations; the original files must remain at an accessible path on disk.

---

## FAQ & Permissions

<details>
<summary><strong>Why does macOS ask for "System &amp; App Protection Override" (or "Accessibility")? Is it safe?</strong></summary>

- **It is a standard macOS rename, not a bug:** On macOS 14–26, sending simulated keyboard shortcuts (<kbd>⌘</kbd><kbd>V</kbd>) requires **Privacy & Security → Accessibility**. On newer macOS versions (macOS 27+), Apple renamed that pane for non-assistive automation/utility apps (such as clipboard managers, launchers, and window managers) to **System & App Protection Override** (`系统与 App 保护覆盖`), reserving "Accessibility" strictly for screen readers and voice control.
- **Why ShelfPaste asks for it:** Only to send <kbd>⌘</kbd><kbd>V</kbd> to your active app when **Direct Paste** is enabled. ShelfPaste is open-source, 100% local, and makes zero network requests.
- **It is completely optional:** If you prefer not to grant this permission, simply skip it or turn off **Direct Paste** in Settings. Selecting a card will copy it to the system clipboard, and you can press <kbd>⌘</kbd><kbd>V</kbd> yourself.

</details>

<details>
<summary><strong>Direct Paste stopped working after updating or rebuilding ShelfPaste</strong></summary>

Because local builds use ad-hoc signing (`codesign --sign -`), macOS ties the permission to the exact binary signature. Open **System Settings → Privacy & Security → Accessibility** (or **System & App Protection Override**), select **ShelfPaste**, click **`-`** to remove the old entry, and re-add/enable the new app.

</details>

<details>
<summary><strong>macOS says ShelfPaste cannot be opened / developer cannot be verified</strong></summary>

Right-click `ShelfPaste.app` → **Open** (or go to **System Settings → Privacy & Security → Open Anyway**), or clear the download quarantine attribute in Terminal:
```bash
xattr -dr com.apple.quarantine /Applications/ShelfPaste.app
```
Alternatively, build directly from source with `./scripts/build.sh` (no quarantine flag).

</details>

<details>
<summary><strong><code>⇧⌘V</code> conflicts with Paste or another app</strong></summary>

Click the ShelfPaste clipboard icon in the top menu bar (or right-click it → **Settings…**), open the **Shortcuts** tab, and record any combination you prefer.

</details>

---

## Development & Testing

Run the automated test suite (covers clipboard round-trips, sensitive-type filtering, pinboards, retention expiry, search, undo, keyboard navigation, paste stack, and SwiftUI shelf layout using isolated temporary pasteboards and directories):

```bash
./scripts/test.sh
```

Regenerate all preview screenshots in `Resources/Preview/`:

```bash
SHELFPASTE_PREVIEW_DIR="$PWD/Resources/Preview" ./scripts/test.sh
```

---

## Scope & Credits

ShelfPaste is an independent, local-only macOS implementation inspired by Paste's bottom-shelf workflow and keyboard ergonomics, featuring an original app icon and zero external dependencies. Cloud features such as iCloud multi-device sync, shared pinboards, and smart suggestions are currently out of scope.

Reference documentation from Paste: [Paste on Mac Help](https://pasteapp.io/help/paste-on-mac) · [Keyboard Shortcuts](https://pasteapp.io/help/keyboard-shortcuts)
