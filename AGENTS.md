# AGENTS.md: Dualbar

## Safety and boundaries
- Never modify, patch, re-sign, copy, or redistribute `Claude.app`. Launch the official installed app only (`open -n -a "Claude" --args --user-data-dir=...`).
- Never read, copy, move, inspect, or log authentication tokens, cookies, or macOS Keychain items.
- Zero network calls, zero telemetry or analytics, and zero third-party dependencies.
- Never run destructive `rm` on user profile data; move removed profile folders to the macOS Trash (`trashItem`) after explicit user confirmation.

## Code and UI conventions
- Target native macOS 14+ (Apple Silicon, `arm64`) using Swift and SwiftUI (`MenuBarExtra` and AppKit where needed).
- Use SF Symbols, system typography, native Light and Dark mode semantics, and WCAG AA+ contrast.
- Keep files small, readable, and clearly commented for maintainability.
- Do not use em dashes in documentation files.

## Verification and workflow
- Run `./scripts/build-app.sh` and `"./dist/Dualbar.app/Contents/MacOS/Dualbar" --self-test` before opening a pull request or cutting a release.
- Only report a build, script, or test step as verified after confirming it exits with code `0`.
- Commit in small, logical steps using concise, imperative commit messages.
