# Claude Profiles

Lightweight native macOS 14+ menu bar app for running multiple isolated [Claude Desktop](https://claude.ai/download) accounts side by side (such as `Default`, `Personal`, and `Work`), each with its own `--user-data-dir` under `~/Library/Application Support/Claude-Profiles/`.

## Features
- **Menu bar launcher:** Click any profile (including built-in `Default` for standard `Claude.app`) to launch it or bring its window to the front.
- **Visual identity:** Per-profile WCAG AA+ colour palette and SF Symbol or emoji badge, plus live `Running` / `Active` status indicators.
- **Profile management:** Add, rename, customize, and delete profiles (deleting asks for confirmation and moves the profile's data folder to the macOS Trash).
- **Safe first-time sign-in:** Prompts to temporarily quit open Claude windows before signing into a new profile so `claude://` browser callbacks land in the right window, then reopens your previous windows in one click.
- **Duplicate-account warning:** Automatically checks non-secret `config.json` account metadata (and optional account labels) to warn when two profiles are signed into the same account, avoiding Computer Link conflicts.
- **Global shortcuts & Login Item:** Optional global keyboard shortcut per profile (`Carbon` hotkeys, zero Accessibility permission needed) and native **Launch at Login** (`SMAppService`).

## Structure
- `Package.swift`: Zero-dependency Swift package targeting macOS 14+ (`arm64`).
- `Sources/ClaudeProfiles/`: SwiftUI `MenuBarExtra` app, models, launcher, `KERN_PROCARGS2` process monitor, conflict detector, and views.
- `Resources/`: Bundle `Info.plist` (`LSUIElement = true` so no Dock icon appears) and `AppIcon.icns`.
- `scripts/build-app.sh`: Compiles a release binary and packages an ad-hoc signed `dist/Claude Profiles.app`.
- `scripts/spike-launch.sh`: Phase 1 CLI launcher (`test-a`, `test-b`, `--status`, `--quit`).
- `docs/spike-checklist.md`: Phase 1 manual verification checklist.

## Build & Run
Requires macOS 14+ (Apple Silicon) with Apple Command Line Tools or Xcode:

- `./scripts/build-app.sh`: build `dist/Claude Profiles.app`.
- `./scripts/build-app.sh --open`: build and launch `dist/Claude Profiles.app`.
- `./scripts/build-app.sh --install --open`: install to `~/Applications/Claude Profiles.app` and launch.
- `"./dist/Claude Profiles.app/Contents/MacOS/ClaudeProfiles" --self-test`: run the built-in verification suite.
- `open Package.swift`: open the Swift package directly in Xcode (if installed).

Profile settings are stored in `~/Library/Application Support/Claude-Profiles/profiles.json`, alongside each profile's data folder (`~/Library/Application Support/Claude-Profiles/<profile>/`).

## Known Limitations
- **Unofficial tool:** Not affiliated with or endorsed by Anthropic. Launches the official, unmodified `Claude.app` using Electron's `--user-data-dir` flag and never touches tokens, cookies, or Keychain entries.
- **May break on updates:** Future `Claude.app` updates could ignore `--user-data-dir`, add a global single-instance lock, or move session state into shared Keychain items.
- **Corporate & IT policy:** Do not use with corporate or managed accounts without IT/security approval.
- **OAuth deep links & global hotkeys:** System-wide `claude://` links and Claude's own quick-entry shortcut route through macOS LaunchServices; use the built-in **Sign In Solo** flow when signing into a profile while other Claude windows are open.
- **Same-account conflicts:** Signing into the exact same Claude account across multiple profiles can cause Computer Link or background connector conflicts; the app displays an automatic warning banner if this occurs.

See `AGENTS.md` for workspace rules.
