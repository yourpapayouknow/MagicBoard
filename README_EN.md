<div align="center">

<img src="assets/readme-badge.png" alt="MagicBoard project banner" />

# MagicBoard

*A full-size Mac-style keyboard for iPads running TrollStore*

<img src="https://img.shields.io/badge/Platform-iPadOS%2016%2B-blue.svg?style=flat-square" alt="Platform: iPadOS 16 and later" />
<img src="https://img.shields.io/badge/Language-Swift-orange.svg?style=flat-square" alt="Language: Swift" />
<img src="https://img.shields.io/badge/App%20UI-SwiftUI-green.svg?style=flat-square" alt="App UI: SwiftUI" />

[简体中文](README.md) · [Download](https://github.com/yourpapayouknow/MagicBoard/releases/latest)

</div>

---

MagicBoard brings a six-row keyboard to iPad with offline Rime Chinese input, common hardware keyboard shortcuts, and key forwarding to macOS and Windows.

## Features

| Feature | Details |
| --- | --- |
| Mac-style keyboard | Portrait and landscape layouts, light and dark appearance, and adjustable size, spacing, and colors |
| Editing | Shift, Caps Lock, press-and-hold Delete, swipe-down alternate characters, and trackpad-style cursor movement |
| Function keys | Sends Esc, Tab, F1–F12, Ctrl, Option, Command, and arrow keys via HID |
| Modifier keys | Hold, toggle, and mixed modes. Releases held keys when the keyboard closes, the host app goes to the background, or the extension restarts |
| Offline Chinese input | Rime full Pinyin, six double Pinyin schemes, and supplemental candidates from the system lexicon |
| Local clipboard | Automatically saves plain text and images. Pause capture, delete an item, or clear history |
| Key feedback | Configurable key sounds, speaker-based tactile feedback, and accent color |
| Remote companion | Forwards function keys, modifiers, or all keystrokes to macOS or Windows |

## Quick Start

Send this prompt to your coding assistant.

```text
Download the latest MagicBoard.tipa and install it on my connected iPad running TrollStore.
https://github.com/yourpapayouknow/MagicBoard
```

## Manual Installation

### Requirements

| Device | Requirements |
| --- | --- |
| iPad | iPadOS 16.0 or later on a [TrollStore-compatible version](https://github.com/opa334/TrollStore#compatibility), with TrollStore installed |
| Mac | Building from source requires Xcode 16 with Swift 6, XcodeGen, `ldid`, the system `zip`, `unzip`, and `plutil` utilities, and network access to resolve dependencies |

HID key dispatch uses a private entitlement and requires installation through TrollStore.

### 1. Download and install

Download [MagicBoard.tipa](https://github.com/yourpapayouknow/MagicBoard/releases/latest/download/MagicBoard.tipa), then open it with TrollStore on the iPad to install it.

### 2. Enable the keyboard

Open MagicBoard and follow the setup guide to **Settings → General → Keyboard → Keyboards**. Add MagicBoard and turn on **Allow Full Access**. Open a text field and use the globe key to switch to MagicBoard.

iPadOS switches to the system keyboard in password fields and in apps that disable third-party keyboards.

> **Privacy** The TrollStore package declares pasteboard access for both the app and the keyboard extension. Only the extension reads the clipboard. With Full Access enabled, it automatically saves copied text and images while the keyboard is visible. This may include verification codes and other sensitive information. Tap **暂停收录** in the clipboard panel to pause capture.

In a narrow iPad window, MagicBoard keeps a dedicated number row and swipe symbols, without F-keys, media keys, or an arrow cluster. Long-press the space bar for cursor control and tap the symbols key for punctuation. Tap the Chinese scheme name to cycle it before composition, or the candidate chevron to expand choices during composition. Microsoft and Sitong double pinyin keep a direct semicolon key. Wide windows retain the existing Mac layout.

## Usage

![MagicBoard input test in an iPad Pro simulator](docs/magicboard-simulator.png)

### Chinese input and appearance

Under **Chinese Input**, tap a full or double Pinyin scheme to select it. Drag the handles to reorder the list. When not composing, tap the scheme name at the top left of the Chinese keyboard to cycle through that list.

While composing, tap the arrow at the top right to browse all candidates. Scroll vertically to see more or tap the arrow again to return to the keys without losing the composition. Hold Delete to erase the Pinyin first, then the preceding text.

Use the main app to adjust keyboard size, spacing, colors, key feedback, and modifier behavior.

### Local clipboard

When you aren't composing, tap the clipboard icon on the right of the candidate bar. Tap text to insert it locally. Tap an image to copy the original to this iPad, then choose **Paste** in an app that accepts images. Tap the keyboard icon to return.

The keyboard listens for clipboard changes while visible. It checks the current item when it reappears, the host app returns to the foreground, or you open the clipboard panel. If you copy several items between checks, only the last one may be saved.

History stays on the iPad and is never sent to the remote companion. Duplicates move to the top. History holds up to 30 entries or 64 MiB. Each text entry can contain up to 1 MiB. Images must fit within 8 MiB and 48 megapixels. Files, folders, and previews with file URLs are excluded.

Tap the corner of an entry to remove it, or tap the trash icon and confirm to clear history. Deleting history leaves the system clipboard intact.

#### How to stop clipboard permission prompts

1. Open TrollStore and tap **MagicBoard** in the app list.
2. Select `Switch to "User" Registration`. Skip this step if MagicBoard is already registered as **User**.
3. Open **Settings** on your iPad and tap **MagicBoard**.
4. Set **Paste from Other Apps** to **Allow**.

If you previously denied paste access and capture is paused, tap **恢复收录** in the clipboard panel.

### Remote Companion

If remote desktop software drops keystrokes, run the companion on the remote computer. MagicBoard sends standard USB HID usage codes over UDP. The companion dispatches them through macOS system events or Windows `SendInput`.

| Remote computer | Download |
| --- | --- |
| macOS (Apple silicon) | [cpmac](https://github.com/yourpapayouknow/MagicBoard/releases/latest/download/cpmac) |
| Windows 11 x64 | [cpwin.exe](https://github.com/yourpapayouknow/MagicBoard/releases/latest/download/cpwin.exe) |

On macOS, grant the terminal or `cpmac` permission under **System Settings → Privacy & Security → Accessibility** on first run.

```zsh
chmod +x ./cpmac
./cpmac --port 52088
```

On Windows, use PowerShell 7. If the session lacks administrator privileges, `--elevate` requests them through UAC.

```powershell
.\cpwin.exe --elevate --port 52088
```

In the MagicBoard app, open **Remote Companion**, enable the companion, select the remote operating system, and enter the computer's LAN address, `.local` hostname, or Tailscale IP. Use the same port on both ends. **Ping** confirms that a test packet was sent, not that it was received.

On that page, set **Input Destination** to **Local** (default), **Remote Keys** (special keys only), or **Remote Full** (also forwards typing). Your choice persists until you disable the companion or change the destination, which resets it to **Local**. Use only on trusted networks.

> [!WARNING]
> MBCP v1 uses unauthenticated, unencrypted UDP. Use it on a trusted LAN or private Tailscale network. If Windows requires an inbound rule for UDP 52088, limit it to the trusted network.

## Development

### Build and test

```zsh
git clone https://github.com/yourpapayouknow/MagicBoard.git
cd MagicBoard
./scripts/build-tipa.zsh
```

The script generates the Xcode project, builds the arm64 Release target, applies the entitlements for the main app and keyboard extension, checks the package structure, and writes `build/MagicBoard.tipa`.

| Command | Purpose |
| --- | --- |
| `swift test --package-path Packages/MagicBoardShared` | Verify shared configuration and input state |
| `./scripts/build-tipa.zsh` | Build and verify the TrollStore package |

Before releasing, test HID shortcuts, third-party apps, restricted input fields, and multi-touch key combinations on an iPad running TrollStore.

### Project structure

| Path | Purpose |
| --- | --- |
| `App/` | SwiftUI settings app |
| `Keyboard/` | UIKit keyboard extension, Objective-C HID bridge, and Rime resources |
| `Packages/MagicBoardShared/` | Configuration shared through an App Group, input state, and tests |
| `Companion/` | macOS and Windows companion sources, build scripts, and verification scripts |
| `project.yml` | XcodeGen project, versions, dependencies, and entitlements |
| `scripts/` | Package builds and Rime resource maintenance |

### Upstream projects

Chinese input uses [LibrimeKit](https://github.com/zhanggenlove/LibrimeKit), [Rime](https://github.com/rime/librime), and OpenCC conversion data. See the [third-party resource notice](Keyboard/RimeResources/NOTICE.md) for sources and licenses.
