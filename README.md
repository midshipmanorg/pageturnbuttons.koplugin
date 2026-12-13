# pageturnbuttons.koplugin – extra page turn buttons for KOReader

A [KOReader](https://github.com/koreader/koreader) plugin that makes additional hardware
buttons turn pages. Written for the **PocketBook Q (PB5084)**: its right-hand buttons turn pages
out of the box, the two left-hand buttons do nothing.

## Why the buttons do nothing

KOReader translates key codes into names such as `LPgFwd` through `Device.input.event_map`.
Codes that are missing from that map are silently dropped by `Input:handleKeyBoardEv`.
This plugin adds the extra buttons to the map as `LPgFwd` (next page) and `LPgBack`
(previous page), which both the paging (PDF/CBZ) and rolling (EPUB) readers already
bind to page turning.

## Usage

- **Default:** on PocketBook (InkView input mode) the second page buttons
  `IV_KEY_PREV2` (−28) and `IV_KEY_NEXT2` (−29) are mapped to previous/next, but only
  if KOReader does not already use these codes. Nothing to configure if your buttons send these codes.
- **Learn a button:** Settings (gear) → Navigation → Physical buttons → **Extra page turn buttons**
  → *Learn button for next page* (or *previous page*), then press the button. If the code is
  already used by KOReader, you are asked before it is reassigned.
- **Swap direction**, **Button test** (shows code and current function of a button) and
  **Restore default** are in the same menu.
- The mapping is stored in `settings.reader.lua` as `pageturnbuttons_map`.

The UI is in English with a German translation (`pageturnbuttons_i18n.lua`).

## Installation

Copy this folder as `pageturnbuttons.koplugin` into `koreader/plugins/`
(on PocketBook: `applications/koreader/plugins/`) and restart KOReader.

## Tests

    luajit test/unit.lua

## License

AGPL-3.0, like KOReader.
