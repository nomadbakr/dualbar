# Changelog

All notable changes to Dualbar will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] - 2026-12-03

### Added
- Native macOS 14+ (`arm64`) SwiftUI menu bar app (`Dualbar.app`) for launching isolated `Claude.app` instances side by side.
- Pinned `Default` profile entry for standard `Claude.app` alongside custom profiles in `~/Library/Application Support/Claude-Profiles/`.
- Per-profile WCAG AA+ Light and Dark mode colour palette, SF Symbol and emoji badges, optional account labels, and `profiles.json` persistence.
- Safe first sign-in flow (**Quit Others & Sign In** plus one-click **Reopen**) to prevent `claude://` browser sign-in callbacks from landing in another open window.
- Automatic duplicate-account warning using non-secret `config.json` metadata and optional account labels.
- Native process detection via `NSWorkspace` and Darwin `KERN_PROCARGS2`, excluding `chrome-native-host` and Electron helper processes.
- Per-profile global keyboard shortcuts (`Carbon` hotkeys) and **Launch at Login** (`SMAppService`).
- Profile deletion confirmation that moves the selected profile's local data directory to the macOS Trash.
- Release packaging script (`scripts/package-release.sh`) producing an ad-hoc signed `.zip` archive and SHA-256 checksum, plus a built-in `--self-test` suite.
