# DMS Board

Workspace-based notes and kanban board plugin for [DMS](https://github.com/AvengeMedia/DankMaterialShell), forked from [Dadangdut33/dms-plugins](https://github.com/Dadangdut33/dms-plugins) (ClipBoard+).

## Features

- **Workspaces**: isolated notes and kanban boards per workspace. Starts with a single empty `Default` workspace.
- **Notes**: sticky note cards on a free canvas, editable titles/content, colors, privacy blur, resizing and exporting.
- **Kanban**: draggable columns and cards, inline editable titles/descriptions, add/delete columns and items, drop ghosts while sorting.
- **Clipboard history**: categorization, search, pinned items, auto-paste options.
- **Emoji & Unicode picker**.
- **ToDo** integration and keyboard navigation.
- Notes / Kanban tab switcher and Workspace selector in the panel.

## Attribution

This project is a fork of ClipBoard+ from [Dadangdut33/dms-plugins](https://github.com/Dadangdut33/dms-plugins), which itself was:

- Ported / inspired from [clipper in noctalia-shell](https://noctalia.dev/plugins/clipper/) by [blackbartblues](https://github.com/blackbartblues).
- Emoji picker code taken from [dms-emoji-launcher](https://github.com/devnullvoid/dms-emoji-launcher) by [devnullvoid](https://github.com/devnullvoid).

Licensed under the MIT License (see `LICENSE`).

## Requirements

- [DMS](https://github.com/AvengeMedia/DankMaterialShell) >= 1.2.0
- `cliphist`, `wl-clipboard` (`wl-copy`, `wl-paste`) for clipboard history
- `wtype` (optional, for auto-paste)

## Installation

Clone into your DMS plugins directory:

```bash
git clone https://github.com/ksckaan1/dms-board ~/.config/dms/plugins/dms-board
```

Then enable **DMS Board** from DMS plugin settings and add its widget to your bar.

> The internal plugin id and IPC target remain `clipboardPlus` for compatibility with existing ClipBoard+ configs and keybindings.

## Usage / IPC

```bash
# Open / close / toggle panel
dms ipc call clipboardPlus openPanel
dms ipc call clipboardPlus closePanel
dms ipc call clipboardPlus togglePanel

# Emoji picker
dms ipc call clipboardPlus openEmojiPanel

# Note cards
dms ipc call clipboardPlus addNoteCard "Quick note"
dms ipc call clipboardPlus listNoteCards
dms ipc call clipboardPlus exportNoteCard "note_id"

# Clipboard helpers
dms ipc call clipboardPlus addClipboardToTodo
dms ipc call clipboardPlus addClipboardToNoteCard
```

Example niri binds:

```kdl
Mod+V hotkey-overlay-title="DMS Board" {
    spawn-sh "dms ipc call clipboardPlus togglePanel"
}
Mod+Period {
    spawn-sh "dms ipc call clipboardPlus openEmojiPanel"
}
Mod+Shift+V hotkey-overlay-title="Add to note card" {
    spawn-sh "dms ipc call clipboardPlus addClipboardToNoteCard"
}
```

## Data storage

All data is stored by default under `~/.config/dms-clipboardPlus/data/`:

| File / folder | Contents |
| --- | --- |
| `workspaces.json` | Workspace list and active workspace id |
| `notecards/*.json` | One JSON file per note; each note has a `workspaceId` |
| `kanban.json` | Kanban columns and items keyed by workspace id |
| `pinned.json` | Pinned clipboard items |
| `todo.json` | ToDo pages and items |
| `emoji-recents.json` | Recently used emojis |

Notes and kanban records are filtered by the active workspace, so each workspace is isolated. Deleting a workspace also removes that workspace's note files and kanban data.

## Blurring the background (niri)

```kdl
layer-rule {
    match namespace="^dms-clipboardPlus-panel"
    background-effect {
        blur true
        xray false
    }
}
```
