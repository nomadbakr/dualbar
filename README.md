# Claude Profiles

Lightweight native macOS launcher for running multiple isolated [Claude Desktop](https://claude.ai/download) accounts side by side (for example, `Personal` and `Work`), each with its own `--user-data-dir` under `~/Library/Application Support/Claude-Profiles/`.

## Structure
- `scripts/spike-launch.sh`: Phase 1 feasibility launcher (`test-a`, `test-b`).
- `docs/spike-checklist.md`: Phase 1 manual verification checklist and troubleshooting notes.

## Commands (Phase 1 Spike)
- `./scripts/spike-launch.sh`: launch both `test-a` and `test-b` profile instances side by side.
- `./scripts/spike-launch.sh test-a`: launch a single named profile (`test-a` or `test-b`).
- `./scripts/spike-launch.sh --status`: list currently running `Claude.app` profile instances.
- `./scripts/spike-launch.sh --quit`: gracefully quit running `Claude-Profiles` instances.

## Known Limitations
- **Unofficial tool:** Not affiliated with or endorsed by Anthropic. Relies on Electron's `--user-data-dir` flag in the official, unmodified `Claude.app`.
- **May break on updates:** Future `Claude.app` updates could ignore `--user-data-dir`, enforce a global single-instance lock, or move session state into shared Keychain keys.
- **Corporate & IT policy:** Do not use with corporate or managed accounts without IT/security approval.
- **Global app shortcuts & URL schemes:** System-wide Claude quick-entry hotkeys and `claude://` deep links (such as browser OAuth callbacks) may route to whichever Claude instance macOS LaunchServices considers active.

See `AGENTS.md` for workspace rules.
