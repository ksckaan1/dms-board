# DMS Board

Workspace-based notes and kanban board plugin for [DMS](https://github.com/AvengeMedia/DankMaterialShell), forked from [Dadangdut33/dms-plugins](https://github.com/Dadangdut33/dms-plugins) (ClipBoard+).

## Features

- **Workspaces**: isolated notes and kanban boards per workspace. Starts with a single empty `Default` workspace.
- **Notes**: sticky note cards on a free canvas, editable titles/content, colors, privacy blur, resizing and exporting.
- **Kanban**: draggable columns and cards, inline editable titles/descriptions, add/delete columns and items, drop ghosts while sorting.
- **Clipboard history**: categorization, search, auto-paste options and keyboard navigation.
- Notes / Kanban tab switcher and Workspace selector in the panel.

## Attribution

This project is a fork of ClipBoard+ from [Dadangdut33/dms-plugins](https://github.com/Dadangdut33/dms-plugins), which was ported / inspired from [clipper in noctalia-shell](https://noctalia.dev/plugins/clipper/) by [blackbartblues](https://github.com/blackbartblues).

Licensed under the MIT License (see `LICENSE`).

## Requirements

- [DMS](https://github.com/AvengeMedia/DankMaterialShell) >= 1.2.0 (clipboard history and auto-paste use DMS's built-in clipboard service by default)
- `cliphist` and `wl-clipboard` (`wl-copy`, `wl-paste`) are only needed if you turn off the built-in DMS clipboard in the plugin settings

Notes are stored as JSON under `~/.config/dms-board/data/notes.json` and exported `.txt` files go to `~/Documents` (both paths are configurable in settings).

## Installation

Clone into your DMS plugins directory:

```bash
git clone https://github.com/ksckaan1/dms-board ~/.config/dms/plugins/dms-board
```

Then enable **DMS Board** from DMS plugin settings and add its widget to your bar.

> The DMS plugin id is `dmsBoard`, while IPC calls use the `board` target.

## Usage / IPC

```bash
# Open / close / toggle panel
dms ipc call board openPanel
dms ipc call board closePanel
dms ipc call board togglePanel

# Note cards
dms ipc call board addNoteCard "Quick note"
dms ipc call board listNoteCards
dms ipc call board exportNoteCard "note_id"
dms ipc call board addClipboardToNoteCard

# Workspaces
dms ipc call board listWorkspaces
dms ipc call board currentWorkspace
dms ipc call board selectWorkspace "Default"
dms ipc call board addWorkspace "Project"
dms ipc call board renameWorkspace "Project" "New Name"
dms ipc call board deleteWorkspace "New Name"

# Kanban (current workspace)
dms ipc call board listKanban
dms ipc call board addKanbanColumn "To-Do"
dms ipc call board renameKanbanColumn "<column-id>" "Doing"
dms ipc call board deleteKanbanColumn "<column-id>"
dms ipc call board moveKanbanColumn "<column-id>" 0
dms ipc call board addKanbanItem "<column-id>" "Task title" "Task description"
dms ipc call board updateKanbanItem "<item-id>" "New title" "New description"
dms ipc call board setKanbanItemTitle "<item-id>" "New title"
dms ipc call board setKanbanItemDescription "<item-id>" "New description"
dms ipc call board deleteKanbanItem "<item-id>"
dms ipc call board moveKanbanItem "<item-id>" "<column-id>" 0
```

Example niri binds:

```kdl
Mod+V hotkey-overlay-title="DMS Board" {
    spawn-sh "dms ipc call board togglePanel"
}
Mod+Shift+V hotkey-overlay-title="Add to note card" {
    spawn-sh "dms ipc call board addClipboardToNoteCard"
}
```

## Screenshots

### Notes

![DMS Board – Notes](screenshots/board-notes.png)

### Kanban

![DMS Board – Kanban](screenshots/board-kanban.png)

## Data storage

All data is stored by default under `~/.config/dms-board/data/`:

| File / folder | Contents |
| --- | --- |
| `workspaces.json` | Workspace list and active workspace id |
| `notecards/*.json` | One JSON file per note; each note has a `workspaceId` |
| `kanban.json` | Kanban columns and items keyed by workspace id |

Notes and kanban records are filtered by the active workspace, so each workspace is isolated. Deleting a workspace also removes that workspace's note files and kanban data.

## Blurring the background (niri)

```kdl
layer-rule {
    match namespace="^dms-board-panel"
    background-effect {
        blur true
        xray false
    }
}
```
