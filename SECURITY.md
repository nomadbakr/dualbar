# Security Policy

## Supported versions

| Version | Supported |
| ------- | --------- |
| 1.0.x   | Yes       |

## Security model

Dualbar is a local macOS process launcher with a minimal attack surface:
- Zero network calls, telemetry, or remote update checks.
- Zero third-party dependencies.
- Launches only the official `Claude.app` installed on your Mac via macOS LaunchServices.
- Never reads, copies, moves, or logs authentication tokens, browser cookies, process environment variables, or macOS Keychain entries.

## Reporting a vulnerability

Please **do not** open a public GitHub issue for security vulnerabilities.

Instead, report security issues privately through GitHub Security Advisories:
1. Go to <https://github.com/nomadbakr/dualbar/security/advisories/new>.
2. Include steps to reproduce, affected Dualbar and macOS versions, and potential impact.
3. Redact any personal paths, account identifiers, or sensitive local details before submitting.

You can expect an initial acknowledgement within 7 days.
