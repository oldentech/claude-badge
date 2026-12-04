# Claude Badge: see which Claude Desktop profile you are in (macOS)

**Claude Badge is a small, free, open-source macOS app that shows a colored name badge in the title bar of Claude Desktop and in the macOS menu bar.** If you run several Claude Desktop apps side by side (for example a personal and a work account, or one profile per client), the badge tells you at a glance which account the window in front of you belongs to. It is written in Swift (AppKit), has no dependencies, needs no Accessibility permission for its default behavior and makes no network requests.

![Three Claude Desktop windows, each with a colored badge centered in the title bar: Claude Personal (orange), Claude Work (blue), Claude Client (green)](docs/preview.svg)

## Contents

- [Features](#features)
- [Requirements](#requirements)
- [Installation](#installation)
- [Configuration](#configuration)
- [Usage](#usage)
- [How it works](#how-it-works)
- [Uninstall](#uninstall)
- [Troubleshooting](#troubleshooting)
- [FAQ](#faq)
- [Contributing](#contributing)
- [License and disclaimer](#license-and-disclaimer)

## Features

- **Colored badge per app or profile.** Each configured app gets its own name and color, for example "Claude Personal" in orange and "Claude Work" in blue.
- **Centered in the title bar by default.** It stays centered when you resize the window.
- **Optional: centered on the pane you work in.** With **Center on Active Pane** turned on, the badge sits over the artifact panel when one is open, otherwise over the area right of the sidebar, and follows when you open, close or resize panes. This option needs Accessibility permission; see [Center on Active Pane](#center-on-active-pane).
- **Shows only when it matters.** The badge appears with a short glow when you switch to a configured app and hides when another app comes to the front.
- **Menu bar pill.** While a Claude Desktop window is open, a pill in the same color shows its name in the menu bar, even when another app is in front. Click it to bring that app to the front or to open the settings menu.
- **Drag it anywhere.** Drop it near the center and it snaps back to the center. Drop it elsewhere and it keeps its distance to the nearer window edge. It never slides out of the window.
- **No Accessibility permission by default, no network.** Window positions come from a public macOS API that needs no special rights. Only the optional **Center on Active Pane** asks for Accessibility permission.
- **Works with any macOS app,** not only Claude Desktop. You choose the apps by bundle ID.
- **Tiny and auditable.** About 850 lines of Swift in a single file, built locally with `swiftc`. No Xcode project, no third-party code.

## Requirements

- macOS 13 Ventura or later (Apple silicon or Intel)
- Xcode Command Line Tools, which provide the Swift compiler. Install them with `xcode-select --install`. The full Xcode app is not required.

## Installation

Claude Badge is always built from source on your Mac. Homebrew does that for you; without Homebrew, the install script does. Either way it takes about a minute.

### With Homebrew (recommended)

```sh
brew install oldentech/tap/claude-badge
brew services start claude-badge
```

`brew services start` launches Claude Badge now and at every login. Switch to Claude Desktop: the badge appears centered in the title bar. Update with `brew upgrade claude-badge`, remove it with `brew services stop claude-badge && brew uninstall claude-badge`. The configuration file is created the first time you choose **Open Configuration…** in the badge menu.

With a Homebrew installation, use `brew services` instead of the menu item **Launch at Login**: Homebrew moves the app to a new folder on every upgrade, which would leave a stale login item behind. The menu item shows this hint instead of a checkbox.

### From source, without Homebrew

**1. Install the Xcode Command Line Tools** (skip this if `swiftc --version` already works):

```sh
xcode-select --install
```

**2. Clone the repository:**

```sh
git clone https://github.com/oldentech/claude-badge.git
cd claude-badge
```

**3. Run the installer:**

```sh
./install.sh
```

The installer:

1. checks for macOS 13+ and the Swift compiler,
2. compiles the app and installs it to `~/Applications/Claude Badge.app`,
3. creates the configuration file `~/.config/claude-badge/variants.json` if it does not exist yet (an existing file is never overwritten),
4. starts the app.

**4. Switch to Claude Desktop.** The badge appears centered in the title bar.

**5. Optional: start it automatically.** Right-click the badge and enable **Launch at Login**.

To update later, run `git pull` and then `./install.sh` again. Your configuration and badge positions are kept.

If you use **Center on Active Pane** and the app is signed ad hoc (see [Center on Active Pane](#center-on-active-pane)), grant the Accessibility permission again after every update (`./install.sh` or `brew upgrade`).

## Configuration

The configuration file is `~/.config/claude-badge/variants.json`. The default file covers the official Claude Desktop app:

```json
{
  "variants": [
    { "bundleId": "com.anthropic.claudefordesktop", "name": "Claude", "color": "#D97757" }
  ]
}
```

| Field      | Meaning                                                    |
|------------|------------------------------------------------------------|
| `bundleId` | The bundle identifier of the app the badge belongs to      |
| `name`     | The text shown on the badge                                |
| `color`    | Badge background color as a hex value, `#RRGGBB`           |

**Several Claude Desktop profiles.** If you run more than one copy of Claude Desktop, each copy has its own bundle ID. Add one entry per copy (see [`examples/multiple-profiles.json`](examples/multiple-profiles.json)):

```json
{
  "variants": [
    { "bundleId": "com.anthropic.claudefordesktop", "name": "Claude Personal", "color": "#C74B0D" },
    { "bundleId": "com.example.claude.work",        "name": "Claude Work",     "color": "#203B62" }
  ]
}
```

**Find an app's bundle ID:**

```sh
osascript -e 'id of app "Claude"'
# com.anthropic.claudefordesktop
```

After editing the file, right-click the badge and choose **Reload Configuration**, or restart the app. If the file is missing, unreadable or contains invalid JSON, Claude Badge falls back to the default above and writes the reason to the system log. Entries with an invalid color are skipped and logged.

## Usage

| Action                         | Result                                                         |
|--------------------------------|----------------------------------------------------------------|
| Switch to a configured app     | Badge appears with a short glow                                |
| Switch to any other app        | Badge hides                                                    |
| Move or resize the window      | Badge hides while the window moves, reappears when it rests    |
| Drag the badge                 | New position is saved per app                                  |
| Drop it near the window center | It snaps to the exact center                                   |
| Right-click the badge          | Reset Position, Reload Configuration, Open Configuration, Launch at Login, Show in Menu Bar, Center on Active Pane, Quit |
| Click the menu bar pill        | Show the app, plus the same menu as the badge                  |

**Menu bar pill.** The pill shows the configured app you used last, as long as it has a visible window on the current Space. When that window closes, the pill switches to another configured app with an open window, or disappears if there is none. Turn it off with **Show in Menu Bar** in either menu.

### Center on Active Pane

By default a centered badge sits in the middle of the window. In Claude Desktop the window is often split into a sidebar, the chat and an artifact or code panel, and the window center then lands somewhere in between. With **Center on Active Pane** the centered badge moves over the pane you work in:

| Layout                                   | Badge is centered over                       |
|------------------------------------------|----------------------------------------------|
| Sidebar, chat and artifact panel         | the artifact panel                           |
| Chat and artifact panel, sidebar closed  | the artifact panel                           |
| Sidebar and chat                         | the chat area right of the sidebar           |
| Sidebar and artifact only                | the artifact area right of the sidebar       |

It follows when you open or close panels and when you drag a divider. Turning the option on moves the badge of the app in front back to the center. A badge you drag to a side edge afterwards stays there.

To turn it on, right-click the badge and choose **Center on Active Pane**. macOS asks for Accessibility permission: allow **Claude Badge** in **System Settings > Privacy & Security > Accessibility**. Until you do, the menu item reads "allow in System Settings…" and the badge stays in the window center.

What it reads: the position and size of the panes in Claude Desktop's accessibility tree (the same information VoiceOver uses), about three times a second while a configured app is in front. It does not read chat or artifact text. If it cannot recognize the layout, for example after a Claude Desktop update changes it, the badge falls back to the window center.

**The permission and updates.** macOS ties the permission to the app's code signature:

- If your keychain holds an **Apple Development** certificate (any free or paid Apple developer account set up in Xcode), `./install.sh` signs the app with it. The permission then survives every rebuild.
- Otherwise the app is signed ad hoc, and macOS treats every rebuild as a new app. The Homebrew formula always signs ad hoc. After an update, Claude Badge asks for the permission again at launch. Switching the old entry off and on is not enough: remove it, then allow the new one:

  ```sh
  tccutil reset Accessibility de.oldentech.claude-badge
  ```

  Then quit and start Claude Badge, and allow it when macOS asks.

To choose the signing identity yourself, set `CLAUDE_BADGE_SIGN_IDENTITY` when running `./install.sh` or `./build.sh` (`-` forces ad hoc).

Claude Badge has no Dock icon. To quit it, choose **Quit Claude Badge** from the menu, or run `pkill -x ClaudeBadge`.

## How it works

- Claude Badge listens for app switches (`NSWorkspace.didActivateApplicationNotification`). When the frontmost app's bundle ID is in your configuration, it shows the badge.
- It reads the frontmost window's frame ten times per second with `CGWindowListCopyWindowInfo`. This API returns window positions and sizes without Accessibility or Screen Recording permission. Claude Badge does not read window titles or contents.
- The menu bar pill is a standard `NSStatusItem`. Once per second Claude Badge checks which configured apps have a visible window.
- The badge is a borderless, non-activating floating panel. It never takes keyboard focus away from the app you are using.
- With **Center on Active Pane** on, it reads pane frames from the app's accessibility tree (`AXUIElement`) on a background queue. Chromium-based apps such as Claude Desktop expose that tree only when asked, so Claude Badge sets `AXManualAccessibility` on them.
- Badge positions are stored per bundle ID in the app's user defaults (`de.oldentech.claude-badge`).
- The app makes no network connections and collects no data.

## Uninstall

Installed with Homebrew: `brew services stop claude-badge && brew uninstall claude-badge`. Installed from source:

```sh
./uninstall.sh           # removes the app and its saved badge positions
./uninstall.sh --purge   # also deletes ~/.config/claude-badge
```

If you enabled **Launch at Login**, turn it off in the badge's right-click menu first. You can also remove it later in **System Settings > General > Login Items**.

## Troubleshooting

**The badge does not appear.**
Check that the app's bundle ID is in the configuration (`osascript -e 'id of app "Claude"'`), then choose **Reload Configuration** or restart Claude Badge. Very small windows (under 200 × 150 points) are ignored.

**`xcrun: error: invalid active developer path`** or **`swiftc: command not found`.**
The Xcode Command Line Tools are missing. Run `xcode-select --install`, then `./install.sh` again.

**The badge is in the wrong place.**
Right-click it and choose **Reset Position**. It returns to the center of the title bar.

**Center on Active Pane does nothing.**
If the menu item reads "allow in System Settings…" although **Claude Badge** is switched on in **System Settings > Privacy & Security > Accessibility**, the entry belongs to an earlier, differently signed build. Run `tccutil reset Accessibility de.oldentech.claude-badge`, restart Claude Badge and allow it again.

**Configuration changes have no effect.**
Validate the file with `python3 -m json.tool ~/.config/claude-badge/variants.json`. Errors are logged; view them with:

```sh
log show --last 5m --predicate 'process == "ClaudeBadge"'
```

## FAQ

### How can I tell which Claude Desktop account I am using?
Install Claude Badge and give each Claude Desktop app a name and a color in `variants.json`. The badge in the title bar then shows which account or profile the current window belongs to.

### Can I run multiple Claude Desktop accounts at the same time on a Mac?
Claude Desktop itself runs one account per app. Some people run several copies of the app, each with its own bundle ID and data folder, to keep personal, work and client accounts apart. Claude Badge does not create these copies. It labels them so you do not mix them up.

### Does Claude Badge need Accessibility or Screen Recording permission?
Not by default. It reads window frames with `CGWindowListCopyWindowInfo`, which macOS allows without extra permissions. Only the optional **Center on Active Pane** needs Accessibility permission, to find the panes inside the window. Screen Recording is never needed.

### Does Claude Badge send any data?
No. It makes no network requests. Everything stays on your Mac.

### Does it work with apps other than Claude Desktop?
Yes. Any macOS app with a bundle ID works, for example several Chrome or Slack profiles that run as separate apps.

### Why is there no prebuilt download?
Building from source takes a minute, keeps the code auditable, and avoids Gatekeeper warnings for unsigned downloads. The app is signed ad hoc on your own machine.

### Is this an official Anthropic product?
No. Claude Badge is an independent community project. See the disclaimer below.

## Contributing

Issues and pull requests are welcome. Please keep the app dependency-free and in a single Swift file. Build locally with `./build.sh`, which writes to `./build/`. The app icon `assets/AppIcon.icns` is drawn by `scripts/make-icon.swift`; after changing the script, run `swiftc scripts/make-icon.swift -o /tmp/make-icon && /tmp/make-icon` from the repository root.

## License and disclaimer

Released under the [MIT License](LICENSE).

Claude Badge is not affiliated with, endorsed by, or sponsored by Anthropic. "Claude" and "Claude Desktop" are trademarks of Anthropic, PBC, and are used here only to describe the app this tool works with.
