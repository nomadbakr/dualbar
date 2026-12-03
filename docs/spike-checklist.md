# Phase 1: Feasibility Spike Checklist

Goal: Confirm the unmodified macOS `Claude.app` supports true multi-account isolation using `--user-data-dir` under `~/Library/Application Support/Claude-Profiles/`.

## Quick Start

From the project root:

```bash
./scripts/spike-launch.sh
./scripts/spike-launch.sh --status
```

This creates:
- `~/Library/Application Support/Claude-Profiles/test-a`
- `~/Library/Application Support/Claude-Profiles/test-b`

---

## Manual Verification Checklist

Run through the 5 checks below in order and note Pass / Fail for each:

- [ ] **1. Both windows open at the same time**
  - Run `./scripts/spike-launch.sh`.
  - Verify two separate `Claude` icons appear in the Dock and two independent windows open simultaneously (no single-instance redirect or profile-lock error).
  - Run `./scripts/spike-launch.sh --status` and confirm two distinct PIDs are listed for `test-a` and `test-b`.

- [ ] **2. Sign into a different account in each**
  - Sign into **Account A** (e.g. Personal) in the first window (`test-a`).
  - Sign into **Account B** (e.g. Work / secondary) in the second window (`test-b`).
  - *Watch for OAuth deep-link routing:* `Claude.app` registers `claude://` for browser sign-in callbacks. If signing into `test-b` while `test-a` is open sends the browser callback back to `test-a`'s window instead of `test-b`, quit `test-a` (`Cmd+Q`), finish signing into `test-b` alone, and then re-run `./scripts/spike-launch.sh` to open both together. Please note if that happened so Phase 2 can guide first-time sign-in cleanly.

- [ ] **3. Quit and relaunch both: each stays signed into its own account**
  - Focus the `test-a` window and press `Cmd+Q`; focus the `test-b` window and press `Cmd+Q` (confirm `./scripts/spike-launch.sh --status` shows neither running).
  - Relaunch both with `./scripts/spike-launch.sh`.
  - Verify `test-a` opens directly into **Account A** and `test-b` opens directly into **Account B** without prompting to sign in again.

- [ ] **4. Signing into one does NOT log out the other (Keychain conflict check)**
  - With both windows open, send a quick test message or refresh chats in **Account A** (`test-a`) and **Account B** (`test-b`).
  - Also test signing out and back into `test-b` (or opening your default unmodified `Claude.app` if you use one) and verify `test-a` remains authenticated and does not get invalidated or switched to Account B.

- [ ] **5. Projects, chats, and memory load correctly in both**
  - In `test-a`, open an existing conversation, Project, and memory/settings panel for **Account A**.
  - In `test-b`, open an existing conversation, Project, and memory/settings panel for **Account B**.
  - Confirm chat histories, Projects, and account settings remain completely separate with no cross-talk.

---

## Cleanup After Testing (Optional)

Once Phase 1 is verified, you can quit both test profiles (`Cmd+Q` in each window) and move `test-a` / `test-b` from `~/Library/Application Support/Claude-Profiles/` to Trash in Finder if you no longer want the test folders.

## If Any Step Fails — What to Report Back

Tell me which step number failed and what happened:
- **Second window closes immediately or focuses the first:** `Claude.app` is ignoring `--user-data-dir` or enforcing a global single-instance lock outside `userData`.
- **Browser sign-in callback lands in the wrong window:** `claude://` URL scheme routing goes to the primary running instance (solvable in UX by launching a new profile solo for initial sign-in, or adjusting LaunchServices activation order).
- **Signing into B logs out A (or relaunch loses login):** Session tokens or rolling encryption keys are colliding in a shared macOS Keychain item rather than staying scoped per `--user-data-dir` cookie store.
