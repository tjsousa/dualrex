# DualRex

A menu-bar app that turns a DualSense (or any extended gamepad) into a keyboard for
terminal and coding-agent work on macOS: Rex (by Superlogical) panes and
tabs, Claude Code, Wispr Flow push-to-talk, and Shoji window switching.

Hold **L2** to switch every button to its second key.

| Button | Key | With L2 |
|---|---|---|
| Cross | Enter (hold: Ctrl+Enter) | new tab |
| Circle | Esc | close pane |
| Square | Backspace (repeats) | close tab |
| Triangle | View Activity | Go to Anything |
| D-pad | arrows (repeat) | panes ←/→, sessions ↑/↓ |
| L1 / R1 | previous / next tab | move tab forward / split right |
| Options | Claude mode (Shift+Tab) | float pane |
| Create | copy | zoom pane |
| L3 / R3 | rex-open picker / Ghostty quick terminal | Insert Path… / Go to Directory… |
| R2 (hold) | Wispr push-to-talk | split down |
| Touchpad | Wispr hands-free | |
| Left stick | scroll | |
| Right stick | flick between Shoji windows | |

Rex shortcuts use Hyper (Ctrl+Option+Cmd); bind them in Rex to match. The mapping lives in
`Sources/DualRexCore/Layouts/rex-claude.json`; the engine is in `DualRexCore`.

## Install

```sh
brew install --cask tjsousa/cask/dualrex
```

The cask installs the signed release, which includes the optional Pro features. To build the
free app from source instead:

```sh
./build.sh && cp -R build/DualRex.app /Applications/
```

Then grant **Accessibility** access when asked (System Settings → Privacy & Security), since
DualRex sends key presses to other apps. Use the menu to turn it off while gaming, or to
launch it at login.

`build.sh` produces an unsigned local app and does not use signing identities.
Accessibility access may need granting again after rebuilding.

`DualRexCore` exports the Codable layout model, JSON validation, mapping engine and
`LayoutProvider.currentLayout()` extension point. Run `swift test --disable-sandbox`
to check the default mapping and key lifecycle.

## License

MIT

## Layouts

Choose **Layout** in the menu to switch by hand. **Import layout from URL…** accepts
an HTTPS JSON URL (including raw gists), or a single-file gist page. Imports are
validated, saved and selected; duplicate IDs get a new ID so existing files survive.
**Reveal layouts folder** opens `~/Library/Application Support/DualRex/Layouts`.
Files edited by hand are reloaded when the menu opens. Invalid files are skipped
with a notice. The bundled default is always available.

Use the bundled JSON as the format reference: `id`, `name`, `apps` (bundle IDs),
`bindings`, `scroll` (left stick), and optional `flick` (right stick direction keys).
Each binding has `button`, `key`, `repeats`, optional `l2`, and optional `longPress`
(`key` and `after` in seconds). Keys use macOS virtual key codes and a `modifiers`
array containing `control`, `option`, `shift`, and/or `command`. L2 is the layer
modifier. Long press and repeat cannot be enabled together. Repeat starts after
0.35 seconds, then runs every 0.05 seconds; L2 actions do not repeat.

Layouts are freely readable, editable and shareable JSON. The free app ignores
`apps`; Pro can use those bundle IDs for automatic switching. Both builds share
the free menu through `DualRexCore.DualRexApplication`, so licence fallback keeps
the same layout import and manual selection behavior. Automatic updates (Sparkle) ship only
in the released Pro build; this source build has none.
