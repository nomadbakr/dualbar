# AGENTS.md: Claude Profiles

## Safety and boundaries
- Never modify, patch, re-sign, copy, or redistribute `Claude.app`. Launch the official installed app only (`open -n -a "Claude" --args --user-data-dir=...`).
- Never read, copy, move, inspect, or log authentication tokens, cookies, or macOS Keychain items.
- Zero network calls, zero telemetry/analytics, and zero third-party dependencies without explicit approval.
- Never run destructive `rm` on user data without explicit confirmation; prefer macOS Trash (`trashItem`) when removing profile data from the UI.

## Code and UI conventions
- Target native macOS 14+ (Apple Silicon) using Swift and SwiftUI (`MenuBarExtra` / AppKit bridge where needed).
- Use SF Symbols, system typography, native light/dark mode semantics, and WCAG AA+ contrast.
- Use Canadian English (`colour`) in user-facing copy and docs.
- Keep files small, readable, and clearly commented for easy maintenance.

## Workflow
- Phase 1 (feasibility spike) must be manually verified by the user before writing Phase 2 app code.
- Only report a build, script, or verification step as verified after confirming it exits with code `0`.
- Commit in small, logical steps on `main` using concise, imperative commit messages.
