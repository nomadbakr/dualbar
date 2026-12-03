# Dualbar: multi-account launcher for the Claude desktop app

Run your personal and work Claude desktop accounts side by side on macOS. Unofficial.

## The problem

The Claude desktop app signs into one account at a time. While you can switch accounts in a browser, the web version cannot access your Mac (local files, computer use, or Claude Code).

## Why Dualbar?

- **Safe first sign-in:** Warns when other Claude windows are open and can temporarily close and reopen them in one click so browser sign-in callbacks (`claude://`) never land in the wrong window.
- **Duplicate-account warning:** Alerts you if two profiles are signed into the same account so features like Computer Link do not conflict.
- **Single menu bar hub:** Lives quietly in the macOS menu bar with per-profile colours, SF Symbols or emojis, global keyboard shortcuts, and no extra apps or Dock icons.
- **Default profile untouched:** Your normal `Claude.app` installation and data stay untouched and appear at the top as the `Default` profile.
- **Free, open source, zero network calls:** MIT-licensed native SwiftUI app with zero analytics, zero telemetry, and zero third-party dependencies.

## Screenshots

<!-- Optional demo GIF: drop docs/images/demo.gif and uncomment the line below -->
<!-- ![Dualbar demo](docs/images/demo.gif) -->

### Menu bar overview
![Menu bar overview](docs/images/hero-menu.png)

### Two accounts running side by side
![Two Claude windows side by side](docs/images/side-by-side.png)

### Customize profile colour, icon, and shortcut
![Edit profile view](docs/images/edit-profile.png)

### Safe first sign-in prompt
![First sign-in prompt](docs/images/first-sign-in.png)

### Duplicate-account warning
![Duplicate-account warning](docs/images/duplicate-warning.png)

## Requirements

- Apple Silicon Mac (`arm64`)
- macOS 14 Sonoma or later
- Official [Claude desktop app](https://claude.ai/download) installed in `/Applications/Claude.app` or `~/Applications/Claude.app`

## Install

1. Download `Dualbar-v1.0.0-macos-arm64.zip` from the latest [GitHub Release](https://github.com/nomadbakr/dualbar/releases).
2. *(Optional)* Verify the download against `Dualbar-v1.0.0-macos-arm64.zip.sha256`:
   ```bash
   shasum -a 256 -c Dualbar-v1.0.0-macos-arm64.zip.sha256
   ```
3. Unzip the archive and drag `Dualbar.app` to `/Applications` (or `~/Applications`).
4. **Open an unsigned app (macOS Gatekeeper):** Dualbar is distributed free without a paid Apple Developer ID certificate, so macOS blocks the first launch by default:
   - Double-click `Dualbar.app` once and click **Done** (or **Cancel**) on the prompt.
   - Open **System Settings > Privacy & Security**, scroll down to the **Security** section, and click **Open Anyway** next to `"Dualbar" was blocked to protect your Mac`.
   - Confirm your password or Touch ID, then click **Open**.

## First sign-in tip

`Claude.app` uses the `claude://` URL scheme to complete browser sign-in. If multiple Claude windows are open at once during initial login, macOS LaunchServices can route the callback to an already-open window.

When you click a newly created profile while other Claude windows are open, Dualbar displays a **First-time sign-in** prompt. Choose **Quit Others & Sign In** to close your open windows gracefully, complete sign-in in the new window, and then click **Reopen** in the Dualbar menu to restore your previous windows. You can also trigger **Sign In Solo (Quit Others)** anytime from any profile's `...` menu.

## How it works

Dualbar is a lightweight native SwiftUI launcher for the Claude desktop app. It never modifies, copies, or patches `Claude.app`. Instead, it launches the official app with an isolated Chromium/Electron user data directory per profile:

```bash
open -n -a "Claude" --args --user-data-dir="$HOME/Library/Application Support/Claude-Profiles/<profile>"
```

- **Profile data:** Stored under `~/Library/Application Support/Claude-Profiles/<profile>/` (`0700` owner-only permissions).
- **Launcher settings:** Stored in `~/Library/Application Support/Claude-Profiles/profiles.json`.
- **Default profile:** Launches standard `Claude.app` (`open -n -a "Claude"`), using `~/Library/Application Support/Claude/` as normal.
- **Process tracking:** Queries `NSWorkspace` and Darwin `sysctl` (`KERN_PROCARGS2`) to map running GUI windows to profiles while ignoring background helpers such as `chrome-native-host` and Electron renderer processes.

## Privacy

- **Zero network calls:** Dualbar has no networking code, update checks, telemetry, or analytics.
- **No token or Keychain access:** Dualbar never reads, copies, moves, inspects, or logs authentication tokens, cookies, process environment variables, or macOS Keychain items.
- **Minimal local metadata check:** To detect whether a profile has completed first-time sign-in and to warn when two profiles share the same account, Dualbar reads only two non-secret UI fields (`lastKnownAccountUuid` and `windowSizeWasSignedIn`) from `<profile>/config.json` in memory. Account UUIDs are never persisted or logged.

## Known limitations

- **Unofficial:** Dualbar relies on Electron's `--user-data-dir` flag in the official `Claude.app`.
- **May break on Claude app updates:** Future `Claude.app` releases could ignore `--user-data-dir`, add a global single-instance lock, or move session state into shared Keychain items.
- **Gatekeeper warning:** Release binaries are ad-hoc signed without Apple notarization and require **System Settings > Privacy & Security > Open Anyway** on first launch.
- **System-wide shortcuts and links:** Claude's built-in global quick-entry shortcut and external `claude://` links route to whichever Claude instance macOS considers active.
- **Managed accounts:** Check your organization's IT and security policies before signing into corporate accounts.

## Build from source

Requires macOS 14+ on Apple Silicon with Apple Command Line Tools (`xcode-select --install`) or Xcode:

```bash
git clone https://github.com/nomadbakr/dualbar.git
cd dualbar

# Build and install to ~/Applications/Dualbar.app, then launch:
./scripts/build-app.sh --install --open

# Run the built-in automated verification suite:
"./dist/Dualbar.app/Contents/MacOS/Dualbar" --self-test

# Package a release zip and SHA-256 checksum in dist/:
./scripts/package-release.sh v1.0.0
```

## Uninstall

1. Click the Dualbar menu bar icon and choose **Settings > Quit Dualbar** (running Claude windows stay open).
2. If you enabled **Launch at Login**, turn it off first or remove Dualbar under **System Settings > General > Login Items**.
3. Move `Dualbar.app` from `/Applications` or `~/Applications` to the Trash.
4. *(Optional)* To remove Dualbar's settings and all isolated profile data folders, move `~/Library/Application Support/Claude-Profiles/` to the Trash. Your default `~/Library/Application Support/Claude/` folder is unaffected.

---

Unofficial. Not affiliated with or endorsed by Anthropic. Claude is a trademark of Anthropic.
