# Lock In

A macOS menu bar app for keeping one priority in front of you.

You keep a short list of focuses (up to about ten words each). Pick one to make it the
active priority, and mark it complete or canceled when you're done. Every change is written
to an append-only log, so you can always see how your priorities changed over time.

## The menu

```
┌──────────────────────────┐
│ ✓ Ship the v1 draft      │  ← your priorities. Click to activate, click again to unlock.
│   Reply to Sam           │
├──────────────────────────┤
│ Mark Complete            │  ← acts on the active priority, then unsets it
│ Mark Canceled            │
├──────────────────────────┤
│ Set Priorities…    ⌘,    │  ← add, edit, remove, and reorder priorities
│ Launch at Login          │
│ Show Log in Finder       │
│ Quit Lock In       ⌘Q    │
└──────────────────────────┘
```

- **Activate:** click a priority. It gets a checkmark, and the menu bar shows its title.
- **Unlock:** click the active priority again. Nothing is completed or canceled; it just stops
  being the active one.
- **Complete / Cancel:** these act on the active priority and then unset it. Both are greyed
  out when nothing is active. Completed and canceled priorities leave the menu.
- **Menu bar icon:** an open lock when nothing is active, and a closed lock plus the title of
  the active priority when something is.

### Set Priorities

The window has three things:

- A field at the top to add a priority (press Return or click Add).
- The list. Click a title to edit it; the change is saved when you press Return or click away.
  Empty edits revert.
- The trash button removes a priority, and dragging a row reorders the list.

Removing the active priority also unsets it.

## Requirements

- macOS 14 or later
- Xcode or the Swift 6 toolchain, to build from source

## Install

```
./scripts/install.sh
```

This builds the app, copies it to `~/Applications/LockIn.app`, and launches it. The first time
it runs from there, it adds itself to Login Items, so it starts at login. To turn that off, use
**Launch at Login** in the menu, or System Settings > General > Login Items.

The app is ad-hoc signed, so macOS may ask you to confirm it the first time it opens.

To update after pulling changes, run `./scripts/install.sh` again. It quits the running copy
and replaces it.

To build without installing, run `./scripts/build-app.sh`. That produces `build/LockIn.app`.

## Your data

Everything is stored in one file:

```
~/Library/Application Support/LockIn/events.jsonl
```

It holds one JSON object per line, with a millisecond timestamp on each:

```
{"ts":"2026-11-30T14:50:12.123Z","type":"added","id":"…","title":"Ship the v1 draft"}
{"ts":"2026-11-30T14:51:03.456Z","type":"activated","id":"…"}
{"ts":"2026-11-30T16:02:40.789Z","type":"completed","id":"…"}
```

Event types:

| Type          | Meaning                                              |
| ------------- | ---------------------------------------------------- |
| `added`       | A new priority was created                           |
| `renamed`     | A priority's title was changed                       |
| `removed`     | A priority was deleted from the list                 |
| `reordered`   | The list order changed (includes the full new order) |
| `activated`   | A priority became the active one                     |
| `deactivated` | The active priority was unlocked                     |
| `completed`   | The active priority was marked complete              |
| `canceled`    | The active priority was marked canceled              |

The rules behind the file:

- **Append-only.** The app only ever adds lines. It never edits or deletes earlier ones.
- **Replayed, not stored.** The current state (the list, the order, the active priority) is
  never saved separately. It is rebuilt by replaying the log on launch.
- **No-op actions are skipped.** For example, Mark Complete with nothing active isn't logged.
- **Crash-tolerant.** A half-written line is skipped when reading, and the next write starts
  on a fresh line. One bad line never stops the app from loading.

## Development

```
swift build      # debug build
swift test       # unit tests for the log, replay, and store logic
```

The code is split in two:

- `Sources/LockInCore/` holds the event model, the log file, the derived priority state, and
  `FocusStore`, which turns user actions into events. It has no UI and is what the tests cover.
- `Sources/LockIn/` holds the menu bar app: `AppDelegate` for the status item and menu,
  and `SettingsView` for the Set Priorities window.

## Limitations

- There are no keyboard shortcuts for activating, unlocking, completing, or canceling a
  priority yet. Only Set Priorities (⌘,) and Quit (⌘Q) have them.
- A completed or canceled priority can't be reopened. To work on it again, add it as a new
  priority.
- The app is only built and run locally. It isn't signed or notarized for distribution.
