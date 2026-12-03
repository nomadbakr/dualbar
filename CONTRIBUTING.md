# Contributing to Dualbar

Thank you for helping improve Dualbar.

## Prerequisites

- Apple Silicon Mac (`arm64`) running macOS 14 Sonoma or later
- Apple Command Line Tools (`xcode-select --install`) or Xcode
- Official [Claude desktop app](https://claude.ai/download) installed locally for manual testing

## Build and test locally

```bash
# Build dist/Dualbar.app:
./scripts/build-app.sh

# Run automated self-tests (must exit 0):
"./dist/Dualbar.app/Contents/MacOS/Dualbar" --self-test
```

You can also open `Package.swift` directly in Xcode.

## Project boundaries

Pull requests must keep Dualbar lightweight, private, and safe:
- Never modify, patch, re-sign, or redistribute `Claude.app`.
- Never read, copy, move, or log authentication tokens, cookies, or macOS Keychain items.
- Do not add network requests, analytics, or third-party dependencies without prior discussion in an issue.
- Use native SwiftUI, SF Symbols, system fonts, and WCAG AA+ contrast across Light and Dark modes.
- Keep documentation free of em dashes and personal machine paths.

## Opening a pull request

1. Fork the repository and create a topic branch from `main`.
2. Keep changes focused and commits small with clear imperative messages.
3. Confirm `./scripts/build-app.sh` and `"./dist/Dualbar.app/Contents/MacOS/Dualbar" --self-test` both exit `0`.
4. Open a pull request describing what changed and how you tested it.
