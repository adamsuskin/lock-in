# Lock In

A macOS menu bar app for tracking what you're focused on.

```
┌──────────────────────┐
│ ✓ Ship the v1 draft  │  ← your priorities; click to activate, click again to unlock
│   Reply to Sam       │
├──────────────────────┤
│ Mark Complete        │  ← acts on the active priority, then unsets it
│ Mark Canceled        │
├──────────────────────┤
│ Set Priorities…      │  ← add / edit / remove / reorder
│ Show Log in Finder   │
│ Quit Lock In         │
└──────────────────────┘
```

The menu bar icon is a closed lock plus the active priority's title when one is set, an open lock otherwise.

## Install

```
./scripts/install.sh
```

Builds, copies to `~/Applications/LockIn.app`, and launches it. On first run from there it
adds itself to Login Items; turn that off with **Launch at Login** in the menu (or in
System Settings > General > Login Items). Re-run the script after pulling changes to update.

`swift test` runs the tests.

## Data

Everything is an append-only log at
`~/Library/Application Support/LockIn/events.jsonl`, one JSON object per line:

```
{"ts":"2026-11-30T14:50:12.123Z","type":"added","id":"…","title":"Ship the v1 draft"}
{"ts":"2026-11-30T14:51:03.456Z","type":"activated","id":"…"}
{"ts":"2026-11-30T16:02:40.789Z","type":"completed","id":"…"}
```

Types: `added`, `renamed`, `removed`, `reordered`, `activated`, `deactivated`, `completed`, `canceled`.
Current state is never stored; it is rebuilt by replaying the log on launch.
Completed and canceled priorities leave the menu but stay in the log forever.
