---
title: Keybindings
description: Keyboard and pointer controls defined by the active Hyprland configuration.
order: 30
---

::page{layout="docs" width="normal" sidebar=true}

# Keybindings

The AGS keybind sheet renders the tables on this page. `dot/hypr/.config/hypr/keybinds.lua` remains authoritative for live behavior, so update this guide with every binding change.

The tracked Vial backup is `hardware/keyboards/s.vil`, with layer 0 as the primary shortcut layer. Letter shortcuts below keep their former QWERTY physical positions while naming the key emitted by layer 0. Modifier names remain unchanged because the layout still emits the standard left Alt, Ctrl, GUI/Super, and Shift keycodes.

## Shell and environment controls

| Keybinding | Description |
|---|---|
| Tap `SUPER`                | Open AGS Apps                 |
| Hold `CTRL`, tap `SUPER`   | Open AGS Apps (dedicated GPU) |
| `SUPER` `Space`            | Select English input          |
| `SUPER` `Alt` `Space`      | Select Mandarin (`pinyin`)    |
| `SUPER` `SHIFT` `Space`    | Select Japanese (`mozc`)      |
| `SUPER` `Delete`           | Open AGS Power                |
| `SUPER` `SHIFT` `Delete`   | Lock screen                   |
| `SUPER` `SHIFT` `CTRL` `P` | Reload configs                |
| `SUPER` `Z`                | Toggle AGS bar                |
| `SUPER` `Slash (/)`        | Toggle keybind sheet          |
| `SUPER` `Bracket Left ([)` | Toggle laptop controls        |
| `SUPER` `Bracket Right (])` | Toggle desktop/day planner   |

The two launcher shortcuts run when `SUPER` is released. Holding `SUPER` for another chord does not open the launcher on key-down.

## System hardware utilities

| Keybinding | Description |
|---|---|
| `Audio Mute`              | Mute                          |
| `Audio Volume Up`         | Volume up                     |
| `Audio Volume Down`       | Volume down                   |
| `Mon Brightness Up`       | Brightness up                 |
| `Mon Brightness Down`     | Brightness down               |
| `SUPER` `Equal (=)`       | Volume up                     |
| `SUPER` `Minus (-)`       | Volume down                   |
| `SUPER` `H`               | Mute                          |
| `SUPER` `Alt` `Equal (=)` | Brightness up                 |
| `SUPER` `Alt` `Minus (-)` | Brightness down               |
| `SUPER` `V`               | Open AGS Clipboard            |
| `SUPER` `R`               | Screenshot region → clipboard |
| `SUPER` `Alt` `R`         | Screenshot window → clipboard |
| `SUPER` `SHIFT` `R`       | Screenshot region → edit      |
| `SUPER` `SHIFT` `Alt` `R` | Screenshot window → edit      |
| `SUPER` `CTRL` `R`        | Screenshot region → file      |
| `SUPER` `CTRL` `Alt` `R`  | Screenshot window → file      |
| `SUPER` `Comma (,)`       | Click-to-select cursor mode   |
| `SUPER` `Period (.)`      | Grid cursor mode              |

## Media player controls

| Keybinding | Description |
|---|---|
|`SUPER` `KP_Delete`|Current Player|
|`SUPER` `KP_Insert`|Play / Pause|
|`SUPER` `Left`|Seek back 5s|
|`SUPER` `Right`|Seek forward 5s|
|`SUPER` `Alt` `Left`|Previous track|
|`SUPER` `Alt` `Right`|Next track|
|`SUPER` `Up`|Volume up|
|`SUPER` `Down`|Volume down|
|`SUPER` `Alt` `Up`|Next player|
|`SUPER` `Alt` `Down`|Previous player|

## Application Launchers

| Keybinding | Description |
|---|---|
|`SUPER` `Q`|Open terminal|
|`SUPER` `W`|Open browser|
|`SUPER` `F`|Open file manager|
|`SUPER` `P`|Open text editor|
|`SUPER` `B`|Open calculator|
|`SUPER` `Alt` `KP_Insert`|Launch default preset|

## Window management

### Display and mouse controls

| Keybinding | Description |
|---|---|
| `SUPER` `Left Mouse Drag`  | Move window        |
| `SUPER` `Right Mouse Drag` | Resize window      |
| `SUPER` `D`                | Close window       |
| `SUPER` `SHIFT` `D`        | Force close window |
| `SUPER` `Y`                | Toggle floating    |
| `SUPER` `S`                | Toggle maximize    |
| `SUPER` `T`                | Toggle IME-safe fullscreen |
| `SUPER` `O`                | Pin window         |
| `SUPER` `Middle Mouse`     | Toggle floating    |
| `SUPER` `Alt` `Middle Mouse` | Pin window       |
| `SUPER` `SHIFT` `Middle Mouse` | Float, pin, and size for video |
| `SUPER` `Mouse Wheel Up/Down` | Move a floating window clockwise/anticlockwise between corners |
| `SUPER` `SHIFT` `Mouse Wheel Up/Down` | Shrink/enlarge a floating window |

`SUPER S` toggles ordinary maximization. `SUPER T` asks the client for fullscreen UI while keeping Hyprland in its maximized state, because true compositor fullscreen can hide Fcitx Wayland candidate popups. Both modes drop workspace gaps, borders, and the AGS bar, but `SUPER T` also gives applications their fullscreen interface while keeping Pinyin and Mozc candidates visible.

Obsidian's primary `notes` vault window opens in IME-safe fullscreen: Hyprland maximizes it internally, reports fullscreen to Obsidian, and suppresses later client fullscreen requests. Separate native modal windows are centered and floated above it with fullscreen requests suppressed. Settings and Community Plugins are views inside the primary Obsidian surface rather than separate compositor windows, so Hyprland cannot float them independently. AGS unmaps its bar on that workspace, while Pinyin and Mozc candidates and genuine floating windows remain visible above it.

### Layout navigation and adjustments

| Keybinding | Description |
|---|---|
| `SUPER` `M` / `I` / `E` / `N`         | Focus left / right / up / down       |
| `SUPER` `SHIFT` `M` / `I` / `E` / `N` | Move window left / right / up / down |
| `SUPER` `SHIFT` `Minus (-)`           | Decrease split ratio                 |
| `SUPER` `SHIFT` `Equal (=)`           | Increase split ratio                 |

## Tabbed Windows (Groups)

| Keybinding | Description |
|---|---|
| `SUPER` `Alt` `Backslash (\)`       | Toggle window group                         |
| `SUPER` `Alt` `Bracket Left ([)`    | Previous tab in group                       |
| `SUPER` `Alt` `Bracket Right (])`   | Next tab in group                           |
| `SUPER` `Alt` `M` / `I` / `E` / `N` | Move window into group (left/right/up/down) |
| `SUPER` `Alt` `Backspace`           | Toggle group lock                           |

## Workspace controls

### Target navigation

| Keybinding | Description |
|---|---|
| `SUPER` `[1 - 0]`        | Go to workspace 1–10         |
| `SUPER` `Semicolon (;)`  | Go to workspace on the left  |
| `SUPER` `Apostrophe (')` | Go to workspace on the right |
| `SUPER` `Grave`          | Toggle scratchpad            |

### Workspace relocation and swapping

| Keybinding | Description |
|---|---|
| `SUPER` `SHIFT` `[1 - 0]`           | Move window to workspace and follow                  |
| `SUPER` `SHIFT` `Alt` `[1 - 0]`     | Move window to workspace, stay on current            |
| `SUPER` `SHIFT` `;` / `'`           | Move window to left/right workspace and follow       |
| `SUPER` `SHIFT` `Alt` `;` / `'`     | Move window to left/right workspace, stay on current |
| `SUPER` `SHIFT` `Grave`       | Move window to scratchpad and follow                 |
| `SUPER` `SHIFT` `Alt` `Grave` | Move window to scratchpad, stay on current           |
| `SUPER` `Alt` `[1 - 0]`             | Swap current workspace with another                  |
| `SUPER` `Alt` `;` / `'`             | Swap current workspace with left/right workspace     |

Workspace numbers are relative to the active monitor. Each monitor owns a block of ten workspace IDs.
